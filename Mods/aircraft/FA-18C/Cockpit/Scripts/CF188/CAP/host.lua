-- CF-188 capabilities: runs them inside the CF188_ILS device. Reads the displays, carries out
-- commands and runs the behaviours. If anything in here fails it logs that once and stops; the
-- VOR/ILS device goes on without it.
--
-- dofile'd by ILS/ils_device.lua; defines the global CF188_CapHost(env) -> host, or nil when off.
-- env:
--   read(indicator)                 list_indication
--   press(display, button, value)   works a pushbutton, display 1 = left DDI, 2 = right, 3 = AMPCD
--   waypoint                        CF188_WyptEntry, or false
--   stock_ufc_busy()                true while our code is working the stock UFC
--   button_busy()                   true while our code is working a display button
--   log(text)

local DIR = LockOn_Options.script_path .. "CF188/CAP/"

-- Runs one of our files and hands back what it returns. (Not dofile: nothing in the project has
-- shown that DCS's own version of that returns anything.)
local function run(file)
    return assert(loadfile(DIR .. file))()
end

function CF188_CapHost(env)
    local config = run("config.lua")
    if not config.enabled then return nil end
    for _, file in ipairs({"indication.lua", "observer.lua", "registry.lua", "commander.lua"}) do run(file) end
    local index = run("index.lua")

    local self = {}
    local time = 0
    local function now() return time end
    local function log(text) env.log("CAP " .. text) end

    local tables = {}
    for _, file in ipairs(index.registry) do tables[#tables + 1] = run(file) end
    local registry = CF188_Registry(tables)
    local state = CF188_Observer(now)
    local commander = CF188_Commander({state = state, registry = registry, env = env, config = config, now = now, log = log})
    self.state, self.registry, self.request = state, registry, commander.request

    -- Sources: {name =, indicator =, period = s, read = function(tree or nil, state)}.
    -- They take turns, so that no frame reads more than one display unless a command needs it.
    local sources = {}
    for _, file in ipairs(index.sources) do
        for _, s in ipairs(run(file)) do
            s.next = #sources * 0.1
            sources[#sources + 1] = s
            sources[s.name] = s
        end
    end
    for _, file in ipairs(index.commands) do
        for name, command in pairs(run(file)) do commander.add(name, command) end
    end
    local behaviors = {}
    for _, file in ipairs(index.behaviors) do
        local b = run(file)
        if config.behaviors[b.name] then behaviors[#behaviors + 1] = b end
    end

    local function sample(source)
        source.next = time + source.period
        local tree = CF188_ParseIndication(env.read(source.indicator))
        source.read(tree, state)
    end

    local function update(dt)
        time = time + dt
        local due
        for _, s in ipairs(sources) do
            if time >= s.next and (not due or s.next < due.next) then due = s end
        end
        if due then sample(due) end
        for _, name in ipairs(commander.sources()) do
            if sources[name] ~= due then sample(sources[name]) end
        end
        commander.update()
        for i = #behaviors, 1, -1 do
            local b = behaviors[i]
            local ok, why = pcall(b.update, state, self.request, log, dt)
            if not ok then
                table.remove(behaviors, i)
                log("behaviour " .. b.name .. " stopped: " .. tostring(why))
            end
        end
    end

    local stopped = false
    function self.update(dt)
        if stopped then return end
        local ok, why = pcall(update, dt)
        if ok then return end
        stopped = true
        pcall(commander.abort, "capabilities stopped") -- lets go of a button we may be holding
        log("stopped: " .. tostring(why))
    end

    log(string.format("ready: %d features, %d behaviours on%s", #registry.order, #behaviors, config.dry_run and ", dry run" or ""))
    return self
end
