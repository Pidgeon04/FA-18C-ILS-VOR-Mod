# Development

## How it works

```
map beacons.lua ──► ils_device.lua (avLuaDevice, cockpit Lua)
                        │  package.loadlib
                        ▼
                    CF188_Core.dll (C++ core)
                        │  deviation, flags, course, range
                        ▼
                    cockpit parameters CF188_ILS_*
                        │
                        ▼
                    HUD / HSI / UFC / ADI indicator files
```

- **C++ core** (`src/core`): the receiver model. Tuning, pairing localizer and glideslope,
  coverage, needle deflection, damping, power, VOR, and the state machine of the UFC page. Tested without DCS.
- **Lua binding** (`src/lua`): exposes the core as a Lua 5.1 module (`luaopen_cf188_core`),
  linked against DCS's own `bin/lua.dll`.
- **Cockpit Lua** (`mod/`): the avLuaDevice that loads the DLL, feeds it the map's beacons and own-ship
  position, handles key binds and publishes the results.
- **Steering** (`CF188/ILS/ils_steering.lua`): the circle and heading caret. Optional: the installer writes the
  pilot's choice to `CF188/options.lua`, and without it the UFC page has no `CRS` and `STRG`. The ILS course
  line and `CSEL` on the HSI (`vor_nav.lua`) are always there, and share one course with the circle.
- **Carrier ILS** (`CF188/ILS/stock_icls.lua`): the device can't reach it directly, so it reads and
  presses the stock UFC behind our page. The carrier ILS coming on is noticed while its UFC page is open.
  It also clears the stock UFC when our page opens, so that anything that shows up there later was put there by DCS,
  and our page closes for it.
- **Course switch**: clicks and key binds come to our device under numbers of our own (10011, 10012), as the left DDI's
  clash with the UFC's. A press that sets a VOR or ILS course stays with us, the others go on to DCS.
- **TCN, WYPT, VOR and ILS** (`CF188/ILS/stock_steering.lua`): keeps only one of them boxed on the HSI, so there is one
  course line. TACAN itself is left alone, and its data and the VOR's or ILS's show together.
- Full needle travel is `FULL_SCALE_DI` in `CF188/HUD/cf188_hud_ils.lua`.

In the jet, the mod only uses public interfaces: the Lua C API, cockpit parameters and the map's beacon data.
It doesn't open or patch ED's binaries.

## Build

### Windows (the real DLL)

Needs Visual Studio 2022 or newer with **Desktop development with C++** (includes CMake).

Double-click **`Build.cmd`**. It compiles, runs the tests, writes the installer to `package\` and
offers to install it. By hand:

```bat
cmake -S . -B build -A x64
cmake --build build --config Release
ctest --test-dir build -C Release
```

The pictures in [PAGES.md](PAGES.md) come from `python3 tools/draw-pages.py`. Run it again when a page changes.

Every push also builds on GitHub Actions. The `CF188-Mod` artifact of a run is the package.

### Linux / WSL (tests only)

```sh
sudo apt-get install -y cmake g++ liblua5.1-0-dev lua5.1
cmake -S . -B build && cmake --build build -j && ctest --test-dir build
```

## Try a change in the jet

1. **Fully exit DCS** (Windows locks a loaded DLL), run `Build.cmd`, answer Y, start DCS.
2. Lua changes go the same way. The C++ part is skipped when nothing changed.
3. Logs: `Saved Games\DCS\Logs\dcs.log`, search `CF188_ILS`.
4. Crashes: Visual Studio > Debug > Attach to Process > `DCS.exe`, with the `.pdb` next to the DLL.

## Make a release

1. Set `kVersion` in `src/lua/cf188_core.cpp`, and add a `## [<version>] - <date>` section to `CHANGELOG.md`.
2. Merge to `main`. GitHub Actions builds, tests and prepares a **draft** release with the zip and that section
   as its notes. Merging again before it is published refreshes the draft.
3. Check the draft on the Releases page, then press **Publish release**. That creates the `v<version>` tag.
   Nothing is published by itself.

From then on, the pilots' updater (`install.ps1 -Update`) offers that release. It takes GitHub's "latest" release, so not a
draft or a pre-release, and needs a tag like `v1.2.3`, exactly one `.zip` attached, and the same version in its `version.txt`.
The workflow above makes them that way.

## Repository rules

- Never commit ED game files or other mods' files. Stock-file edits are documented as snippets in `docs/`.
- `reference/` is git-ignored for local copies of reference material.

## HSI capabilities (`CF188/CAP`)

[HSI-CAPABILITIES.md](HSI-CAPABILITIES.md) lists what the mod can do with the HSI, what each item
stands on, and whether that was seen working in the jet or only inferred.

It is switched off as installed, because nothing the pilot uses needs it yet. Set `enabled = true` in
`CAP/config.lua` to work on it: it then reads the three displays about twice a second and writes changes to
`dcs.log` (search `CAP state`). It presses nothing by itself. If it fails it stops itself, and the VOR/ILS
receiver carries on.

- `CAP/registry/`: the features and the interfaces they stand on. A command is refused unless its
  feature is marked `flown`.
- `CAP/sources/`: reads displays into named facts. A fact nobody could read is unknown, not false.
- `CAP/commands/`: presses buttons, then waits for a new reading that shows the result.
- `CAP/behaviors/`: reacts to facts and asks for commands.

**To add something:** write the registry entry, then a source, command or behaviour file, and list
the files in `CAP/index.lua`. Then run `lua5.1 tools/registry.lua doc` and the tests.

**After a DCS update:** this looks up every name and number the registry relies on:

```sh
lua5.1 tools/registry.lua check "<DCS>/Mods/aircraft/FA-18C/Cockpit/Scripts"
```
