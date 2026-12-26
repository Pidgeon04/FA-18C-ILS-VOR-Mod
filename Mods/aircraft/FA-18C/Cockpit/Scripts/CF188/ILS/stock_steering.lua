-- CF-188: keeps the stock steering boxes on the HSI, TCN (button 5) and WYPT (button 11), in
-- step with our ILS and VOR.
--
-- On the CF-18, TACAN, VOR and ILS steering exclude each other: selecting one deselects the others.
-- (The US Hornet's NATOPS lets its own ILS be combined with TACAN or waypoint steering.) The stock
-- avionics only do that for TCN and WYPT, so when the pilot boxes ILS or VOR this presses the boxed
-- one once more to take its box off. The stock carrier ILS is left as it is.
--
-- dofile'd by ils_device.lua; defines the global CF188_StockSteering.

-- press(display, button, value): works a pushbutton of a display.
function CF188_StockSteering(press, log)
    local self = {}
    local WAIT, HOLD, GIVE_UP = 0.15, 0.15, 1.0 -- s
    local BUTTON = {TCN = 5, WYPT = 11}
    local state = {}        -- as last read: TCN, WYPT = boxed, target = the button reads TGT
    local display           -- a display with the HSI main page on it right now
    local clearing          -- {name, display, time, down}: a box being taken off
    local gave_up = {}      -- name -> true until that box is seen off
    local clear             -- the box to take off: "TCN" or "WYPT"
    local quiet = 0         -- time since the pilot let go of the buttons

    -- texts: list_indication() of each display. Returns the one that was boxed since the
    -- last look, if any. Without an HSI main page to read, the last state stands.
    function self.sample(texts)
        display = nil
        for i, text in ipairs(texts) do
            if text:find("CF188_HSI_ILS_Menu\n", 1, true) then
                display = i
                local old = state
                state = {known = true, TCN = text:find("TCN_1_box", 1, true) ~= nil,
                    WYPT = text:find("WYPT_1_box", 1, true) ~= nil,
                    -- The label is written downwards, one letter to a line.
                    target = text:find("WYPT_1__id:%d+\n%s*W") == nil}
                for name in pairs(BUTTON) do
                    if not state[name] then gave_up[name] = nil end
                end
                if clear and not state[clear] then clear = nil end
                for name in pairs(BUTTON) do
                    if old.known and state[name] and not old[name] then return name end
                end
                return
            end
        end
    end

    -- ILS or VOR was boxed or unboxed by the pilot.
    function self.ours_boxed(boxed) clear = boxed and (state.TCN and "TCN" or state.WYPT and "WYPT") or nil end

    -- True while we are working a button, which looks the same as the pilot doing it.
    function self.busy() return clearing ~= nil end

    -- True while TCN or WYPT (or TGT) is boxed and we can't or won't take its box off.
    function self.box_stays() return state.TCN and gave_up.TCN or state.WYPT and gave_up.WYPT or false end

    -- held: the pilot is on a button.
    function self.update(dt, held)
        if clearing then
            clearing.time = clearing.time + dt
            if clearing.down then
                if clearing.time >= HOLD then
                    clearing.down = false
                    press(clearing.display, BUTTON[clearing.name], 0)
                end
            elseif not state[clearing.name] then
                clearing = nil
                quiet = 0
            elseif clearing.time >= GIVE_UP then
                log(clearing.name .. " did not unbox")
                gave_up[clearing.name] = true
                clearing = nil
            end
            return
        end
        quiet = held and 0 or quiet + dt
        if quiet < WAIT or not display then return end
        local name = clear
        if not name or gave_up[name] then return end
        if name == "WYPT" and state.target then
            log("TGT stays boxed: pressing it could drop the target")
            gave_up.WYPT = true
            return
        end
        clearing = {name = name, display = display, time = 0, down = true}
        press(display, BUTTON[name], 1)
    end

    return self
end
