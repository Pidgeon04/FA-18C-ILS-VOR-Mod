-- Loads MPD/stock/HSI_MAIN_DMC.lua around a small stand-in for the installed HSI file and
-- checks that the TACAN data and symbols step aside for VOR, the TCN button doesn't, and the rows are spread. No ED files needed.
-- usage: lua5.1 test_hsi_page.lua <CF188 script folder>
local scripts = arg[1]
LockOn_Options = {script_path = "@/"}

-- Like DCS, elements can be written but not read by scripts.
local data, by_name = {}, {}
function CreateElement()
    local fields = {}
    local element = setmetatable({}, {
        __newindex = function(_, k, v) fields[k] = v end,
        __index = function(_, k) error("element field read: " .. tostring(k)) end,
    })
    data[element] = fields
    return element
end
function Add(element)
    local e = assert(data[element], "Add got something that isn't a DCS element")
    assert(not e.parent_element or by_name[e.parent_element], "parent missing: " .. tostring(e.parent_element))
    by_name[e.name] = e
end
local stock_create, stock_add = CreateElement, Add

local real_dofile = dofile
function dofile(path)
    local own = path:match("^@/CF188/(.*)")
    if own then return real_dofile(scripts .. "/" .. own) end
    assert(path:find("/HSI/HSI_MAIN_DMC.lua$"), path)
    local function element(name, y, parent)
        local e = CreateElement()
        e.name, e.parent_element, e.init_pos = name, parent, {-450, y, 0}
        Add(e)
        e.level = 5 -- the stock page sets the clip level after Add
        return e
    end
    for _ = 1, 2 do -- outline and colour, with the same names
        element("Rose", 0)
        element("TACANTimeToGo", 370)
        element("TRCTime", 370)
        element("TACANMarkRootNTU", 0, "Rose")
        element("HSI_Main_Root_PB_1_5", 0)
        element("TCN_1__id:6", 307, "HSI_Main_Root_PB_1_5")
        element("MODE_1__id:7", 0, "HSI_Main_Root_PB_1_5")
        element("POS_Menu", 0)
        element("TCN_1__id:9", 0, "POS_Menu")
    end
end
dofile("@/CF188/MPD/stock/HSI_MAIN_DMC.lua")

assert(CreateElement == stock_create and Add == stock_add, "DCS functions put back")
local function parent(name) return by_name[name].parent_element end
for name, original in pairs({TACANTimeToGo = false, TACANMarkRootNTU = "Rose"}) do
    local root = by_name[parent(name)]
    assert(root.element_params[1] == "CF188_HSI_VOR_SHOWN" and root.controllers[1][1] == "move_up_down_using_parameter"
        and math.abs(root.controllers[1][3]) >= 100, name .. " steps aside by moving")
    assert((root.parent_element or false) == original, name .. " keeps its own parent above that")
    assert(by_name[name].level == 5)
end
assert(parent("MODE_1__id:7") == "HSI_Main_Root_PB_1_5" and parent("TCN_1__id:6") == "HSI_Main_Root_PB_1_5" and parent("TCN_1__id:9") == "POS_Menu" and not parent("TRCTime"))
assert(by_name.TACANTimeToGo.init_pos[2] == 362 and by_name.TRCTime.init_pos[2] == 362 and by_name["TCN_1__id:6"].init_pos[2] == 307)

-- Our own symbols: every parent exists and no name is used twice, drawn as on the AMPCD (twice).
-- The ILS station's dot turns and moves with the station and hides by itself, in both rose layouts.
local names = {}
function Add(element)
    local name = data[element].name
    assert(not names[name], "name used twice: " .. name)
    names[name] = true
    stock_add(element)
end
local function drawing(name, parent_name, controllers)
    local e = CreateElement()
    e.name, e.parent_element, e.controllers = name, parent_name, controllers
    Add(e)
end
function GetScale() return 1 end
function addPlaceholder(name, _, parent_name, controllers) drawing(name, parent_name, controllers) end
function addStrokeSymbol(name, _, _, _, parent_name) drawing(name, parent_name) end
function addMeshOval(name, _, _, _, parent_name) drawing(name, parent_name) end
function addStrokeCircle(name, _, _, parent_name) drawing(name, parent_name) end
function addStrokeLine(name, _, _, _, parent_name) drawing(name, parent_name) end
function addStrokeText(name, _, _, _, _, parent_name) drawing(name, parent_name) end
function setSymbolCommonProperties(e, name, _, parent_name) e.name, e.parent_element = name, parent_name end
STROKE_FNT_DFLT_120, stringdefs = 1, {{}}
dofile("@/CF188/MPD/hsi_vor.lua")
cf188_add_hsi_vor("_outline")
cf188_add_hsi_vor("")
for frame, param in pairs({TN_UP = "CF188_VOR_ILS_STATION", DCTR = "CF188_VOR_ILS_DCTR_STATION"}) do
    local id = "CF188_VOR_" .. frame .. "_ILS_Station"
    assert(parent(id .. "_Dot1") == id .. "_Move" and parent(id .. "_Move") == id .. "_Turn" and parent(id .. "_Turn") == id)
    assert(by_name[id].element_params[1] == param and parent(id) == "CF188_VOR_" .. frame)
end
print("HSI page test passed.")
