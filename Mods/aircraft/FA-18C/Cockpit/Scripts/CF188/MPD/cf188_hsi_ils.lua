-- CF-188: VOR/ILS button and VOR symbols on the HSI page of the left and right DDIs.
dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/Common/indicator/Pages/MPD/MPD_page_defs.lua")
dofile(LockOn_Options.script_path .. "CF188/MPD/hsi_ils_button.lua")
dofile(LockOn_Options.script_path .. "CF188/MPD/hsi_vor.lua")

default_material = stroke_material
cf188_add_hsi_ils_button("")
cf188_vor_mark_material = "INDICATION_COMMON_GREEN" -- as the TACAN symbols on this page
cf188_add_hsi_vor("")
