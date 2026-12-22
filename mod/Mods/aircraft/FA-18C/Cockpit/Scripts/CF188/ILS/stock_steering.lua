-- CF-188: keeps the stock steering boxes on the HSI, TCN (button 5) and WYPT (button 11), in
-- step with VOR.
--
-- NATOPS: TACAN and waypoint steering exclude each other, selecting one deselects the other;
-- ILS steering can be combined with either. VOR joins that group, and takes over the TCN
-- button. The stock avionics don't know about that and still box TCN when button 5 is pressed,
-- so each time that happens this presses it once more to take the box off again.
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
    local clear_wypt = false
    local quiet = 0         -- time since the pilot let go of the buttons

    -- texts: list_indication() of each display. Returns true if WYPT was boxed since the last
    -- look. Without an HSI main page to read, the last state stands.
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
                if not state.WYPT then clear_wypt = false end
                return old.known and state.WYPT and not old.WYPT
            end
        end
        return false
    end

    -- VOR was boxed or unboxed by the pilot.
    function self.vor_boxed(boxed) clear_wypt = boxed and state.WYPT or false end

    -- True while we are working a button, which looks the same as the pilot doing it.
    function self.busy() return clearing ~= nil end

    -- True while TCN or WYPT is boxed: the course switch then turns the stock course.
    function self.stock_steers() return state.TCN or state.WYPT or false end

    -- vor_button: VOR has button 5, so TCN must not be boxed; held: the pilot is on a button.
    function self.update(dt, vor_button, held)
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
        local name = vor_button and state.TCN and "TCN" or clear_wypt and "WYPT"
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
