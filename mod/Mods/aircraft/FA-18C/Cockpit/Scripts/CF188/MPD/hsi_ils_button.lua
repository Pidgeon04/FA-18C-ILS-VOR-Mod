-- CF-188: draws the ILS and VOR buttons on the HSI main menu, in the style of the stock ones.
-- ILS is at button 4, where the stock carrier ILS button is: that one only shows while the
-- carrier ILS is on, and the two are never on together. VOR takes the place of TCN at button 5
-- (hsi_stock.lua moves TCN away), as only one of the two can steer.
--   CF188_ILS_POWER       1 = on, ILS selected
--   CF188_ILS_BOXED       1 = selected for steering (box shown)
--   CF188_HSI_VOR_BUTTON  1 = VOR on, and TACAN not switched on after it
--   CF188_VOR_BOXED       1 = selected for steering (box shown)
-- ils_device.lua looks for the element names CF188_HSI_ILS_On and CF188_HSI_VOR_On to know the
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
        {4, "ILS", "CF188_ILS_POWER", "CF188_ILS_BOXED"},
        {5, "VOR", "CF188_HSI_VOR_BUTTON", "CF188_VOR_BOXED"},
    }) do
        local number, label, shown, is_boxed = unpack(b)
        local on = "CF188_HSI_" .. label .. "_On" .. suffix
        param_root(on, menu, shown)
        add_PB_label(number, {label, on})
        local boxed = "CF188_HSI_" .. label .. "_Boxed" .. suffix
        param_root(boxed, on, is_boxed)
        -- same size and offset as addTextFromArgTable's box for a 3-letter vertical label
        local pos = PB_positions[number]
        addStrokeBox("CF188_HSI_" .. label .. "_box" .. suffix, 26, 3 * 32, "LeftCenter", {pos[1] - 6, pos[2]}, boxed)
    end
end
