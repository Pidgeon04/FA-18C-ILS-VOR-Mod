-- Smoke test for the Lua binding. Usage: lua5.1 test_binding.lua <path to module>
local path = assert(arg[1], "pass the module path")
local open = assert(package.loadlib(path, "luaopen_cf188_core"))
local core = open()

assert(type(core.version()) == "string")
core.clear_stations()
local n = core.add_station({
    frequency_hz = 110300000, ident = "ILU", name = "Batumi",
    loc_x = -356584.8125, loc_y = 10.03, loc_z = 618472.4375, loc_direction_deg = -54.415131,
    gs_x = -355396.8125, gs_y = 10.04, gs_z = 616600.5,
})
assert(n == 1, "station count")

-- Missing required field must raise a Lua error, not crash.
assert(not pcall(core.add_station, { frequency_hz = 1 }))

core.set_power(true)
core.tune(110300000)
assert(core.tuned() == 110300000)

-- On the localizer centreline, 5 nm beyond the glideslope antenna, at ~3 degrees.
local dir = math.rad(-54.415131)
local lx, lz, gx, gz, gy = -356584.8125, 618472.4375, -355396.8125, 616600.5, 10.04
local gs_along = (gx - lx) * math.cos(dir) + (gz - lz) * math.sin(dir)
local along = gs_along + 5 * 1852
local x = lx + math.cos(dir) * along
local z = lz + math.sin(dir) * along
local horiz = math.sqrt((x - gx) ^ 2 + (z - gz) ^ 2)
local y = gy + math.tan(math.rad(3)) * horiz
local out
for _ = 1, 60 do out = core.update(0.05, x, y, z) end
assert(out.found and out.loc_valid and out.gs_valid, "valid on approach")
assert(math.abs(out.loc) < 0.05 and math.abs(out.gs) < 0.05, "centred")
assert(out.ident == "ILU")
assert(math.abs(out.course_deg - 125.584869) < 1e-3)

-- UFC page through the binding.
local r = core.ufc_press("KEY1")
assert(r.forward == "KEY1", "closed page passes keys through")
r = core.ufc_press("ILS")
assert(r.forward == nil, "ILS opens our page")
local d = core.ufc_display()
assert(d.active and d.opt1 == "VOR" and d.opt2 == "ILS" and d.cue2 == ":" and not d.entering and d.spnum == "110.30" and d.sp1 == "O" and d.sp2 == "N")
core.ufc_press("OPT2")
for _, k in ipairs({"KEY1", "KEY0", "KEY9", "KEY5", "KEY0"}) do core.ufc_press(k) end
assert(core.ufc_display().spnum == "10950" and core.ufc_display().entering)
r = core.ufc_press("ENT")
assert(r.request == "tune" and math.abs(r.hz - 109500000) < 1)
-- VOR: its own frequency; the ILS receiver goes quiet while it is selected.
assert(core.add_vor({frequency_hz = 116900000, ident = "LAS", x = 0, y = 600, z = 0, dme = true}) == 1)
r = core.ufc_press("OPT1")
assert(r.request == "mode" and core.mode() == "VOR")
core.tune_vor(116900000)
core.ufc_press("OPT1")
assert(core.ufc_display().spnum == "116.90" and core.ufc_display().cue1 == ":")
local v = core.update_vor(-18520, 3000, 0)
assert(v.found and v.valid and v.dme and v.ident == "LAS" and math.abs(v.ground_nm - 10) < 1e-6 and v.bearing_deg < 1e-6)
assert(not core.update(0.05, x, y, z).found)
core.ufc_press("OPT2")
assert(core.update(0.05, x, y, z).found and not core.update_vor(-18520, 3000, 0).found)
r = core.ufc_press("OPT5")
assert(r.forward == "ILS" and not core.ufc_display().active, "ICLS hands back to stock")
assert(not pcall(core.ufc_press, "BOGUS"))

print("Lua binding test passed: " .. core.version())
