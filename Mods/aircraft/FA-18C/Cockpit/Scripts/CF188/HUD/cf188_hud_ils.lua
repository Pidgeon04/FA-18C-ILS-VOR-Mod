-- CF-188: land ILS needles on the HUD.
--
-- Added to the HUD NAV/AA/AG pages by CF188/common_init_patch.lua.
-- Two lines centred on the velocity vector, as the stock ICLS needles in HUD_common.lua. Ours are driven by CF188/ILS/ils_device.lua:
--   CF188_ILS_HUD        1 = needles wanted (land ILS on and boxed on the HSI)
--   CF188_ILS_LOC_VALID  1 = localizer usable,  CF188_ILS_LOC  -1..+1, + = right of course
--                        (on the back course: right of the way in, see ils_device.lua)
--   CF188_ILS_GS_VALID   1 = glideslope usable, CF188_ILS_GS   -1..+1, + = above glide path
--   CF188_ILS_HUD_TEXT  " 2.1 ILU", CF188_ILS_MARKER  "OM"/"MM"/"BC", each shown by its _ON parameter
-- Fly to the needles: right of course puts the vertical needle left of the velocity
-- vector, above the glide path puts the horizontal needle below it.

dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/HUD_AVQ32/indicator/HUD_page_defs.lua")

stroke_thickness = 0.8
stroke_fuzziness = 0.4

local LINE_LEN = 202       -- same as the stock ILS_Vert/ILS_Hor
local FULL_SCALE_DI = 51   -- needle offset at full deflection (HUD display units), as passed to the stock ILS_*_Root
-- Two dots beside the velocity vector are the scale of the vertical needle: 1.25 and 2.5 degrees off the localizer,
-- half and full deflection. They stand still and the needle moves across them. Their
-- places are those of DCS's TACAN dots (76 = 4 * DIInOneDegForSteering in HUD_common.lua), clear of the velocity
-- vector's wings, so the needle swings further than the stock ICLS needle.
--   CF188_ILS_DOTS  1 = dots on the right, -1 = on the left, 0 = none
-- The needle comes from the aircraft's angle at the localizer antenna, off the runway's course (loc_angle in
-- src/core/ils_receiver.cpp, over loc_full_scale_deg). Needle and dots share one scale, so the dots are true angles.
local DOTS_DEG = {1.25, 2.5}
local LOC_FULL_SCALE_DEG = 2.5 -- loc_full_scale_deg in src/core/ils_receiver.h
local LOC_DI_PER_DEG = 152 / LOC_FULL_SCALE_DEG
-- init_pos and vertices are scaled by DCS, but the move_*_using_parameter gains are not:
-- they are in metres, so convert with GetScale() (as the stock files do for font sizes).

-- Our own velocity-vector anchor. The stock VelVec_origin can't be used: DCS only finds
-- parents within the same page subset, and it lives in HUD_common.lua's.
addPlaceholder("CF188_VelVec_origin", {0, 0}, nil, {{"HUD_VelVecPos", 0}})

-- Built by hand rather than with addPlaceholder so every field (element_params
-- included) is set once, before Add. Element fields can't be read back.
local function needle_root(name, valid_param, value_param, move_controller, full_scale_di)
    local root = CreateElement "ceSimple"
    root.name = name
    root.init_pos = {0, 0, 0}
    root.collimated = collimated or false
    root.parent_element = "CF188_VelVec_origin"
    root.element_params = {"CF188_ILS_HUD", valid_param, value_param}
    root.controllers = {
        {"parameter_in_range", 0, 0.9, 1.1},          -- CF188_ILS_HUD
        {"parameter_in_range", 1, 0.9, 1.1},          -- valid flag
        {move_controller, 2, -full_scale_di * GetScale()}, -- deflection, sign: fly to the needle
    }
    Add(root)
end

needle_root("CF188_ILS_Vert_Root", "CF188_ILS_LOC_VALID", "CF188_ILS_LOC", "move_left_right_using_parameter",
    LOC_FULL_SCALE_DEG * LOC_DI_PER_DEG)
addStrokeLine("CF188_ILS_Vert", LINE_LEN, {0, LINE_LEN / 2}, 180, "CF188_ILS_Vert_Root")

needle_root("CF188_ILS_Hor_Root", "CF188_ILS_GS_VALID", "CF188_ILS_GS", "move_up_down_using_parameter", FULL_SCALE_DI)
addStrokeLine("CF188_ILS_Hor", LINE_LEN, {-LINE_LEN / 2, 0}, -90, "CF188_ILS_Hor_Root")

