-- CF-188: VOR side of the VOR/ILS receiver: magnetic variation, selected course (VOR and ILS
-- each have their own), and the numbers the HSI and HUD drawings need (MPD/hsi_vor.lua, HUD/cf188_hud_vor.lua).
--
-- dofile'd by ils_device.lua; defines the global CF188_VorNav.

local function wrap180(d) return (d + 180) % 360 - 180 end

local PARAMS = {
    "SHOW", "BRG", "DIST", "LINE", "CRS", "X", "HALF", "TEXT1", "TEXT2", "TEXT3", "CSEL", "CSEL_ON",
    "HUD", "DEV", "REL", "HUD_TEXT", "HUD_TEXT_ON", "STATION", "DCTR_STATION", "DCTR_FRONT",
    "DCTR_BACK", "ILS_STATION", "ILS_DCTR_STATION", "FUEL", "FUEL_ON", "TOP", "BOTTOM", "OFFSET", "OFFSET_ON",
}
local TEXTS = {TEXT1 = true, TEXT2 = true, TEXT3 = true, CSEL = true, HUD_TEXT = true, OFFSET = true}

-- course_switch(): the cockpit's course switch, -1 = less, 0, +1 = more.
function CF188_VorNav(sensor_data, log, course_switch)
    local self = {}
    local P = {}
    for _, n in ipairs(PARAMS) do
        P[n] = get_param_handle("CF188_VOR_" .. n)
        P[n]:set(TEXTS[n] and "" or 0)
    end

    -- A numeric-looking string would become a number and crash the text drawing.
    local function set_text(name, text)
        if tonumber(text) then text = text .. "_" end -- "_" is blank or a dash in the DCS fonts
        P[name]:set(text)
    end

    ---------------------------------------------------------------------------
    -- Magnetic variation: magnetic minus grid heading. Whether getHeading() counts
    -- clockwise differs between accounts of the API, so both are tried and the one that
    -- gives a believable (small) variation is kept, once the heading tells them apart.
    ---------------------------------------------------------------------------
    local sign
    local variation = 0
    local logged = false
    local function update_variation()
        if type(sensor_data.getHeading) ~= "function" or type(sensor_data.getMagneticHeading) ~= "function" then return end
        local raw = math.deg(sensor_data.getHeading())
        local mag = math.deg(sensor_data.getMagneticHeading())
        local cw, ccw = wrap180(mag - raw), wrap180(mag + raw)
        local use = sign or (math.abs(cw) <= math.abs(ccw) and 1 or -1)
        if not sign and math.abs(wrap180(2 * raw)) > 60 then sign = use end
        variation = use == 1 and cw or ccw
        if sign and not logged then
            logged = true
            log(string.format("headings: getHeading %.1f, magnetic %.1f, counts %s, variation %+.1f",
                raw % 360, mag % 360, sign == 1 and "clockwise" or "counter-clockwise", variation))
        end
    end

    ---------------------------------------------------------------------------
    -- Selected course: our own, turned with the cockpit's course switch. While the HSI shows a stock CSEL, DCS draws a course line of its
    -- own and the switch belongs to that one. Ours is left out meanwhile, so there is only ever one:
    -- for the moment it takes to unbox TCN or WYPT, and with TGT, which stays boxed.
    -- Boxing VOR shows no course at first, as with TCN and WYPT. It is remembered, and the first
    -- press of the switch brings it up as it was.
    ---------------------------------------------------------------------------
    local courses = {VOR = 0, ILS = 0}
    local using = "VOR" -- the one the switch turns
    local stock_course
    local held = 0
    local swept = 0 -- degrees turned in this press
    local turned = false -- the switch has changed the course
    local vor_course_shown = false -- since VOR was boxed
    local keep = false -- a typed course stays put until the switch is let go
    local function update_course(dt, ours)
        if stock_course or not ours then
            held = 0 -- the switch turns DCS's, or nothing that shows
            return
        end
        local v = course_switch()
        if math.abs(v) < 0.5 then
            held = 0
            keep = false
            return
        end
        if keep then return end
        if held == 0 then swept = 0 end
        local dir = v > 0 and 1 or -1
        local brings_up = using == "VOR" and not vor_course_shown
        vor_course_shown = vor_course_shown or brings_up
        turned = held == 0 or held > 0.5
        if brings_up then
            turned = false
        elseif held == 0 then
            courses[using] = (math.floor(courses[using] + 0.5) + dir) % 360 -- one press, one degree
        elseif held > 0.5 then
            local step = dt * (held > 2 and 60 or 20)
            courses[using] = (courses[using] + dir * step) % 360
            swept = swept + step
            keep = swept >= 360 -- once round is enough: a release that got lost can't leave it turning
        end
        held = held + dt
    end

    function self.stop_turning() keep = held > 0 end
    function self.set_course(mode, degrees)
        courses[mode] = degrees
        if mode == "VOR" then vor_course_shown = true end
        self.stop_turning()
    end
    -- The ILS course, if the switch has changed it since the last call.
    function self.turned_ils_course()
        local changed = turned and using == "ILS"
        turned = false
        return changed and math.floor(courses.ILS + 0.5) % 360 or nil
    end
    -- True while a boxed TCN or WYPT gives the HSI a stock course.
    function self.has_stock_course() return stock_course ~= nil end
    -- For the log: our VOR course and the one DCS shows.
    function self.courses() return math.floor(courses.VOR + 0.5) % 360, stock_course end

    ---------------------------------------------------------------------------
    -- What the stock pages show: map scale, course, and whether the HUD has data of its own.
    ---------------------------------------------------------------------------
    local scale = 40
    local hud_data_shown = false
    local tacan_shown = false -- its data has the top left corner
    function self.read_displays(hud, displays)
        stock_course, tacan_shown = nil, false
        for _, text in ipairs(displays) do
            scale = tonumber(text:match("SCL/(%d+)")) or scale
            stock_course = tonumber(text:match("CSELData\n%s*(%d+)")) or stock_course
            tacan_shown = tacan_shown or text:find("TACANBearingAndRange\n[^\n]*%d") ~= nil
        end
        hud_data_shown = (hud:match("HUD_RangeAndIdentification\n([^\n]*)") or ""):find("%w") ~= nil
    end

    ---------------------------------------------------------------------------
    -- True while the stock HUD shows a distance and ident of its own.
    function self.stock_hud_data() return hud_data_shown end

    local last_x, last_z
    local track, speed = 0, 0 -- grid track (degrees) and ground speed (m/s)
    local function update_track(dt, x, z)
        if last_x then
            local vx, vz = (x - last_x) / dt, (z - last_z) / dt
            speed = math.sqrt(vx * vx + vz * vz)
            if speed > 5 then track = math.deg(math.atan2(vz, vx)) end
        end
        last_x, last_z = x, z
    end

    -- Ground track (magnetic, degrees), ground speed (m/s), and the track on the map's grid.
    function self.motion() return (track + variation) % 360, speed, track end

    -- Fuel left on reaching the station at the present speed and fuel flow, lb (nil = unknown).
    -- As DCS does it for TACAN and waypoints: the total on the jet's own fuel gauge (IFEI), less the fuel flow times
    -- the time to go. The gauge reads less than the fuel in the tanks: about 16 lb as a rule, 126 lb on a flight with air refuelling.
    -- It shows whole tens, cut off, so what lies between comes from the weight of the fuel.
    local LB_PER_KG = 2.20462
    local fuel_logged
    local unseen = 0 -- fuel in the tanks that the gauge leaves out, lb
    local gauge_read = false
    function self.read_fuel_gauge(text)
        if type(sensor_data.getTotalFuelWeight) ~= "function" then return end
        -- T marks the total. The QTY button puts other tanks in its place: keep the last difference then.
        local gauge = tonumber(text:match("txt_FUEL_UP\n%s*(%d+)%s*T") or text:match("txt_FUEL_DOWN\n%s*(%d+)%s*T"))
        local weight = tonumber(sensor_data.getTotalFuelWeight())
        if not (gauge and weight) then return end
        local most = weight * LB_PER_KG - gauge
        unseen = gauge_read and math.max(most - 10, math.min(most, unseen)) or most - 5
        gauge_read = true
    end
    local function fuel_at_station(seconds)
        if type(sensor_data.getTotalFuelWeight) ~= "function"
            or type(sensor_data.getEngineLeftFuelConsumption) ~= "function"
            or type(sensor_data.getEngineRightFuelConsumption) ~= "function" then return nil end
        local total = tonumber(sensor_data.getTotalFuelWeight())
        local left = tonumber(sensor_data.getEngineLeftFuelConsumption())
        local right = tonumber(sensor_data.getEngineRightFuelConsumption())
        if not (total and left and right) then return nil end
        local pounds = math.max(0, (total - (left + right) * seconds) * LB_PER_KG - unseen)
        if not fuel_logged or math.abs(unseen - fuel_logged) > 50 then
            fuel_logged = unseen
            log(string.format("fuel: %.0f lb on the gauge%s, %.0f lb in the tanks, flow %.0f lb/h, at VOR %.0f lb",
                total * LB_PER_KG - unseen, gauge_read and "" or " (not read)", total * LB_PER_KG,
                (left + right) * 3600 * LB_PER_KG, pounds))
        end
        return pounds
    end

    -- Geometry on its own, for the tests. bearing/course magnetic, distance in map radii.
    -- Returns offset of the course line (+ = right), and angular deviation in degrees.
    function self.geometry(bearing, crs, dist)
        local off = math.sin(math.rad(bearing - crs))
        return off * dist, math.deg(math.asin(math.max(-1, math.min(1, off))))
    end

    -- Course line: bearing magnetic, dist in map radii.
    local function draw_line(bearing, course, dist, visible)
        local offset, deviation = self.geometry(bearing, course, dist)
        local crosses = math.abs(offset) < 1
        P.CRS:set(-math.rad(course))
        P.LINE:set(visible and crosses and 1 or 0)
        P.X:set(crosses and offset or 0)
        P.HALF:set(crosses and math.sqrt(1 - offset * offset) or 0)
        return deviation
    end

    -- Where the station is on the rose. Returns whether its symbol is on the map, and on the
    -- decentred one: much of that rose is off the display, which the stock page masks and a
    -- separate drawing file can't, so what would fall outside is left out.
    local function place_station(bearing, dist, known)
        P.BRG:set(-math.rad(bearing))
        P.DIST:set(math.min(1, dist))
        local from_track = math.rad(wrap180(bearing - (track + variation)))
        local on_map = known and dist <= 1
        return on_map, on_map and dist * math.cos(from_track) > -0.1, from_track
    end

    -- vor: output of core.update_vor; on: VOR powered and shown in TACAN's place; boxed: selected on the HSI
    -- ils: nil unless ILS is boxed: {out = output of core.update, received =}. ILS has the selected course and its line through the localizer in
    -- common with VOR, and a dot at the localizer that the line runs through: its needles follow the localizer, whatever the course.
    -- ils_data: output of core.update while the ILS is on and receives a station, boxed or not
    -- stock_switch: the course switch is DCS's.
    function self.update(dt, x, z, vor, on, boxed, ils, ils_data, stock_switch)
        update_track(dt, x, z)
        update_variation()
        local now = ils and "ILS" or "VOR"
        if now ~= using then using, held, keep = now, 0, false end
        if not (on and boxed) then vor_course_shown = false end
        update_course(dt, (on and boxed or ils) and not stock_switch)

        local course = courses[using]
        local ours = not stock_course and (ils ~= nil or vor_course_shown) -- the course line on display
        local show = on and vor and vor.valid
        P.SHOW:set(show and 1 or 0)
        P.CSEL_ON:set((on and boxed or ils) and ours and 1 or 0)
        set_text("CSEL", string.format("%03d°", math.floor(course + 0.5) % 360))
        P.ILS_STATION:set(0)
        P.ILS_DCTR_STATION:set(0)
        if not show then
            for _, n in ipairs({"STATION", "DCTR_STATION", "DCTR_FRONT", "DCTR_BACK", "FUEL_ON", "OFFSET_ON"}) do P[n]:set(0) end
            P.LINE:set(0)
            P.HUD:set(0)
            P.HUD_TEXT_ON:set(0)
            P.BOTTOM:set(ils_data and 1 or 0)
            if ils_data then
                -- No bearing: an ILS signal doesn't give one. The distance is the one the HUD shows, the DME's.
                set_text("TEXT1", "")
                set_text("TEXT2", string.format("%.1fNM", ils_data.dme_nm))
                set_text("TEXT3", ils_data.ident)
            end
            if ils and ils.received then
                local bearing, dist = (ils.out.bearing_deg + variation) % 360, ils.out.ground_nm / scale
                draw_line(bearing, course, dist, ours)
                local on_map, on_decentred = place_station(bearing, dist, true)
                P.ILS_STATION:set(on_map and 1 or 0)
                P.ILS_DCTR_STATION:set(on_decentred and 1 or 0)
            end
            return
        end

        local bearing = (vor.bearing_deg + variation) % 360
        -- Without DME the distance is unknown: the course line is drawn as if it were at the rose.
        local dist = vor.dme and vor.ground_nm / scale or 1
        local deviation = draw_line(bearing, course, dist, boxed and ours)
        local on_map, on_decentred, from_track = place_station(bearing, dist, vor.dme)
        P.STATION:set(on_map and 1 or 0)
        P.DCTR_STATION:set(on_decentred and 1 or 0)
        P.DCTR_FRONT:set(math.abs(from_track) < math.rad(30) and 1 or 0)
        P.DCTR_BACK:set(math.abs(from_track) > math.rad(150) and 1 or 0)

        -- How far off the course line, as TACAN shows it.
        P.OFFSET_ON:set(boxed and vor.dme and ours and 1 or 0)
        set_text("OFFSET", string.format("%.1fC", math.abs(vor.ground_nm * math.sin(math.rad(bearing - course)))))

        local brg = math.floor(bearing + 0.5) % 360
        local fuel
        P.TOP:set(tacan_shown and 0 or 1)
        P.BOTTOM:set(tacan_shown and 1 or 0)
        if tacan_shown then
            -- Beside TACAN there is only a corner outside the rose.
            set_text("TEXT1", string.format("V%03d°", brg))
            set_text("TEXT2", vor.dme and string.format(vor.slant_nm < 99.95 and "/%.1f" or "/%.0f", vor.slant_nm) or "")
        elseif vor.dme then
            set_text("TEXT1", string.format("%03d°/%5.1f", brg, vor.slant_nm))
            local s = speed > 5 and vor.ground_nm * 1852 / speed or 0
            set_text("TEXT2", s > 0 and s < 6000 and string.format("%d:%02d", math.floor(s / 60), math.floor(s % 60)) or "")
            fuel = boxed and s > 0 and s < 6000 and fuel_at_station(s)
        else
            set_text("TEXT1", string.format("%03d°", brg))
            set_text("TEXT2", "")
        end
        set_text("TEXT3", vor.ident)
        P.FUEL:set(fuel or 0)
        P.FUEL_ON:set(fuel and 1 or 0)

        P.HUD:set(boxed and ours and 1 or 0)
        P.DEV:set(math.max(-1, math.min(1, deviation / 5))) -- full scale: the outer dot of HUD/cf188_hud_vor.lua
        P.REL:set(-math.rad(wrap180(course - (track + variation))))
        set_text("HUD_TEXT", vor.dme and string.format("%5.1f %s", vor.slant_nm, vor.ident) or "      " .. vor.ident)
        P.HUD_TEXT_ON:set(boxed and not hud_data_shown and 1 or 0)
        self.readout = string.format("%s VOR %03d° %s CRS %03d DEV %+.1f", vor.ident, brg,
            vor.dme and string.format("%.1f NM", vor.slant_nm) or "no DME", math.floor(course + 0.5) % 360, deviation)
    end

    return self
end
