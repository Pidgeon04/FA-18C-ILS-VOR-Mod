-- Tests CF188/CAP: the registry, the HSI reader against readouts from a real flight, and the
-- command checks. No ED files needed.
-- usage: lua5.1 test_capabilities.lua <repository folder>
local repo = arg[1] .. "/"
local CF188 = repo .. "mod/Mods/aircraft/FA-18C/Cockpit/Scripts/CF188/"

local function read_file(path)
    local f = assert(io.open(path, "rb"), "can't open " .. path)
    local text = f:read("*a")
    f:close()
    return (text:gsub("\r\n", "\n"))
end
local function fixture(name) return read_file(repo .. "tests/fixtures/hsi/" .. name .. ".txt") end
local function eq(got, want, what)
    assert(got == want, string.format("%s: expected %s, got %s", what, tostring(want), tostring(got)))
end

---------------------------------------------------------------------- Registry
dofile(repo .. "tools/registry.lua")
local registry, tables = cf188_load_registry(CF188)
assert(#registry.order > 0)

local cmake = read_file(repo .. "CMakeLists.txt")
for _, id in ipairs(registry.order) do
    local f = registry.features[id]
    for _, fn in ipairs(f.functions) do
        assert(read_file(CF188 .. fn[1]):find(fn[2], 1, true), id .. ": " .. fn[2] .. " is not in " .. fn[1])
    end
    for _, name in ipairs(f.tests) do assert(cmake:find("NAME " .. name .. "%s"), id .. ": no test " .. name) end
end
eq(read_file(repo .. "docs/HSI-CAPABILITIES.md"), cf188_registry_doc(registry, tables),
    "docs/HSI-CAPABILITIES.md is out of date, run lua5.1 tools/registry.lua doc")

-- Bad entries are refused.
local function feature(changes)
    local f = {id = "f", title = "t", kind = "command", state = "flown", readback = "r", fallback = "f", flight_test = "f",
        interfaces = {"i"}, functions = {{"a", "b"}}, tests = {"t"}}
    for k, v in pairs(changes) do f[k] = v end
    return f
end
local function rejects(evidence, changes, reason)
    local ok, why = pcall(CF188_Registry, {{interfaces = {{id = "i", what = "w", source = "s", evidence = evidence, build = "1"}}, features = {feature(changes)}}})
    assert(not ok and tostring(why):find(reason, 1, true), "should be refused for: " .. reason .. ", got " .. tostring(why))
end
rejects("script", {}, "marked flown but")
rejects("guide", {state = "tested"}, "which is only guide")
rejects("flown", {interfaces = {"j"}}, "unknown interface")
rejects("flown", {interfaces = {}}, "names no interface")
rejects("flown", {tests = {}}, "names no test")
rejects("rumour", {}, "unknown evidence")

eq(registry.may_command("hsi.select_waypoint"), true, "flown command")
eq(registry.may_command("hsi.show_waypoint_page"), false, "unflown command")
eq(registry.may_command("hsi.show_waypoint_page", true), true, "unflown command, allowed")
eq(registry.may_command("hsi.select_waypoint_absolute", true), false, "blocked command")
eq(registry.may_command("hsi.edit_waypoint", true), false, "planned command")
eq(registry.may_command("hsi.read_page", true), false, "not a command")
eq(registry.may_command("nonsense", true), false, "unknown command")

---------------------------------------------------------------------- Host in a stand-in for DCS
LockOn_Options = {script_path = "@/"}
local real_dofile, real_loadfile = dofile, loadfile
local config_changes, replaced = {}, {}
function loadfile(path)
    local file = path:match("^@/CF188/(.*)")
    if replaced[file] then return replaced[file] end
    if file == "CAP/config.lua" then
        return function()
            local c = real_dofile(CF188 .. file)
            assert(c.enabled == false, "off unless somebody switches it on")
            c.enabled = true
            for k, v in pairs(config_changes) do c[k] = v end
            return c
        end
    end
    return real_loadfile(CF188 .. (file or path))
end
real_dofile(CF188 .. "CAP/host.lua")

local shown, logged, presses, reads, busy, wypt
local host
local function start(changes)
    config_changes = changes or {}
    shown, logged, presses, reads, busy = {}, {}, {}, 0, {}
    wypt = {busy = function() return wypt.target ~= nil end, go_to = function(n) wypt.target = n end}
    host = CF188_CapHost({
        read = function(i) reads = reads + 1; return shown[i] or "" end,
        press = function(d, b, v)
            presses[#presses + 1] = d .. ":" .. b .. ":" .. v
            if wypt.on_press then wypt.on_press(d, b, v) end
        end,
        waypoint = wypt,
        stock_ufc_busy = function() return busy.ufc end,
        button_busy = function() return busy.button end,
        log = function(text) logged[#logged + 1] = text end,
    })
end
local function run(seconds, each)
    for _ = 1, math.floor(seconds / 0.05 + 0.5) do
        if each then each() end
        host.update(0.05)
    end
end
local function fact(name) return (host.state.get(name)) end
local function log_has(text) return table.concat(logged, "\n"):find(text, 1, true) ~= nil end

---------------------------------------------------------------------- Reading, from flight readouts
start()
run(1)
eq(fact("hsi.page.ampcd"), nil, "nothing shown is unknown"); eq(fact("hsi.tcn_boxed"), nil, "unknown, not false")

shown = {[2] = fixture("left_ddi_stores"), [3] = fixture("right_ddi_radar"), [4] = fixture("ampcd_main")}
run(1)
eq(fact("hsi.page.left"), "other", "left"); eq(fact("hsi.page.right"), "other", "right"); eq(fact("hsi.page.ampcd"), "main", "AMPCD")
eq(fact("hsi.waypoint"), "0", "waypoint on the main page"); eq(fact("hsi.scale"), 40, "scale"); eq(fact("hsi.course"), nil, "no course")
for _, b in ipairs({"tcn", "wypt", "icls", "land_ils", "vor"}) do eq(fact("hsi." .. b .. "_boxed"), false, b) end

shown[4] = fixture("ampcd_main_tcn_boxed"); run(1)
eq(fact("hsi.tcn_boxed"), true, "TCN boxed"); eq(fact("hsi.course"), 250, "course"); eq(fact("hsi.wypt_boxed"), false, "WYPT")
assert(log_has("hsi.tcn_boxed false -> true"), "changes are logged")

-- Our ILS button has the stock one's name. Only its parent tells them apart.
shown[4] = fixture("ampcd_main_land_ils_boxed"); run(1)
assert(shown[4]:find("ILS_1__id", 1, true))
eq(fact("hsi.land_ils_boxed"), true, "land ILS boxed"); eq(fact("hsi.icls_boxed"), false, "not the carrier ILS")

shown[4] = fixture("ampcd_data_wypt_8"); run(1)
eq(fact("hsi.page.ampcd"), "data_wypt", "DATA"); eq(fact("hsi.waypoint"), "8", "waypoint on DATA")
eq(fact("hsi.land_ils_boxed"), true, "boxes stand while the main menu is away")
local d = fact("hsi.waypoint.details")
eq(d.number, "8", "details"); eq(d.latitude, "N  0°00.00'", "latitude"); eq(d.longitude, "E  0°00.00'", "longitude")
eq(d.grid, "31N AA 660000", "grid"); eq(d.elevation, "0FT", "elevation")

-- Made up from the readouts: things not in the logs.
local function swap(text, from, to)
    local a, b = text:find(from, 1, true)
    assert(a, "not in the readout: " .. from)
    return text:sub(1, a - 1) .. to .. text:sub(b + 1)
end
local bar = shown[4]:match("^%-+\n")
shown[4] = swap(fixture("ampcd_data_wypt_8"), "WYPT_Page_Number\n8\n", "WYPT_Page_Number\nM3\n"); run(1)
eq(fact("hsi.waypoint"), "M3", "mark point")
shown[4] = swap(fixture("ampcd_main"), "VEC_1__id:1\n", "ILS_1__id:5\nI\nL\nS\n" .. bar .. "ILS_1_box__id:6\n\n" .. bar .. "VEC_1__id:1\n"); run(1)
eq(fact("hsi.icls_boxed"), true, "carrier ILS boxed"); eq(fact("hsi.land_ils_boxed"), false, "land ILS isn't")
shown[4] = swap(fixture("ampcd_main"), "Symbol_124-arrow-up", "WYPT_1_box__id:80\n\n" .. bar .. "Symbol_124-arrow-up"); run(1)
eq(fact("hsi.wypt_boxed"), true, "WYPT boxed")
-- Sub-menu: the page is still up, its main menu isn't, and the boxes stand.
shown[4] = fixture("ampcd_main"):gsub("CF188_HSI_ILS_Menu", "gone"); run(1)
eq(fact("hsi.page.ampcd"), "submenu", "sub-menu"); eq(fact("hsi.wypt_boxed"), true, "box stands")
-- The HSI moves to the left DDI.
shown = {[2] = fixture("ampcd_main_tcn_boxed"), [4] = fixture("right_ddi_radar")}; run(1)
eq(fact("hsi.page.left"), "main", "HSI on the left"); eq(fact("hsi.page.ampcd"), "other", "and gone from the AMPCD"); eq(fact("hsi.page.right"), nil, "off")

-- Broken text is no reading, and never an error.
for _, text in ipairs({"", "garbage", "-----\n", "-----\nA\n\nchildren are {\n", "}\n}\n", "-----\nWYPT_Grid_label\nGRID\n", "-----\nWYPT_Grid_label\nGRID\n-----\nWYPT_Page_Number\n??\n"}) do
    shown[4] = text; run(1)
end
eq(fact("hsi.waypoint"), "0", "the last good number stands"); assert(not log_has("stopped"), "no error")
eq(fixture("ampcd_main"):len() > 13000, true, "whole readout")

-- DCS's own UFC page.
local function ufc(...)
    local names = {"OptionDisplay1", "OptionCueing1", "OptionDisplay2", "OptionCueing2", "OptionDisplay3", "OptionCueing3", "OptionDisplay4",
        "OptionCueing4", "OptionDisplay5", "OptionCueing5", "ScratchPadString1Display", "ScratchPadString2Display", "ScratchPadNumberDisplay"}
    local out = {bar .. "UFC_MainDummy\n\nchildren are {\n"}
    for i, name in ipairs(names) do out[#out + 1] = bar .. "UFC_" .. name .. "\n" .. (select(i, ...) or "") .. "\n" end
    return table.concat(out) .. "}\n"
end
start(); shown = {[4] = fixture("ampcd_data_wypt_8"), [6] = ufc("WYPT", ":", "MRKP")}; run(1)
eq(fact("ufc.stock"), "1[:WYPT] 2[MRKP] 3[] 4[] 5[] pad[||]", "stock UFC")
shown[6] = ufc("WYPT", ":", "MRKP", "", "", "", "", "", "", "", "", "", "     27"); run(1)
assert(fact("ufc.stock"):find("pad[||     27]", 1, true), "spaces are kept")
eq(fact("hsi.sequence"), "0- 1", "sequence line"); eq(#presses, 0, "reading presses nothing")

-- One display per frame: the three displays twice a second, the UFC five times.
shown = {}; reads = 0
run(10); assert(reads >= 95 and reads <= 113, "reads in 10 s: " .. reads)
for _ = 1, 20 do reads = 0; host.update(0.05); assert(reads <= 1, "one display per frame") end
local before = #logged; run(5); eq(#logged, before, "nothing new, nothing logged"); eq(#presses, 0, "reading presses nothing")

---------------------------------------------------------------------- Commands
local function result_of(name, argument)
    local r = {}
    r.first, r.why = host.request(name, argument, function(status, reason) r.status, r.reason = status, reason end)
    return r
end
local function page(n) return swap(fixture("ampcd_data_wypt_8"), "WYPT_Page_Number\n8\n", "WYPT_Page_Number\n" .. n .. "\n") end

start(); shown[4] = page(8); run(1)
local r = result_of("hsi.select_waypoint", 25); eq(r.first, "started", "select"); eq(wypt.target, 25, "handed to the waypoint entry")
eq(result_of("hsi.select_waypoint", 3).status, "refused", "one at a time")
run(1); eq(r.status, nil, "sent is not confirmed")
shown[4] = page(20); run(0.5); eq(r.status, nil, "on its way")
shown[4] = page(25); wypt.target = nil; run(0.1); eq(r.status, nil, "has to stand still"); run(0.5); eq(r.status, "confirmed", "select")
r = result_of("hsi.select_waypoint", 30); shown[4] = page(4); run(0.3); eq(r.status, nil, "still working"); wypt.target = nil; run(0.3)
eq(r.status, "failed", "ended elsewhere"); assert(r.reason:find("waypoint 4"), r.reason)
-- A reading from before the command proves nothing.
r = result_of("hsi.select_waypoint", 4); shown[4] = nil; wypt.target = nil; run(11); eq(r.status, nil, "waiting"); run(1.5); eq(r.status, "timeout", "display gone")

start(); shown[4] = page(8); run(1)
for _, n in ipairs({-1, 60, 2.5, "7", 0 / 0}) do eq(result_of("hsi.select_waypoint", n).status, "refused", "waypoint " .. tostring(n)) end
eq(result_of("hsi.select_waypoint").status, "refused", "no number")
busy.ufc = true; eq(result_of("hsi.select_waypoint", 1).status, "refused", "UFC in use"); busy.ufc = false
busy.button = true; eq(result_of("hsi.select_waypoint", 1).status, "refused", "button in use"); busy.button = false
wypt.target = 9; eq(result_of("hsi.select_waypoint", 1).status, "refused", "pilot's entry under way"); eq(wypt.target, 9, "left alone"); wypt.target = nil
shown[4] = fixture("ampcd_main"); run(1); eq(result_of("hsi.select_waypoint", 1).status, "refused", "not on DATA")
eq(result_of("hsi.nonsense").status, "unsupported", "unknown")
eq(result_of("hsi.show_waypoint_page").status, "unsupported", "not flown yet"); eq(#presses, 0, "refusing presses nothing"); eq(wypt.target, nil, "nor starts")

start({allow_unflown = true}); shown[4] = fixture("ampcd_main"); run(1)
wypt.on_press = function(_, _, v) if v == 0 then shown[4] = page(8) end end
r = result_of("hsi.show_waypoint_page"); run(1); eq(r.status, "confirmed", "DATA opened")
eq(table.concat(presses, " "), "3:10:1 3:10:0", "one press, let go again")
eq(result_of("hsi.show_waypoint_page").status, "refused", "already there")
wypt.on_press = nil; shown[4] = fixture("ampcd_main"); run(1); presses = {}
r = result_of("hsi.show_waypoint_page"); run(3); eq(r.status, "timeout", "DATA didn't open"); eq(#presses, 2, "not pressed again")
shown[4] = fixture("ampcd_main"):gsub("CF188_HSI_ILS_Menu", "gone"); run(1)
eq(result_of("hsi.show_waypoint_page").status, "refused", "button 10 is something else in a sub-menu")

start({allow_unflown = true, dry_run = true}); shown[4] = fixture("ampcd_main"); run(1)
eq(result_of("hsi.show_waypoint_page").status, "dry run", "dry run"); eq(#presses, 0, "dry run presses nothing")

---------------------------------------------------------------------- Failures stay inside
start({enabled = false}); eq(host, nil, "switched off")
start({allow_unflown = true}); shown[4] = fixture("ampcd_main"); run(1)
result_of("hsi.show_waypoint_page")
shown = setmetatable({}, {__index = function() error("DCS says no") end}); run(1)
assert(log_has("stopped: ") and presses[#presses] == "3:10:0", "stops, and lets go of the button")
before = #logged; run(1); eq(#logged, before, "says so once")

-- A new behaviour is a file and a line in the index; if it breaks, the rest goes on.
replaced["CAP/index.lua"] = function()
    local index = real_dofile(CF188 .. "CAP/index.lua")
    index.behaviors[#index.behaviors + 1] = "behaviors/new.lua"
    index.behaviors[#index.behaviors + 1] = "behaviors/broken.lua"
    return index
end
replaced["CAP/behaviors/broken.lua"] = function() return {name = "broken", update = function() error("oops") end} end
local asked
replaced["CAP/behaviors/new.lua"] = function()
    return {name = "new", update = function(state, request)
        if not asked and state.get("hsi.page.ampcd") == "data_wypt" then asked = request("hsi.select_waypoint", 12) end
    end}
end
start({behaviors = {state_log = true, new = true, broken = true}}); shown[4] = page(8); run(1)
eq(asked, "started", "new behaviour"); eq(wypt.target, 12, "its command"); assert(log_has("behaviour broken stopped"))
assert(log_has("state: "), "the log goes on")
print("Capabilities test passed.")
