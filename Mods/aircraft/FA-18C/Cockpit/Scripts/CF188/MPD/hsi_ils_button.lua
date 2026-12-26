-- CF-188: draws the ILS / VOR button on the HSI main menu, in the style of the stock ones. It
-- is at button 4, where the stock carrier ILS button is: that one only shows while the carrier
-- ILS is on, and the two are never on together. The receiver works as VOR or as ILS, and the
-- button names the one it is set to. The stock page has no button to spare for the other: 1 looks
-- empty at times, but it is DCS's ACL, which switches the carrier ILS on.
--   CF188_NAV_POWER                   1 = receiver on
--   CF188_ILS_POWER, CF188_VOR_POWER  1 = on as ILS, as VOR
--   CF188_ILS_BOXED, CF188_VOR_BOXED  1 = selected for steering (box shown)
-- ils_device.lua looks for the element name CF188_HSI_Nav_On to know the
-- button is on screen, and stock_steering.lua for CF188_HSI_ILS_Menu.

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
    -- 0 = HSI main menu: hides the button in the MODE, VEC, ... sub-menus like stock
    addPlaceholder(menu, {0, 0}, nil, {{"MPD_HSI_PB_Label_Main_PB_1_5", 0}})

    local receiver = "CF188_HSI_Nav_On" .. suffix
    param_root(receiver, menu, "CF188_NAV_POWER")

    for _, label in ipairs({"ILS", "VOR"}) do
        local on = "CF188_HSI_" .. label .. "_On" .. suffix
        param_root(on, receiver, "CF188_" .. label .. "_POWER")
        add_PB_label(4, {label, on})
        local boxed = "CF188_HSI_" .. label .. "_Boxed" .. suffix
        param_root(boxed, on, "CF188_" .. label .. "_BOXED")
        -- same size and offset as addTextFromArgTable's box for a 3-letter vertical label
        local pos = PB_positions[4]
        addStrokeBox("CF188_HSI_" .. label .. "_box" .. suffix, 26, 3 * 32, "LeftCenter", {pos[1] - 6, pos[2]}, boxed)
    end
end
