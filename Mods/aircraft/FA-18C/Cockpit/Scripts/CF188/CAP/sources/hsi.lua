-- CF-188 capabilities: reads the HSI on the three displays. Facts, with <d> = left, right, ampcd:
--   hsi.page.<d>          "main", "submenu" (MODE, VEC, ... open), "data_wypt", "other"; unknown
--                         while the display shows nothing readable
--   hsi.waypoint          selected waypoint as shown: "0".."59", "M1".."M9"
--   hsi.waypoint.details  {number, latitude, longitude, grid, elevation}: the text of the DATA page
--   hsi.sequence          the sequence line of the DATA page, as shown
--   hsi.tcn_boxed, hsi.wypt_boxed, hsi.icls_boxed, hsi.land_ils_boxed, hsi.vor_boxed
--   hsi.course            selected course, degrees; unknown while the HSI shows none
--   hsi.scale             map scale, NM

local PERIOD = 0.5 -- s; the AMPCD text is about 14,000 characters, so not every frame

local function trim(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end
local function text_of(tree, name)
    local value = tree:value(name)
    value = value and trim(value) or ""
    return value ~= "" and value or nil
end

local function read_waypoint(tree, state)
    local text = text_of(tree, "WYPT_Page_Number") -- on the main page as well as on DATA
    if not text then return end
    local mark = text:match("^M%s*(%d+)$")
    local number = mark and "M" .. mark or text:match("^%d+$")
    if number then state.set("hsi.waypoint", number) end
    return number
end

local function read_main(tree, state)
    -- Unlike the page itself these buttons go away in a sub-menu, so only now do they say anything.
    -- The stock ILS button is not under ours.
    state.set("hsi.tcn_boxed", tree:find("TCN_1_box") ~= nil)
    state.set("hsi.wypt_boxed", tree:find("WYPT_1_box") ~= nil)
    state.set("hsi.icls_boxed", tree:find("ILS_1_box", nil, "CF188_") ~= nil)
    state.set("hsi.land_ils_boxed", tree:find("CF188_HSI_ILS_box") ~= nil)
    state.set("hsi.vor_boxed", tree:find("CF188_HSI_VOR_box") ~= nil)
end

local function reader(display)
    local page = "hsi.page." .. display
    return function(tree, state)
        if not tree then return state.set(page, nil) end
        if tree:value("WYPT_Grid_label") then
            state.set(page, "data_wypt")
            local number = read_waypoint(tree, state)
            state.set("hsi.sequence", text_of(tree, "WYPT_SequenceData"))
            state.set("hsi.waypoint.details", number and {
                number = number,
                latitude = text_of(tree, "WYPT_Latitude"),
                longitude = text_of(tree, "WYPT_Longitude"),
                grid = text_of(tree, "WYPT_Grid"),
                elevation = text_of(tree, "WYPT_Elev"),
            } or nil)
        elseif tree:value("CSELData_Label") and tree:value("HSELData_Label") then
            local main = tree:value("CF188_HSI_ILS_Menu") ~= nil
            state.set(page, main and "main" or "submenu")
            read_waypoint(tree, state)
            state.set("hsi.course", tonumber((text_of(tree, "CSELData") or ""):match("^%d+")))
            if main then
                read_main(tree, state)
                for _, e in ipairs(tree) do
                    local scale = e.value:match("^SCL/(%d+)")
                    if scale then state.set("hsi.scale", tonumber(scale)) break end
                end
            end
        else
            state.set(page, "other")
        end
    end
end

return {
    {name = "left", indicator = 2, period = PERIOD, read = reader("left")},
    {name = "right", indicator = 3, period = PERIOD, read = reader("right")},
    {name = "ampcd", indicator = 4, period = PERIOD, read = reader("ampcd")},
}
