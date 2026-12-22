-- CF-188: route the UFC buttons the ILS page needs through the CF188_ILS device.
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
