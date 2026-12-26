-- CF-188: land ILS bars on the ADI page, same size and place as the stock carrier ILS bars
-- (ADI_Director_Indicator_* in ADI_SPIN/ADI.lua). Parameters as in HUD/cf188_hud_ils.lua.
dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/Common/indicator/Pages/MPD/MPD_page_defs.lua")

default_material = stroke_material

local CENTER_Y = 100         -- CircleYOffset in ADI.lua
local TRAVEL = 310 * 0.8     -- DirBarsR in ADI.lua: half length and full-scale travel
local GAIN = -TRAVEL * GetScale() -- move_* gains are metres

local function bar_root(name, pos, valid_param, value_param, move_controller)
    local root = CreateElement "ceSimple"
    root.name = name
    root.init_pos = {pos[1], pos[2], 0}
    root.collimated = collimated or false
    root.element_params = {"CF188_ILS_HUD", valid_param, value_param}
    root.controllers = {
        {"parameter_in_range", 0, 0.9, 1.1},
        {"parameter_in_range", 1, 0.9, 1.1},
        {move_controller, 2, GAIN},
    }
    Add(root)
end

local yellow = {{"MPD_RDR_EADI_SetYellowColor"}} -- as the stock bars

bar_root("CF188_ADI_ILS_Vert_Root", {0, CENTER_Y - TRAVEL}, "CF188_ILS_LOC_VALID", "CF188_ILS_LOC", "move_left_right_using_parameter")
addStrokeLine("CF188_ADI_ILS_Vert", TRAVEL * 2, {0, 0}, 0, "CF188_ADI_ILS_Vert_Root", yellow)

bar_root("CF188_ADI_ILS_Hor_Root", {-TRAVEL, CENTER_Y}, "CF188_ILS_GS_VALID", "CF188_ILS_GS", "move_up_down_using_parameter")
addStrokeLine("CF188_ADI_ILS_Hor", TRAVEL * 2, {0, 0}, -90, "CF188_ADI_ILS_Hor_Root", yellow)
