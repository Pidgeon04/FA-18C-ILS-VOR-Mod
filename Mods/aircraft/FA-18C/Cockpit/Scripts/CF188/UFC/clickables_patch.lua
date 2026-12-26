-- CF-188: route the UFC buttons the ILS page needs, and the course switch, through the CF188_ILS device.
--
-- dofile'd as the LAST line of Cockpit/Scripts/clickabledata.lua (see docs/INSTALL.md).
-- The CF188_ILS device passes every press it doesn't use straight on to the
-- stock UFC, so the UFC keeps working normally.
--
-- If the CF188_ILS device isn't declared (mod half-installed), nothing changes.
if not devices or not devices.CF188_ILS then return end

local UFC_POINTS = {
    "pnt_128", "pnt_129", "pnt_130", "pnt_131", "pnt_132", "pnt_133", "pnt_134", -- function buttons
    "pnt_100", "pnt_101", "pnt_102", "pnt_103", "pnt_106",                       -- option select 1-5
    "pnt_111", "pnt_112", "pnt_113", "pnt_114", "pnt_115",                       -- keypad 1-5
    "pnt_116", "pnt_117", "pnt_118", "pnt_119", "pnt_120",                       -- keypad 6-0
    "pnt_47_121", "pnt_47_122",                                                  -- CLR, ENT
}

for _, name in ipairs(UFC_POINTS) do
    local e = elements[name]
    if e and e.device == devices.UFC then
        e.device = devices.CF188_ILS
    end
end

-- Course switch: with numbers of our own, as the left DDI's commands and the UFC's have the same ones.
-- CF188_ILS passes every press on to DCS, except while ILS or VOR is on and boxed: then it sets their course.
local course = elements["pnt_313"]
if course and course.device == devices.MDI_LEFT and MDI_commands then
    local ours = {[MDI_commands.MDI_Left_CRS_Positive] = 10011, [MDI_commands.MDI_Left_CRS_Negative] = 10012}
    local actions = {}
    for i, command in ipairs(course.action) do actions[i] = ours[command] end
    if #actions == #course.action then
        course.device = devices.CF188_ILS
        course.action = actions
        course.stop_action = {unpack(actions)}
    end
end
