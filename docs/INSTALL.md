# Installing the F/A-18C ILS VOR Mod

VOR and ILS for the DCS F/A-18C. One package holds everything. How to use it in the cockpit: [GUIDE.md](GUIDE.md).

All paths below are inside your DCS install, for example
`C:\Program Files (x86)\Steam\steamapps\common\DCSWorld\`.

> [!WARNING]
> **This mod breaks DCS's integrity check (IC).** It changes the F/A-18C's own cockpit files, so multiplayer servers that
> enforce the check won't let you in. Uninstall it, or disable it in OvGME, before you join one. Single player and
> servers without the check aren't affected.

## Install, update, remove

Exit DCS first, then:

| To | Do this |
|---|---|
| **Install** | Unzip the package and double-click **`Install.cmd`** |
| **Update**, or repair after a DCS update | Run **Update ILS VOR Mod** from the Windows Start menu, or **`Update.cmd`** in the package |
| **Remove** | Double-click **`Uninstall.cmd`**, or Windows Settings > Apps > **ILS VOR Mod for DCS F/A-18C** > Uninstall |

### The updater

It asks GitHub for the newest published release and compares it with the version you have. If there is a newer one, it shows
what is new and asks before it changes anything. Then it downloads the package, checks it, and runs its installer.

- It keeps your steering circle choice, key binds and UFC binds.
- If you already have the newest version, but a DCS update undid part of the mod, it offers to put that back.
- It only looks when you run it, and sends nothing about you or your PC beyond what any download does.
- Versions 1.0.0 and 1.0.1 came without it. Download the new package once and run `Install.cmd` over the old version.
- With OvGME it only tells you that there is a new version. See [With OvGME](#with-ovgme).
- Prefer to do it by hand? Download the new package and run `Install.cmd`. That does the same.

### Good to know

The package is `FA-18C-ILS-VOR-Mod-<version>.zip` on the repository's Releases page.

- Windows may warn about an unknown publisher, because the files aren't signed. Choose **More info**, then
  **Run anyway**, if you got them from this repository.
- It finds DCS by itself (Steam or standalone). If it can't, run `install.ps1 -DcsPath "D:\path\to\DCS World"`
  from PowerShell.
- It checks the stock files before it changes anything, and stops if one isn't as expected.
- If the DCS folder needs administrator rights, Windows asks for them.
- Removing puts every stock file back byte for byte, moves your UFC and course switch binds back, and deletes the
  mod's files and backups. A backup stays only if the file was changed by something else meanwhile.
- The Settings entry works without the package folder.

**Steering circle.** Experimental and untested in this version. The installer asks if you want the F-16 style steering circle, which the real Hornet doesn't
have. Everything else is the same with and without it. Run `Install.cmd` again to change your answer. Pressing Enter keeps what you have. `-SteeringCircle On` or
`-SteeringCircle Off` skips the question.

Options of `Update.cmd`: `-Yes` installs without asking, `-DryRun` only looks. Options of `Install.cmd`: `-NoKeybinds` skips the optional key binds, `-DryRun` shows what would change.

**UFC buttons on HOTAS, keyboard or a WinWing UFC.** Bound UFC buttons normally go straight to the
stock UFC and would skip the ILS page. The installer points the UFC function, option and keypad
binds, and the course switch's, at the mod's device instead, and renames your existing binds in
`Saved Games\DCS\Config\Input\FA-18C_hornet\*\*.diff.lua` so they keep working (a
`.cf188-backup` of each file is kept). Uninstall moves them back. Use `-NoBindMigration` to leave
Saved Games alone, or `-SavedGamesPath` if yours is somewhere unusual.

## With OvGME

Use this instead of `Install.cmd`, not on top of it. OvGME needs its own archives, which you make on your PC:

1. If the mod is installed, run `Uninstall.cmd`.
2. Unzip the package and double-click **`Make-OvGME.cmd`**. It writes two archives next to itself, and
   changes nothing in the DCS folder. Each is the whole mod:
   - **`FA-18C-ILS-VOR-Mod.zip`**: without the steering circle. Closest to the real jet.
   - **`FA-18C-ILS-VOR-Mod-Steering-Circle.zip`**: the same, plus the F-16 style steering circle on the HUD (experimental, untested).

   Both show the ILS dot, course line and `CSEL` on the HSI.
3. In OvGME, choose a configuration whose root folder is your DCS World **install** folder, not Saved Games.
4. **Mods > Import mods**, pick the archive you want (or both), then **enable only one**. Keep the zips' names: OvGME
   refuses an archive that is called differently from the folder in it.

| When | Do this |
|---|---|
| Before a DCS update | Disable the mod in OvGME. Otherwise OvGME later puts back old DCS files |
| After a DCS update, or for a new version of the mod | Disable it, run `Make-OvGME.cmd` again, import the new archives |
| Before a server with an integrity check | Disable it |
| To change the steering circle | Disable the one you have, then enable the other |

**Why isn't it a ready-made download?** The mod adds lines to eight DCS files, and OvGME can only replace whole files. The
archives therefore hold copies of your own DCS files with those lines in. They fit your DCS version, and they belong to
Eagle Dynamics, so please don't share the archives.

- **Don't import the downloaded package itself** (`FA-18C-ILS-VOR-Mod-<version>.zip`). OvGME may accept it, but the lines are missing, so
  the mod won't do anything.
- **Other mods that change the same files:** enable them first, then make the archives, and enable ours last. Disable
  it first.
- **UFC binds:** `Make-OvGME.cmd` saves each of your UFC and course switch binds a second time, for the mod's device, so they work with the mod
  on and off. It keeps a `.cf188-backup` of each file. If you change binds later and some are missing after you
  switch the mod on or off, disable it and run `Make-OvGME.cmd` again. `-NoBindMigration` leaves them alone.
- `Install.cmd` and `Uninstall.cmd` stop if OvGME has the mod enabled.

## What the installer changes (manual install)

Every added block sits between `-- CF188-MOD BEGIN <id>` and `-- CF188-MOD END <id>` lines.
Before it adds lines to a stock file it saves `<file>.cf188-backup` next to it.

### 1. Copy the mod files

From the package:

| From | To |
|---|---|
| `Mods\aircraft\FA-18C\bin\CF188_Core.dll` | `Mods\aircraft\FA-18C\bin\CF188_Core.dll` |
| `Mods\aircraft\FA-18C\Cockpit\Scripts\CF188\` | `Mods\aircraft\FA-18C\Cockpit\Scripts\CF188\` |

For the optional steering circle, set `steering_circle = true` in `CF188\options.lua`.

### 2. Declare the device: `Cockpit\Scripts\devices.lua`

Add this as the **last** line. Never insert it higher up: that would shift every
device id after it and break exports such as DCS-BIOS.

```lua
devices["CF188_ILS"]                = counter()
```

### 3. Create the device: `Cockpit\Scripts\device_init.lua`

Add next to the other `creators[...]` entries (anywhere before the end of the file):

```lua
creators[devices.CF188_ILS] = {"avLuaDevice", LockOn_Options.script_path.."CF188/ILS/ils_device.lua"}
```

### 4. UFC overlay page: `Cockpit\Scripts\UFC\indicator\UFC_init.lua`

Add these three lines at the **end** of the file:

```lua
page_subsets[id_pagesubset.MAIN] = LockOn_Options.script_path.."CF188/UFC/cf188_ufc_stock_page.lua"
page_subsets[1] = LockOn_Options.script_path.."CF188/UFC/cf188_ufc_ils_page.lua"
pages[id_Page.PAGE_MAIN] = {id_pagesubset.MAIN, 1}
```

### 5. UFC buttons: `Cockpit\Scripts\clickabledata.lua`

Add this as the **last** line of the file:

```lua
dofile(LockOn_Options.script_path.."CF188/UFC/clickables_patch.lua")
```

This routes the UFC function buttons, option buttons and keypad through the CF188 device.
It passes every press it doesn't use straight on to the stock UFC.

### 6. Key binds (optional): `Input\FA-18C\keyboard\default.lua` (and `joystick\default.lua`)

Paste this just above the final `return res`:

```lua
join(res.keyCommands, {
    {down = 10001, cockpit_device_id = devices.CF188_ILS, value_down = 1.0, name = _('ILS Power Toggle'),      category = _('Land Navigation')},
})
```

For the joystick file, use `res.keyCommands` the same way (the joystick profile uses the same table).

### 7. HSI, HUD and ADI: `Cockpit\Scripts\Multipurpose_Display_Group\Common\indicator\Common_init.lua`

Add this as the **last** line of the file:

```lua
dofile(LockOn_Options.script_path.."CF188/common_init_patch.lua")
```

### 8. SARI needles: `Cockpit\Scripts\mainpanel_init.lua`

Add this as the **last** line of the file:

```lua
pcall(dofile, LockOn_Options.script_path.."CF188/mainpanel_patch.lua")
```

## Check that it works

Fly the [practice approach](GUIDE.md#land-on-an-ils-runway) at Batumi. If nothing happens, open
`Saved Games\DCS\Logs\dcs.log` and search for `CF188_ILS`:

- `loaded CF188_Core <version>`: the mod is running.
- `package.loadlib failed`: the DLL is missing or in the wrong folder.
- `0 ILS and`: the map's beacons failed to load.
- No `CF188_ILS` at all, and the UFC doesn't respond: the `clickabledata.lua` line is in, but the device isn't
  declared or created (steps 2 and 3).
