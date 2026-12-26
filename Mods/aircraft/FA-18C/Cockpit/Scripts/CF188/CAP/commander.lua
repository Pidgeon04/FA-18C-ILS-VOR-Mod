-- CF-188 capabilities: carries out one command at a time and checks the result on the displays.
-- Sending a press is not success: a command is "confirmed" only when a reading made after it
-- shows the expected state. Nothing is ever repeated here, so a toggle can't be flipped back.
--
-- A command (commands/*.lua) is a table:
--   feature    id of its registry entry, which decides if it may be used
--   sources    names of the sources to read every frame meanwhile (optional)
--   timeout    s
--   stable     how long the expected state must hold, s (optional)
--   check(state, argument, env)  -> true, or false and why not. Must not press anything.
--   start(state, argument, env)  does it. May return a function to call after HOLD s (the release).
--   done(state, argument, since) -> true once the reading shows it. since: time it was started.
--   failed(state, argument, env, since) -> a reason, to stop waiting early (optional)
--
-- Results: "confirmed", "failed", "timeout", "refused", "unsupported", "dry run".
-- Defines the global CF188_Commander.

local HOLD = 0.1 -- s, how long a button is held

function CF188_Commander(options)
    local self = {}
    local state, registry, env, config, now, log =
        options.state, options.registry, options.env, options.config, options.now, options.log
    local commands = {}
    local job

    function self.add(name, command) commands[name] = command end
    function self.busy() return job ~= nil end
    function self.sources() return job and job.command.sources or {} end

    local function report(name, argument, status, reason, on_result)
        log(string.format("command %s(%s): %s%s", name, tostring(argument), status, reason and ", " .. reason or ""))
        if on_result then on_result(status, reason) end
        return status, reason
    end

    local function finish(status, reason)
        local j = job
        job = nil
        if j.release then j.release() end
        report(j.name, j.argument, status, reason, j.on_result)
    end

    -- Returns "started" and calls on_result(status, reason) later, or returns the refusal.
    function self.request(name, argument, on_result)
        local function no(status, reason) return report(name, argument, status, reason, on_result) end
        local command = commands[name]
        if not command then return no("unsupported", "no such command") end
        local usable, why = registry.may_command(command.feature, config.allow_unflown)
        if not usable then return no("unsupported", why) end
        if job then return no("refused", job.name .. " is still running") end
        local ok, reason = command.check(state, argument, env)
        if not ok then return no("refused", reason) end
        if config.dry_run then return no("dry run") end
        job = {name = name, command = command, argument = argument, on_result = on_result, since = now()}
        log(string.format("command %s(%s): started", name, tostring(argument)))
        job.release = command.start(state, argument, env)
        return "started"
    end

    function self.update()
        if not job then return end
        local elapsed = now() - job.since
        if job.release then
            if elapsed < HOLD then return end
            local release = job.release
            job.release = nil
            release()
        end
        local command = job.command
        if command.done(state, job.argument, job.since) then
            job.held = job.held or now()
            if now() - job.held >= (command.stable or 0) then finish("confirmed") end
            return
        end
        job.held = nil
        local reason = command.failed and command.failed(state, job.argument, env, job.since)
        if reason then return finish("failed", reason) end
        if elapsed >= command.timeout then finish("timeout", "the displays never showed it") end
    end

    -- Lets go of a held button and drops the job, for when something broke.
    function self.abort(reason)
        if job then finish("failed", reason) end
    end

    return self
end
