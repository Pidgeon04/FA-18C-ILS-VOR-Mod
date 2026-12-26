-- CF-188: VOR/ILS button and VOR symbols on the AMPCD's HSI page. Drawn twice like everything in
-- HSI_MAIN_DMC.lua, so it stays readable over the moving map: black outline, then colour.
dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/Common/indicator/MDG_materials.lua")
dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/Common/indicator/MDG_strokesDefs.lua")
dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/Common/indicator/Pages/MPD/MPD_page_defs.lua")
dofile(LockOn_Options.script_path .. "CF188/MPD/hsi_ils_button.lua")
dofile(LockOn_Options.script_path .. "CF188/MPD/hsi_vor.lua")

override_materials = true

override_material  = "MPD_DMC_OUTLINE"
stroke_font        = "font_MPD_DMC_outline"
override_thickness = DMC_outline_thickness
override_fuzziness = DMC_outline_fuzziness
default_material   = "MPD_DMC_OUTLINE"
cf188_add_hsi_ils_button("_outline")
cf188_add_hsi_vor("_outline")

override_material  = stroke_material
stroke_font        = "font_MPD_DMC_main"
override_thickness = DMC_stroke_thickness
override_fuzziness = DMC_stroke_fuzziness
default_material   = stroke_material
cf188_add_hsi_ils_button("")
cf188_redraw_csel_label = true
cf188_add_hsi_vor("")
