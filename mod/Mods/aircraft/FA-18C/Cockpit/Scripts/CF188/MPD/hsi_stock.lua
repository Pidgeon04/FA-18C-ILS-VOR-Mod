-- CF-188: loads the HSI files that are installed (ED's or a display mod's) so that VOR can take
-- TACAN's place and the data at the top gets some room. Works like UFC/cf188_ufc_stock_page.lua:
-- the installed file runs as it is, and a few of its elements are adjusted on the way.
-- While CF188_HSI_VOR_BUTTON is 1, VOR is shown instead of TACAN: the TCN label and box, the
-- TACAN data and the TACAN symbols on the rose step aside. Without our device it stays 0 and
-- the page shows TACAN as usual. They are moved out of sight rather than hidden, because list_indication() leaves out hidden
-- elements and ILS/stock_steering.lua has to see the TCN box.
--
-- MPD/stock/*.lua call cf188_run_stock_hsi with the name of the file they stand in for.

local PARAM = "CF188_HSI_VOR_BUTTON"
local OUT_OF_SIGHT_M = 1000
local ROW = 8 -- added to the 30 units between rows: at 30, one row's black outline covers the next
local MENU = "HSI_Main_Root_PB_1_5" -- parent of the main menu's button labels

-- name -> row below the first one
local TACAN_ROWS = {TACANBearingAndRange = 0, TACANTimeToGo = 1, TACANStationIdentification = 2,
    TACAN_FuelRemaining = 3, TACAN_DistToDescent = 4}
-- Placeholders that carry the TACAN symbols, bearing marks and course line.
local TACAN_SYMBOLS = {TACANMarkRootNTU = true, TACANMarkRootBackup = true, TACANMarkRootDecentered = true,
    PH_ForTACANStationSymbol = true, TACANCourseLineRoot = true, TACANCourseLineRoot_DCTR = true}
local WAYPOINT_ROWS = {TRCTime = 1, TRCInfo = 2, WPT_FuelRemaining = 2, WPT_DistToDescent = 3}

function cf188_run_stock_hsi(file)
    local create, add = CreateElement, Add
    -- DCS elements can be written but not read back, so remember every field that is set.
    local fields_of, element_of, roots = {}, {}, {}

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

    -- A placeholder under parent that moves away while VOR has TACAN's place.
    local function aside(parent)
        local name = "CF188_aside_" .. (parent or "page")
        if not roots[name] then
            roots[name] = true
            local root = create "ceSimple"
            root.name = name
            root.init_pos = {0, 0, 0}
            if parent then root.parent_element = parent end
            root.element_params = {PARAM}
            root.controllers = {{"move_up_down_using_parameter", 0, -OUT_OF_SIGHT_M}}
            add(root)
        end
        return name
    end

    function Add(proxy)
        local element, fields = element_of[proxy], fields_of[proxy]
        if not element then return add(proxy) end
        local name = type(fields.name) == "string" and fields.name or ""
        local row = TACAN_ROWS[name] or WAYPOINT_ROWS[name]
        if row then
            local pos = fields.init_pos
            element.init_pos = {pos[1], pos[2] - row * ROW, pos[3] or 0}
        end
        local parent = fields.parent_element
        if TACAN_ROWS[name] or TACAN_SYMBOLS[name] or parent == MENU and name:find("^TCN_") then
            element.parent_element = aside(parent)
        end
        return add(element)
    end

    dofile(LockOn_Options.script_path .. "Multipurpose_Display_Group/Common/indicator/Pages/MPD/HSI/" .. file)
    CreateElement, Add = create, add
end
