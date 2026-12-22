-- Works with the capability registry (CF188/CAP/registry), outside DCS.
--
--   lua5.1 tools/registry.lua doc                       writes docs/HSI-CAPABILITIES.md
--   lua5.1 tools/registry.lua check <Cockpit/Scripts>
--       looks up every name and number of the registry in the installed Hornet scripts. Run it
--       after a DCS update. Reads only.
--
-- Run from the repository's folder. tests/test_capabilities.lua uses cf188_registry_doc too.

local CF188 = "mod/Mods/aircraft/FA-18C/Cockpit/Scripts/CF188/"

function cf188_load_registry(cf188)
    dofile(cf188 .. "CAP/registry.lua")
    local tables = {}
    for _, file in ipairs(dofile(cf188 .. "CAP/index.lua").registry) do tables[#tables + 1] = dofile(cf188 .. "CAP/" .. file) end
    return CF188_Registry(tables), tables
end

local STATE = {
    flown = "Works, flown", tested = "Built, passes the tests, not flown",
    planned = "Not built", blocked = "Not possible with what DCS offers",
}

function cf188_registry_doc(registry, tables)
    local out = {}
    local function line(text, ...) out[#out + 1] = select("#", ...) > 0 and string.format(text, ...) or text end
    line("# What the mod can do with the HSI")
    line("")
    line("Made from `CF188/CAP/registry` by `lua5.1 tools/registry.lua doc`. Don't edit it by hand.")
    line("")
    line("**Verified** means seen working in the running jet. Everything else is **inferred**:")
    line("`script` = the name or number is in the installed cockpit files, `guide` = only in a manual,")
    line("`unavailable` = looked for in the running jet and not there.")
    line("")
    line("| Feature | State | Weakest evidence |")
    line("|---|---|---|")
    for _, id in ipairs(registry.order) do
        local f = registry.features[id]
        line("| [%s](#%s) | %s | %s |", f.title, id:gsub("%.", ""), STATE[f.state], registry.evidence(id))
    end
    for _, id in ipairs(registry.order) do
        local f = registry.features[id]
        line("")
        line("## %s", id)
        line("")
        line("%s. %s.", f.title, STATE[f.state])
        line("")
        line("- **Stands on:**")
        for _, name in ipairs(f.interfaces) do
            local i = registry.interfaces[name]
            line("  - %s `%s`: %s", i.evidence == "flown" and "Verified" or i.evidence == "unavailable" and "Unavailable" or "Inferred (" .. i.evidence .. ")", name, i.what)
        end
        if #f.functions > 0 then
            local names = {}
            for _, fn in ipairs(f.functions) do names[#names + 1] = string.format("`%s` (`%s`)", fn[1], fn[2]) end
            line("- **Our code:** %s", table.concat(names, ", "))
        end
        line("- **Readback:** %s", f.readback)
        line("- **If it can't:** %s", f.fallback)
        line("- **Tests:** %s", #f.tests > 0 and "`" .. table.concat(f.tests, "`, `") .. "`" or "none")
        line("- **In the jet:** %s", f.flight_test)
    end
    line("")
    line("## Interfaces")
    line("")
    line("| Interface | Evidence | Where from |")
    line("|---|---|---|")
    for _, t in ipairs(tables) do
        for _, i in ipairs(t.interfaces or {}) do
            line("| `%s` | %s%s | %s |", i.id, i.evidence, i.build and ", DCS " .. i.build or "", i.source)
        end
    end
    return table.concat(out, "\n") .. "\n"
end

local function read_file(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local text = f:read("*a")
    f:close()
    return text
end

local function check(scripts)
    if not scripts:find("[/\\]$") then scripts = scripts .. "/" end
    local registry, tables = cf188_load_registry(CF188)
    local bad, looked = 0, 0
    local function expect(ok, text, ...)
        looked = looked + 1
        if not ok then
            bad = bad + 1
            print("CHANGED: " .. string.format(text, ...))
        end
    end
    LockOn_Options = {script_path = scripts}
    dofile(scripts .. "devices.lua")
    dofile(scripts .. "command_defs.lua")
    local clickable = assert(read_file(scripts .. "clickabledata.lua"), "no clickabledata.lua in " .. scripts)
    for _, t in ipairs(tables) do
        for _, i in ipairs(t.interfaces or {}) do
            local c = i.check or {}
            for name, id in pairs(c.devices or {}) do
                expect(devices[name] == id, "%s: device %s is %s, was %d", i.id, name, tostring(devices[name]), id)
            end
            for group, commands in pairs(c.commands or {}) do
                for name, id in pairs(commands) do
                    local now = _G[group] and _G[group][name]
                    expect(now == id, "%s: command %s is %s, was %d", i.id, name, tostring(now), id)
                end
            end
            for number, label in pairs(c.clickable or {}) do
                local found = false
                for l in clickable:gmatch("[^\r\n]+") do
                    if l:find('"' .. label .. '"', 1, true) and l:find("[%s,]" .. number .. "%)") then found = true end
                end
                expect(found, "%s: argument %d is not \"%s\"", i.id, number, label)
            end
            if c.file then
                local text = read_file(scripts .. c.file)
                expect(text, "%s: no file %s", i.id, c.file)
                for _, name in ipairs(c.names) do
                    expect(text and text:find(name, 1, true), "%s: %s is not in %s", i.id, name, c.file)
                end
            end
        end
    end
    print(string.format("%d looked up, %d changed", looked, bad))
    return bad == 0
end

local mode = arg and arg[0] and arg[0]:find("registry%.lua$") and arg[1]
if mode == "doc" then
    local f = assert(io.open("docs/HSI-CAPABILITIES.md", "wb"))
    f:write(cf188_registry_doc(cf188_load_registry(CF188)))
    f:close()
elseif mode == "check" and arg[2] then
    os.exit(check(arg[2]) and 0 or 1)
elseif mode ~= nil and mode ~= false or arg and arg[0] and arg[0]:find("registry%.lua$") then
    print("usage: lua5.1 tools/registry.lua doc | check <Cockpit/Scripts folder>")
    os.exit(2)
end
