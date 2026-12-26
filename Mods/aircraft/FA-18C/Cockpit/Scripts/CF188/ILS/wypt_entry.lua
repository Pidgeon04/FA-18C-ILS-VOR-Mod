-- CF-188: go to a waypoint by number. Holding WYPT (button 7) or a waypoint arrow (12, 13) on
-- the HSI DATA waypoint page opens a number entry on the UFC; ENT goes to that waypoint.
--
-- The number is set by the core (`direct`). If that isn't available here, or the jet doesn't take
-- it, the entry falls back to working the DATA page's own buttons: one press per tick, reading the
-- number back, and a slower way if any press is lost.
--
-- dofile'd by ils_device.lua; defines the global CF188_WyptEntry.

local PAGE_MARK = "\nWYPT_Grid_label" -- only on the waypoint page of HSI DATA
local LAST_WAYPOINT, MARKS = 59, 9
local RING = LAST_WAYPOINT + 1 + MARKS -- 0..59, M1..M9 (also when none is stored), then 0
local UP, DOWN, WYPT = 12, 13, 7

local HOLD_TO_OPEN = 1.0 -- s, as for the course switch
local TAP = 0.1          -- how long a single press is held, s
local SETTLE = 0.3       -- the number must stand still this long after a jump, s
local TIMEOUT = 0.6      -- a single press that changes nothing by then has failed, s
local FOLLOW = 2.0       -- the jet must show a number that was set directly by then, s
local MAX_JUMPS, MAX_FAILS = 7, 3
-- Ways to send a run of presses. The last resort after these: one press, wait, the next.
local WAYS = {"one per tick", "press and release on alternate ticks"}

