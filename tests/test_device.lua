-- Runs ILS/ils_device.lua against a small stand-in for DCS: a stock UFC with an ICLS page,
-- three displays, and the button and switch animations. No ED files needed.
-- usage: lua5.1 test_device.lua <CF188_Core module> <CF188 script folder> [no-steering]
local core_path, scripts = arg[1], arg[2]
local with_steering = arg[3] ~= "no-steering"

local real_dofile, real_loadlib = dofile, package.loadlib
LockOn_Options = {script_path = "@/"}
UFC_commands = nil
function dofile(path)
    local own = path:match("CF188/(.*)")
    if own == "options.lua" then
        assert(real_dofile(scripts .. "/" .. own).steering_circle == false, "off unless the installer writes otherwise")
        return {steering_circle = with_steering}
    end
    if own then return real_dofile(scripts .. "/" .. own) end
    if path:find("devices.lua", 1, true) then devices = {UFC = 25, MDI_LEFT = 35, MDI_RIGHT = 36, AMPCD = 37, CF188_ILS = 73} end
    if path:find("command_defs", 1, true) then
        MDI_commands = {MDI_Left_CRS_Positive = 3006, MDI_Left_CRS_Negative = 3007, MDI_PB_1 = 3101, MDI_PB_5 = 3105, MDI_PB_11 = 3111, MDI_PB_12 = 3112, MDI_PB_13 = 3113}
        AMPCD_commands = {AMPCD_PB_1 = 3201, AMPCD_PB_5 = 3205, AMPCD_PB_11 = 3211, AMPCD_PB_12 = 3212, AMPCD_PB_13 = 3213}
        UFC_commands = {}
        for i, n in ipairs({"FuncSwAP", "FuncSwIFF", "FuncSwTCN", "FuncSwILS", "FuncSwDL", "FuncSwBCN", "FuncSwOnOff",
            "OptSw1", "OptSw2", "OptSw3", "OptSw4", "OptSw5", "KbdSw0", "KbdSw1", "KbdSw2", "KbdSw3", "KbdSw4",
            "KbdSw5", "KbdSw6", "KbdSw7", "KbdSw8", "KbdSw9", "KbdSwCLR", "KbdSwENT"}) do UFC_commands[n] = 3000 + i end
    end
end
local real_loadfile = loadfile
function loadfile(path)
    local own = path:match("CF188/(.*)")
    if own == "CAP/config.lua" then -- off as shipped; on here, to see that it doesn't get in the way
        return function() local c = real_dofile(scripts .. "/" .. own); c.enabled = true; return c end
    end
    return real_loadfile(own and scripts .. "/" .. own or path)
end
package.preload["i_18n"] = function() return {translate = function(s) return s end} end
local core -- as the device loads it
package.loadlib = function(_, f)
    local open = assert(real_loadlib(core_path, f))
    return function(...) core = open(...); return core end
