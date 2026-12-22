-- CF-188: draws the ILS and VOR buttons on the HSI main menu, in the style of the stock ones.
-- As on the real CF-18, TCN, VOR and ILS are on the page together. Both of ours show while the
-- VOR/ILS receiver is on, whichever of the two it is set to. ILS is at button 4, where the stock
-- carrier ILS button is: that one only shows while the carrier ILS is on, and the two are never
-- on together. VOR is at button 1, which the stock main menu leaves empty.
--   CF188_NAV_POWER       1 = receiver on
--   CF188_ILS_BOXED, CF188_VOR_BOXED  1 = selected for steering (box shown)
-- ils_device.lua looks for the element name CF188_HSI_ILS_On to know the
-- buttons are on screen, and stock_steering.lua for CF188_HSI_ILS_Menu.

local function param_root(name, parent, param)
    local root = CreateElement "ceSimple"
    root.name = name
    root.init_pos = {0, 0, 0}
    root.collimated = collimated or false
    root.parent_element = parent
    root.element_params = {param}
    root.controllers = {{"parameter_in_range", 0, 0.9, 1.1}}
    Add(root)
end

-- suffix keeps the names apart when the buttons are drawn twice (AMPCD outline + colour)
function cf188_add_hsi_ils_button(suffix)
    local menu = "CF188_HSI_ILS_Menu" .. suffix
    -- 0 = HSI main menu: hides the buttons in the MODE, VEC, ... sub-menus like stock
    addPlaceholder(menu, {0, 0}, nil, {{"MPD_HSI_PB_Label_Main_PB_1_5", 0}})

    for _, b in ipairs({
        {4, "ILS", "CF188_ILS_BOXED"},
        {1, "VOR", "CF188_VOR_BOXED"},
    }) do
        local number, label, is_boxed = unpack(b)
        local on = "CF188_HSI_" .. label .. "_On" .. suffix
        param_root(on, menu, "CF188_NAV_POWER")
        add_PB_label(number, {label, on})
        local boxed = "CF188_HSI_" .. label .. "_Boxed" .. suffix
        param_root(boxed, on, is_boxed)
        -- same size and offset as addTextFromArgTable's box for a 3-letter vertical label
        local pos = PB_positions[number]
        addStrokeBox("CF188_HSI_" .. label .. "_box" .. suffix, 26, 3 * 32, "LeftCenter", {pos[1] - 6, pos[2]}, boxed)
    end
end
