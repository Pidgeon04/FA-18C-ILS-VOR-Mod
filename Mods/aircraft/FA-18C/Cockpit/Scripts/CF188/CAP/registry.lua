-- CF-188 capabilities: the registry. Every feature names the simulator interfaces it stands on,
-- and every interface says how we know it works. docs/HSI-CAPABILITIES.md is made from it.
--
-- Evidence, strongest first:
--   flown        seen working in the running jet, in dcs.log or by the pilot
--   script       this exact name or number is in the installed cockpit Lua; behaviour not seen
--   guide        described in a manual only
--   unavailable  looked for in the running jet and not there
-- Only "flown" is verified. script and guide are inferred.
--
-- State of a feature: "flown", "tested" (built, passes the tests, not flown), "planned", "blocked".
--
-- Defines the global CF188_Registry(files) -> registry; errors on a bad entry.

local RANK = {flown = 4, script = 2, guide = 1, unavailable = 0}
local STATES = {flown = true, tested = true, planned = true, blocked = true}
local KINDS = {read = true, command = true, draw = true}

function CF188_Registry(files)
    local self = {interfaces = {}, features = {}, order = {}}

    local function need(entry, id, field, kind)
        if type(entry[field]) ~= (kind or "string") or entry[field] == "" then
            error(string.format("registry: %s has no %s", tostring(id), field), 0)
        end
    end

    for _, file in ipairs(files) do
        for _, i in ipairs(file.interfaces or {}) do
            need(i, "an interface", "id")
            for _, field in ipairs({"what", "source", "evidence"}) do need(i, i.id, field) end
            if not RANK[i.evidence] then error("registry: " .. i.id .. ": unknown evidence " .. i.evidence, 0) end
            if i.evidence == "flown" then need(i, i.id, "build") end
            if self.interfaces[i.id] then error("registry: " .. i.id .. " is there twice", 0) end
            self.interfaces[i.id] = i
        end
    end
    for _, file in ipairs(files) do
        for _, f in ipairs(file.features or {}) do
            need(f, "a feature", "id")
            for _, field in ipairs({"title", "kind", "state", "readback", "fallback", "flight_test"}) do need(f, f.id, field) end
            for _, field in ipairs({"interfaces", "functions", "tests"}) do need(f, f.id, field, "table") end
            if not KINDS[f.kind] then error("registry: " .. f.id .. ": unknown kind " .. f.kind, 0) end
            if not STATES[f.state] then error("registry: " .. f.id .. ": unknown state " .. f.state, 0) end
            if self.features[f.id] then error("registry: " .. f.id .. " is there twice", 0) end
            if #f.interfaces == 0 then error("registry: " .. f.id .. " names no interface", 0) end
            for _, id in ipairs(f.interfaces) do
                local i = self.interfaces[id]
                if not i then error("registry: " .. f.id .. " uses unknown interface " .. id, 0) end
                -- A feature can't be better proven than what it stands on.
                if f.state == "flown" and i.evidence ~= "flown" then
                    error(string.format("registry: %s is marked flown but %s is only %s", f.id, id, i.evidence), 0)
                end
                if f.state == "tested" and RANK[i.evidence] < RANK.script then
                    error(string.format("registry: %s is built on %s, which is only %s", f.id, id, i.evidence), 0)
                end
            end
            if (f.state == "flown" or f.state == "tested") and (#f.tests == 0 or #f.functions == 0) then
                error("registry: " .. f.id .. " is built but names no test or function", 0)
            end
            self.features[f.id] = f
            self.order[#self.order + 1] = f.id
        end
    end

    -- Weakest evidence among the interfaces of a feature.
    function self.evidence(id)
        local worst
        for _, name in ipairs(self.features[id].interfaces) do
            local e = self.interfaces[name].evidence
            if not worst or RANK[e] < RANK[worst] then worst = e end
        end
        return worst
    end

    -- May a command of this feature be sent? allow_unflown: also if it is only "tested".
    function self.may_command(id, allow_unflown)
        local f = self.features[id]
        if not f then return false, "not in the registry: " .. tostring(id) end
        if f.kind ~= "command" then return false, id .. " is not a command" end
        if f.state == "flown" or f.state == "tested" and allow_unflown then return true end
        if f.state == "tested" then return false, "not proven in flight yet" end
        return false, "not available: " .. f.state
    end

    return self
end
