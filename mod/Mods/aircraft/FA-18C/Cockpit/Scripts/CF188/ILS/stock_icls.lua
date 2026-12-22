-- CF-188: watches and works the stock carrier ILS (ICLS) and TACAN pages, so that only one of
-- the two ILS systems, and only one of VOR and TACAN, is on at a time, and clears the stock UFC
-- when our page closes. ED gives scripts no access to those devices, so this works the way a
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
    local tasks = {}             -- what is left to do: "ICLS", "TACAN" (switch off) or "clear"
    local state, timer, tries    -- step within tasks[1], nil = not started
    local opened_page
    local queue = {}             -- pilot presses that arrived in the meantime
    local last_on = false        -- carrier ILS when its page was last open
    local revealed = false       -- stock text back in view, for a second try at reading it

    -- How to know each page (its option 1) and how to open it.
    local PAGES = {
        ICLS = {option1 = "CHNL", button = ids.ILS, name = "carrier ILS"},
        TACAN = {option1 = "T/R", button = ids.TCN, name = "TACAN"},
    }

    local function ufc_text()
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

    -- The stock element comes first in the list; our page reuses the names after it.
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

    -- Only meaningful while our page shows nothing itself.
    local function blank()
        local text = ufc_text()
        for i = 1, 5 do
            if field(text, "UFC_OptionDisplay" .. i) ~= "" then return false end
        end
        return field(text, "UFC_ScratchPadNumberDisplay") == ""
    end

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

    function self.busy() return #tasks > 0 end

    -- Pilot presses wait here while we are using the stock UFC.
    function self.enqueue(command, value) queue[#queue + 1] = {command, value} end

    function self.switch_off() add("ICLS") end
    function self.switch_off_tacan() add("TACAN") end

    -- Clears whatever page the stock UFC has open, by pressing CLR.
    function self.clear() add("clear") end
    -- True until that is done: the stock text stays out of sight, so it doesn't flash up.
    function self.clearing()
        for _, task in ipairs(tasks) do
            if task == "clear" then return true end
        end
        return false
    end

    local function finish()
        state = nil
        revealed = false
        table.remove(tasks, 1)
        if #tasks > 0 then return end
        local waiting = queue
        queue = {}
        for _, p in ipairs(waiting) do press(p[1], p[2]) end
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
                go("close")
            end
        elseif state == "close" then
            if opened_page then tap(page.button) end
            go("done")
        elseif state == "done" then
            finish()
        end
    end

    function self.update(dt)
        if held then
            held_time = held_time + dt
            if held_time >= HOLD then
                press(held, 0)
                held = nil
            end
            return
        end
        if #tasks == 0 then return end
        timer = (timer or 0) + dt
        if tasks[1] == "clear" then update_clear() else update_switch_off(tasks[1]) end
    end

    return self
end