end
local function core_course() return (core.ils_steering()) end
local logged = {}
log = {INFO = 1, write = function(_, _, text) logged[#logged + 1] = text end}
function GetSelf() return {listen_command = function() end} end
function make_default_activity() end
local pos = {12000, 10 + 14500 * math.tan(math.rad(3.2)), 200}
local grid_heading, variation = 90, -12 -- degrees; getHeading() counts counter-clockwise here
function get_base_data()
    return {
        getSelfCoordinates = function() return unpack(pos) end,
        getHeading = function() return math.rad(360 - grid_heading) end,
        getTotalFuelWeight = function() return 4000 end,
        getEngineLeftFuelConsumption = function() return 1 end,
        getEngineRightFuelConsumption = function() return 1 end,
        getMagneticHeading = function() return math.rad((grid_heading + variation) % 360) end,
    }
end
local param = {}
function get_param_handle(n) return {set = function(_, v) param[n] = v end} end
BEACON_TYPE_ILS_LOCALIZER, BEACON_TYPE_ILS_GLIDESLOPE, BEACON_TYPE_VORTAC, BEACON_TYPE_VOR = 1, 2, 3, 4
BEACON_TYPE_ILS_FAR_HOMER, BEACON_TYPE_AIRPORT_HOMER_WITH_MARKER, BEACON_TYPE_DME = 5, 6, 7
local beacon_file = os.tmpname()
local f = io.open(beacon_file, "w")
f:write([[beacons = {
  {type = 1, frequency = 110300000, callsign = "ILU", display_name = "Batumi", position = {0, 10, 0}, direction = 0},
  {type = 2, frequency = 110300000, position = {-2500, 10, 120}},
  {type = 5, frequency = 443000, callsign = "AP", position = {7000, 10, 0}},
  {type = 6, frequency = 215000, callsign = "P", position = {4000, 10, 0}},
  {type = 3, frequency = 116900000, callsign = "LAS", position = {0, 10, 37040}},
  {type = 4, frequency = 112300000, callsign = "BLD", position = {0, 10, 37040}}}]])
f:close()
function get_terrain_related_data(k) return k == "beacons" and beacon_file or "Test" end

-- Stock UFC: ILS opens/closes the ICLS page, ON/OFF switches the ICLS while it is open.
local stock = {page = nil, icls = false, unreadable = false, tacan = false, clears = 0, clears_needed = 1}
local hsi = {[2] = "none", [3] = "none", [4] = "main"} -- display -> HSI menu
-- Stock HSI: TCN and WYPT share one box, and pressing the boxed one clears it.
local box, wypt_label = nil, "W\nY\nP\nT"
local function press_hsi(name) box = box ~= name and name or nil end
-- Waypoint page of HSI DATA: the arrows walk `ring`. With one_per_frame, DCS would take only
-- the first of several presses sent in one go.
local ring, at, one_per_frame, taken, arrow_presses = {}, 1, false, false, 0
for i = 0, 59 do ring[#ring + 1] = tostring(i) end
for i = 1, 9 do ring[#ring + 1] = "M" .. i end
local hold_ticks, pressed_at, tick = 0, nil, 0 -- how long DCS must see a press before it counts
local function press_arrow(step, value)
    if hold_ticks > 0 then -- counts on release
        if value == 1 then pressed_at = tick return end
        if not pressed_at or tick - pressed_at < hold_ticks then return end
    elseif value ~= 1 then return end
    arrow_presses = arrow_presses + 1
    if one_per_frame and taken then return end
    taken = true
    at = (at - 1 + step) % #ring + 1
end
local buttons = {} -- cockpit animations
local stock_course_presses = 0
function GetDevice(id)
    return {performClickableAction = function(_, command, value)
        if id == 35 and (command == 3006 or command == 3007) then -- DCS's course switch
            buttons[313] = value
            if value ~= 0 then stock_course_presses = stock_course_presses + 1 end
            return
        end
        if id >= 35 and id <= 37 and hsi[id - 33] == "data" then
            return press_arrow((command % 100 == 12 and 1) or (command % 100 == 13 and -1), value)
        end
        if id == 25 then -- DCS misses a UFC button that is let go in the frame it was pressed in
            if value == 1 then stock.down_at = {command, tick}
            elseif stock.down_at and stock.down_at[1] == command then assert(stock.down_at[2] < tick, "press too short for DCS: " .. command) end
        end
        if value ~= 1 then return end
        if id >= 35 and id <= 37 then
            local first = id == 37 and 3200 or 3100
            assert(hsi[id - 33] == "main", "pressed on a display without the HSI")
            if command == first + 1 then -- ACL: boxing it switches the carrier ILS on, and keeps it on
                if not stock.acl_stuck then stock.acl = not stock.acl end
                stock.icls = stock.icls or stock.acl
                return
            end
            return press_hsi(command == first + 5 and "TCN" or command == first + 11 and "WYPT")
        end
        assert(id == 25, "press on device " .. tostring(id))
        if command == UFC_commands.OptSw5 then stock.opt5 = (stock.opt5 or 0) + 1 end
        if (stock.misses or 0) > 0 and command == UFC_commands.FuncSwILS then stock.misses = stock.misses - 1; return end
        if command == UFC_commands.FuncSwILS then stock.page = stock.page ~= "ICLS" and "ICLS" or nil
        elseif command == UFC_commands.FuncSwTCN then stock.page = stock.page ~= "TCN" and "TCN" or nil
        elseif command == UFC_commands.KbdSwCLR then stock.clears = stock.clears + 1; if stock.clears >= stock.clears_needed then stock.page, stock.number, stock.csel = nil, nil, nil end
        elseif command == UFC_commands.FuncSwOnOff and stock.page == "ICLS" then stock.icls = stock.acl or not stock.icls
        elseif command == UFC_commands.FuncSwOnOff and stock.page == "TCN" then stock.tacan = not stock.tacan end
    end}
end
local stock_hsi, stock_hud = "", "" -- extra stock text on the HSI and HUD
function list_indication(i)
    if i == 6 then
        local tacan = stock.page == "TCN" and stock.tacan
        local ils = stock.page == "ICLS" and not (stock.unreadable and param.CF188_UFC_ACTIVE == 1)
        return "---\nUFC_MainDummy\n\nchildren are {\n---\nUFC_OptionDisplay1\n" .. (ils and "CHNL" or stock.page == "TCN" and "T/R" or stock.page or "")
            .. "\n---\nUFC_ScratchPadString1Display\n" .. ((ils and stock.icls or tacan) and "O" or "")
            .. "\n---\nUFC_ScratchPadString2Display\n" .. ((ils and stock.icls or tacan) and "N" or "")
            .. "\n---\nUFC_OptionDisplay5\n" .. (stock.csel and "CSEL" or "")
            .. "\n---\nUFC_ScratchPadNumberDisplay\n" .. (stock.number or "")
            -- Stock text first, then ours with the same names.
            .. "\n---\nCF188_UFC_root\n\nchildren are {\n---\nUFC_OptionDisplay1\nILS\n}\n}\n"
    end
    if hsi[i] == "main" then
        return "---\n" .. (param.CF188_NAV_POWER == 1 and "CF188_HSI_Nav_On\n---\n" or "")
            .. "_1__id:8\nSCL/40\n" .. stock_hsi .. (stock.icls and "\n---\nILS_1__id:5\nI\nL\nS\n" or "")
            .. "\n---\nACL_1__id:1\nA\nC\nL\n" .. (stock.acl and "---\nACL_1_box_2\n" or "")
            .. "\n---\nCF188_HSI_ILS_Menu\n---\nTCN_1__id:6\nT\nC\nN\n" .. (box == "TCN" and "---\nTCN_1_box__id:7\n" or "")
            .. "---\nWYPT_1__id:13\n" .. wypt_label .. "\n" .. (box == "WYPT" and "---\nWYPT_1_box__id:14\n" or "")
    end
    if hsi[i] == "data" then
        return "-----\nWYPT_Page_Number\n" .. ring[at] .. "\n-----\nWYPT_Grid_label\nGRID\n"
    end
    if i == 1 then return stock_hud end
    return ""
end
function get_cockpit_draw_argument_value(a) return buttons[a] or 0 end

real_dofile(scripts .. "/ILS/ils_device.lua")
post_initialize()
os.remove(beacon_file)
local device_update = update
function update() tick = tick + 1; device_update() end

local function run(seconds) for _ = 1, math.floor(seconds / 0.05 + 0.5) do taken = false; update() end end
local function ufc(name)
    SetCommand(UFC_commands[name], 1); run(0.1); SetCommand(UFC_commands[name], 0); run(0.1)
end
local function pb4(arg, menu_after)
    buttons[arg] = 1
    if menu_after then hsi[4] = menu_after end
    run(0.15); buttons[arg] = 0; run(0.1)
end
-- Button 1, VOR: the stock main menu has nothing there.
local function expect(name, want)
    local got = param[name]
    assert(got == want, string.format("%s: expected %s, got %s", name, tostring(want), tostring(got)))
end

local function shown(base) -- what the UFC page draws for a text
    return param[base .. "_M"] == 0 and param[base .. "_S"]
        or string.format(CF188_TEXT_FORMATS[param[base .. "_M"]], param[base .. "_N"])
end

run(1)
expect("CF188_ILS_POWER", 0) -- off at start

-- Carrier ILS as in stock: option 5 opens its page, ON/OFF switches it, and going back
-- through our page never closes it. The colon marks what is in use.
ufc("FuncSwILS"); expect("CF188_UFC_CUE2_S", ""); expect("CF188_UFC_CUE5_S", "")
ufc("OptSw5"); assert(stock.page == "ICLS"); expect("CF188_UFC_ACTIVE", 0)
ufc("FuncSwOnOff"); run(0.5); assert(stock.icls, "carrier ILS on")
ufc("FuncSwILS"); expect("CF188_UFC_CUE5_S", ":"); expect("CF188_UFC_CUE2_S", "")
ufc("OptSw5"); run(1); assert(stock.page == "ICLS" and stock.icls, "page open again, still on")

-- Land ILS on switches it off, also if the stock text can't be read behind our page.
for _, unreadable in ipairs({false, true}) do
    stock.icls, stock.unreadable = true, unreadable
    run(0.5); ufc("FuncSwILS"); ufc("FuncSwOnOff"); run(4)
    assert(not stock.icls, "carrier ILS switched off, unreadable=" .. tostring(unreadable))
    expect("CF188_ILS_POWER", 1); expect("CF188_UFC_ACTIVE", 1)
    expect("CF188_UFC_CUE2_S", ":"); expect("CF188_UFC_CUE5_S", "")
    ufc("FuncSwOnOff"); run(4); expect("CF188_ILS_POWER", 0); expect("CF188_UFC_CUE2_S", "")
    ufc("FuncSwILS"); stock.unreadable = false; stock.page = "ICLS"
end
pb4(186); expect("CF188_ILS_BOXED", 0)

-- Tune, and switch on with ON/OFF while the carrier ILS is on behind the TCN page.
stock.icls, stock.page = true, "TCN"
ufc("FuncSwILS"); expect("CF188_UFC_ACTIVE", 1); expect("CF188_UFC_OPT2_S", "ILS"); expect("CF188_UFC_OPT1_S", "VOR")
ufc("OptSw2"); expect("CF188_UFC_SPNUM_S", "   .  ")
for _, k in ipairs({1, 1, 0, 3, 0}) do ufc("KbdSw" .. k) end
ufc("KbdSwENT")
ufc("FuncSwOnOff"); run(2)
expect("CF188_ILS_POWER", 1); expect("CF188_UFC_ACTIVE", 1)
assert(not stock.icls and stock.page ~= "ICLS", "carrier ILS switched off and its page closed again")

-- Needles only while boxed.
expect("CF188_ILS_LOC_VALID", 1); expect("CF188_ILS_GS_VALID", 1); expect("CF188_ILS_HUD", 0)
expect("CF188_ILS_HUD_TEXT_ON", 0)
-- SARI: its needles show at once, without the box. With the ILS off they do what the stock jet wants,
-- which is read from the spare arguments.
local function sari_shows_land(what)
    assert(param.CF188_ILS_LOC ~= 0 and math.abs(param.CF188_SARI_VERT + 0.7 * param.CF188_ILS_LOC) < 1e-9, "SARI left and right, " .. what)
    assert(param.CF188_ILS_GS > 0 and math.abs(param.CF188_SARI_HOR + 0.7 * param.CF188_ILS_GS) < 1e-9, "too high: SARI needle low, " .. what)
end
expect("CF188_ILS_BOXED", 0); sari_shows_land("not boxed")
ufc("FuncSwOnOff"); run(0.5); expect("CF188_ILS_POWER", 0)
expect("CF188_SARI_VERT", 1); expect("CF188_SARI_HOR", 1) -- nothing to read: out of sight, never centred
buttons[971], buttons[972] = -0.25, 0.5; run(0.1); expect("CF188_SARI_VERT", -0.25); expect("CF188_SARI_HOR", 0.5)
ufc("FuncSwOnOff"); run(3); expect("CF188_ILS_POWER", 1); sari_shows_land("on again")
pb4(186); expect("CF188_ILS_BOXED", 1); expect("CF188_ILS_HUD", 1)
sari_shows_land("boxed")
do -- localizer only: the other needle is the stock one. Out of range: both are.
    local there = pos
    pos = {-16000, 600, 600}; run(0.5); expect("CF188_ILS_GS_VALID", 0); expect("CF188_ILS_LOC_VALID", 1); expect("CF188_SARI_HOR", 0.5)
    assert(math.abs(param.CF188_SARI_VERT + 0.7 * param.CF188_ILS_LOC) < 1e-9, "SARI on the back course")
    pos = {60 * 1852, 3000, 0}; run(0.5); expect("CF188_SARI_VERT", -0.25); expect("CF188_SARI_HOR", 0.5)
    pos = there; run(3)
end
expect("CF188_ILS_HUD_TEXT_ON", 1); expect("CF188_ILS_HUD_TEXT", "  7.8 ILU"); expect("CF188_ILS_MARKER_ON", 0)

-- Installed without the steering circle: the frequency ends the entry, a course can't be typed, no circle.
if not with_steering then
    expect("CF188_UFC_OPT3_S", ""); expect("CF188_UFC_OPT4_S", ""); expect("CF188_UFC_CUE3_S", ""); expect("CF188_UFC_CUE4_S", "")
    assert(shown("CF188_UFC_SPNUM") == "110.30")
    ufc("OptSw3"); for _, k in ipairs({1, 6, 8}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT")
    assert(shown("CF188_UFC_SPNUM") == "pww0w", "taken as a frequency"); ufc("OptSw4"); run(2); ufc("KbdSwENT")
    assert(shown("CF188_UFC_SPNUM") == "110.30"); expect("CF188_ILS_CMD_SHOW", 0); expect("CF188_ILS_HUD", 1); expect("CF188_ILS_LOC_VALID", 1)
    -- As on the real jet the course is on the HSI: the runway's is 180 grid, 168 magnetic. Switch or
    -- UFC, and a line through the localizer. The needles don't follow it.
    local hud_loc, approach = param.CF188_ILS_LOC, pos
    -- The needle is the true angle at the antenna, at any distance: half way out (the inner dot) at 1.25 degrees, all the
    -- way (the outer dot) at 2.5, and no further.
    for _, x in ipairs({6000, 12000, 25000}) do
        for deg, want in pairs({[0] = 0, [0.625] = 0.25, [1.25] = 0.5, [2.5] = 1, [4] = 1}) do
            for _, side in ipairs({1, -1}) do -- right and left of course
                pos = {x, approach[2], -side * x * math.tan(math.rad(deg))}; run(5)
                assert(math.abs(param.CF188_ILS_LOC - side * want) < 0.001, x .. " m, " .. side * deg .. " deg: " .. param.CF188_ILS_LOC)
                if deg > 0 then expect("CF188_ILS_DOTS", -side) end
            end
        end
    end
    -- HUD dots: on the needle's side, on the right when it is centred, and none without a localizer.
    for i, case in ipairs({{0, 1}, {-400, 1}, {0, 1}, {400, -1}, {20, -1}, {-20, 1}, {20, 1}}) do
        pos = {approach[1] - 400 * i, approach[2], -case[1]}; run(4) -- the needle takes its time
        local loc = param.CF188_ILS_LOC
        assert((loc > 0) == (case[1] > 0) or math.abs(loc) < 0.02, "right of course: " .. loc)
        expect("CF188_ILS_DOTS", case[2])
    end
    pos = {approach[1] + 60 * 1852, approach[2], 0}; run(0.1); expect("CF188_ILS_DOTS", 0)
    pos = approach; run(0.1)
    ufc("FuncSwILS")
    expect("CF188_VOR_CSEL", "000°"); expect("CF188_VOR_CSEL_ON", 1); expect("CF188_VOR_SHOW", 0)
    buttons[313] = 1; run(0.1); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "001°")
    buttons[313] = 1; run(1.2); for _, k in ipairs({1, 6, 8}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); buttons[313] = 0; run(1)
    expect("CF188_VOR_CSEL", "168°"); expect("CF188_VOR_LINE", 1); expect("CF188_VOR_SHOW", 0); expect("CF188_VOR_HUD", 0)
    assert(math.abs(param.CF188_VOR_CRS + math.rad(168)) < 1e-6)
    assert(math.abs(param.CF188_VOR_X - 200 / 1852 / 40) < 1e-6, "200 m left of the line: " .. param.CF188_VOR_X)
    -- The station's dot is on the map, and the line runs through it.
    expect("CF188_VOR_ILS_STATION", 1); expect("CF188_VOR_STATION", 0)
    assert(math.abs(param.CF188_VOR_DIST * math.sin(param.CF188_VOR_CRS - param.CF188_VOR_BRG) - param.CF188_VOR_X) < 1e-6, "line through the dot")
    assert(math.abs(param.CF188_ILS_LOC - hud_loc) < 1e-3, "the needles don't follow the course")
    -- Its data is at the bottom left, boxed or not, with the HUD's distance and no bearing.
    local function ils_data()
        expect("CF188_VOR_BOTTOM", 1); expect("CF188_VOR_SHOW", 0); expect("CF188_VOR_TEXT3", param.CF188_ILS_HUD_TEXT:match("%S+$"))
        expect("CF188_VOR_TEXT1", ""); expect("CF188_VOR_TEXT2", param.CF188_ILS_HUD_TEXT:match("[%d.]+") .. "NM")
    end
    ils_data()
    pb4(186); expect("CF188_VOR_ILS_STATION", 0); expect("CF188_VOR_BOTTOM", 1); pb4(186); run(0.5); ils_data()
    -- While DCS shows a course of its own, its line is the only one.
    stock_hsi = "---\nCSELData\n090°\n"; run(0.5); expect("CF188_VOR_CSEL_ON", 0); expect("CF188_VOR_LINE", 0); expect("CF188_VOR_ILS_STATION", 1)
    stock_hsi = ""; run(0.5); expect("CF188_VOR_CSEL_ON", 1)
    -- TCN and WYPT take the box from ILS, which stays on and tuned. The switch is DCS's then, and the
    -- ILS course stays. Boxing ILS takes it back.
    for _, name in ipairs({"TCN", "WYPT"}) do
        press_hsi(name); run(0.5); expect("CF188_ILS_BOXED", 0); assert(box == name, name .. " stays boxed")
        expect("CF188_ILS_HUD", 0); expect("CF188_VOR_LINE", 0); expect("CF188_VOR_CSEL_ON", 0); expect("CF188_VOR_ILS_STATION", 0)
        expect("CF188_ILS_POWER", 1); expect("CF188_ILS_FREQ_MHZ", 110.3); expect("CF188_ILS_LOC_VALID", 1); expect("CF188_VOR_BOTTOM", 1)
        buttons[313] = 1; run(0.3); buttons[313] = 0; run(0.1)
        pb4(186); run(1); expect("CF188_ILS_BOXED", 1); assert(box == nil, name .. " off"); expect("CF188_ILS_HUD", 1)
        expect("CF188_VOR_CSEL_ON", 1); expect("CF188_VOR_CSEL", "168°"); expect("CF188_VOR_LINE", 1); expect("CF188_VOR_ILS_STATION", 1)
    end
    -- A target stays boxed: pressing it could drop it.
    wypt_label = "T\nG\nT"; press_hsi("WYPT"); run(0.5); expect("CF188_ILS_BOXED", 0); pb4(186); run(1); expect("CF188_ILS_BOXED", 1); assert(box == "WYPT", "TGT stays")
    wypt_label = "W\nY\nP\nT"; press_hsi("WYPT"); run(0.5); expect("CF188_ILS_BOXED", 1)
    -- Out of range of the ILS there is no line; unboxed no course at all.
    pos = {19 * 1852, 3000, 0}; run(0.1); expect("CF188_VOR_LINE", 0); expect("CF188_VOR_ILS_STATION", 0); expect("CF188_VOR_BOTTOM", 0); expect("CF188_VOR_CSEL_ON", 1); pos = approach
    pb4(186); expect("CF188_VOR_LINE", 0); expect("CF188_VOR_ILS_STATION", 0); expect("CF188_VOR_CSEL_ON", 0); pb4(186); run(0.5); expect("CF188_VOR_LINE", 1)
    if param.CF188_UFC_ACTIVE ~= 1 then ufc("FuncSwILS") end
    ufc("FuncSwOnOff"); run(0.1); expect("CF188_VOR_BOTTOM", 0) -- off
    print("Cockpit device test without the steering circle passed.")
    return
end

-- Command steering: nothing before the course is typed (UFC page: CRS). The runway's is 180 grid,
-- 168 magnetic. Then flown by a pilot who turns and climbs towards the circle.
expect("CF188_ILS_CMD_SHOW", 0); expect("CF188_VOR_CSEL_ON", 1); expect("CF188_VOR_LINE", 1); expect("CF188_VOR_ILS_STATION", 1)
local approach = pos
expect("CF188_UFC_OPT3_S", "CRS"); expect("CF188_UFC_CUE3_S", ":"); expect("CF188_UFC_OPT4_S", "STRG"); expect("CF188_UFC_CUE4_S", ":")
for _, k in ipairs({1, 6, 8}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); expect("CF188_UFC_CUE3_S", "")
-- The HSI's course line and CSEL take the course typed here.
run(0.1); expect("CF188_VOR_CSEL", "168°"); assert(math.abs(param.CF188_VOR_X - 200 / 1852 / 40) < 1e-6)
local function fly(from, heading, seconds, watch)
    pos = {unpack(from)}
    local path, speed = 0, 75
    for i = 1, seconds / 0.05 do
        local h, g = math.rad(heading), math.rad(path)
        pos[1], pos[3] = pos[1] + speed * 0.05 * math.cos(h) * math.cos(g), pos[3] + speed * 0.05 * math.sin(h) * math.cos(g)
        pos[2] = pos[2] + speed * 0.05 * math.sin(g)
        update()
        if i > 5 and param.CF188_ILS_CMD_SHOW == 1 then
            heading = heading + 3 * param.CF188_ILS_CMD_X * 0.05
            path = path + (param.CF188_ILS_CMD_TICK == 1 and 1.5 * param.CF188_ILS_CMD_Y or 0) * 0.05
        end
        if watch then watch(i, heading) end
    end
    return heading, path
end
local most = 0
local h, path = fly({18000, 610, 1500}, 180, 160, function(_, now) most = math.max(most, math.abs(now - 180)) end)
assert(most > 15 and most < 46, "intercept angle " .. most)
assert(math.abs(h - 180) < 1 and math.abs(pos[3]) < 15, string.format("on the localizer: heading %.1f, %.0f m off", h, pos[3]))
expect("CF188_ILS_CMD_TICK", 1); expect("CF188_ILS_CMD_CROSS", 0)
assert(math.abs(path + 3) < 0.3 and math.abs(param.CF188_ILS_GS) < 0.15, string.format("on the glideslope: path %.1f, %.2f", path, param.CF188_ILS_GS))
assert(math.abs(param.CF188_ILS_CMD_CARET) < 1 and math.abs(param.CF188_ILS_CMD_X) < 0.1)
-- Glideslope lost: an X, and only left and right steering.
fly({pos[1], pos[2] + 1500, pos[3]}, 180, 3); expect("CF188_ILS_CMD_CROSS", 1); expect("CF188_ILS_CMD_TICK", 1)
assert(math.abs(param.CF188_ILS_CMD_Y) < 0.01)
-- A wrong course steers wrong, the needles stay right.
expect("CF188_UFC_ACTIVE", 0); ufc("FuncSwILS"); ufc("OptSw3"); ufc("KbdSw1"); ufc("KbdSw7"); ufc("KbdSw8"); ufc("KbdSwENT")
fly({12000, 300, 0}, 180, 60); assert(math.abs(param.CF188_ILS_LOC) > 0.2, "a wrong course: " .. param.CF188_ILS_LOC)
expect("CF188_UFC_ACTIVE", 0); ufc("FuncSwILS")
-- The other way round: the course switch, and a course typed as CSEL, steer the circle as well.
expect("CF188_VOR_CSEL", "178°"); buttons[313] = -1; run(0.1); buttons[313] = 0; run(0.1)
expect("CF188_VOR_CSEL", "177°"); assert(core_course() == 177)
-- DCS's own course entry, opened by the same switch, doesn't count and is gone at the end.
buttons[313] = 1; run(1.2); expect("CF188_UFC_OPT5_S", "CSEL"); stock.csel = true; run(0.5); expect("CF188_UFC_ACTIVE", 1)
for _, k in ipairs({1, 6, 8}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); run(2)
assert(not stock.csel, "cleared, the switch still held"); expect("CF188_VOR_CSEL", "168°"); buttons[313] = 0; run(1)
-- The same from the open ILS page, which is back afterwards, the switch held all along.
if param.CF188_UFC_OPT2_S ~= "ILS" then ufc("FuncSwILS"); run(1) end; expect("CF188_UFC_ACTIVE", 1); expect("CF188_UFC_OPT2_S", "ILS")
buttons[313] = 1; run(1.2); stock.csel = true; run(0.5); expect("CF188_UFC_OPT5_S", "CSEL")
for _, k in ipairs({1, 7, 0}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); run(2); expect("CF188_VOR_CSEL", "170°")
expect("CF188_UFC_ACTIVE", 1); expect("CF188_UFC_OPT2_S", "ILS"); ufc("FuncSwILS")
assert(not stock.csel); buttons[313] = 0; run(1); expect("CF188_VOR_CSEL", "170°")
buttons[313] = 1; run(1.2); for _, k in ipairs({1, 6, 8}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); buttons[313] = 0; run(1)
expect("CF188_VOR_CSEL", "168°"); assert(core_course() == 168)
-- The number blinks, then the UFC is blank: the stock page before it was cleared.
if param.CF188_UFC_ACTIVE == 1 then ufc("FuncSwILS") end; if stock.page ~= "TCN" then ufc("FuncSwTCN") end; run(0.5); assert(stock.page == "TCN")
buttons[313] = 1; run(1.2); for _, k in ipairs({1, 6, 8}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); buttons[313] = 0
expect("CF188_UFC_OPT5_S", "CSEL"); expect("CF188_UFC_ACTIVE", 1); run(1); expect("CF188_UFC_ACTIVE", 0); run(1); assert(stock.page == nil)
-- Boxing TCN unboxes ILS: only DCS's line shows, no circle, and the ILS course is kept.
press_hsi("TCN"); stock_hsi = "---\nCSELData\n090°\n"; run(0.5); expect("CF188_ILS_BOXED", 0); expect("CF188_ILS_CMD_SHOW", 0); expect("CF188_VOR_CSEL_ON", 0); expect("CF188_VOR_LINE", 0)
buttons[313] = 1; run(0.3); buttons[313] = 0; run(0.1); assert(core_course() == 168)
stock_hsi = ""; pb4(186); run(1); expect("CF188_ILS_BOXED", 1); assert(box == nil, "TCN off"); expect("CF188_VOR_CSEL", "168°")
-- STRG off, back course, unboxed: no circle.
fly(approach, 180, 1); expect("CF188_ILS_CMD_SHOW", 1)
ufc("OptSw4"); expect("CF188_ILS_CMD_SHOW", 0); expect("CF188_UFC_CUE4_S", ""); expect("CF188_ILS_HUD", 1); ufc("OptSw4")
fly(approach, 180, 1); expect("CF188_ILS_CMD_SHOW", 1); pb4(186); expect("CF188_ILS_CMD_SHOW", 0); pb4(186)
fly({-9000, 600, 0}, 180, 1); expect("CF188_ILS_CMD_SHOW", 0)
pos = {7000, 300, 0}; run(0.1); expect("CF188_ILS_MARKER_ON", 1); expect("CF188_ILS_MARKER", "OM")
pos = {4000, 90, 0}; run(0.1); expect("CF188_ILS_MARKER", "MM")
pos = {-9000, 600, 0}; run(0.1); expect("CF188_ILS_MARKER_ON", 0) -- back course: localizer only
expect("CF188_ILS_LOC_VALID", 1); expect("CF188_ILS_GS_VALID", 0)
-- Back course (localizer at the origin, front course 180 grid, so flown in on 0 from the south).
-- Flying in, the needle is corrected and BC shows; the circle takes either course and flies it.
for _, typed in ipairs({"168", "348"}) do
    if param.CF188_UFC_ACTIVE == 0 then ufc("FuncSwILS") end
    ufc("OptSw3"); for k in typed:gmatch("%d") do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); assert(core_course() == tonumber(typed))
    fly({-16000, 600, 600}, 0, 1); expect("CF188_ILS_MARKER_ON", 1); expect("CF188_ILS_MARKER", "BC"); expect("CF188_ILS_CMD_SHOW", 1)
    -- East of the centreline flying north is right of it: needle and circle to the left.
    assert(param.CF188_ILS_LOC > 0.2, "corrected: " .. param.CF188_ILS_LOC); assert(param.CF188_ILS_CMD_X < 0)
    local heading, climb = fly({-16000, 600, 600}, 0, 150)
    assert(math.abs(heading) < 1.5 and math.abs(pos[3]) < 25, string.format("back course: heading %.1f, %.0f m off", heading, pos[3]))
    assert(climb == 0); expect("CF188_ILS_CMD_TICK", 0); expect("CF188_ILS_CMD_CROSS", 0); expect("CF188_ILS_GS_VALID", 0)
    assert(math.abs(param.CF188_ILS_CMD_CARET) < 2)
end
-- Flying out on that side the needle was right already. No cue, no circle.
fly({-9000, 600, -400}, 180, 1); expect("CF188_ILS_MARKER_ON", 0); expect("CF188_ILS_CMD_SHOW", 0); assert(param.CF188_ILS_LOC > 0.2)
-- Unboxed: no cue.
fly({-9000, 600, 0}, 0, 1); expect("CF188_ILS_MARKER_ON", 1); pb4(186); run(0.1); expect("CF188_ILS_MARKER_ON", 0); pb4(186)
if param.CF188_UFC_ACTIVE == 0 then ufc("FuncSwILS") end; ufc("OptSw3"); for _, k in ipairs({1, 6, 8}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT")
pos = approach; stock_hud = "---\nHUD_RangeAndIdentification\n 20.1 LSV\n"; run(0.5); expect("CF188_ILS_HUD_TEXT_ON", 0)
stock_hud = ""; run(3)
pb4(186); expect("CF188_ILS_HUD", 0); expect("CF188_ILS_HUD_TEXT_ON", 0)
pb4(57); expect("CF188_ILS_BOXED", 0) -- HSI isn't on the left DDI
pb4(186); expect("CF188_ILS_HUD", 1)

-- MODE menu: button 4 is N UP there and returns to the main menu.
hsi[4] = "mode"; run(0.5)
pb4(186, "main"); run(0.5); expect("CF188_ILS_BOXED", 1)

-- HSI off every display keeps the selection; the HSI can come back on a DDI.
hsi[4] = "none"; run(0.5); expect("CF188_ILS_HUD", 1)
hsi[2] = "main"; run(0.5); pb4(57); expect("CF188_ILS_HUD", 0); pb4(57); expect("CF188_ILS_HUD", 1)

-- Carrier ILS on: land ILS goes off and the box clears; the frequency stays.
ufc("OptSw5"); assert(stock.page == "ICLS"); expect("CF188_ILS_POWER", 1)
ufc("FuncSwOnOff"); run(0.5)
assert(stock.icls, "carrier ILS on")
expect("CF188_ILS_POWER", 0); expect("CF188_ILS_BOXED", 0); expect("CF188_ILS_HUD", 0)
expect("CF188_ILS_FREQ_MHZ", 110.3)

-- Land ILS on again; a pilot press during the switch-over arrives afterwards.
ufc("FuncSwILS"); ufc("FuncSwOnOff"); ufc("FuncSwTCN"); run(2)
assert(not stock.icls and stock.page == "TCN", "switch-over done, then TCN: " .. tostring(stock.page))
expect("CF188_ILS_POWER", 1); expect("CF188_ILS_BOXED", 0)

-- ACL on the HSI switches the carrier ILS on with no UFC page open: ours makes way all the same.
-- Ours back on switches the carrier ILS off again and stays on.
ufc("FuncSwTCN"); ufc("FuncSwILS"); if param.CF188_UFC_ACTIVE == 1 then ufc("FuncSwILS") end; run(2)
expect("CF188_UFC_ACTIVE", 0); assert(stock.page == nil)
hsi[2], hsi[4] = "none", "main"; run(0.5); pb4(186); expect("CF188_ILS_BOXED", 1); expect("CF188_ILS_HUD", 1)
stock.icls = true; run(0.6); expect("CF188_ILS_POWER", 0); expect("CF188_ILS_BOXED", 0); expect("CF188_ILS_HUD", 0); expect("CF188_NAV_POWER", 0)
assert(stock.icls, "the carrier ILS stays on")
ufc("FuncSwILS"); ufc("FuncSwOnOff"); run(3); assert(not stock.icls); expect("CF188_ILS_POWER", 1)
-- The two buttons are never drawn over each other, and ACL wins at once, also in the middle of our switching the
-- carrier ILS off. With ACL boxed the carrier ILS can't be switched off: ours gives up.
local function watch_overlap(seconds)
    for _ = 1, seconds * 20 do update(); assert(not (stock.icls and param.CF188_NAV_POWER == 1), "both buttons drawn") end
end
for i, arg in ipairs({54, 79, 183}) do -- on each display, the others without an HSI
    for d = 2, 4 do hsi[d] = d == i + 1 and "main" or "none" end
    run(0.5); buttons[arg] = 1; run(0.05); stock.acl, stock.icls = true, true; watch_overlap(0.1); buttons[arg] = 0
    expect("CF188_ILS_POWER", 0); run(0.5)
    ufc("FuncSwOnOff"); watch_overlap(3); expect("CF188_ILS_POWER", 1); assert(not stock.acl and not stock.icls, "ACL off on display " .. i)
end
buttons[183] = 1; run(0.05); stock.acl, stock.icls = true, true; watch_overlap(0.1); buttons[183] = 0
expect("CF188_ILS_POWER", 0); watch_overlap(1); assert(stock.icls)
stock.acl_stuck = true
SetCommand(UFC_commands.FuncSwOnOff, 1); watch_overlap(10); SetCommand(UFC_commands.FuncSwOnOff, 0)
expect("CF188_ILS_POWER", 0); assert(stock.icls and stock.page == nil)
-- Normally ACL's box comes off, and then the carrier ILS goes off. Ours stays on.
stock.acl_stuck = false
ufc("FuncSwOnOff"); watch_overlap(3); expect("CF188_ILS_POWER", 1); assert(not stock.acl and not stock.icls and stock.page == nil)
ufc("FuncSwOnOff"); run(1); stock.icls = true; run(0.5); expect("CF188_ILS_POWER", 0)
SetCommand(UFC_commands.FuncSwOnOff, 1); watch_overlap(0.3); SetCommand(UFC_commands.FuncSwOnOff, 0)
expect("CF188_ILS_POWER", 1); stock.acl = true; watch_overlap(0.1); expect("CF188_ILS_POWER", 0); run(3)
assert(stock.icls and stock.page == nil, "carrier ILS left on, its page closed"); expect("CF188_ILS_POWER", 0)
stock.acl = false; ufc("FuncSwOnOff"); run(3); assert(not stock.icls); expect("CF188_ILS_POWER", 1)
ufc("FuncSwILS"); run(1); hsi[2], hsi[4] = "main", "none"; run(0.5)

-- Off with ON/OFF.
ufc("FuncSwILS"); expect("CF188_UFC_SP1_S", "O"); ufc("FuncSwOnOff"); run(1); expect("CF188_ILS_POWER", 0)
assert(not stock.icls, "land ILS off leaves the carrier ILS off")

-- VOR: option 1, 116.90 (typed), on, boxed. The station is 20 NM grid east = 078 magnetic.
local function near(name, want, tol)
    assert(math.abs(param[name] - want) <= (tol or 1e-3), string.format("%s: expected %s, got %s", name, want, tostring(param[name])))
end
pos = {0, 3000, 0}
ufc("OptSw1"); expect("CF188_UFC_CUE1_S", ":"); expect("CF188_UFC_CUE2_S", "")
for _, k in ipairs({1, 1, 6, 9, 0}) do ufc("KbdSw" .. k) end
ufc("KbdSwENT"); ufc("FuncSwOnOff"); run(2)
expect("CF188_VOR_POWER", 1); expect("CF188_ILS_POWER", 0); expect("CF188_VOR_SHOW", 1)
expect("CF188_VOR_LINE", 0); expect("CF188_VOR_HUD", 0) -- not boxed yet
expect("CF188_VOR_STATION", 1); expect("CF188_VOR_ILS_STATION", 0)
near("CF188_VOR_BRG", -math.rad(78)); near("CF188_VOR_DIST", 0.5)
expect("CF188_VOR_TEXT1", "078°/ 20.1"); expect("CF188_VOR_TEXT3", "LAS"); expect("CF188_VOR_TOP", 1); expect("CF188_VOR_BOTTOM", 0)
-- TACAN data at the top left: the VOR data goes to the bottom left, whichever of the two is boxed.
do
    local before = stock_hsi
    stock_hsi = before .. "---\nTACANBearingAndRange\n203°/ 16.8\n"; run(0.5)
    expect("CF188_VOR_TOP", 0); expect("CF188_VOR_BOTTOM", 1); expect("CF188_VOR_TEXT1", "V078°"); expect("CF188_VOR_TEXT2", "/20.1"); expect("CF188_VOR_TEXT3", "LAS")
    stock_hsi = before; run(0.5); expect("CF188_VOR_TOP", 1)
end
hsi[4] = "main"; run(0.5); pb4(186); run(1); assert(box == nil)
expect("CF188_VOR_BOXED", 1); expect("CF188_ILS_BOXED", 0); expect("CF188_ILS_HUD", 0)
-- Like TCN and WYPT: no course until the switch is used, and that press only brings it up.
local function course_shown(want)
    for _, n in ipairs({"CSEL_ON", "LINE", "HUD", "OFFSET_ON"}) do expect("CF188_VOR_" .. n, want) end
end
course_shown(0); expect("CF188_VOR_STATION", 1)
buttons[313] = 1; run(0.1); buttons[313] = 0; run(0.1); course_shown(1)
expect("CF188_VOR_CSEL", "000°"); expect("CF188_VOR_HUD_TEXT", " 20.1 LAS")

-- Course switch: a press is one degree, holding it runs.
buttons[313] = 1; run(0.1); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "001°")
buttons[313] = -1; run(0.1); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "000°")
buttons[313] = 1; run(2); buttons[313] = 0; run(0.1)
assert(tonumber(param.CF188_VOR_CSEL:match("%d+")) > 20, "holding the switch runs the course")

-- Holding it also opens course entry; typing stops the course running, ENT sets it.
expect("CF188_UFC_ACTIVE", 1); expect("CF188_UFC_OPT5_S", "CSEL"); expect("CF188_UFC_CUE5_S", "")
expect("CF188_UFC_OPT1_S", ""); assert(shown("CF188_UFC_SPNUM") == "")
buttons[313] = 1; run(1.2); ufc("KbdSw0"); ufc("KbdSw4"); assert(shown("CF188_UFC_SPNUM") == "04")
ufc("KbdSw5"); assert(shown("CF188_UFC_SPNUM") == "045")
ufc("KbdSwENT"); run(1); expect("CF188_VOR_CSEL", "045°"); expect("CF188_UFC_OPT1_S", "VOR")
buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "045°")
buttons[313] = 1; run(0.1); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "046°")

