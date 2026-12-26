-- CF-188 capabilities: reads DCS's own UFC page, also while ours covers it. Fact:
--   ufc.stock   "1[:POSN] 2[ GRID] ... pad[N |  | 12]": the five option windows with their cueing,
--               and the three parts of the scratchpad, spaces kept; unknown while the UFC is off

return {
    {name = "ufc", indicator = 6, period = 0.2, read = function(tree, state)
        if not tree or not tree:value("UFC_OptionDisplay1") then return state.set("ufc.stock", nil) end
        local parts = {}
        for i = 1, 5 do
            parts[i] = string.format("%d[%s%s]", i, tree:value("UFC_OptionCueing" .. i) or "", tree:value("UFC_OptionDisplay" .. i) or "")
        end
        parts[6] = string.format("pad[%s|%s|%s]", tree:value("UFC_ScratchPadString1Display") or "",
            tree:value("UFC_ScratchPadString2Display") or "", tree:value("UFC_ScratchPadNumberDisplay") or "")
        state.set("ufc.stock", table.concat(parts, " "))
    end},
}
