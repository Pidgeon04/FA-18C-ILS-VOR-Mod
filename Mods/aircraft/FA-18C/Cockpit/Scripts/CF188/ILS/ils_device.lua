-- CF-188 VOR/ILS receiver: cockpit side (avLuaDevice).
--
-- Loads CF188_Core.dll, hands it the map's ILS and VOR beacons, feeds it own-ship
-- position every frame and publishes the results as cockpit parameters that
-- HUD / HSI / UFC indicator files can draw from.
--
-- Registered from device_init.lua (see docs/INSTALL.md):
--   creators[devices.CF188_ILS] = {"avLuaDevice", LockOn_Options.script_path.."CF188/ILS/ils_device.lua"}

local gettext = require("i_18n")
_ = gettext.translate

dofile(LockOn_Options.script_path .. "command_defs.lua") -- UFC_commands
dofile(LockOn_Options.script_path .. "devices.lua")      -- devices.UFC (not global in a device script)
dofile(LockOn_Options.script_path .. "CF188/UFC/text_formats.lua") -- CF188_TEXT_MODE
dofile(LockOn_Options.script_path .. "CF188/ILS/stock_icls.lua")   -- CF188_StockIcls
dofile(LockOn_Options.script_path .. "CF188/ILS/vor_nav.lua")      -- CF188_VorNav
dofile(LockOn_Options.script_path .. "CF188/ILS/ils_steering.lua") -- CF188_IlsSteering
dofile(LockOn_Options.script_path .. "CF188/ILS/stock_steering.lua") -- CF188_StockSteering
dofile(LockOn_Options.script_path .. "CF188/ILS/wypt_entry.lua")     -- CF188_WyptEntry
pcall(dofile, LockOn_Options.script_path .. "CF188/CAP/host.lua")    -- CF188_CapHost; we do without if it is broken

local dev = GetSelf()
local UPDATE_DT = 0.05 -- 20 Hz
make_default_activity(UPDATE_DT)

local sensor_data = get_base_data()

-------------------------------------------------------------------------------
-- Logging helpers (dcs.log)
-------------------------------------------------------------------------------
-- print() from a cockpit device doesn't reach dcs.log; use DCS's log module when present.
local dcs_log = log
local function log(msg)
    local text = "CF188_ILS: " .. tostring(msg)
    if type(dcs_log) == "table" and type(dcs_log.write) == "function" then
        pcall(dcs_log.write, "CF188", dcs_log.INFO, text)
    else
        print(text)
    end
end

-- Shows the pilot a message. For things they have to know, not for debugging.
local function screen(msg)
    if type(print_message_to_user) == "function" then
        pcall(print_message_to_user, msg)
    end
end

-------------------------------------------------------------------------------
-- Native core
-------------------------------------------------------------------------------
local DLL_PATH = LockOn_Options.script_path .. "../../bin/CF188_Core.dll"

local core
do
    local open, why = package.loadlib(DLL_PATH, "luaopen_cf188_core")
    if open then
        local ok, mod = pcall(open)
        if ok and type(mod) == "table" then
            core = mod
            log("loaded " .. core.version() .. " from " .. DLL_PATH)
        else
            log("luaopen_cf188_core failed: " .. tostring(mod))
        end
    else
        log("package.loadlib failed for " .. DLL_PATH .. ": " .. tostring(why))
    end
end

-- Chosen in the installer.
local ok, options = pcall(dofile, LockOn_Options.script_path .. "CF188/options.lua")
local steering_installed = ok and type(options) == "table" and options.steering_circle == true
if core then core.set_steering_installed(steering_installed) end
log("steering circle " .. (steering_installed and "installed" or "not installed"))

-- Lets the entry set the number through the core. nil: not available here, the buttons are used instead.
local direct_waypoint
if core then
    local problem = core.waypoint_problem()
    if problem == "" then direct_waypoint = {selected = core.waypoint, set = core.set_waypoint} end
    log("direct waypoint " .. (problem == "" and "on" or "not possible, the arrows are used: " .. problem))
end

-------------------------------------------------------------------------------
-- Cockpit parameters (read by indicator files with get_param_handle)
-------------------------------------------------------------------------------
local P = {}
for _, name in ipairs({
    "CF188_ILS_POWER", "CF188_ILS_FOUND", "CF188_ILS_LOC_VALID", "CF188_ILS_GS_VALID",
    "CF188_ILS_LOC", "CF188_ILS_GS", "CF188_ILS_COURSE", "CF188_ILS_DIST_NM",
    "CF188_ILS_FREQ_MHZ", "CF188_ILS_IDENT", "CF188_ILS_HUD", "CF188_ILS_BOXED", "CF188_VOR_POWER", "CF188_VOR_BOXED", "CF188_NAV_POWER",
    "CF188_ILS_DOTS", "CF188_ILS_HUD_TEXT", "CF188_ILS_HUD_TEXT_ON", "CF188_ILS_MARKER", "CF188_ILS_MARKER_ON",
}) do
    P[name] = get_param_handle(name)
end

local MARKER_NAMES = {OM = "outer", MM = "middle"}
local last_marker = ""

-- Distance, ident and the HSI's line and dot come and go with the localizer: beside, above or beyond the approach
-- there is nothing.
local function ils_received(out) return out and out.loc_valid end