-- With a target's course line on the HSI, or for the heading switch, our page makes way instead.
pb4(186); wypt_label = "T\nG\nT"; press_hsi("WYPT"); run(0.5); pb4(186); run(1); expect("CF188_VOR_BOXED", 1); assert(box == "WYPT")
stock_hsi = "---\nCSELData\n068°\n"; run(0.5); expect("CF188_UFC_ACTIVE", 1)
buttons[313] = 1; run(1.2); buttons[313] = 0; run(0.1); expect("CF188_UFC_ACTIVE", 0)
stock_hsi = ""; press_hsi("WYPT"); wypt_label = "W\nY\nP\nT"; run(0.5)
buttons[313] = 1; run(0.1); buttons[313] = 0; run(0.1); -- the first press only shows the course
ufc("FuncSwILS"); expect("CF188_UFC_ACTIVE", 1)
buttons[312] = -1; run(1.2); buttons[312] = 0; run(0.1); expect("CF188_UFC_ACTIVE", 0)
ufc("FuncSwILS")

-- While the HSI shows a stock CSEL, DCS draws a course line: ours and its HUD arrow are left out.
stock_hsi = "---\nCSELData\n068°\n---\nTACANBearingAndRange\n078°/ 20.1\n"
stock_hud = "---\nHUD_RangeAndIdentification\n 20.1 LSV\n"
run(0.5)
expect("CF188_VOR_CSEL_ON", 0); expect("CF188_VOR_HUD_TEXT_ON", 0)
expect("CF188_VOR_LINE", 0); expect("CF188_VOR_HUD", 0); expect("CF188_VOR_OFFSET_ON", 0); expect("CF188_VOR_STATION", 1)
stock_hsi, stock_hud = "", "---\nHUD_RangeAndIdentification\n\n---\n"; run(0.5)
expect("CF188_VOR_CSEL_ON", 1); expect("CF188_VOR_CSEL", "046°") -- our own is still there
expect("CF188_VOR_HUD_TEXT_ON", 1); expect("CF188_VOR_LINE", 1); expect("CF188_VOR_HUD", 1)
local function type_course(digits)
    buttons[313] = 1; run(1.2); for d in digits:gmatch("%d") do ufc("KbdSw" .. d) end
    ufc("KbdSwENT"); buttons[313] = 0; run(2); expect("CF188_VOR_CSEL", digits .. "°")