-- Command steering (ILS/ils_steering.lua), drawn as in ED's F-16 (addIlsCmdStrg in its
-- HUD_common.lua): the same symbol sizes, and the same reach compared with the needles.
--   CF188_ILS_CMD_SHOW   1 = shown
--   CF188_ILS_CMD_X/_Y   -1..+1, + = turn right / climb: the circle's place beside the velocity vector
--   CF188_ILS_CMD_TICK   1 = up and down steering on,  CF188_ILS_CMD_CROSS  1 = glideslope lost
--   CF188_ILS_CMD_CARET  typed course minus ground track, degrees
local CMD_REACH = FULL_SCALE_DI * 13 / 25
local DI_PER_HEADING_DEG = 16.8 -- DI_PerOneDegree in HUD_common.lua

local function node(name, parent, params, controllers)
    local e = CreateElement "ceSimple"
    e.name = name
    e.init_pos = {0, 0, 0}
    e.collimated = collimated or false
    e.parent_element = parent
    e.element_params = params
    e.controllers = controllers
    Add(e)
    return name
end
local SHOWN = {"parameter_in_range", 0, 0.9, 1.1}

for _, side in ipairs({1, -1}) do
    local name = "CF188_ILS_Dots_" .. (side == 1 and "Right" or "Left")
    node(name, "CF188_VelVec_origin", {"CF188_ILS_HUD", "CF188_ILS_DOTS"},
        {SHOWN, {"parameter_in_range", 1, side - 0.1, side + 0.1}})
    for i, deg in ipairs(DOTS_DEG) do
        addStrokeCircle(name .. i, 5, {side * deg * LOC_DI_PER_DEG, 0}, name, nil, nil, math.pi * 2 / 4)
    end
end

local circle = node("CF188_ILS_Cmd", "CF188_VelVec_origin",
    {"CF188_ILS_CMD_SHOW", "CF188_ILS_CMD_X", "CF188_ILS_CMD_Y"},
    {SHOWN, {"move_left_right_using_parameter", 1, CMD_REACH * GetScale()},
        {"move_up_down_using_parameter", 2, CMD_REACH * GetScale()}})
local radius, tick = MilToDI(2.5), MilToDI(5)
addStrokeCircle("CF188_ILS_Cmd_Circle", radius, {0, 0}, circle, nil, nil, math.pi * 2 / 4)
addStrokeLine("CF188_ILS_Cmd_Tick", tick, {0, radius}, 0, node("CF188_ILS_Cmd_Tick_Root", circle, {"CF188_ILS_CMD_TICK"}, {SHOWN}))
add_X_Over("CF188_ILS_Cmd_X", tick, tick, {0, radius + tick}, node("CF188_ILS_Cmd_Lost", circle, {"CF188_ILS_CMD_CROSS"}, {SHOWN}))

-- Below the stock heading index, which is 24 high. The two heights are hdgScaleY_NAV and
-- hdgScaleY_WEAP of HUD_common.lua.
local weapons_y = DegToDI(7) + 4
addPlaceholder("CF188_HeadingScale", {0, 0}, nil, {{"HUD_HeadingScaleOrigin", weapons_y - DegToDI(1.25), weapons_y}})
local caret = node("CF188_ILS_Caret_Root", "CF188_HeadingScale", {"CF188_ILS_CMD_SHOW", "CF188_ILS_CMD_CARET"},
    {SHOWN, {"move_left_right_using_parameter", 1, DI_PER_HEADING_DEG * GetScale()}})
addCaretByWidthHeight("CF188_ILS_Caret", 20, 16, {0, -28}, 180, caret)

-- Distance and ident where the stock HUD_RangeAndIdentification goes, and the marker cue below
-- it ("2.1 STL", "MM").
local function text(name, pos, on_param, text_param)
    local t = CreateElement "ceStringSLine"
    setSymbolCommonProperties(t, name, pos, nil, nil, stroke_font)
    t.alignment = "LeftCenter"
    t.stringdefs = stringdefs_HUD_norm_120
    t.formats = {"%s"}
    t.element_params = {on_param, text_param}
    t.controllers = {{"parameter_in_range", 0, 0.9, 1.1}, {"text_using_parameter", 1, 0}}
    Add(t)
end
text("CF188_ILS_RangeAndIdent", {220, -180}, "CF188_ILS_HUD_TEXT_ON", "CF188_ILS_HUD_TEXT")
text("CF188_ILS_Marker", {220, -215}, "CF188_ILS_MARKER_ON", "CF188_ILS_MARKER")
