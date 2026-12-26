-- CF-188: adds our drawing files to the stock HUD and display pages.
--
-- dofile'd by a hook at the end of
-- Multipurpose_Display_Group/Common/indicator/Common_init.lua (see docs/INSTALL.md).
-- That file runs once per display (HUD, both DDIs, AMPCD); pages a display doesn't
-- have are skipped. New drawing files only need a line here, not a new hook.

local next_id = 0
for k in pairs(page_subsets) do
    if type(k) == "number" and k > next_id then next_id = k end
end

local function add_subset(file, ...)
    next_id = next_id + 1
    page_subsets[next_id] = LockOn_Options.script_path .. "CF188/" .. file
    for i = 1, select("#", ...) do
        local page = select(i, ...)
        if page and pages[page] then table.insert(pages[page], next_id) end
    end
end

add_subset("HUD/cf188_hud_ils.lua", PAGE_HUD_NAV, PAGE_HUD_AA, PAGE_HUD_AG)
add_subset("HUD/cf188_hud_vor.lua", PAGE_HUD_NAV, PAGE_HUD_AA, PAGE_HUD_AG)
if not isHUD then
    -- The HSI files run through ours, see MPD/hsi_stock.lua.
    for id, path in pairs(page_subsets) do
        local name = type(path) == "string" and path:match("/HSI/(HSI_[%u_]+%.lua)$")
        if name == "HSI_MAIN.lua" or name == "HSI_MAIN_DMC.lua"
            or name == "HSI_BACKUP_COMMON.lua" or name == "HSI_BACKUP_COMMON_DMC.lua" then
            page_subsets[id] = LockOn_Options.script_path .. "CF188/MPD/stock/" .. name
        end
    end
    add_subset("MPD/cf188_hsi_ils.lua", PAGE_HSI_MAIN)
    add_subset("MPD/cf188_hsi_ils_ampcd.lua", PAGE_HSI_MAIN_AMPCD)
    add_subset("MPD/cf188_adi_ils.lua", PAGE_ADI)
end
