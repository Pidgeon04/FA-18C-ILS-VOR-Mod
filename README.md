# F/A-18C ILS VOR Mod: land navigation for the DCS Hornet

Find an airfield with **VOR**, and land on its runway with **ILS**. The stock DCS F/A-18C can do neither: it only has TACAN
and the carrier ILS (ICLS).

> [!WARNING]
> **This mod breaks DCS's integrity check (IC).** It changes the F/A-18C's own cockpit files, so multiplayer servers that
> enforce the check won't let you in. Uninstall it, or disable it in OvGME, before you join one. Single player and
> servers without the check aren't affected.

It is based on the VOR/ILS receiver that Canadian and Australian Hornets had, fitted into the displays the DCS jet already
has. It isn't an exact copy, so some pages and buttons
[differ from the real jet](docs/GUIDE.md#how-it-differs-from-the-real-cf-18).

**New here? Read the [pilot guide](docs/GUIDE.md)**, from tuning to landing. [Page by page](docs/PAGES.md) has a picture of every
UFC, HSI and HUD page and explains each part.

**Found a problem, or have an idea?** See [Problems and ideas](#problems-and-ideas).

![The UFC with the land ILS page open](docs/images/ufc-ils-page.svg)

## What you get

| Feature | In short |
|---|---|
| **VOR** | Bearing, distance and a course line to a ground beacon, shown like TACAN. The HSI's `ILS` button reads `VOR` while you use it |
| **Land ILS** | Needles on the HUD and the SARI, the standby attitude indicator, that lead you down to a runway |
| **ILS data on the HSI** | Distance and ident of the ILS station |
| **ILS course line** | A dot on the HSI marks the ILS station, and the course you set is drawn as a line with an arrow through it |
| **Courses for ILS, VOR and TACAN** | Box one on the HSI, then set its course with the cockpit's course switch. [How it works](docs/GUIDE.md#set-a-course-for-ils-vor-or-tacan) |
| **Back course approaches** | **Not fully tested.** `BC` on the HUD, and a needle you steer towards as usual |
| **Waypoint by number** | On the HSI DATA page, hold **WYPT** or a waypoint arrow, and type a number on the UFC. The mod presses the arrow for you until it gets there |

The carrier ILS and TACAN still work. TACAN can stay on beside the VOR or the ILS, and the HSI shows both.

![The HUD on an ILS approach](docs/images/hud-ils-needles.svg)

*On the HUD: the needles, the dots that show how far off the centreline you are, and the distance and ident of the station.
Everything is green in the jet. Yellow marks what the mod adds.*

## Install

You need DCS World for Windows with the F/A-18C module.

1. Close DCS.
2. Download `FA-18C-ILS-VOR-Mod-<version>.zip` from [Releases](../../releases) and unzip it.
3. Double-click **`Install.cmd`**. When it asks about the optional steering circle, answer **N** for the mod as shown here.
   [What that option is](docs/GUIDE.md#steering-circle-optional).

**Using OvGME?** Double-click `Make-OvGME.cmd` instead. It makes the mod archives from your own DCS files. Import and
enable **`FA-18C-ILS-VOR-Mod.zip`**, and only that one. [How to use it](docs/INSTALL.md#with-ovgme).

**Update:** close DCS and run **Update ILS VOR Mod** from the Windows Start menu, or `Update.cmd`. It looks for a new release, asks, and installs it.
A DCS update can undo the mod's changes, and this puts them back too. (With OvGME, see the link above.)
**Remove:** double-click **`Uninstall.cmd`**, or use Windows Settings > Apps. Your stock files are put back.

More detail: [docs/INSTALL.md](docs/INSTALL.md).

## First approach in two minutes

At Batumi (Caucasus), about 12 NM out for runway 13, at 2,500 ft:

1. On the UFC, press **ILS**, then **ON/OFF**. `ON` appears.
2. Type `11030`, press **ENT**. If you used VOR before, press option button 2 (**ILS**) first.
3. On the HSI, press the button beside **ILS**. A box appears around it.
4. Hold the course switch for a second, type the runway course `126`, press **ENT**. The HSI shows it
   as a line through the dot that marks the ILS station.
5. Fly towards the needles on the HUD. Where they cross is the way down to the runway.

## Known limits

- **Back course approaches haven't been fully tested.** Don't rely on them yet.
- Not checked in the jet yet: marker beacon cues, the ILS bars on
  the DDI's attitude page (ADI), the HSI's ILS button on the left DDI, and the OvGME archives.
- The glideslope is always 3 degrees, because the DCS map data gives no angle. The PAPI lights beside a runway are DCS's,
  and can show a different angle.
- Going to a waypoint steps through the ones in between, up to about 4 seconds. Mark points can't be typed.
- Last flown with DCS 2.9.34.31370. A later DCS update may need a new version of the mod.

## Problems and ideas

- **Something doesn't work, or you have an idea?** [Open an issue](../../issues/new/choose). A short form asks for what we need.
- **You like flying approaches?** Test something from the list above, and tell us how it went.

The mod is free to use, but its source code isn't published, so please don't send pull requests.

### Help wanted: jump straight to a waypoint

Waypoint by number works by pressing the HSI's waypoint arrow for you, about ten times a second, the shorter way round.
The numbers in between flash by, and a long jump takes up to about 4 seconds.

**Do you know a way to select a waypoint directly in the DCS F/A-18C from a cockpit Lua script?** For example a command
or parameter that takes the waypoint's number. We only found commands that go one up or one down. If you know of one,
please [open an issue](../../issues/new/choose).

## More

- [Pilot guide](docs/GUIDE.md): how to use everything, and what to check when something doesn't work
- [Page by page](docs/PAGES.md): a picture of every page, and what each part does
- [Changelog](CHANGELOG.md): what changed in each version
- [Installing](docs/INSTALL.md): options, and what the installer changes

## Licence

Free to use, but not to share elsewhere or to change and publish: see the [licence](LICENSE). Not made or endorsed by Eagle Dynamics. No Eagle Dynamics files are included.
