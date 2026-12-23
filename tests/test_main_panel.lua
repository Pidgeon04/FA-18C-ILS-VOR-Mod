-- Runs mainpanel_patch.lua against a stand-in for the stock main panel.
-- usage: lua5.1 test_main_panel.lua <CF188 script folder>
local scripts = arg[1]
local real_dofile = dofile
LockOn_Options = {script_path = "@/"}
function dofile(path) return real_dofile(scripts .. "/" .. path:match("CF188/(.*)")) end

local gauges, refuse
function CreateGauge(kind)
    if refuse then error("no such gauge") end
    gauges[#gauges + 1] = {kind = kind}
    return gauges[#gauges]
end
local function run(vertical, horizontal)
    gauges = {}
    SAI_vertical_pointer, SAI_horisontal_pointer = vertical, horizontal
    dofile("@/CF188/mainpanel_patch.lua")
end

-- Ours move the needles, the stock ones move an argument each that nothing else uses.
run({arg_number = 211}, {arg_number = 212})
assert(#gauges == 3 and gauges[3].arg_number == 313 and gauges[3].parameter_name == "CF188_COURSE_SWITCH")
for i, want in ipairs({{211, "CF188_SARI_VERT"}, {212, "CF188_SARI_HOR"}}) do
    local g = gauges[i]
    assert(g.kind == "parameter" and g.arg_number == want[1] and g.parameter_name == want[2])
    assert(g.input[1] == -1 and g.input[2] == 1 and g.output[1] == -1 and g.output[2] == 1)
end
assert(SAI_vertical_pointer.arg_number == 971 and SAI_horisontal_pointer.arg_number == 972)

-- A stock file that changed, or a DCS without such gauges: the stock needles stay as they are.
run(nil, nil); assert(#gauges == 1)
refuse = true; run({arg_number = 211}, {arg_number = 212})
assert(SAI_vertical_pointer.arg_number == 211 and SAI_horisontal_pointer.arg_number == 212)
print("Main panel test passed.")
