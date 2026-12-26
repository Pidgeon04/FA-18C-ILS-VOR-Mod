-- CF-188 capabilities: writes changes of the HSI's state to dcs.log. Presses nothing. This is how
-- the readings are checked against what the pilot saw on a test flight.

local WATCHED = {
    "hsi.page.left", "hsi.page.right", "hsi.page.ampcd", "hsi.waypoint", "hsi.sequence", "hsi.course", "hsi.scale",
    "hsi.tcn_boxed", "hsi.wypt_boxed", "hsi.icls_boxed", "hsi.land_ils_boxed", "hsi.vor_boxed",
}
local last = {}

return {
    name = "state_log",
    update = function(state, _, log)
        local changes = {}
        for _, name in ipairs(WATCHED) do
            local value = tostring(state.get(name))
            if value ~= (last[name] or "nil") then
                changes[#changes + 1] = string.format("%s %s -> %s", name, last[name] or "nil", value)
                last[name] = value
            end
        end
        if #changes > 0 then log("state: " .. table.concat(changes, ", ")) end
    end,
}
