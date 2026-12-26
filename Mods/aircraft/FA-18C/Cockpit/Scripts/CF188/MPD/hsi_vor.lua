-- CF-188: VOR on the HSI, laid out like the stock TACAN display (HSI_MAIN.lua and
-- HSI_BACKUP_COMMON.lua): bearing marks outside the rose, station symbol, course line with
-- arrow, and bearing/distance, time to go, ident and fuel at the top left. As on the real
-- CF-18, the station is a hexagon and the data is marked V. Driven by ILS/ils_device.lua:
--   CF188_VOR_SHOW   1 = station received (data and bearing marks)
--   CF188_VOR_STATION, _DCTR_STATION          1 = station symbol is on the map
--   CF188_VOR_ILS_STATION, _ILS_DCTR_STATION  1 = the ILS station's dot is on the map
--   CF188_VOR_DCTR_FRONT, _DCTR_BACK          1 = bearing mark is on the decentred display
--   CF188_VOR_BRG    -bearing to the station, radians (DCS turns counter-clockwise)
--   CF188_VOR_DIST   distance on the rose, 0..1 (1 = at the rose or beyond)
--   CF188_VOR_LINE   1 = VOR or ILS boxed and the course line crosses the rose (ILS uses the line,
--                    its dot at the localizer and CSEL only)
--   CF188_VOR_CRS    -selected course, radians
--   CF188_VOR_X      course line's offset from the aircraft, -1..1, + = right of it
--   CF188_VOR_HALF   half the course line's length, 0..1
--   CF188_VOR_TOP    1 = VOR data at the top left, while TACAN has none there
--   CF188_VOR_BOTTOM 1 = VOR data at the bottom left, beside TACAN's; or ILS data, which is always there
--   CF188_VOR_TEXT1..3, CF188_VOR_CSEL   texts (CF188_VOR_CSEL_ON shows the last one)
--   CF188_VOR_FUEL   fuel at the station, lb (number); CF188_VOR_FUEL_ON shows it
--   CF188_VOR_OFFSET distance off the course line ("5.6C"); CF188_VOR_OFFSET_ON shows it
-- TACAN's data and symbols stay on the page. To tell the two apart, a hexagon marks the VOR's
-- bearing as well as its station, with a small circle on the opposite side.
--
-- Everything on the rose hangs under stock rose controllers, which turn it with the rose in
-- T UP, N UP and DCTR. Each step (turn, move) has its own placeholder, so the order is fixed.

local IN_RANGE = "parameter_in_range"

local function node(name, parent, param, controller, pos)
    local e = CreateElement "ceSimple"
    e.name = name
    e.init_pos = {pos and pos[1] or 0, pos and pos[2] or 0, 0}
    e.collimated = collimated or false
    if parent then e.parent_element = parent end
    e.element_params = {param}
    e.controllers = {controller}
    Add(e)
    return name
end

local function shown(name, parent, param)
    return node(name, parent, param, {IN_RANGE, 0, 0.9, 1.1})
end

-- Text parameters always hold text that DCS can't take for a number (see text_formats.lua).
local function text(name, param, align, pos, parent, format)
    local t = CreateElement "ceStringSLine"
    setSymbolCommonProperties(t, name, pos, parent, nil, stroke_font)
    t.alignment = align
    t.stringdefs = type(STROKE_FNT_DFLT_120) == "table" and STROKE_FNT_DFLT_120 or stringdefs[STROKE_FNT_DFLT_120]
    t.formats = {format or "%s"}
    t.element_params = {param}
    t.controllers = {{"text_using_parameter", 0, 0}}
    Add(t)
end

