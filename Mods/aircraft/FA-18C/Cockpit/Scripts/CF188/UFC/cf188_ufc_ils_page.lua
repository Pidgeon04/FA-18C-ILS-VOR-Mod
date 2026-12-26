-- CF-188: UFC overlay for the land ILS page.
--
-- Added as an extra page subset in UFC/indicator/UFC_init.lua (see docs/INSTALL.md),
-- beside the stock UFC page. While CF188_UFC_ACTIVE is 1 the stock option windows
-- and scratchpad are out of sight (cf188_ufc_stock_page.lua) and this draws our text in
-- their place, with the same font texture, colour, size, position and depth.
--
-- Uses DCS's generic indicator controllers ("parameter_in_range",
-- "text_using_parameter") with element_params, fed by CF188/ILS/ils_device.lua.

dofile(LockOn_Options.script_path .. "UFC/indicator/UFC_usefull_definitions.lua")

local ACTIVE = "CF188_UFC_ACTIVE"
local Z = -0.00005 -- same depth as the stock page

-- Element fields can be assigned but not read back (CreateElement objects are
-- not plain tables), so params and controllers are built here and assigned once.
local function visible_when_active(element, extra_params, extra_controllers)
    local params = {ACTIVE}
    for _, p in ipairs(extra_params or {}) do params[#params + 1] = p end
    local controllers = {{"parameter_in_range", 0, 0.9, 1.1}}
    for _, c in ipairs(extra_controllers or {}) do controllers[#controllers + 1] = c end
    element.element_params = params
    element.controllers = controllers
end

local root = CreateElement "ceSimple"
root.name = "CF188_UFC_root"
root.init_pos = {0.0, 0.0, Z}
visible_when_active(root)
Add(root)

-- Our text ---------------------------------------------------------------------
-- Each text has a string element and one number element per CF188_TEXT_FORMATS entry; the
-- device sets <param>_M to pick one (see set_text in ils_device.lua). A "%s"
-- element must never be fed a number: DCS crashes in sprintf.
--
-- The elements use the STOCK element names so exports that read the UFC with
-- list_indication (WinWing SimAppPro, DCS-BIOS) see our text. This subset is
-- drawn after the stock one, so our entries come last in the export.
dofile(LockOn_Options.script_path .. "CF188/UFC/text_formats.lua")
local NUMBER_FORMATS = CF188_TEXT_FORMATS

local function add_text_mode(name, param, mode, format, pos, alignment, stringdefs)
    local t = CreateElement "ceStringPoly"
    t.name = name
    t.material = "font_UFC"
    t.init_pos = {pos[1], pos[2], 0}
    t.alignment = alignment
    t.stringdefs = stringdefs
    t.value = ""
    t.formats = {format}
    visible_when_active(t, {param .. "_M", param .. (mode == 0 and "_S" or "_N")}, {
        {"parameter_in_range", 1, mode - 0.1, mode + 0.1},
        {"text_using_parameter", 2, 0},
    })
    t.parent_element = root.name
    Add(t)
    use_mipfilter(t)
end

local function add_text(name, param, pos, alignment, stringdefs)
    add_text_mode(name, param, 0, "%s", pos, alignment, stringdefs)
    for mode = 1, #NUMBER_FORMATS do
        add_text_mode(name, param, mode, NUMBER_FORMATS[mode], pos, alignment, stringdefs)
    end
end

for i = 1, 5 do
    local y = option_display_pos_y0 - option_display_pos_dy * (i - 1)
    add_text("UFC_OptionDisplay" .. i, "CF188_UFC_OPT" .. i, {option_display_pos_x, y}, "LeftCenter", UFC_OptionDisplay_font)
    add_text("UFC_OptionCueing" .. i, "CF188_UFC_CUE" .. i, {option_cueing_pos_x, y}, "LeftCenter", UFC_OptionDisplay_font)
end

add_text("UFC_ScratchPadString1Display", "CF188_UFC_SP1",
    {scratch_pad_string1_display_pos_x, scratch_pad_string_display_pos_y}, "LeftCenter", UFC_ScratchPadStringDisplay_font)
add_text("UFC_ScratchPadString2Display", "CF188_UFC_SP2",
    {scratch_pad_string2_display_pos_x, scratch_pad_string_display_pos_y}, "LeftCenter", UFC_ScratchPadStringDisplay_font)
add_text("UFC_ScratchPadNumberDisplay", "CF188_UFC_SPNUM",
    {scratch_pad_number_display_pos_x, scratch_pad_number_display_pos_y}, "RightCenter", UFC_ScratchPadNumberDisplay_font)
