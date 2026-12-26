-- CF-188: watches and works the stock carrier ILS (ICLS) page, so that only one of the two
-- ILS systems is on at a time, and clears the stock UFC when our page closes. ED gives scripts no access to those devices, so this works the way a
-- pilot does: it reads the stock UFC text and presses stock UFC buttons. While ours is open the
-- stock text is out of sight but still there to be read (see UFC/cf188_ufc_stock_page.lua).
--
-- dofile'd by ils_device.lua; defines the global CF188_StockIcls.

local HOLD = 0.1     -- how long a button is held, s
local SETTLE = 0.3   -- wait before trusting the page text, s
local TIMEOUT = 1.0  -- give up waiting for the UFC, s
local MAX_TRIES = 3  -- presses of ON/OFF or CLR before giving up

-- press(command, value): sends a button to the stock UFC.
-- ids: {ILS = ..., TCN = ..., ONOFF = ..., CLR = ...}
function CF188_StockIcls(press, ids, log)
    local self = {}
    local ufc_indicator
    local held, held_time        -- button we are holding down
    local tasks = {}             -- what is left to do: "ICLS" (switch off), "clear", "show ICLS" or "show TACAN"
    local state, timer, tries    -- step within tasks[1], nil = not started
    local opened_page
    local queue = {}             -- pilot presses that arrived in the meantime
    local queue_wait = 0         -- s until the next of them is sent
    local last_on = false        -- carrier ILS when its page was last open
    local ours_open, fresh = false, false -- our page is up; and nothing cleared behind it yet
    local quiet = 0              -- s since we last worked the stock UFC, or our page opened
    local left_open              -- a stock page that CLR didn't clear
    local refused = false        -- the carrier ILS didn't switch off
    local waited = 0             -- s since the pilot asked for a stock page
    local revealed = false       -- stock text back in view, for a second try at reading it

    -- How to know each page (its option 1) and how to open it.
    local PAGES = {
        ICLS = {option1 = "CHNL", button = ids.ILS, name = "carrier ILS"},
        TACAN = {option1 = "T/R", button = ids.TCN, name = "TACAN"},
    }

    local function indication()
        if type(list_indication) ~= "function" then return "" end
        if ufc_indicator then return list_indication(ufc_indicator) or "" end
        for i = 0, 15 do
            local ok, text = pcall(list_indication, i)
            if ok and type(text) == "string" and text:find("UFC_MainDummy", 1, true) then
                ufc_indicator = i
                return text
            end
        end
        return ""
    end

    -- The stock elements come first in the list; our page reuses their names after its root.
    local function ufc_text()
        local text = indication()
        local ours = text:find("\nCF188_UFC_root\n", 1, true)
        return ours and text:sub(1, ours) or text
    end

    local function field(text, name)
        local value = text:match(name .. "\n([^\n]*)") or ""
        return (value:gsub("%s", ""))
    end

    -- Returns page_open, is_on. is_on is only known while that stock page is open.
    local function read(page)
        local text = ufc_text()
        if field(text, "UFC_OptionDisplay1") ~= PAGES[page].option1 then return false, false end
        local on = field(text, "UFC_ScratchPadString1Display") .. field(text, "UFC_ScratchPadString2Display") == "ON"
        if page == "ICLS" then last_on = on end
        return true, on
    end
    function self.read() return read("ICLS") end
    function self.read_tacan() return read("TACAN") end

    -- The stock page: its options in one text, and its number.
    local function stock_page()
        local text, options = ufc_text(), {}
        for i = 1, 5 do options[i] = field(text, "UFC_OptionDisplay" .. i) end
        return table.concat(options, "|"), field(text, "UFC_ScratchPadNumberDisplay")
    end

    local NO_OPTIONS = "||||"
    local function blank()
        local options, number = stock_page()
        return options == NO_OPTIONS and number == ""
    end

    function self.number() return field(ufc_text(), "UFC_ScratchPadNumberDisplay") end -- for the log

    function self.option1() return field(ufc_text(), "UFC_OptionDisplay1") end -- for the log

    -- The carrier ILS can only be switched on its own page, so what we last read there holds.
    function self.is_on() return last_on end

    -- True while the stock text has to be in view, so our page must step aside.
    function self.needs_view() return revealed end

    local function tap(id)
        press(id, 1)
        held, held_time = id, 0
    end

    local function go(new_state)
        state, timer = new_state, 0
    end

    local function add(task)
        for i = 2, #tasks do
            if tasks[i] == task then return end
        end
        if tasks[1] ~= task then tasks[#tasks + 1] = task end
    end

    function self.busy() return #tasks > 0 or #queue > 0 end

    -- Pilot presses wait here while we are using the stock UFC.
    function self.enqueue(command, value) queue[#queue + 1] = {command, value} end

    function self.switch_off() add("ICLS") end

    -- Opens a stock page for the pilot, "ICLS" or "TACAN", and presses again if it doesn't come up.
    -- After "clear", so also from another stock page.
    function self.show(page)
        waited = 0
        add("show " .. page)
    end
    -- True until that page is up (or we gave up): our own page stays in view meanwhile.
    function self.showing()
        for _, task in ipairs(tasks) do
            if task:find("^show") then return true end
        end
        return false
    end
    local function drop_show()
        for i = #tasks, 1, -1 do
            if tasks[i]:find("^show") then
                table.remove(tasks, i)
                if i == 1 then state = nil end
            end
        end
    end

    -- DCS wants the carrier ILS on after all: leave it, and close its page if we opened it.
    function self.keep_on()
        for i = #tasks, 2, -1 do
            if tasks[i] == "ICLS" then table.remove(tasks, i) end
        end
        if tasks[1] == "ICLS" and state ~= "close" and state ~= "done" then
            if state == nil then opened_page = false end
            go("close")
        end
    end

    -- True once after the carrier ILS stayed on in spite of our presses.
    function self.refused()
        local was = refused
        refused = false
        return was
    end

    -- Clears whatever page the stock UFC has open, by pressing CLR.
    function self.clear() add("clear") end
    -- True until that is done: the stock text stays out of sight, so it doesn't flash up.
    function self.clearing()
        for _, task in ipairs(tasks) do
            if task == "clear" then return true end
        end
        return false
    end

    -- Call every update. The stock UFC is cleared behind our page when that opens, so whatever shows
    -- up there later is DCS's doing: returns its text then, otherwise nil.
    function self.opened_by_dcs(dt, active)
        if active and not ours_open then
            quiet, fresh, left_open = 0, true, nil
            drop_show() -- the pilot is back on our page
            if not blank() then self.clear() end
        end
        ours_open = active
        if not active then return nil end
        if self.busy() then
            quiet, fresh = 0, false
            return nil
        end
        quiet = quiet + dt
        if quiet < SETTLE then return nil end
        local options, number = stock_page()
        if options == NO_OPTIONS and number == "" then
            fresh, left_open = false, nil
        elseif fresh then
            self.clear() -- was still opening when ours did
        elseif options ~= left_open then
            return options .. " [" .. number .. "]"
        end
        return nil
    end

    local function finish()
        state = nil
        revealed = false
        table.remove(tasks, 1)
    end

    -- One at a time: DCS misses a button that is pressed and let go in the same moment.
    local function send_queue(dt)
        queue_wait = queue_wait - dt
        if queue_wait > 0 or #queue == 0 then return end
        local p = table.remove(queue, 1)
        press(p[1], p[2])
        queue_wait = HOLD
    end

    local function update_show(which)
        local page = PAGES[which]
        if read(which) then
            log(string.format("%s: page open after %.2f s", page.name, waited))
            finish()
        elseif state == nil then
            tries = 1
            tap(page.button)
            go("showing")
        elseif timer >= TIMEOUT and tries < MAX_TRIES then
            log(page.name .. ": page didn't open, pressing again")
            tries = tries + 1
            tap(page.button)
            go("showing")
        elseif timer >= TIMEOUT then
            log(page.name .. ": page didn't open, option 1 [" .. self.option1() .. "]")
            finish()
        end
    end

    local function update_clear()
        if state == nil then
            tries = 1
            tap(ids.CLR)
            go("cleared")
        elseif timer >= SETTLE then
            if blank() then
                finish()
            elseif tries < MAX_TRIES then
                tries = tries + 1
                tap(ids.CLR)
                go("cleared")
            else
                log("stock UFC didn't clear, option 1 [" .. self.option1() .. "]")
                left_open = stock_page()
                finish()
            end
        end
    end

    local function update_switch_off(which)
        local page = PAGES[which]
        if state == nil then
            opened_page, tries = false, 0
            go("open")
        end
        if state == "open" then
            if not read(which) then
                opened_page = true
                tap(page.button)
            end
            go("wait_open")
        elseif state == "wait_open" then
            if read(which) then
                go("settle")
            elseif timer >= TIMEOUT and not revealed then
                revealed = true
                log(page.name .. ": can't read the stock UFC page out of view, showing it")
                go("reveal")
            elseif timer >= TIMEOUT then
                log(page.name .. ": stock UFC page didn't open, can't check it is off")
                finish()
            end
        elseif state == "reveal" then
            if timer >= SETTLE then go("open") end -- look before pressing the button again
        elseif state == "settle" then
            if timer >= SETTLE then
                local _, on = read(which)
                if on then
                    tries = tries + 1
                    tap(ids.ONOFF)
                    go("wait_off")
                else
                    go("close")
                end
            end
        elseif state == "wait_off" then
            local _, on = read(which)
            if not on then
                log(page.name .. " switched off")
                go("close")
            elseif timer >= TIMEOUT and tries < MAX_TRIES then
                go("settle")
            elseif timer >= TIMEOUT then
                log(page.name .. " didn't switch off")
                refused = true
                go("close")
            end
        elseif state == "close" then
            if opened_page then tap(page.button) end
            go("done")
        elseif state == "done" and (timer >= SETTLE or not opened_page) then
            if opened_page and read(which) then self.clear() end -- the button didn't close it
            finish()
        end
    end

    function self.update(dt)
        waited = waited + dt
        if held then
            held_time = held_time + dt
            if held_time >= HOLD then
                press(held, 0)
                held = nil
            end
            return
        end
        if #tasks == 0 then return send_queue(dt) end
        timer = (timer or 0) + dt
        local show = tasks[1]:match("^show (%w+)")
        if show then update_show(show)
        elseif tasks[1] == "clear" then update_clear()
        else update_switch_off(tasks[1]) end
    end

    return self
end
