-- CF-188: the ILS needles on the SARI, the standby attitude indicator.
--
-- Land ILS on and received, boxed on the HSI or not: the same deflections as on the HUD. Otherwise the needle
-- goes where the stock jet wants it: the carrier ILS, or out of sight. See mainpanel_patch.lua.
local ARGS = dofile(LockOn_Options.script_path .. "CF188/ILS/sari_args.lua")

local FULL_TRAVEL = 0.7 -- of the needle's reach at full deflection, so that it stays in view (our choice)
local OUT_OF_SIGHT = 1  -- the horizontal needle was seen at the top with the carrier ILS off

local M = {}

function M.new(get_argument, log)
    local vertical, horizontal = get_param_handle(ARGS.vertical.param), get_param_handle(ARGS.horizontal.param)
    local source, stock_seen

    local function stock()
        local v = get_argument and get_argument(ARGS.vertical.spare) or 0
        local h = get_argument and get_argument(ARGS.horizontal.spare) or 0
        -- Both exactly 0 means that nothing moves the spare arguments. Never show that: centred
        -- needles would say "on course".
        if v == 0 and h == 0 then return OUT_OF_SIGHT, OUT_OF_SIGHT end
        if not stock_seen then
            stock_seen = true
            log(string.format("SARI: stock needles can be read, %+.2f %+.2f", v, h))
        end
        return v, h
    end

    local self = {}

    -- shown: land ILS on. out: the receiver's output, or nil.
    function self.update(out, shown)
        local v, h = stock()
        local loc, gs = shown and out and out.loc_valid, shown and out and out.gs_valid
        -- Fly to the needles: right of course is needle left, above the glide path is needle low.
        if loc then v = -out.loc * FULL_TRAVEL end
        if gs then h = -out.gs * FULL_TRAVEL end
        vertical:set(v)
        horizontal:set(h)
        local now = (loc and "land" or "stock") .. "/" .. (gs and "land" or "stock")
        if now ~= source then
            source = now
            log(string.format("SARI needles left-right/up-down: %s, %+.2f %+.2f", now, v, h))
        end
    end

    return self
end

return M