end
-- Course 068: the station is 10 degrees right of it, so the line is right of us by 20 NM * sin 10.
type_course("068"); near("CF188_VOR_CRS", -math.rad(68)); near("CF188_VOR_X", 0.5 * math.sin(math.rad(10)))
near("CF188_VOR_DEV", 1) -- 10 degrees: held at 5
type_course("258"); near("CF188_VOR_X", 0) -- the same line flown the other way

-- Ground track: fly magnetic 078 (grid east) on course 078: arrow points straight up.
type_course("078")
for _ = 1, 20 do pos[3] = pos[3] + 10; update() end
near("CF188_VOR_REL", 0); near("CF188_VOR_DEV", 0); expect("CF188_VOR_TEXT2", "3:04")
-- Like TACAN: fuel on arrival (184 s at 2 kg/s) and marks.
near("CF188_VOR_FUEL", (4000 - 2 * 184.2) * 2.20462, 2); expect("CF188_VOR_FUEL_ON", 1)
expect("CF188_VOR_STATION", 1); expect("CF188_VOR_DCTR_STATION", 1)
expect("CF188_VOR_DCTR_FRONT", 1); expect("CF188_VOR_DCTR_BACK", 0)
type_course("046")
expect("CF188_VOR_OFFSET_ON", 1)
assert(param.CF188_VOR_OFFSET:find("^%d+%.%dC$"), param.CF188_VOR_OFFSET)
stock_hsi = ""; run(0.5)

