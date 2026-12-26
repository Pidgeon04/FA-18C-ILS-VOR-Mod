-- CF-188: loads ED's own UFC page so its text can step aside for ours.
--
-- Replaces the stock file in page_subsets (UFC/indicator/UFC_init.lua, see
-- docs/INSTALL.md) and runs it from there, so nothing of ED's is copied. While it runs,
-- the option windows and scratchpad are hung under a placeholder that moves them far out of
-- sight while CF188_UFC_ACTIVE is 1. Our page can then draw on the bare UFC glass; covering
-- the stock text with black shapes showed as dark patches, because the glass itself is part
-- of the cockpit model.
--
-- They are moved rather than hidden because ILS/stock_icls.lua reads the carrier ILS from
-- them, and list_indication() leaves out hidden elements. Undrawn copies don't work either:
-- DCS fills in the option text of only one element per window (seen in the 0.5.1 log).

local create, add = CreateElement, Add
local ROOT = "CF188_UFC_stock_root"
local OUT_OF_SIGHT_M = 1000
local root_added = false

local function steps_aside(name)
    return type(name) == "string"
        and (name:find("^UFC_Option") ~= nil or name:find("^UFC_ScratchPad") ~= nil)
end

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

local function add_root(parent)
    local root = create "ceSimple"
    root.name = ROOT
    root.init_pos = {0, 0, 0}
    root.parent_element = parent
    root.element_params = {"CF188_UFC_ACTIVE"}
    root.controllers = {{"move_up_down_using_parameter", 0, -OUT_OF_SIGHT_M}}
    add(root)
    root_added = true
end

function Add(proxy)
    local element, fields = element_of[proxy], fields_of[proxy]
    if not element then return add(proxy) end
    if steps_aside(fields.name) then
        if not root_added then add_root(fields.parent_element) end
        element.parent_element = ROOT
    end
    return add(element)
end

dofile(LockOn_Options.script_path .. "UFC/indicator/UFC_main_page.lua")

CreateElement, Add = create, add
