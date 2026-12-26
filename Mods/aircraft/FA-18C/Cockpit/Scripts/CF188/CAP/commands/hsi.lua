-- CF-188 capabilities: HSI commands. They work the same buttons the pilot would.

local DISPLAYS = {"left", "right", "ampcd"} -- numbered like the press function's displays
local DATA_BUTTON = 10 -- "DATA" on the HSI main menu; something else in its sub-menus

-- Display showing that HSI page right now, AMPCD first.
local function showing(state, page)
    for i = #DISPLAYS, 1, -1 do
        if state.get("hsi.page." .. DISPLAYS[i], 1.5) == page then return i, DISPLAYS[i] end
    end
end

local function hands_off(env)
    if env.stock_ufc_busy() or env.button_busy() then return "another part of the mod is pressing buttons" end
    if env.waypoint and env.waypoint.busy() then return "a waypoint entry is under way" end
end

return {
    -- argument: 0 to 59. The arrows, the route and the retries are ILS/wypt_entry.lua's.
    ["hsi.select_waypoint"] = {
        feature = "hsi.select_waypoint",
        sources = {"left", "right", "ampcd"},
        timeout = 12,
        stable = 0.2,
        check = function(state, number, env)
            if not env.waypoint then return false, "the displays can't be read" end
            if type(number) ~= "number" or number % 1 ~= 0 or number < 0 or number > 59 then
                return false, "not a waypoint from 0 to 59"
            end
            local wait = hands_off(env)
            if wait then return false, wait end
            if not showing(state, "data_wypt") then return false, "no display shows the HSI waypoint page" end
            return true
        end,
        start = function(_, number, env) env.waypoint.go_to(number) end,
        done = function(state, number, since)
            local shown, at = state.get("hsi.waypoint")
            return at ~= nil and at > since and shown == tostring(number)
        end,
        failed = function(state, number, env, since)
            local _, at = state.get("hsi.waypoint")
            if not env.waypoint.busy() and at and at > since then
                return "waypoint " .. tostring(state.get("hsi.waypoint")) .. " is selected"
            end
        end,
    },

    -- HSI main page -> its DATA page. No argument.
    ["hsi.show_waypoint_page"] = {
        feature = "hsi.show_waypoint_page",
        sources = {"left", "right", "ampcd"},
        timeout = 2,
        check = function(state, _, env)
            local wait = hands_off(env)
            if wait then return false, wait end
            if showing(state, "data_wypt") then return false, "it is already shown" end
            if not showing(state, "main") then return false, "no display shows the HSI main menu" end
            return true
        end,
        start = function(state, _, env)
            local display = showing(state, "main")
            env.press(display, DATA_BUTTON, 1)
            return function() env.press(display, DATA_BUTTON, 0) end
        end,
        done = function(state, _, since)
            for _, name in ipairs(DISPLAYS) do
                local page, at = state.get("hsi.page." .. name)
                if page == "data_wypt" and at > since then return true end
            end
            return false
        end,
    },
}
