-- CF-188: ILS command steering, modelled on the F-16's (CMD STRG on its T-ILS page). The real
-- Hornet doesn't have it. Works out the steering circle and the heading caret that
-- HUD/cf188_hud_ils.lua draws:
--   circle  fly the velocity vector into it. Sideways it turns onto the localizer, at 45 degrees
--           at most, and rolls out on the typed course. Up and down it steers only once the
--           glideslope has been met; until then it stays level with the velocity vector.
--   tick    on top of the circle: up and down steering is on. An X over it: glideslope lost.
--   caret   under the heading scale: ground track to the typed course, so wind is allowed for.
-- Flying in on the back course (out.back_inbound) it steers left and right only. The course may be
-- the runway's ILS course or the one flown in on.
-- As in the F-16 all of it follows the course the pilot typed, right or wrong. The needles don't.
-- How strongly the circle steers is our own choice; the F-16's numbers aren't published.
--
-- dofile'd by ils_device.lua; defines the global CF188_IlsSteering.

local INTERCEPT_MAX = 45    -- degrees, F-16 manual: intercept the localizer at no more than this
local LOC_TIME, GS_TIME = 15, 8 -- s in which the circle takes out an error
local FULL_TRACK, FULL_PATH = 10, 3 -- degrees of track and flight path that move the circle all the way
local CAPTURE = 0.3         -- glideslope needle this close to the centre: met
local STEEPEST = 6          -- degrees down
local CARET_RANGE = 14      -- degrees either side that fit on the heading scale
local SMOOTH = 0.3          -- s, as the needles

local function wrap180(d) return (d + 180) % 360 - 180 end
local function limit(v, max) return math.max(-max, math.min(max, v)) end

function CF188_IlsSteering()
    local self = {}
    local P = {}
    for _, n in ipairs({"SHOW", "X", "Y", "TICK", "CROSS", "CARET"}) do
        P[n] = get_param_handle("CF188_ILS_CMD_" .. n)
        P[n]:set(0)
    end
    local x, y = 0, 0
    local met = false     -- the glideslope has been met on this approach
    local shown = false

    -- Errors in degrees: turn right by, climb by. out: core.update(); track magnetic, path up.
    function self.solve(out, course, track, path, speed)
        speed = math.max(speed, 60)
        local right = out.ground_nm * 1852 * math.sin(math.rad(out.loc_deg))
        local intercept = limit(math.deg(math.atan(right / (speed * LOC_TIME))), INTERCEPT_MAX)
        local above = out.gs_nm * 1852 * math.sin(math.rad(out.gs_deg))
        if out.back_inbound then return wrap180(course - intercept - track), 0 end
        local down = out.glide_deg + math.deg(math.atan(above / (speed * GS_TIME)))
        return wrap180(course - intercept - track), -math.max(0, math.min(STEEPEST, down)) - path
    end

    -- on: ILS boxed and STRG on; course: as typed, nil until then
    function self.update(dt, on, out, course, track, path, speed)
        local show = on and course and out and out.loc_valid and (out.back_inbound or not out.back_course) and speed > 5
        P.SHOW:set(show and 1 or 0)
        if not show then
            shown, met = false, false
            P.TICK:set(0)
            P.CROSS:set(0)
            return
        end
        if out.back_inbound then
            met = false
            -- out.course_deg is on the map's grid, close enough to magnetic to tell the two ends apart.
            if math.abs(wrap180(course - out.course_deg)) < 90 then course = wrap180(course + 180) end
        end
        if out.gs_valid and math.abs(out.gs) <= CAPTURE then met = true end
        local turn, climb = self.solve(out, course, track, path, speed)
        local to_x = limit(turn / FULL_TRACK, 1)
        local to_y = met and out.gs_valid and limit(climb / FULL_PATH, 1) or 0
        local k = shown and math.min(1, dt / SMOOTH) or 1
        x, y, shown = x + (to_x - x) * k, y + (to_y - y) * k, true
        P.X:set(x)
        P.Y:set(y)
        P.TICK:set(met and 1 or 0)
        P.CROSS:set(met and not out.gs_valid and 1 or 0)
        P.CARET:set(limit(wrap180(course - track), CARET_RANGE))
    end

    return self
end
