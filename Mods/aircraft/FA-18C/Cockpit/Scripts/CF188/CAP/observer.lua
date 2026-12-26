-- CF-188 capabilities: what the cockpit shows, as named facts with the time they were read.
--
-- A fact that can't be read right now keeps its last value and its old time. nil means it was
-- never read: unknown, not false. Sources (sources/*.lua) do the reading; this only keeps it.
--
-- Defines the global CF188_Observer(now).

function CF188_Observer(now)
    local self = {}
    local facts = {}

    -- value == nil forgets the fact (the thing it describes is gone).
    function self.set(name, value)
        if value == nil then
            facts[name] = nil
        else
            facts[name] = {value = value, at = now()}
        end
    end

    -- max_age (s), optional: older than that counts as unknown.
    function self.get(name, max_age)
        local f = facts[name]
        if f and (not max_age or now() - f.at <= max_age) then return f.value, f.at end
        return nil
    end

    function self.names()
        local names = {}
        for name in pairs(facts) do names[#names + 1] = name end
        table.sort(names)
        return names
    end

    return self
end
