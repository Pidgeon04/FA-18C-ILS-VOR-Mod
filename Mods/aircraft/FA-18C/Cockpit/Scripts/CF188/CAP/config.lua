-- CF-188 capabilities: what is switched on. Edit and restart the mission.
return {
    -- Off: nothing the pilot uses needs them yet. Switch on to develop or to look into a problem.
    enabled = false,
    -- Behaviours by name (files in behaviors/). state_log writes changes of the HSI to dcs.log.
    behaviors = {state_log = true},
    -- Commands whose registry entry has not been proven in flight are refused unless this is true.
    allow_unflown = false,
    -- Log what a command would do instead of doing it.
    dry_run = false,
}
