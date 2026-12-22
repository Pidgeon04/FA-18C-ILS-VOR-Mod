-- CF-188: VOR steering on the HUD. Same look as the stock TACAN steering (SteeringSymbol in
-- HUD_common.lua): an arrow beside the velocity vector showing where the course line is and
-- which way it runs, two dots at 4 and 8 degrees, and distance + ident at the lower right.
-- Driven by ILS/ils_device.lua:
--   CF188_VOR_HUD       1 = VOR boxed on the HSI and received
--   CF188_VOR_DEV       course deviation / 8 degrees, -1..1, + = course line is to the right
--   CF188_VOR_REL       -(course - ground track), radians
--   CF188_VOR_HUD_TEXT  "12.3 LAS",  CF188_VOR_HUD_TEXT_ON  1 = stock steering data isn't there
dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/HUD_AVQ32/indicator/HUD_page_defs.lua")

stroke_thickness = 0.8
stroke_fuzziness = 0.4

local DI_PER_DEG = 19     -- DIInOneDegForSteering in HUD_common.lua
local FULL_SCALE_DEG = 8
local DOTS_FROM_DEG = 1.25 -- no dots when closer to the course than this

local function node(name, parent, params, controllers)
    local e = CreateElement "ceSimple"
    e.name = name
    e.init_pos = {0, 0, 0}
    e.collimated = collimated or false
    if parent then e.parent_element = parent end
    e.element_params = params
    e.controllers = controllers
    Add(e)
    return name
end

addPlaceholder("CF188_VOR_VelVec", {0, 0}, nil, {{"HUD_VelVecPos", 0}})
local root = node("CF188_VOR_Steering", "CF188_VOR_VelVec", {"CF188_VOR_HUD"}, {{"parameter_in_range", 0, 0.9, 1.1}})

local arrow = node("CF188_VOR_Arrow_Move", root, {"CF188_VOR_DEV"},
    {{"move_left_right_using_parameter", 0, FULL_SCALE_DEG * DI_PER_DEG * GetScale()}})
arrow = node("CF188_VOR_Arrow_Turn", arrow, {"CF188_VOR_REL"}, {{"rotate_using_parameter", 0, 1}})
addStrokeSymbol("CF188_VOR_Arrow", {"stroke_symbols_MDI_AMPCD", "124-arrow-up"}, "FromSet", nil, arrow)

local from = DOTS_FROM_DEG / FULL_SCALE_DEG
for _, s in ipairs({{"Right", 1, from, 1.1}, {"Left", -1, -1.1, -from}}) do
    local dots = node("CF188_VOR_Dots_" .. s[1], root, {"CF188_VOR_DEV"}, {{"parameter_in_range", 0, s[3], s[4]}})
    for _, deg in ipairs({4, 8}) do
        addStrokeCircle("CF188_VOR_Dot_" .. s[1] .. deg, 5, {s[2] * deg * DI_PER_DEG, 0}, dots, nil, nil, math.pi * 2 / 4)
    end
end

-- Distance and ident, where the stock HUD_RangeAndIdentification goes.
local t = CreateElement "ceStringSLine"
setSymbolCommonProperties(t, "CF188_VOR_RangeAndIdent", {220, -180}, nil, nil, stroke_font)
t.alignment = "LeftCenter"
t.stringdefs = stringdefs_HUD_norm_120
t.formats = {"%s"}
t.element_params = {"CF188_VOR_HUD_TEXT_ON", "CF188_VOR_HUD_TEXT"}
t.controllers = {{"parameter_in_range", 0, 0.9, 1.1}, {"text_using_parameter", 1, 0}}
Add(t)
