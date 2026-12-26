-- CF-188: lets the mod move the two ILS needles on the SARI, the standby attitude indicator, and the course switch.
--
-- dofile'd by a hook at the end of mainpanel_init.lua (see docs/INSTALL.md).
-- In the stock file the needles follow the carrier ILS: cockpit arguments 211 (left and right) and
-- 212 (up and down). Here each gets a gauge that reads a parameter from ILS/sari.lua instead, and the
-- stock gauge moves to a spare argument, where ILS/sari.lua reads it to pass the carrier ILS on.

local SARI = dofile(LockOn_Options.script_path .. "CF188/ILS/sari_args.lua")

local function take_over(stock, needle)
    if not stock then return end -- not as expected: the needle stays with the carrier ILS
    -- The new gauge first: if DCS refuses it, the stock one is still in place.
    local ok, gauge = pcall(CreateGauge, "parameter")
    if not ok or not gauge then return end
    gauge.arg_number = needle.arg
    gauge.input = {-1.0, 1.0}
    gauge.output = {-1.0, 1.0}
    gauge.parameter_name = needle.param
    stock.arg_number = needle.spare
end

take_over(SAI_vertical_pointer, SARI.vertical)
take_over(SAI_horisontal_pointer, SARI.horizontal) -- spelled as in the stock file

-- The course switch, argument 313. DCS moves it only for the presses it gets, and ILS/ils_device.lua keeps some.
local ok, course = pcall(CreateGauge, "parameter")
if ok and course then
    course.arg_number = 313
    course.input = {-1.0, 1.0}
    course.output = {-1.0, 1.0}
    course.parameter_name = "CF188_COURSE_SWITCH"
end