-- HUD distance + ident, and the marker being passed (HUD/cf188_hud_ils.lua).
local function publish_hud_data(out, steering, stock_data_shown)
    local received = steering and ils_received(out)
    P.CF188_ILS_HUD_TEXT:set(received and string.format("%5.1f %s", out.dme_nm, out.ident) or "-")
    P.CF188_ILS_HUD_TEXT_ON:set(received and not stock_data_shown and 1 or 0)
    local marker = steering and out and out.marker or ""
    local cue = marker ~= "" and marker or steering and out and out.back_inbound and "BC" or ""
    P.CF188_ILS_MARKER:set(cue ~= "" and cue or "-")
    P.CF188_ILS_MARKER_ON:set(cue ~= "" and 1 or 0)
    if marker ~= last_marker and marker ~= "" then
        log(string.format("%s marker, %.1f NM from %s", MARKER_NAMES[marker], out.dme_nm, out.found and out.ident or "no station"))
    end
    last_marker = marker
end

-- The stock ILS button is on the HSI at the place of ours, which then stays out of its way.
local stock_ils_shown = false

-- The HUD's two dots are on the needle's side, as DCS's TACAN dots are on the arrow's, and on the right with the needle
-- centred. Not at once when the needle crosses the middle, or they would flicker.
local dots_side = 1
local function publish_dots(out)
    if not (out and out.loc_valid) then
        dots_side = 1
        P.CF188_ILS_DOTS:set(0)
        return
    end
    if out.loc > 0.1 then dots_side = -1 elseif out.loc < 0 then dots_side = 1 end -- right of course: needle left
    P.CF188_ILS_DOTS:set(dots_side)
end

local function publish(out, freq_hz, powered, boxed)
    local ils = not core or core.mode() == "ILS"
    P.CF188_NAV_POWER:set(powered and not stock_ils_shown and 1 or 0)
    P.CF188_ILS_POWER:set(powered and ils and 1 or 0)
    P.CF188_VOR_POWER:set(powered and not ils and 1 or 0)
    P.CF188_ILS_BOXED:set(ils and boxed and 1 or 0)
    P.CF188_VOR_BOXED:set(not ils and boxed and 1 or 0)
    -- HUD and ADI needles: like stock, only while ILS is boxed on the HSI.
    P.CF188_ILS_HUD:set(powered and ils and boxed and 1 or 0)
    P.CF188_ILS_FREQ_MHZ:set(freq_hz / 1e6)
    publish_dots(out)
    if not out then
        P.CF188_ILS_FOUND:set(0)
        P.CF188_ILS_LOC_VALID:set(0)
        P.CF188_ILS_GS_VALID:set(0)
        P.CF188_ILS_LOC:set(0)
        P.CF188_ILS_GS:set(0)
        P.CF188_ILS_IDENT:set("")
        return
    end
    P.CF188_ILS_FOUND:set(out.found and 1 or 0)
    P.CF188_ILS_LOC_VALID:set(out.loc_valid and 1 or 0)
    P.CF188_ILS_GS_VALID:set(out.gs_valid and 1 or 0)
    P.CF188_ILS_LOC:set(out.loc)
    P.CF188_ILS_GS:set(out.gs)
    P.CF188_ILS_COURSE:set(out.course_deg)
    P.CF188_ILS_DIST_NM:set(out.dist_nm)
    P.CF188_ILS_IDENT:set(out.ident)
end

-- UFC overlay parameters (read by CF188/UFC/cf188_ufc_ils_page.lua)
--
-- DCS stores a string that looks like a number ("1", "108.10") as a NUMBER, and a
-- "%s" text element fed a number crashes DCS inside sprintf. So every UFC text is
-- split into three params: <base>_S (a string that is never numeric), <base>_N (a
-- number) and <base>_M (0 = show _S, else the CF188_TEXT_FORMATS index). The page
-- has one element per mode and shows the one that matches.
local U = {}
local function text_param(base)
    U[base] = {
        s = get_param_handle(base .. "_S"),
        n = get_param_handle(base .. "_N"),
        m = get_param_handle(base .. "_M"),
    }
    -- Give every param a value of the right type before the page first draws.
    U[base].s:set("")
    U[base].n:set(0)
    U[base].m:set(0)
end
local UFC_ACTIVE = get_param_handle("CF188_UFC_ACTIVE")
for _, base in ipairs({"CF188_UFC_SP1", "CF188_UFC_SP2", "CF188_UFC_SPNUM"}) do text_param(base) end
for i = 1, 5 do
    text_param("CF188_UFC_OPT" .. i)
    text_param("CF188_UFC_CUE" .. i)
end

-- Pick the element mode for a text (see CF188/UFC/text_formats.lua): the first
-- number format that prints the text back exactly, else plain "%s" if the text
-- isn't numeric to DCS.
local function set_text(base, text)
    local p = U[base]
    text = tostring(text or "")
    local n = tonumber(text)
    if n then
        local after_point = tonumber(text:match("^ *%.(%d+) *$") or "")
        for mode, f in ipairs(CF188_TEXT_FORMATS) do
            for _, v in ipairs({n, after_point}) do
                if string.format(f, v) == text then
                    p.n:set(v)
                    p.s:set("")
                    p.m:set(mode)
                    return
                end
            end
        end
        -- A number we have no exact format for: show it plainly rather than crash.
        p.n:set(n)
        p.s:set("")
        p.m:set(CF188_TEXT_MODE["%.2f"])
        return
    end
    p.s:set(text)
    p.m:set(0)
end