-- TCN, WYPT and VOR: one box, the last press wins. Tuning and the VOR course stay.
expect("CF188_VOR_BOXED", 1)
press_hsi("WYPT"); run(0.5); expect("CF188_VOR_BOXED", 0); expect("CF188_VOR_HUD", 0); expect("CF188_VOR_SHOW", 1)
pb4(186); run(1); expect("CF188_VOR_BOXED", 1); assert(box == nil, "WYPT off")
pb4(186); run(1); expect("CF188_VOR_BOXED", 0); assert(box == nil)
pb4(57); run(1); expect("CF188_VOR_BOXED", 1); expect("CF188_VOR_CSEL", "046°")
-- MODE menu: button 4 is N UP there. Button 1 is ACL in DCS, and does nothing of ours.
hsi[2], hsi[4] = "none", "mode"; run(0.5); buttons[186] = 1; hsi[4] = "main"; run(0.15); buttons[186] = 0; run(1)
expect("CF188_VOR_BOXED", 1)
buttons[183] = 1; run(0.15); buttons[183] = 0; run(1); expect("CF188_VOR_BOXED", 1); expect("CF188_VOR_POWER", 1)
-- Boxed WYPT while the HSI is off the displays: settled when it is back.
hsi[4] = "none"; run(0.5); press_hsi("WYPT"); hsi[4] = "main"; run(0.5); expect("CF188_VOR_BOXED", 0)
-- If the stock box doesn't move, one try and no more.
local real_press, tries = press_hsi, 0
box = "TCN"; run(0.5); press_hsi = function() tries = tries + 1 end; pb4(186); run(1); run(5); assert(tries == 1, "tries " .. tries)
press_hsi = real_press; box = nil; run(0.5); expect("CF188_VOR_BOXED", 1)