-- displays: {name =, indicator =, first = draw argument of button 1}
-- press(display, button, value): works a pushbutton. read(indicator), argument(number): DCS's
-- list_indication and get_cockpit_draw_argument_value. open(): opens the UFC entry.
-- notify(text): tells the pilot. direct: nil, or {selected() -> number or nil, on a mark point,
-- set(number, and these two as they are now) -> done}.
function CF188_WyptEntry(displays, press, read, argument, open, log, notify, direct)
    local self = {}
    local held = {}          -- per display and button: time held
    local source             -- display the entry was opened from
    local job                -- the move under way, nil = idle
    local best_way = 1       -- index into WAYS; past the end: one by one

    -- Waypoint number shown on a display's DATA page (mark point n = 59 + n), nil if not there.
    local function shown(display)
        local text = "\n" .. (read(displays[display].indicator) or "")
        if not text:find(PAGE_MARK, 1, true) then return nil end
        local value = text:match("\nWYPT_Page_Number[^\n]*\n([^\n]*)") or ""
        local mark = value:match("^%s*M%s*(%d+)%s*$")
        if mark then return LAST_WAYPOINT + tonumber(mark) end
        return tonumber(value:match("^%s*(%d+)%s*$"))
    end

    local function down(display, button)
        return (argument(displays[display].first + button - 1) or 0) > 0.3
    end

    -- True if the pilot is on another button of that display than the one we are pressing.
    local function pilot_presses(display, ours)
        for button = 1, 20 do
            if button ~= ours and down(display, button) and not job.held_before[button] then return true end
        end
        return false
    end

    local function stop(why)
        if job.pressed then press(job.display, job.pressed, 0) end
        if why == "reached" and not job.returning then best_way = job.way end
        log(string.format("waypoint %d: %s, from %s, %d jumps, %.1f s", job.target, why, job.origin, job.jumps, job.elapsed))
        job = nil
    end

    function self.busy() return job ~= nil end

    -- True if the number was set directly; step() then waits for the jet to show it.
    local function set_directly(target)
        local from, on_mark = direct.selected()
        if not from then
            log(string.format("waypoint %d: the selected one isn't known, using the arrows", target))
            return false
        end
        if from ~= target or on_mark then
            if not direct.set(target, from, on_mark) then
                log(string.format("waypoint %d: not set directly, using the arrows", target))
                return false
            end
        end
        job = {direct = true, target = target, origin = on_mark and "a mark point" or from, elapsed = 0, jumps = 0}
        return true
    end

    -- The jet has it, and so has every waypoint page that is up.
    local function followed()
        local number, on_mark = direct.selected()
        if number ~= job.target or on_mark then return false end
        for i = 1, #displays do
            local there = shown(i)
            if there and there ~= job.target then return false end
        end
        return true
    end

    function self.go_to(target, arrows_only)
        if job then stop("replaced by a new entry") end
        if direct and not arrows_only and set_directly(target) then return end
        local display = source and shown(source) and source
        for i = 1, #displays do
            if not display and shown(i) then display = i end
        end
        if not display then
            log(string.format("waypoint %d: the DATA page is no longer shown", target))
            notify(string.format("WYPT %d: open the HSI DATA page first", target))
            return
        end
        job = {display = display, target = target, origin = shown(display), elapsed = 0, way = best_way, jumps = 0, fails = 0, seen = {}, held_before = {}}
        for button = 1, 20 do job.held_before[button] = down(display, button) end
    end

    -- Shortest way round from here to the target.
    local function route(from)
        local up = (job.target - from) % RING
        if up <= RING - up then return UP, up end
        return DOWN, RING - up
    end

    local function step(dt)
        job.elapsed = job.elapsed + dt
        if job.direct then
            if followed() then return stop("reached directly") end
            if job.elapsed < FOLLOW then return end
            local target = job.target
            stop("set directly, but the jet didn't follow; using the arrows")
            return self.go_to(target, true)
        end
        local now = shown(job.display)
        if not now then return stop("the DATA page went away") end
        for button in pairs(job.held_before) do
            job.held_before[button] = job.held_before[button] and down(job.display, button)
        end
        if pilot_presses(job.display, job.pressed or job.last) then return stop("stopped, another button was pressed") end

        if job.to_send then -- a run of presses, over several ticks
            job.latest = now
            if job.pressed then
                press(job.display, job.pressed, 0)
                job.pressed = nil
            else
                press(job.display, job.last, 1)
                if job.way == 1 then press(job.display, job.last, 0) else job.pressed = job.last end
                job.to_send = job.to_send - 1
            end
            if job.to_send == 0 and not job.pressed then job.to_send, job.time = nil, 0 end
            return
        end
        if job.pressed then -- a single press, being held
            job.time = job.time + dt
            if job.time >= TAP then
                press(job.display, job.pressed, 0)
                job.pressed, job.time = nil, 0
            end
            return
        end
        if job.jumped then -- wait for the number to stand still
            job.time = now == job.latest and job.time + dt or 0
            job.latest = now
            if job.time < SETTLE then return end
            job.jumped = false
            local moved = (now - job.from) * (job.last == UP and 1 or -1) % RING
            log(string.format("presses sent %s: %d, moved %d, %d to %d", WAYS[job.way], job.steps, moved, job.from, now))
            if now ~= job.target then job.way = job.way + 1 end
        elseif job.from and now == job.from and now ~= job.target then -- after a single press
            job.time = job.time + dt
            if job.time < TIMEOUT then return end
            job.fails = job.fails + 1
            if job.fails >= MAX_FAILS then return stop("the arrows don't change the number") end
        end
        if now == job.target then return stop("reached") end

        local button, steps = route(now)
        if job.way > #WAYS or job.jumps >= MAX_JUMPS then
            -- Keep one direction. Back at a number already seen: the arrows don't lead there
            -- (they stay inside the sequence while AUTO is on, for example).
            button = job.last_single or button
            if now ~= job.from and job.seen[now] then
                if job.returning then return stop("couldn't go back to it") end
                log(string.format("waypoint %d: the arrows don't reach it, going back to %d", job.target, job.origin))
                notify(string.format("WYPT %d: not in the selected sequence", job.target))
                job.returning, job.target, job.seen = true, job.origin, {}
                if now == job.target then return stop("reached") end
            end
            job.seen[now] = true
            job.from, job.pressed, job.last_single, job.last, job.time = now, button, button, button, 0
            press(job.display, button, 1)
            return
        end
        job.jumps = job.jumps + 1
        job.from, job.latest, job.steps, job.last = now, now, steps, button
        job.jumped, job.time = true, 0
        job.to_send = steps
    end

    function self.update(dt)
        if job then step(dt) end
        for i in ipairs(displays) do
            for _, button in ipairs({WYPT, UP, DOWN}) do
                local key = i * 100 + button
                local before = held[key] or 0
                held[key] = down(i, button) and before + dt or 0
                if before < HOLD_TO_OPEN and held[key] >= HOLD_TO_OPEN and shown(i) then
                    if job then stop("replaced by a new entry") end
                    source = i
                    log(string.format("button %d held on %s: waypoint entry", button, displays[i].name))
                    open()
                end
            end
        end
    end

    return self
end
