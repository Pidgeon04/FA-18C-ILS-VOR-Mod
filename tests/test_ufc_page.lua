-- Loads UFC/cf188_ufc_stock_page.lua around a small stand-in for ED's UFC page and checks
-- that the stock text steps aside for ours. No ED files needed.
-- usage: lua5.1 test_ufc_page.lua <CF188 script folder>
local scripts = arg[1]
LockOn_Options = {script_path = "@/"}

-- Like DCS, elements can be written but not read by scripts.
local data, added, by_name = {}, {}, {}
function CreateElement(kind)
    local fields = {kind = kind}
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
    assert(not by_name[e.name], "added twice: " .. e.name)
    added[#added + 1], by_name[e.name] = e, e
end
local stock_create, stock_add = CreateElement, Add

local real_dofile = dofile
function dofile(path)
    assert(path == "@/UFC/indicator/UFC_main_page.lua", path)
    local function element(kind, name, parent, controller)
        local e = CreateElement(kind)
        e.name, e.parent_element = name, parent
        e.material, e.init_pos = "font_UFC", {1, 2, 0}
        if controller then e.controllers = {{controller, 1}} end
        Add(e)
        e.use_mipfilter = true -- the stock page sets this after Add
    end
    element("ceSimple", "UFC_MainDummy")
    element("ceMeshPoly", "UFC_mask", "UFC_MainDummy")
    element("ceStringPoly", "UFC_OptionDisplay1", "UFC_mask", "OptionDisplay")
    element("ceStringPoly", "UFC_ScratchPadNumberDisplay", "UFC_mask", "ScratchPadNumberDisplay")
    element("ceStringPoly", "UFC_Comm1Display", "UFC_mask", "CommChannel")
end
real_dofile(scripts .. "/UFC/cf188_ufc_stock_page.lua")

assert(CreateElement == stock_create and Add == stock_add, "DCS functions put back")
local root = by_name.CF188_UFC_stock_root
assert(root.parent_element == "UFC_mask" and root.element_params[1] == "CF188_UFC_ACTIVE"
    and root.controllers[1][1] == "move_up_down_using_parameter" and math.abs(root.controllers[1][3]) >= 100,
    "stock text leaves only while our page is open, by moving: hidden elements can't be read")
for name, controller in pairs({UFC_OptionDisplay1 = "OptionDisplay", UFC_ScratchPadNumberDisplay = "ScratchPadNumberDisplay"}) do
    local e = by_name[name]
    assert(e.parent_element == "CF188_UFC_stock_root" and e.isvisible == nil and e.use_mipfilter)
    assert(e.controllers[1][1] == controller)
end
assert(by_name.UFC_Comm1Display.parent_element == "UFC_mask", "radio channel windows untouched")
-- DCS fills only one element per option window, so there must be no copies.
assert(#added == 6, "elements added: " .. #added)
print("UFC page test passed.")