-- VOR and TACAN are on together. The HSI shows the data of both, and one course line.
ufc("FuncSwTCN"); assert(stock.page == "TCN"); ufc("FuncSwOnOff"); run(3); assert(stock.tacan)
expect("CF188_VOR_POWER", 1); expect("CF188_VOR_BOXED", 1); expect("CF188_VOR_SHOW", 1)
press_hsi("TCN"); run(1); assert(box == "TCN", "TCN stays boxed")
expect("CF188_VOR_BOXED", 0); expect("CF188_VOR_SHOW", 1); expect("CF188_VOR_LINE", 0); expect("CF188_VOR_HUD", 0); expect("CF188_VOR_POWER", 1)
pb4(186); run(1); assert(box == nil and stock.tacan); expect("CF188_VOR_BOXED", 1)
-- From TCN with a course to VOR: the TACAN's course is never drawn on the VOR.
press_hsi("TCN"); stock_hsi = "---\nCSELData\n005°\n"; run(1); expect("CF188_VOR_BOXED", 0)
do
    local waited = 0
    buttons[186] = 1; run(0.04); buttons[186] = 0
    for _ = 1, 50 do
        run(0.04)
        if box == nil then stock_hsi = "" end -- DCS takes its line away with the box
        if param.CF188_VOR_LINE == 1 then near("CF188_VOR_CRS", -math.rad(46)) else waited = waited + 1 end
        assert(stock_hsi == "" or param.CF188_VOR_LINE == 0 and param.CF188_VOR_HUD == 0 and param.CF188_VOR_CSEL_ON == 0, "two course lines")
    end
    -- Boxed again: the course is remembered, and shows from the first press of the switch, unchanged.
    expect("CF188_VOR_BOXED", 1); course_shown(0); assert(waited == 50, waited)
    buttons[313] = 1; run(0.1); buttons[313] = 0; run(0.1); course_shown(1); expect("CF188_VOR_CSEL", "046°")
    buttons[313] = 1; run(0.1); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "047°")
    buttons[313] = -1; run(0.1); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "046°")
    -- Unboxing and boxing it by its own button is the same. Typing a course shows it too.
    pb4(186); run(0.5); pb4(186); run(0.5); expect("CF188_VOR_BOXED", 1); course_shown(0)
    type_course("046"); course_shown(1)
    -- With TCN boxed the switch is DCS's, also while DCS shows no course yet. The VOR's stays as it was.
    press_hsi("TCN"); run(0.5); expect("CF188_VOR_BOXED", 0)
    buttons[313] = 1; run(0.8); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "046°")
    -- Nor does it turn unseen while nothing is boxed.
    press_hsi("TCN"); run(0.5); buttons[313] = 1; run(0.8); buttons[313] = 0; run(0.1); expect("CF188_VOR_CSEL", "046°")
    pb4(186); run(1); expect("CF188_VOR_BOXED", 1); expect("CF188_VOR_CSEL", "046°")
end
press_hsi("TCN"); run(1); press_hsi("TCN"); run(1) -- unboxed, TACAN's data stays
-- Switching VOR off and on leaves TACAN alone, and doesn't take the display while TCN is boxed.
press_hsi("TCN"); run(1); ufc("FuncSwILS"); ufc("FuncSwOnOff"); run(3); expect("CF188_VOR_POWER", 0); expect("CF188_NAV_POWER", 0); assert(stock.tacan)
ufc("FuncSwOnOff"); run(3); assert(stock.tacan and box == "TCN"); expect("CF188_VOR_POWER", 1)
press_hsi("TCN"); run(1); ufc("FuncSwOnOff"); ufc("FuncSwOnOff"); run(3)
-- One receiver for VOR and ILS: the UFC switches it over, and the button on the HSI is then the other's.
ufc("OptSw2"); run(1); expect("CF188_ILS_BOXED", 0); expect("CF188_VOR_BOXED", 0); pb4(186); run(1); expect("CF188_ILS_POWER", 1); expect("CF188_ILS_BOXED", 1); expect("CF188_VOR_POWER", 0)
expect("CF188_UFC_CUE2_S", ":"); expect("CF188_ILS_FREQ_MHZ", 110.3)
press_hsi("TCN"); run(1); expect("CF188_ILS_BOXED", 0); expect("CF188_ILS_POWER", 1); expect("CF188_ILS_FREQ_MHZ", 110.3)
ufc("OptSw1"); run(1); expect("CF188_ILS_BOXED", 0); assert(box == "TCN"); pb4(186); run(1); expect("CF188_VOR_BOXED", 1); expect("CF188_ILS_POWER", 0); assert(box == nil and stock.tacan)
expect("CF188_UFC_CUE1_S", ":")
-- The UFC does the same without the box.
ufc("OptSw2"); ufc("OptSw1"); run(1); expect("CF188_VOR_POWER", 1); expect("CF188_VOR_BOXED", 0); assert(stock.tacan)

-- CLR: first what was typed, then the page. The UFC is blank then, whatever was open before,
-- and that stock page never comes into view.
ufc("FuncSwILS"); run(1); expect("CF188_UFC_ACTIVE", 0)
for needed = 1, 2 do
    stock.page, stock.clears, stock.clears_needed = "TCN", 0, needed
    ufc("FuncSwILS"); ufc("OptSw1"); ufc("KbdSw1"); ufc("KbdSwCLR"); run(1); expect("CF188_UFC_ACTIVE", 1)
    assert(stock.page == nil and stock.clears == needed, "cleared behind ours")
    SetCommand(UFC_commands.KbdSwCLR, 1); SetCommand(UFC_commands.KbdSwCLR, 0)
    for _ = 1, 60 do update(); assert(param.CF188_UFC_ACTIVE == 1 or stock.page == nil, "stock page in view") end
    expect("CF188_UFC_ACTIVE", 0); assert(stock.page == nil and stock.clears == needed + 1)
end
stock.clears_needed = 1
stock.page = "TCN"; ufc("FuncSwILS"); expect("CF188_UFC_ACTIVE", 1); ufc("FuncSwILS"); run(2)
expect("CF188_UFC_ACTIVE", 0); assert(stock.page == nil, "ILS closes our page the same way")
ufc("FuncSwILS"); ufc("KbdSwCLR"); ufc("FuncSwTCN"); run(2); assert(stock.page == "TCN", "a press meanwhile arrives afterwards")
ufc("FuncSwILS"); ufc("FuncSwTCN"); run(1); assert(stock.page == "TCN"); expect("CF188_UFC_ACTIVE", 0)
ufc("FuncSwILS")

-- A VOR without DME: bearing only, symbol at the rose.
ufc("OptSw1"); for _, k in ipairs({1, 1, 2, 3, 0}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); run(0.2)
expect("CF188_VOR_TEXT1", "078°"); expect("CF188_VOR_STATION", 0); expect("CF188_VOR_FUEL_ON", 0); expect("CF188_VOR_HUD_TEXT", "      BLD")

