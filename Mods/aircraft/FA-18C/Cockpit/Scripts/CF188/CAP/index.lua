-- CF-188 capabilities: the files that make them up. Adding a feature means adding files here;
-- host.lua, registry.lua, observer.lua and commander.lua stay as they are.
return {
    registry = {"registry/hsi_interfaces.lua", "registry/hsi_features.lua"},
    sources = {"sources/hsi.lua", "sources/ufc.lua"},
    commands = {"commands/hsi.lua"},
    behaviors = {"behaviors/state_log.lua"},
}