-- While a frequency is typed, digits stack in from the right like the stock UFC,
-- and the point stays fixed before the last two, like the COMM frequencies:
-- "   .  ", "   . 1", "   .10", "  1.08", " 10.81", "108.15". The UFC font is
-- fixed-width, so leading spaces hold the columns.
local function entry_frame(digits)
    local padded = string.rep(" ", 5 - #digits) .. digits
    return padded:sub(1, 3) .. "." .. padded:sub(4, 5)
end

-- The scratchpad's number field has seven-segment digits. ED's UFC font has 'p' and 'w' for the E and R
-- of "error" there (see fonts.lua), and hardware such as the WinWing UFC can draw only those, not letters.
local ERROR_TEXT = "pww0w"

local icls -- carrier ILS watcher, created below

local function publish_ufc()
    if not core then
        UFC_ACTIVE:set(0)
        return
    end
    local d = core.ufc_display()
    local opening = not d.active and icls.showing() -- ICLS or TCN pressed: our page stays as it is until DCS's is up
    UFC_ACTIVE:set((d.active or opening or icls.clearing()) and not icls.needs_view() and 1 or 0)
    if opening then return end
    if d.active and not core.ufc_course_open() and not core.ufc_waypoint_open() and icls.is_on() then d.cue5 = ":" end
    set_text("CF188_UFC_SP1", d.sp1)
    set_text("CF188_UFC_SP2", d.sp2)
    local spnum = d.spnum
    if spnum == "ERROR" then spnum = ERROR_TEXT end
    if d.entering and spnum:match("^%d*$") then spnum = entry_frame(spnum) end
    set_text("CF188_UFC_SPNUM", spnum)
    for i = 1, 5 do
        set_text("CF188_UFC_OPT" .. i, d["opt" .. i])
        set_text("CF188_UFC_CUE" .. i, d["cue" .. i])
    end
end

-------------------------------------------------------------------------------
-- Map beacons -> stations
-------------------------------------------------------------------------------
-- Same loading pattern as ED's own Computers/MC_No1.lua.
local stations = {}     -- { freq, ident, name, loc = {x,y,z}, dir }

local function load_stations()
    local file = get_terrain_related_data("beacons") or get_terrain_related_data("beaconsFile")
    if not file then
        log("no beacons file for this map")
        return
    end
    local chunk, err = loadfile(file)
    if not chunk then
        log("cannot load beacons: " .. tostring(err))
        return
    end
    chunk() -- defines the global `beacons` and the BEACON_TYPE_* constants
    if type(beacons) ~= "table" then
        log("beacons table missing")
        return
    end

    local locs, gss, dmes, markers, vors = {}, {}, {}, {}, 0
    local vor_types = {} -- type -> has DME; a missing constant is skipped
    if BEACON_TYPE_VOR then vor_types[BEACON_TYPE_VOR] = false end
    if BEACON_TYPE_VOR_DME then vor_types[BEACON_TYPE_VOR_DME] = true end
    if BEACON_TYPE_VORTAC then vor_types[BEACON_TYPE_VORTAC] = true end
    for _, b in pairs(beacons) do
        if vor_types[b.type] ~= nil and b.frequency and b.position then
            if core then
                core.add_vor({frequency_hz = b.frequency, ident = b.callsign or "", name = b.display_name or "",
                    x = b.position[1], y = b.position[2], z = b.position[3], dme = vor_types[b.type]})
            end
            vors = vors + 1
        end
        if BEACON_TYPE_DME and b.type == BEACON_TYPE_DME then
            dmes[#dmes + 1] = b
        elseif b.position and b.type and (b.type == BEACON_TYPE_ILS_FAR_HOMER or b.type == BEACON_TYPE_ILS_NEAR_HOMER
            or b.type == BEACON_TYPE_AIRPORT_HOMER_WITH_MARKER) then
            markers[#markers + 1] = b
        end
        if b.type == BEACON_TYPE_ILS_LOCALIZER then
            locs[#locs + 1] = b
        elseif b.type == BEACON_TYPE_ILS_GLIDESLOPE then
            gss[#gss + 1] = b
        end
    end

    -- Nearest beacon of a list on the same frequency (or on any, without hz).
    local function nearest(list, to, max_m, hz)
        local best, best_d
        for _, b in ipairs(list) do
            if b.position and (not hz or b.frequency and math.abs(b.frequency - hz) < 1000) then
                local dx, dz = b.position[1] - to.position[1], b.position[3] - to.position[3]
                local d = dx * dx + dz * dz
                if d < max_m * max_m and (not best_d or d < best_d) then best, best_d = b, d end
            end
        end
        return best, best_d and math.sqrt(best_d)
    end

    -- Markers stand with the homers of an approach: outer with the far one, middle with the
    -- near one. "With marker" homers don't say which, so go by the distance to the localizer
    -- antenna, which is at the far end of the runway.
    local marker_count = 0
    for _, m in ipairs(markers) do
        local kind = m.type == BEACON_TYPE_ILS_FAR_HOMER and "OM" or m.type == BEACON_TYPE_ILS_NEAR_HOMER and "MM"
        if not kind then
            local _, d = nearest(locs, m, 15000)
            kind = d and (d > 5500 and "OM" or "MM")
        end
        if kind and core then
            core.add_marker(kind, m.position[1], m.position[2], m.position[3])
            marker_count = marker_count + 1
        end
    end

    -- Pair each localizer with the nearest glideslope on the same frequency.
    for _, l in ipairs(locs) do
        local best = nearest(gss, l, 10000, l.frequency)
        local dme = nearest(dmes, l, 10000, l.frequency)

        local t = {
            frequency_hz = l.frequency,
            ident = l.callsign or "",
            name = l.display_name or "",
            loc_x = l.position[1], loc_y = l.position[2], loc_z = l.position[3],
            loc_direction_deg = l.direction or 0,
        }
        if best then
            t.gs_x, t.gs_y, t.gs_z = best.position[1], best.position[2], best.position[3]
            t.glide_angle_deg = 3.0 -- beacons.lua carries no angle; 3 deg is the norm
        end
        if dme then t.dme_x, t.dme_y, t.dme_z = dme.position[1], dme.position[2], dme.position[3] end
        if core then core.add_station(t) end
        stations[#stations + 1] = t

    end
    log(string.format("%d ILS and %d VOR stations, %d markers on %s", #stations, vors, marker_count, tostring(get_terrain_related_data("name"))))
end

-------------------------------------------------------------------------------
-- Tuning
-------------------------------------------------------------------------------
local tuned_hz = 0
local powered = false -- off at start, like the stock carrier ILS
local boxed = false   -- ILS or VOR selected (boxed) on the HSI

-- The course switch is wired through us (UFC/clickables_patch.lua, and the key binds by way of the installer).
-- It is DCS's: every press is passed on at once, unless ILS or VOR is on and boxed. Those presses set our course and
-- DCS never sees them, so its own course and its CSEL page stay as they are.
local CRS_SWITCH = 313 -- its animation: -1 = less, +1 = more
local course_press     -- the press going on: {command, dir = -1 or 1}
local course_commands = false -- presses come through us
local course_passed_on = {} -- command -> true while DCS has the press
local function course_animation()
    return type(get_cockpit_draw_argument_value) == "function" and get_cockpit_draw_argument_value(CRS_SWITCH) or 0
end
-- The animation only counts as long as no press has come through us (a bind that wasn't moved).
local function course_switch()
    if course_commands then return course_press and course_press.dir or 0 end
    return course_animation()
end

-- For our own course: a press that went to DCS stays DCS's until it is let go, also if ILS or VOR is boxed meanwhile.
local function our_course_switch() return next(course_passed_on) and 0 or course_switch() end

local vor = CF188_VorNav(sensor_data, log, our_course_switch)
local ils_steering = CF188_IlsSteering()

local function tune(hz)
    if core and core.mode() == "VOR" then
        core.tune_vor(hz)
        log(string.format("VOR tuned %.2f", hz / 1e6))
        return
    end
    tuned_hz = hz
    if core then core.tune(hz) end
    local label = ""
    for _, s in ipairs(stations) do
        if math.abs(s.frequency_hz - hz) < 1000 then label = s.ident .. " " .. s.name break end
    end
    log(string.format("ILS tuned %.2f %s", hz / 1e6, label))
end

-------------------------------------------------------------------------------
-- Commands (bound in Input/FA-18C/*/default.lua, see docs/INSTALL.md)
-------------------------------------------------------------------------------
-- High numbers so they cannot collide with ED's Hornet command ids.
local CMD = {
    POWER_TOGGLE = 10001,
    COURSE_MORE = 10011, -- course switch
    COURSE_LESS = 10012,
}
for _, id in pairs(CMD) do dev:listen_command(id) end

-------------------------------------------------------------------------------
-- UFC intercept
-------------------------------------------------------------------------------
-- clickabledata.lua (via CF188/UFC/clickables_patch.lua) points these UFC
-- buttons at this device. We ask the core what to do and pass everything we
-- don't use straight on to the stock UFC, so the UFC behaves as normal while
-- our page is closed.
local UFC_BUTTONS = {
    [UFC_commands.FuncSwAP]    = "AP",
    [UFC_commands.FuncSwIFF]   = "IFF",
    [UFC_commands.FuncSwTCN]   = "TCN",
    [UFC_commands.FuncSwILS]   = "ILS",
    [UFC_commands.FuncSwDL]    = "DL",
    [UFC_commands.FuncSwBCN]   = "BCN",
    [UFC_commands.FuncSwOnOff] = "ONOFF",
    [UFC_commands.OptSw1]      = "OPT1",
    [UFC_commands.OptSw2]      = "OPT2",
    [UFC_commands.OptSw3]      = "OPT3",
    [UFC_commands.OptSw4]      = "OPT4",
    [UFC_commands.OptSw5]      = "OPT5",
    [UFC_commands.KbdSw0]      = "KEY0",
    [UFC_commands.KbdSw1]      = "KEY1",
    [UFC_commands.KbdSw2]      = "KEY2",
    [UFC_commands.KbdSw3]      = "KEY3",
    [UFC_commands.KbdSw4]      = "KEY4",
    [UFC_commands.KbdSw5]      = "KEY5",
    [UFC_commands.KbdSw6]      = "KEY6",
    [UFC_commands.KbdSw7]      = "KEY7",
    [UFC_commands.KbdSw8]      = "KEY8",
    [UFC_commands.KbdSw9]      = "KEY9",
    [UFC_commands.KbdSwCLR]    = "CLR",
    [UFC_commands.KbdSwENT]    = "ENT",
}
local UFC_IDS = {}
for id, name in pairs(UFC_BUTTONS) do
    UFC_IDS[name] = id
    dev:listen_command(id)
end

local stock_ufc
local function ufc_device()
    stock_ufc = stock_ufc or GetDevice(devices.UFC)
    return stock_ufc
end

local function press_stock_ufc(command, value)
    local ufc = ufc_device()
    if ufc then ufc:performClickableAction(command, value) end
end
icls = CF188_StockIcls(press_stock_ufc, UFC_IDS, log)

-- Presses meant for the stock UFC wait while we are switching the carrier ILS off.
local function forward_to_ufc(command, value)
    if icls.busy() then icls.enqueue(command, value) else press_stock_ufc(command, value) end
end

local acl_release -- below: takes ACL's box off, then switches the carrier ILS off

-- One system at a time: VOR/ILS on switches the carrier ILS off, and the carrier ILS
-- coming on switches this off (see watch_carrier_ils). Either way the box clears. TACAN is a
-- receiver of its own and stays as it is. ACL needs the carrier ILS, so its box comes off first.
local function set_power(on)
    powered = on
    boxed = false
    if core then core.set_power(on) end
    acl_release(on)
    log((core and core.mode() == "VOR" and "VOR " or "land ILS ") .. (on and "on" or "off"))
end

-------------------------------------------------------------------------------
-- HSI button 4 (CF188/MPD/hsi_ils_button.lua draws it): ILS or VOR
-------------------------------------------------------------------------------
-- Watching the button's cockpit animation catches mouse clicks, key binds and MFD
-- hardware alike, without rerouting anything. A press counts only if our button was
-- already on that display for two samples, so button 4 of the MODE menu (N UP),
-- which returns to the main menu, isn't mistaken for it.
local DISPLAYS = { -- arg: button 4
    {name = "left DDI",  device = "MDI_LEFT",  arg = 57,  indicator = 2, seen = 0, down = false},
    {name = "right DDI", device = "MDI_RIGHT", arg = 82,  indicator = 3, seen = 0, down = false},
    {name = "AMPCD",     device = "AMPCD",     arg = 186, indicator = 4, seen = 0, down = false},
}
local can_read_buttons = type(get_cockpit_draw_argument_value) == "function"
    and type(list_indication) == "function"
if not can_read_buttons then log("can't read the HSI button: needles will show whenever the land ILS is on") end

local function press_display(display, button, value)
    local name = DISPLAYS[display].device
    local command = name == "AMPCD" and AMPCD_commands["AMPCD_PB_" .. button] or MDI_commands["MDI_PB_" .. button]
    local device = GetDevice(devices[name])
    if device then device:performClickableAction(command, value) end
end
local steering = CF188_StockSteering(press_display, log)

-- Holding WYPT on the HSI DATA page: type a waypoint number. Works with our VOR/ILS off too.
local waypoint = can_read_buttons and CF188_WyptEntry({
    {name = "left DDI", indicator = 2, first = 54},
    {name = "right DDI", indicator = 3, first = 79},
    {name = "AMPCD", indicator = 4, first = 183},
}, press_display, list_indication, get_cockpit_draw_argument_value, function() core.ufc_open_waypoint() end, log, screen, direct_waypoint)

-- HSI capabilities (CF188/CAP): state of the HSI, and commands with a check of the result.
local capabilities
if can_read_buttons and type(CF188_CapHost) == "function" then
    local ok, host = pcall(CF188_CapHost, {
        read = list_indication, press = press_display, waypoint = waypoint, log = log,
        stock_ufc_busy = function() return icls.busy() end,
        button_busy = function() return steering.busy() end,
    })
    if ok then capabilities = host else log("CAP not loaded: " .. tostring(host)) end
end

-- TACAN can be on beside VOR or ILS, and the HSI shows the data of both. Boxing one unboxes the
-- other (see stock_steering.lua), so there is only ever one course line.
local function vor_on() return powered and core and core.mode() == "VOR" end

local ACL_BUTTONS = {54, 79, 183} -- button 1 of the displays
local button_held = false
local watch_closely = 0 -- s left of reading the displays every frame, after a press on ILS or VOR
local function watch_hsi_button()
    if not can_read_buttons then
        boxed = powered
        return
    end
    button_held = false
    for _, arg in ipairs(ACL_BUTTONS) do
        if (get_cockpit_draw_argument_value(arg) or 0) > 0.3 then watch_closely = 1.5 end
    end
    for _, d in ipairs(DISPLAYS) do
        local down = (get_cockpit_draw_argument_value(d.arg) or 0) > 0.3
        button_held = button_held or down
        if down and not d.down and powered and not steering.busy() then
            local label = core.mode()
            if d.seen >= 2 then
                boxed = not boxed
                watch_closely = 1.5
                steering.ours_boxed(boxed)
                if boxed and label == "VOR" then
                    local own, stock = vor.courses()
                    log(string.format("VOR course %03d, DCS shows %s", own, stock and string.format("%03d", stock) or "none"))
                end
            end
            log(string.format("%s button on %s: %s, now %s", label, d.name,
                d.seen >= 2 and "shown" or "not shown", boxed and "boxed" or "not boxed"))
        end
        d.down = down
    end
end

-- The stock ILS button is on the HSI while the carrier ILS is on, however that came about: on its
-- UFC page, or with ACL on the HSI, which the UFC doesn't show. Ours has the same name but comes after it.
local function shows_carrier_ils(text)
    local ours = text:find("CF188_HSI_ILS_Menu", 1, true)
    local stock = text:find("\nILS_1__id", 1, true)
    return ours and stock and stock < ours
end

-- ACL on the HSI needs the carrier ILS. Boxed just now: ours goes off at once, even while we are
-- switching the carrier ILS off. Without an HSI to read, the last state stands.
local acl_boxed -- nil = not known
local acl_display -- the display it was read on
local function watch_acl(texts)
    acl_display = nil
    for i, text in ipairs(texts) do
        if text:find("CF188_HSI_ILS_Menu\n", 1, true) then
            local before = acl_boxed
            acl_boxed = text:find("ACL_1_box", 1, true) ~= nil
            acl_display = i
            return acl_boxed and before == false
        end
    end
    return false
end

-- Ours switched on: press the boxed ACL once more, as the pilot would, and only then switch the carrier
-- ILS off, because ACL would hold it on. Needs the HSI main page on a display.
local ACL_HOLD, ACL_WAIT, ACL_PRESSES = 0.15, 1.0, 2
local release -- {time, presses, down = display being pressed}
function acl_release(on)
    if release and release.down then press_display(release.down, 1, 0) end
    release = on and {time = 0, presses = 0} or nil
    if on then acl_boxed = nil end -- read it afresh
end
local function update_acl_release(dt)
    if not release then return end
    release.time = release.time + dt
    if release.down then
        if release.time < ACL_HOLD then return end
        press_display(release.down, 1, 0)
        release.down = nil
        return
    end
    if acl_boxed and acl_display then
        if release.presses > 0 and release.time < ACL_WAIT then return end
        if release.presses < ACL_PRESSES then
            release = {time = 0, presses = release.presses + 1, down = acl_display}
            press_display(acl_display, 1, 1)
            return
        end
        log("ACL did not unbox")
    elseif release.presses > 0 then
        log("ACL unboxed")
    end
    release = nil
    icls.switch_off()
end

local carrier_ils_seen = 0 -- times in a row, so that a display that is a moment behind doesn't count
local function sample_displays()
    if not can_read_buttons then return end
    local texts, carrier_ils = {}, false
    if not powered then acl_boxed = nil end
    for i, d in ipairs(DISPLAYS) do
        local text = powered and list_indication(d.indicator) or ""
        texts[i] = text
        d.seen = powered and text:find("CF188_HSI_Nav_On", 1, true) and math.min(d.seen + 1, 2) or 0
        carrier_ils = carrier_ils or shows_carrier_ils(text)
    end
    stock_ils_shown = carrier_ils
    if not powered then return end
    if watch_acl(texts) then
        log("ACL boxed on the HSI")
        icls.keep_on()
        set_power(false)
        return
    end
    vor.read_displays(list_indication(1) or "", texts)
    vor.read_fuel_gauge(list_indication(5) or "") -- the IFEI
    local stock_boxed = steering.sample(texts)
    if stock_boxed and boxed then
        boxed = false
        log(stock_boxed .. " boxed: " .. core.mode() .. " unboxed")
    end
end

local function watch_carrier_ils()
    if icls.refused() and powered then
        log("carrier ILS stays on")
        set_power(false)
        return
    end
    carrier_ils_seen = stock_ils_shown and not icls.busy() and not release and carrier_ils_seen + 1 or 0
    if icls.busy() or release then return end
    local _, on = icls.read() -- also while ours is off, to remember the carrier ILS state
    if powered and (on or carrier_ils_seen >= 2) then
        carrier_ils_seen = 0
        log("carrier ILS came on")
        set_power(false)
    end
end

-- DCS changes the UFC without telling us: COM 1 and 2 pulled, UFC on the HSI, a weapon page. Whatever
-- it puts there comes first, so our page (or course or waypoint entry) closes as soon as something appears.
local stock_csel = false -- DCS's course entry is open behind ours
local entry_open = false -- ours is
local function watch_stock_pages()
    local entry = core.ufc_course_open()
    local page = icls.opened_by_dcs(UPDATE_DT, core.ufc_display().active)
    -- Holding the course switch for our course entry can bring up DCS's own as well. It would set
    -- TACAN's or the waypoint's course, which isn't the one in use, so this one doesn't count.
    -- It is cleared when our entry closes and when the switch is let go, whichever comes first, and again at the other.
    if page and (entry or stock_csel) and page:find("CSEL", 1, true) then
        stock_csel = true
        page = nil
        if not entry then icls.clear() end
    end
    if stock_csel and entry_open and not entry then icls.clear() end
    entry_open = entry
    if stock_csel and math.abs(course_switch()) < 0.5 then
        stock_csel = false
        icls.clear()
    end
    if page then
        log("DCS opened a UFC page: " .. page .. "; ours closed")
        core.ufc_close()
    end
end

-- Logs how DCS spells its own error, to compare with ERROR_TEXT.
local stock_error = ""
local function log_stock_error()
    local number = icls.number()
    if number ~= stock_error and number:find("%a") then
        stock_error = number
        log("stock UFC number field shows [" .. number .. "]")
    end
end

-- Logs how long DCS keeps a stock UFC page up after the last press, to compare with ours.
local stock_idle, stock_shown = 0, false
local function watch_stock_timeout(dt)
    stock_idle = stock_idle + dt
    if core.ufc_display().active or icls.busy() then
        stock_shown = false
        return
    end
    local shows = icls.option1() ~= ""
    if stock_shown and not shows and stock_idle > 3 then
        log(string.format("stock UFC page closed %.1f s after the last press", stock_idle))
    end
    stock_shown = shows
end

-- command id pressed -> command id we forwarded for it, so the release goes to the same place
local forwarded = {}

local function handle_ufc_request(r)
    if r.request == "power" then
        set_power(not powered)
    elseif r.request == "mode" then
        boxed = false -- steering stays off until the new one is boxed on the HSI
        log(core.mode() .. " selected")
    elseif r.request == "tune" then
        tune(r.hz)
    elseif r.request == "course" then
        vor.set_course(core.mode(), r.course)
        if core.mode() == "ILS" then core.set_ils_course(r.course) end
        log(string.format(core.mode() .. " course %03d typed", r.course))
    elseif r.request == "waypoint" then
        waypoint.go_to(r.waypoint)
    end
end

local last_out -- latest receiver output, for the log
local function log_receiver()
    local o = last_out
    if core and core.mode() == "VOR" then
        log("receiver: " .. (vor.readout or "no VOR received yet"))
        return
    end
    if not o or not o.found then
        log("receiver: no station")
        return
    end
    log(string.format("receiver: %s %.1f NM%s  LOC %s %+.2f deg %+.2f  GS %s %+.2f deg %+.2f",
        o.ident, o.dme_nm, o.back_course and " back course" or "", o.loc_valid and "OK" or "--", o.loc_deg, o.loc,
        o.gs_valid and "OK" or "--", o.gs_deg, o.gs))
end

local opening_button -- the one that asked for the stock page we are opening
local function handle_ufc(command, value)
    local ufc = ufc_device()
    if not core then
        -- No DLL: behave exactly like the stock UFC.
        if ufc then ufc:performClickableAction(command, value) end
        return
    end
    if value ~= 0 then
        if command == opening_button and icls.showing() then return end -- the first press is being worked on
        stock_idle = 0
        if UFC_BUTTONS[command] == "ILS" then
            log_receiver()
        end
        local was_open = core.ufc_display().active
        local r = core.ufc_press(UFC_BUTTONS[command])
        log(string.format("UFC press %s -> forward=%s request=%s page=%s",
            tostring(UFC_BUTTONS[command]), tostring(r.forward), tostring(r.request),
            tostring(core.ufc_display().active)))
        local closed = was_open and not core.ufc_display().active
        if closed and (r.forward == "CLR" or UFC_BUTTONS[command] == "ILS") then
            forwarded[command] = nil
            icls.clear() -- leaves the UFC blank, whatever stock page was open before ours
        elseif closed and (r.forward == "ILS" or r.forward == "TCN") then
            forwarded[command] = nil
            opening_button = command
            icls.show(r.forward == "ILS" and "ICLS" or "TACAN") -- doesn't press if that page is already open
        elseif r.forward then
            local id = UFC_IDS[r.forward]
            forwarded[command] = id
            forward_to_ufc(id, value)
        else
            forwarded[command] = nil
        end
        handle_ufc_request(r)
        if core.ufc_course_open() then vor.stop_turning() end -- typing: stop the course running
    else
        local id = forwarded[command]
        if id then
            forwarded[command] = nil
            forward_to_ufc(id, 0)
        end
    end
    publish_ufc()
end

local function ils_boxed() return powered and boxed and core.mode() == "ILS" end
-- True while the course switch sets the VOR's or ILS's course rather than DCS's: ours is on and boxed. DCS uses the
-- switch only for the course line of a boxed TCN, WYPT or TGT. Boxing ours takes the box off TCN and WYPT, but TGT
-- stays boxed. If its course line is showing, ours is left out and the switch goes on turning that one.
local function course_is_ours()
    return core and boxed and (vor_on() or ils_boxed()) and not (steering.box_stays() and vor.has_stock_course())
end

local STOCK_COURSE = {
    [CMD.COURSE_MORE] = MDI_commands.MDI_Left_CRS_Positive,
    [CMD.COURSE_LESS] = MDI_commands.MDI_Left_CRS_Negative,
}
-- DCS sends us -1, 0 or +1 for commands numbered like its own. For these high numbers it sent 73.125 and 73.375
-- (flown 2026-12-23): our device number, plus -1 and +1 packed as (value + 2) / 8. So a release is 73.25.
local function unpack_value(value)
    if math.abs(value) <= 1 then return value end
    local v = math.floor((value - math.floor(value)) * 8 - 2 + 0.5)
    return math.abs(v) <= 1 and v or 0
end
local function handle_course_switch(command, sent)
    course_commands = true
    local value = unpack_value(sent)
    if value ~= 0 and course_press and course_press.command == command then return end -- sent again while held
    local ours = value ~= 0 and course_is_ours()
    log(string.format("course switch %s %s (DCS sent %.3f)%s", command == CMD.COURSE_MORE and "right" or "left",
        value == 0 and "let go" or "pressed", sent, ours and ", ours" or ""))
    course_press = value ~= 0 and {command = command, dir = command == CMD.COURSE_MORE and 1 or -1} or nil
    if ours or value == 0 and not course_passed_on[command] then return end
    course_passed_on[command] = value ~= 0 or nil
    local display = GetDevice(devices.MDI_LEFT)
    if display then display:performClickableAction(STOCK_COURSE[command], value) end
end

-- The switch in the cockpit model follows every press, also those DCS doesn't get (mainpanel_patch.lua).
local course_lever = get_param_handle("CF188_COURSE_SWITCH")
local lever = 0
local function move_course_lever(dt)
    local to, step = course_press and course_press.dir or 0, 10 * dt
    lever = math.max(lever - step, math.min(lever + step, to))
    course_lever:set(lever)
end

function SetCommand(command, value)
    if STOCK_COURSE[command] then
        handle_course_switch(command, value)
        return
    end
    if UFC_BUTTONS[command] then
        handle_ufc(command, value)
        return
    end
    if value == 0 then return end -- act on press only
    if command == CMD.POWER_TOGGLE then
        set_power(not powered)
    end
end

-------------------------------------------------------------------------------
-- Course and heading switches held: typing on the UFC, as in the stock Hornet
-------------------------------------------------------------------------------
-- The stock course needs TCN or WYPT boxed. Without it a VOR course, or an ILS one as on the real jet, is typed on our own CSEL
-- page; otherwise our page steps aside so the stock entry can be seen and typed into.
local HOLD_FOR_UFC = 1.0 -- s
local SET_SWITCHES = {
    {name = "CRS", read = course_switch, held = 0},
    {name = "HDG", read = function() return get_cockpit_draw_argument_value(312) or 0 end, held = 0},
}
local function watch_set_switches(dt)
    move_course_lever(dt)
    if type(get_cockpit_draw_argument_value) ~= "function" then return end
    for _, s in ipairs(SET_SWITCHES) do
        local before = s.held
        s.held = math.abs(s.read()) > 0.5 and before + dt or 0
        if before < HOLD_FOR_UFC and s.held >= HOLD_FOR_UFC then
            local ours = s.name == "CRS" and course_is_ours() and not next(course_passed_on)
            log(string.format("%s switch held: %s; stock UFC option 1 [%s]", s.name,
                ours and core.mode() .. " course entry" or "left to the stock UFC", icls.option1()))
            if ours then core.ufc_open_course() else core.ufc_close() end
        end
    end
end

-------------------------------------------------------------------------------
-- Lifecycle
-------------------------------------------------------------------------------
function post_initialize()
    if core then
        core.clear_stations()
        core.set_power(powered)
    end
    load_stations()
    publish(nil, 0, powered, boxed)
    publish_ufc()
end

local sari = dofile(LockOn_Options.script_path .. "CF188/ILS/sari.lua").new(get_cockpit_draw_argument_value, log)

local sample_timer = 0
local last_y

-- Back course flown in towards the runway: left and right are those of the front course, so the
-- needle would read reversed. The user wants it corrected, with BC on the HUD (the Navy's T-45A
-- leaves it reversed). Flying out on that side the needle is right as it is.
local back_inbound = false
local function correct_back_course(out)
    local _, speed, track = vor.motion()
    local was = back_inbound
    back_inbound = false
    if out and out.loc_valid and out.back_course and speed > 5 then
        local off = math.abs((track - out.course_deg) % 360 - 180) -- 0 = straight in on the back course
        back_inbound = off < (was and 100 or 80) -- so that it can't flicker when flying across
    end
    if out then
        out.back_inbound = back_inbound
        if back_inbound then out.loc, out.loc_deg = -out.loc, -out.loc_deg end
    end
    if back_inbound ~= was then log(back_inbound and "back course inbound: needle corrected" or "back course left") end
end

local function update_ils_steering(out, y)
    local track, speed = vor.motion()
    local path = last_y and speed > 5 and math.deg(math.atan((y - last_y) / UPDATE_DT / speed)) or 0
    last_y = y
    local course, on = core.ils_steering()
    ils_steering.update(UPDATE_DT, on and ils_boxed(), out, course, track, path, speed)
end

function update()
    if not core then
        sari.update(nil, false)
        return
    end
    local x, y, z = sensor_data.getSelfCoordinates()
    local out = core.update(UPDATE_DT, x, y, z)
    correct_back_course(out)
    sari.update(out, powered and core.mode() == "ILS") -- no box needed, unlike the HUD (the user's choice)
    last_out = out
    icls.update(UPDATE_DT)
    watch_stock_pages()
    watch_hsi_button() -- before sampling, so a press is judged on what was on screen before it
    sample_timer = sample_timer + UPDATE_DT
    watch_closely = watch_closely - UPDATE_DT
    if sample_timer >= 0.2 then
        sample_timer = 0
        sample_displays()
        watch_carrier_ils()
        watch_stock_timeout(0.2)
        log_stock_error()
    elseif watch_closely > 0 or steering.busy() or icls.busy() or release then
        sample_displays()
    end
    update_acl_release(UPDATE_DT)
    if powered then steering.update(UPDATE_DT, button_held) end
    publish(out, tuned_hz, powered, boxed)
    publish_hud_data(out, ils_boxed(), vor.stock_hud_data())
    local vor_out = core.update_vor(x, y, z)
    vor.update(UPDATE_DT, x, z, vor_out, vor_on(), boxed, ils_boxed()
        and {out = out, received = ils_received(out)} or nil,
        powered and core.mode() == "ILS" and ils_received(out) and out or nil, not course_is_ours())
    -- One ILS course for the HSI and the steering circle, wherever it is set.
    local turned = vor.turned_ils_course()
    if turned then core.set_ils_course(turned) end
    update_ils_steering(out, y)
    watch_set_switches(UPDATE_DT)
    if waypoint then waypoint.update(UPDATE_DT) end
    if capabilities then capabilities.update(UPDATE_DT) end
    if core.ufc_tick(UPDATE_DT) then
        log("UFC page timed out")
        icls.clear() -- a stock page we worked behind ours may still be open
    end
    publish_ufc()
end

need_to_be_closed = false -- keep this Lua state alive: update() runs every frame
