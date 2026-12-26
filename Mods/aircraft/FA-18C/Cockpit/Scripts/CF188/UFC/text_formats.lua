-- CF-188: number formats shared by ILS/ils_device.lua and UFC/cf188_ufc_ils_page.lua.
--
-- DCS stores a string that looks like a number ("108.1 ") as a NUMBER, and a "%s"
-- text element fed a number crashes DCS. So numeric-looking text is drawn by an
-- element with a number format instead, and the format has to rebuild the exact
-- text: decimals, a bare trailing point ("108."), and trailing spaces that keep the
-- point in a fixed column. Mode 0 is plain "%s"; mode i is FORMATS[i].
-- The device picks the mode whose output matches the text exactly.
CF188_TEXT_FORMATS = {}
CF188_TEXT_MODE = {}
for decimals = 0, 3 do
    local points = decimals == 0 and {"", "."} or {""}
    for _, point in ipairs(points) do
        for spaces = 0, 2 do
            local f = "%." .. decimals .. "f" .. point .. string.rep(" ", spaces)
            CF188_TEXT_FORMATS[#CF188_TEXT_FORMATS + 1] = f
            CF188_TEXT_MODE[f] = #CF188_TEXT_FORMATS
        end
    end
end
-- Frequency entry frame, digits stacking in from the right with a fixed point:
-- "  1.08", " 10.81" (value as is) and "   .10" (value = the two digits after the point).
-- Course entry: "05", "045".
for _, f in ipairs({"  %.2f", " %.2f", "   .%02.0f", "%02.0f", "%03.0f"}) do
    CF188_TEXT_FORMATS[#CF188_TEXT_FORMATS + 1] = f
    CF188_TEXT_MODE[f] = #CF188_TEXT_FORMATS
end
