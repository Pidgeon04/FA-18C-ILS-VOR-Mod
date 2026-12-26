-- CF-188: loads the HSI files that are installed (ED's or a display mod's) so that the data at
-- the top gets some room. Works like UFC/cf188_ufc_stock_page.lua: the installed file runs as it
-- is, and a few of its elements are adjusted on the way.
--
-- MPD/stock/*.lua call cf188_run_stock_hsi with the name of the file they stand in for.

local ROW = 8 -- added to the 30 units between rows: at 30, one row's black outline covers the next

-- name -> row below the first one
local ROWS = {
    TACANTimeToGo = 1, TACANStationIdentification = 2, TACAN_FuelRemaining = 3, TACAN_DistToDescent = 4,
    TRCTime = 1, TRCInfo = 2, WPT_FuelRemaining = 2, WPT_DistToDescent = 3,
}

function cf188_run_stock_hsi(file)
    local create, add = CreateElement, Add
    -- DCS elements can be written but not read back, so remember every field that is set.
    local fields_of, element_of = {}, {}

    function CreateElement(kind)
        local element, fields, proxy = create(kind), {}, {}
        element_of[proxy], fields_of[proxy] = element, fields
        return setmetatable(proxy, {
            __index = fields,
            __newindex = function(_, key, value)
                fields[key] = value
                element[key] = value
            end,
        })
    end

    function Add(proxy)
        local element, fields = element_of[proxy], fields_of[proxy]
        if not element then return add(proxy) end
        local row = ROWS[fields.name]
        if row then
            local pos = fields.init_pos
            element.init_pos = {pos[1], pos[2] - row * ROW, pos[3] or 0}
        end
        return add(element)
    end

    dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/Common/indicator/Pages/MPD/HSI/" .. file)
    CreateElement, Add = create, add
end