-- Back to ILS: the box clears, and the ILS keeps its frequency.
ufc("OptSw2"); run(0.2)
expect("CF188_ILS_BOXED", 0); expect("CF188_ILS_POWER", 1); expect("CF188_VOR_SHOW", 0); expect("CF188_VOR_HUD", 0)
ufc("OptSw2"); expect("CF188_ILS_FREQ_MHZ", 110.3)
-- Picking VOR or ILS shows its last frequency; typing replaces it.
ufc("OptSw1"); assert(shown("CF188_UFC_SPNUM") == "112.30", shown("CF188_UFC_SPNUM"))
ufc("OptSw2"); assert(shown("CF188_UFC_SPNUM") == "110.30"); ufc("KbdSw1"); assert(shown("CF188_UFC_SPNUM") == "   . 1"); ufc("KbdSwCLR")
assert(shown("CF188_UFC_SPNUM") == "110.30"); expect("CF188_ILS_POWER", 1)
-- No press for 30 s: the page closes, the receiver stays as it is, and the stock UFC is blank.
ufc("KbdSwCLR"); run(1); stock.page = nil; ufc("FuncSwILS"); run(20); ufc("OptSw2"); run(29); expect("CF188_UFC_ACTIVE", 1)
run(3); expect("CF188_UFC_ACTIVE", 0); assert(stock.page == nil)
expect("CF188_ILS_POWER", 1); expect("CF188_ILS_FREQ_MHZ", 110.3); ufc("FuncSwILS"); expect("CF188_UFC_ACTIVE", 1)
-- Whatever DCS puts on the UFC by itself comes into view: COM pulled, UFC on the HSI, a number alone.
-- Our page, and the waypoint entry further down, close for it.
run(1); expect("CF188_UFC_ACTIVE", 1)
for _, by_dcs in ipairs({{page = "GRCV"}, {page = "WYPT"}, {number = "25"}}) do
    local clears = stock.clears
    ufc("KbdSw1"); stock.page, stock.number = by_dcs.page, by_dcs.number
    run(0.1); expect("CF188_UFC_ACTIVE", 0); run(2)
    assert(stock.page == by_dcs.page and stock.clears == clears, "left alone")
    ufc("FuncSwILS"); expect("CF188_UFC_ACTIVE", 1); run(2) -- ILS brings ours back, on a clear UFC
    expect("CF188_UFC_ACTIVE", 1); assert(stock.page == nil and stock.number == nil)
end
stock.page = "GRCV"; run(0.1); ufc("FuncSwILS"); run(2); stock.page = "GRCV"; run(0.1); expect("CF188_UFC_ACTIVE", 0) -- the same page again
-- From COM 2 to our page and on to the carrier ILS, quicker than COM 2's page can be cleared. The carrier ILS's page
-- comes up, also if DCS misses the first press, and TACAN's does the same.
for _, case in ipairs({{"OptSw5", "ICLS", 0.1, 0}, {"OptSw5", "ICLS", 0.1, 1}, {"OptSw5", "ICLS", 0.4, 1}, {"OptSw5", "ICLS", 2, 2}, {"FuncSwTCN", "TCN", 0.1, 0}}) do
    stock.page, stock.number, stock.clears, stock.clears_needed = "GRCV", "305.000", 0, 2; run(1)
    expect("CF188_UFC_ACTIVE", 0); ufc("FuncSwILS"); run(case[3]); expect("CF188_UFC_ACTIVE", 1)
    -- Until it is up our page stays as it was, and pressing again changes nothing.
    stock.misses = case[4]
    local opt5, waits = stock.opt5, 0
    SetCommand(UFC_commands[case[1]], 1)
    while param.CF188_UFC_ACTIVE == 1 do
        assert(shown("CF188_UFC_OPT5") == "ICLS" and shown("CF188_UFC_OPT2") == "ILS", "our page while waiting")
        waits = waits + 1; assert(waits < 100, "never came up")
        if waits % 4 == 0 then SetCommand(UFC_commands[case[1]], waits % 8 == 0 and 1 or 0) end
        run(0.05)
    end
    assert(stock.page == case[2], "blank in between"); SetCommand(UFC_commands[case[1]], 0); run(4)
    assert(stock.opt5 == opt5, "option 5 sent on to DCS")
    assert(stock.page == case[2] and stock.misses == 0, case[2] .. " opened after " .. case[3]); expect("CF188_UFC_ACTIVE", 0)
    stock.clears, stock.clears_needed = 0, 1; ufc("FuncSwILS"); run(1.5); ufc(case[1]); run(1); assert(stock.page == case[2], "again")
    ufc("FuncSwILS"); run(0.1); ufc(case[1]); ufc("FuncSwILS"); run(4); expect("CF188_UFC_ACTIVE", 1); assert(stock.page == nil, "back to ours")
    ufc("FuncSwILS"); run(1); expect("CF188_UFC_ACTIVE", 0)
end
ufc("FuncSwILS"); run(1)
stock.page = "GRCV"; run(0.1); expect("CF188_UFC_ACTIVE", 0)
-- Not a page of DCS's: one that was still opening when ours did, and one that CLR can't clear.
stock.page = nil; run(0.5); ufc("FuncSwILS"); stock.page = "TCN"; run(2); expect("CF188_UFC_ACTIVE", 1); assert(stock.page == nil)
ufc("FuncSwILS"); run(2); stock.page, stock.clears, stock.clears_needed = "GRCV", 0, 99
ufc("FuncSwILS"); run(3); expect("CF188_UFC_ACTIVE", 1); stock.page = "TCN"; run(0.1); expect("CF188_UFC_ACTIVE", 0)
stock.page, stock.clears_needed = nil, 1; run(0.5); ufc("FuncSwILS"); run(1); expect("CF188_UFC_ACTIVE", 1)
-- A bad frequency flashes, without a leftover point in between.
for _, k in ipairs({1, 9, 3, 3}) do ufc("KbdSw" .. k) end; SetCommand(UFC_commands.KbdSwENT, 1)
local flash = {}
for _ = 1, 29 do flash[shown("CF188_UFC_SPNUM")] = true; update() end
assert(flash["pww0w"] and flash[""], "flashes"); flash["pww0w"], flash[""] = nil, nil
assert(next(flash) == nil, "between the flashes: [" .. tostring(next(flash)) .. "]")
SetCommand(UFC_commands.KbdSwENT, 0); run(0.5); assert(shown("CF188_UFC_SPNUM") == "110.30")
-- The course switch, as it comes from the cockpit and the key binds. For our course DCS sees none of it. With TCN
-- boxed DCS gets it all, also the release if the boxes change while it is held.
do
    local MORE, LESS = 10011, 10012
    if param.CF188_ILS_BOXED == 0 then pb4(186); run(1) end
    expect("CF188_ILS_BOXED", 1); ufc("FuncSwILS"); run(1); expect("CF188_UFC_ACTIVE", 0)
    local before = tonumber(param.CF188_VOR_CSEL:match("%d+"))
    SetCommand(MORE, 1); run(0.1); SetCommand(MORE, 0); run(0.2); expect("CF188_VOR_CSEL", string.format("%03d°", (before + 1) % 360))
    SetCommand(LESS, -1); run(0.1); SetCommand(LESS, 0); run(0.2); expect("CF188_VOR_CSEL", string.format("%03d°", before))
    SetCommand(MORE, 1); run(1.2); expect("CF188_UFC_OPT5_S", "CSEL")
    for _, k in ipairs({2, 0, 9}) do ufc("KbdSw" .. k) end; ufc("KbdSwENT"); run(1.5); SetCommand(MORE, 0); run(0.5)
    expect("CF188_VOR_CSEL", "209°"); assert(stock_course_presses == 0 and (buttons[313] or 0) == 0, "DCS saw the switch")
    press_hsi("TCN"); run(0.5); expect("CF188_ILS_BOXED", 0)
    SetCommand(LESS, -1); run(0.1); assert(stock_course_presses == 1 and buttons[313] == -1)
    press_hsi("TCN"); run(0.3); pb4(186); run(0.3)
    SetCommand(LESS, 0); run(0.1); assert(buttons[313] == 0, "let go for DCS too")
    run(1); expect("CF188_ILS_BOXED", 1)
    -- DCS's unless ours is on and boxed. seen(true): DCS gets the press, on and off, and our course stays.
    local function seen(by_dcs, what)
        local n, course = stock_course_presses, param.CF188_VOR_CSEL
        SetCommand(MORE, 1); run(0.1); assert((buttons[313] == 1) == by_dcs, what)
        SetCommand(MORE, 0); run(0.2); assert(buttons[313] == 0, what .. ", let go")
        assert(stock_course_presses == n + (by_dcs and 1 or 0), what)
        assert((param.CF188_VOR_CSEL == course) == by_dcs, what .. ": our course")
    end
    seen(false, "ILS boxed")
    -- The switch let go, but its animation stays over.
    local function stops(what)
        run(0.1); local course = param.CF188_VOR_CSEL
        run(2); assert(param.CF188_VOR_CSEL == course, what)
        if param.CF188_UFC_ACTIVE == 1 then ufc("KbdSwCLR"); run(0.5) end
    end
    SetCommand(MORE, 1); buttons[313] = 1; run(1.5); SetCommand(MORE, 0); stops("animation stays over")
    local was = param.CF188_VOR_CSEL; SetCommand(LESS, -1); run(0.1); SetCommand(LESS, 0); stops("next press"); assert(param.CF188_VOR_CSEL ~= was)
    buttons[313] = 0; run(0.2)
    -- As DCS really sends them: device number + (value + 2) / 8.
    local PRESS, LET_GO, PRESS_LESS = 73.375, 73.25, 73.125
    was = tonumber(param.CF188_VOR_CSEL:match("%d+"))
    SetCommand(MORE, PRESS); run(0.2); expect("CF188_COURSE_SWITCH", 1); SetCommand(MORE, LET_GO); stops("packed, right")
    expect("CF188_COURSE_SWITCH", 0); expect("CF188_VOR_CSEL", string.format("%03d°", (was + 1) % 360))
    SetCommand(LESS, PRESS_LESS); run(0.2); expect("CF188_COURSE_SWITCH", -1); SetCommand(LESS, LET_GO); stops("packed, left")
    expect("CF188_VOR_CSEL", string.format("%03d°", was))
    SetCommand(MORE, PRESS); run(1.2); expect("CF188_UFC_OPT5_S", "CSEL"); SetCommand(MORE, LET_GO); stops("packed, held")
    -- The release doesn't come: it stops after once round.
    SetCommand(MORE, 1); run(9); stops("once round"); SetCommand(MORE, 0); run(0.2)
    pb4(186); run(0.5); expect("CF188_ILS_BOXED", 0); seen(true, "ILS on, not boxed")
    SetCommand(LESS, PRESS_LESS); run(0.1); assert(buttons[313] == -1, "DCS gets plain values")
    SetCommand(LESS, LET_GO); run(0.1); assert(buttons[313] == 0)
    SetCommand(MORE, 1); run(0.2); pb4(186); run(1.5); expect("CF188_ILS_BOXED", 1) -- boxed with the switch held
    expect("CF188_UFC_ACTIVE", 0); local course = param.CF188_VOR_CSEL
    SetCommand(MORE, 0); run(0.3); assert(param.CF188_VOR_CSEL == course and buttons[313] == 0, "that press stays DCS's")
    -- TGT stays boxed beside ours. The switch is DCS's only if TGT's course line is showing.
    pb4(186); run(0.5); wypt_label = "T\nG\nT"; press_hsi("WYPT"); run(0.5); pb4(186); run(1.5)
    expect("CF188_ILS_BOXED", 1); assert(box == "WYPT"); seen(false, "TGT boxed, no course line")
    stock_hsi = "\n---\nCSELData\n090°\n"; run(1); seen(true, "TGT's course line")
    stock_hsi = ""; press_hsi("WYPT"); run(1); wypt_label = "W\nY\nP\nT"; seen(false, "TGT gone")
    local function page(open) if param.CF188_UFC_ACTIVE ~= open then ufc("FuncSwILS"); run(1) end; expect("CF188_UFC_ACTIVE", open) end
    page(1); ufc("FuncSwOnOff"); run(1); page(0); expect("CF188_ILS_POWER", 0); seen(true, "ILS off")
    page(1); ufc("FuncSwOnOff"); run(1); expect("CF188_ILS_POWER", 1); ufc("OptSw1"); run(1); page(0)
    if param.CF188_VOR_BOXED == 0 then pb4(186); run(1) end
    expect("CF188_VOR_BOXED", 1); SetCommand(MORE, 1); run(0.1); SetCommand(MORE, 0); run(0.2); seen(false, "VOR boxed")
    pb4(186); run(0.5); expect("CF188_VOR_BOXED", 0); expect("CF188_VOR_POWER", 1); seen(true, "VOR on, not boxed")
    page(1); ufc("OptSw2"); run(1); page(0)
    if param.CF188_ILS_BOXED == 0 then pb4(186); run(1) end
    expect("CF188_ILS_BOXED", 1)
