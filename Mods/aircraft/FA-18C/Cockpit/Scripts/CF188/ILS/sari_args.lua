-- CF-188: the SARI's needles, for mainpanel_patch.lua and ILS/sari.lua.
--   arg    moves the needle in the cockpit model: -1 = left/down, +1 = right/up. At either end it is
--          out of sight, which is how the stock jet puts it away.
--   spare  not used by the stock cockpit, neither its scripts nor its model
return {
    vertical = {arg = 211, spare = 971, param = "CF188_SARI_VERT"},
    horizontal = {arg = 212, spare = 972, param = "CF188_SARI_HOR"},
}