-- frame: placeholder that turns with the rose; radius: rose radius in display units;
-- mark_radius: where the bearing marks sit; shows: parameters that show the parts
local function add_rose_symbols(id, frame, radius, mark_radius, shows)
    local gain = radius * GetScale() -- move_* gains are metres

    local line_material = default_material
    default_material = cf188_vor_mark_material or default_material

    -- from corner i to the next one (angles clockwise from up, line rotation counter-clockwise)
    local function hexagon(name, side, y, parent)
        for i = 0, 5 do
            local a = math.rad(i * 60)
            addStrokeLine(name .. i, side, {side * math.sin(a), y + side * math.cos(a)}, -(i * 60 + 120), parent)
        end
    end

    -- Bearing marks: towards the station, and opposite.
    local marks = shown(id .. "Marks", frame, "CF188_VOR_SHOW")
    marks = node(id .. "Marks_Turn", marks, "CF188_VOR_BRG", {"rotate_using_parameter", 0, 1})
    hexagon(id .. "Mark_Front", 12, mark_radius, shown(id .. "Mark_Front_On", marks, shows.front))
    addStrokeCircle(id .. "Mark_Back", 6, {0, -mark_radius}, shown(id .. "Mark_Back_On", marks, shows.back))

    -- Station: a hexagon with a dot.
    local station = shown(id .. "Station", frame, shows.station)
    station = node(id .. "Station_Turn", station, "CF188_VOR_BRG", {"rotate_using_parameter", 0, 1})
    station = node(id .. "Station_Move", station, "CF188_VOR_DIST", {"move_up_down_using_parameter", 0, gain})
    hexagon(id .. "Station_Side", 14, 0, station)
    addStrokeCircle(id .. "Station_Dot", 2, {0, 0}, station)

    -- ILS station: a dot. DCS strokes can't be filled, so it
    -- is three circles close enough together to look solid.
    local ils = shown(id .. "ILS_Station", frame, shows.ils_station)
    ils = node(id .. "ILS_Station_Turn", ils, "CF188_VOR_BRG", {"rotate_using_parameter", 0, 1})
    ils = node(id .. "ILS_Station_Move", ils, "CF188_VOR_DIST", {"move_up_down_using_parameter", 0, gain})
    for ring = 1, 3 do addStrokeCircle(id .. "ILS_Station_Dot" .. ring, 1.5 * ring, {0, 0}, ils) end
    default_material = line_material

    -- Course line. DCS scripts can't change a line's length, so each half is a fixed line
    -- hung from its end point, picked from a few lengths so that it reaches past the middle
    -- but not beyond the other end.
    local line = shown(id .. "Course", frame, "CF188_VOR_LINE")
    line = node(id .. "Course_Turn", line, "CF188_VOR_CRS", {"rotate_using_parameter", 0, 1})
    line = node(id .. "Course_Offset", line, "CF188_VOR_X", {"move_left_right_using_parameter", 0, gain})
    local head = node(id .. "Course_Head", line, "CF188_VOR_HALF", {"move_up_down_using_parameter", 0, gain})
    local tail = node(id .. "Course_Tail", line, "CF188_VOR_HALF", {"move_up_down_using_parameter", 0, -gain})
    local longest = 1
    for i = 1, 4 do
        local shortest = i < 4 and longest / 2 or 0
        for _, half in ipairs({{"Head", head, 180}, {"Tail", tail, 0}}) do
            local piece = node(id .. "Course_" .. half[1] .. i, half[2], "CF188_VOR_HALF", {IN_RANGE, 0, shortest, longest})
            addStrokeLine(id .. "Course_" .. half[1] .. "_Line" .. i, radius * longest, {0, 0}, half[3], piece)
        end
        longest = shortest
    end
    addStrokeLine(id .. "Course_Arrow_Left", 20, {0, 0}, 150, head)
    addStrokeLine(id .. "Course_Arrow_Right", 20, {0, 0}, 210, head)
end

-- suffix keeps names apart when everything is drawn twice (AMPCD outline + colour)
function cf188_add_hsi_vor(suffix)
    local id = "CF188_VOR" .. suffix .. "_"

    -- Same controllers, centres and radii as the TACAN symbols in HSI_MAIN.lua.
    addPlaceholder(id .. "TN_UP_Root", {0, 0}, nil, {{"MPD_HSI_CourseRoseMode_Root", 0}})
    addPlaceholder(id .. "TN_UP", {0, 0}, id .. "TN_UP_Root", {{"MPD_HSI_CourseRoseMode_Track_North_UP", 0}})
    add_rose_symbols(id .. "TN_UP_", id .. "TN_UP", 362, 440,
        {front = "CF188_VOR_SHOW", back = "CF188_VOR_SHOW", station = "CF188_VOR_STATION",
         ils_station = "CF188_VOR_ILS_STATION"})
    addPlaceholder(id .. "DCTR_Root", {0, 0}, nil, {{"MPD_HSI_CourseRoseMode_Root", 2}})
    addPlaceholder(id .. "DCTR", {0, -400}, id .. "DCTR_Root", {{"MPD_HSI_CourseRoseMode_Rotate"}})
    add_rose_symbols(id .. "DCTR_", id .. "DCTR", 543, 800,
        {front = "CF188_VOR_DCTR_FRONT", back = "CF188_VOR_DCTR_BACK", station = "CF188_VOR_DCTR_STATION",
         ils_station = "CF188_VOR_ILS_DCTR_STATION"})

    local data = shown(id .. "Data", nil, "CF188_VOR_SHOW")
    -- rows 38 units apart, as hsi_stock.lua spaces the TACAN data
    local top = shown(id .. "Top", data, "CF188_VOR_TOP")
    text(id .. "Text1", "CF188_VOR_TEXT1", "LeftCenter", {-450, 400}, top)
    text(id .. "Text2", "CF188_VOR_TEXT2", "LeftCenter", {-420, 362}, top)
    text(id .. "Text3", "CF188_VOR_TEXT3", "LeftCenter", {-420, 324}, top)
    addStrokeText(id .. "V", "V", STROKE_FNT_DFLT_120, "LeftCenter", {-450, 324}, top)
    text(id .. "Fuel", "CF188_VOR_FUEL", "LeftCenter", {-450, 286}, shown(id .. "Fuel_On", top, "CF188_VOR_FUEL_ON"), "%.0f")
    -- Below TACAN's rows the rose is in the way. This corner is free down to the clock at -371.
    -- Not under Data: ILS has its data here without the bearing marks.
    local bottom = shown(id .. "Bottom", nil, "CF188_VOR_BOTTOM")
    for row = 1, 3 do
        text(id .. "Bottom_Text" .. row, "CF188_VOR_TEXT" .. row, "LeftCenter", {-458, -219 - 38 * row}, bottom)
    end

    local csel = shown(id .. "CSEL", nil, "CF188_VOR_CSEL_ON")
    text(id .. "CSEL_Text", "CF188_VOR_CSEL", "RightTop", {480, -453}, csel)
    text(id .. "Offset", "CF188_VOR_OFFSET", "RightCenter", {467, -405}, shown(id .. "Offset_On", nil, "CF188_VOR_OFFSET_ON"))
    -- The outlines of these two cover part of the stock label between them: draw it again on top.
    if cf188_redraw_csel_label then
        addStrokeText(id .. "CSEL_Label", "CSEL", STROKE_FNT_DFLT_120, "RightTop", {480, -423}, csel)
    end
end