end
do -- The cockpit's own switch and UFC buttons are pointed at our device.
    elements = {pnt_313 = {device = 35, action = {3007, 3006}, stop_action = {3007, 3006}}, pnt_131 = {device = 25, action = {3004}}}
    real_dofile(scripts .. "/UFC/clickables_patch.lua")
    local e = elements.pnt_313
    assert(e.device == 73 and e.action[1] == 10012 and e.action[2] == 10011 and e.stop_action[1] == 10012 and e.stop_action[2] == 10011)
    assert(elements.pnt_131.device == 73 and elements.pnt_131.action[1] == 3004)
end
-- ILS and TCN take the box from each other, and TACAN stays on.
press_hsi("TCN"); run(0.5); pb4(186); run(1); expect("CF188_ILS_BOXED", 1); assert(box == nil and stock.tacan)
press_hsi("TCN"); run(0.5); expect("CF188_ILS_BOXED", 0); assert(box == "TCN")
press_hsi("TCN"); run(0.5); expect("CF188_ILS_BOXED", 0); pb4(186); run(1); expect("CF188_ILS_BOXED", 1)

-- Waypoint entry: hold WYPT on the HSI DATA page, type a number, ENT. Works with VOR/ILS off.
ufc("FuncSwILS"); run(1); if param.CF188_UFC_ACTIVE == 0 then ufc("FuncSwILS") end
ufc("FuncSwOnOff"); run(1); ufc("FuncSwILS"); run(1)
expect("CF188_ILS_POWER", 0); expect("CF188_UFC_ACTIVE", 0)
local function hold(arg, seconds) buttons[arg] = 1; run(seconds); buttons[arg] = 0; run(0.1) end
local function go(...)
    hold(189, 1.2); expect("CF188_UFC_OPT5_S", "WYPT"); expect("CF188_UFC_ACTIVE", 1)
    for _, k in ipairs({...}) do ufc("KbdSw" .. k) end
    ufc("KbdSwENT"); expect("CF188_UFC_ACTIVE", 0)
end
hsi[4] = "data"; hold(189, 1.2); expect("CF188_UFC_ACTIVE", 1); run(1); stock.page = "GRCV"; run(0.1); expect("CF188_UFC_ACTIVE", 0)
stock.page, hsi[4] = nil, "main"; run(1)
hold(189, 1.2); expect("CF188_UFC_ACTIVE", 0) -- not on the DATA page
hsi[4] = "data"
hold(189, 0.5); expect("CF188_UFC_ACTIVE", 0) -- too short
go(2, 5); run(1.6); assert(ring[at] == "25" and arrow_presses == 25, "one per tick: " .. ring[at])
run(1); go(5, 9); run(3); assert(ring[at] == "59")
arrow_presses = 0; go(0, 3); run(2); assert(ring[at] == "3" and arrow_presses == 13, "short way round")
go(3); run(1); assert(arrow_presses == 13 and ring[at] == "3", "already there")
hold(189, 1.2); ufc("KbdSw6"); ufc("KbdSw0"); ufc("KbdSwENT"); assert(shown("CF188_UFC_SPNUM") == "pww0w")
ufc("KbdSwCLR"); expect("CF188_UFC_ACTIVE", 0); run(1); assert(ring[at] == "3")
hold(194, 1.2); expect("CF188_UFC_OPT5_S", "WYPT"); ufc("KbdSwCLR") -- holding an arrow opens it as well
hsi[4], hsi[3] = "none", "data"; hold(85, 1.2); ufc("KbdSw7"); ufc("KbdSwENT"); run(1); assert(ring[at] == "7", "right DDI")
hsi[4], hsi[3] = "data", "none"

-- With SEQ boxed the arrows stay in the sequence: a waypoint outside it leaves us where we were.
local full = ring
ring, at = {"1", "2", "3", "4", "5"}, 2
go(4); run(3); assert(ring[at] == "4", "inside the sequence")
go(3, 0); run(8); assert(ring[at] == "4", "outside: back at 4, not " .. ring[at])

-- Past the mark points in one run, and from a mark point.
ring, at = full, 16
arrow_presses = 0; go(5, 9); run(3); assert(ring[at] == "59" and arrow_presses == 25, "past the marks: " .. ring[at])
at = 62; go(4); run(3); assert(ring[at] == "4", "from a mark: " .. ring[at])

-- DCS losing presses: the next slower way takes over, and is remembered.
local logged_from = #logged
local function log_has(text)
    local found = table.concat(logged, "\n", logged_from + 1):find(text, 1, true) ~= nil
    logged_from = #logged
    return found
end
ring, at, one_per_frame = full, 1, true
go(2, 5); run(3); assert(ring[at] == "25" and not log_has("alternate"), "one per tick: " .. ring[at])
hold_ticks = 1; go(0, 5); run(4); assert(ring[at] == "5" and log_has("alternate"), "alternate ticks: " .. ring[at])
go(2, 5); run(4); assert(ring[at] == "25" and not log_has("one per tick"), "straight to the way that worked: " .. ring[at])
hold_ticks = 2; go(3, 0); run(4); assert(ring[at] == "30", "one by one: " .. ring[at])

-- Another button, or leaving the page, stops it.
go(4, 0, 0); run(0.5); hold(183, 0.1); local stopped = ring[at]; run(3)
assert(ring[at] == stopped and stopped ~= "40", "stopped by the pilot")
go(1, 0); run(0.5); hsi[4] = "none"; run(1); hsi[4] = "data"; stopped = ring[at]; run(2)
assert(ring[at] == stopped and stopped ~= "10", "page left")

-- The HSI capabilities (CF188/CAP) ran along all the time and pressed nothing of their own.
local all = table.concat(logged, "\n")
assert(all:find("CAP ready", 1, true) and all:find("hsi.page.ampcd", 1, true), "capabilities running")
assert(not all:find("CAP stopped", 1, true) and not all:find("CAP command", 1, true), "capabilities stopped or sent something")
print("Cockpit device test passed.")
