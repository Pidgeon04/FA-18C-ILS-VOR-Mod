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

**Found a problem, or want to add something?** You are welcome to: see [Join in](#join-in).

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
| **Steering circle** (optional) | **Experimental and untested.** A circle on the HUD to fly into, as in the F-16. The real Hornet doesn't have it |

The carrier ILS and TACAN still work. TACAN can stay on beside the VOR or the ILS, and the HSI shows both.

## Install

You need DCS World for Windows with the F/A-18C module.

1. Close DCS.
2. Download `FA-18C-ILS-VOR-Mod-<version>.zip` from [Releases](../../releases) and unzip it.
3. Double-click **`Install.cmd`**. It asks "Add the steering circle?":

| Your answer | What you get |
|---|---|
| **N**, closest to the real jet | ILS needles on the HUD, and the ILS station dot, course line and `CSEL` on the HSI |
| **Y**, F-16 style, experimental | All of that, and a circle on the HUD to fly into. The UFC asks for the course after the frequency |

Pressing Enter keeps what you have. On a first install that is **N**.

> [!CAUTION]
> The steering circle is **experimental and untested** in this version. Don't rely on it for an approach: check it against
> the needles.

**Using OvGME?** Double-click `Make-OvGME.cmd` instead. From your own DCS files, it makes two mod archives to
import. Each one is the whole mod, so **enable only one**:

| Archive | What it installs |
|---|---|
| `FA-18C-ILS-VOR-Mod.zip` | The whole mod, **without** the steering circle. Closest to the real jet |
| `FA-18C-ILS-VOR-Mod-Steering-Circle.zip` | The same, **plus** the F-16 style steering circle on the HUD |

Both show the ILS dot, course line and `CSEL` on the HSI. [How to use them](docs/INSTALL.md#with-ovgme).

**Update:** close DCS and run **Update ILS VOR Mod** from the Windows Start menu, or `Update.cmd`. It looks for a new release, asks, and installs it.
A DCS update can undo the mod's changes, and this puts them back too. (With OvGME, see the link above.)
**Change your mind about the steering circle:** run `Install.cmd` again.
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

**With the optional steering circle**, the UFC asks for the runway course after step 2: type `126`, press **ENT**.
That sets the HSI's course line too, so skip step 4. Then fly the velocity vector into the circle.

![What the steering circle looks like in four situations](docs/images/hud-steering.svg)

## Known limits

- **Back course approaches haven't been fully tested.** Don't rely on them yet.
- Not checked in the jet yet: the steering circle together with the ILS course line, marker beacon cues, the ILS bars on
  the DDI's attitude page (ADI), the HSI's ILS button on the left DDI, and the OvGME archives.
- The glideslope is always 3 degrees, because the DCS map data gives no angle.
- Going to a waypoint steps through the ones in between, up to about 4 seconds. Mark points can't be typed.
- Last flown with DCS 2.9.34.31370. A later DCS update may need a new version of the mod.

## Join in

This is an open project, and **you are invited to add to it**. Take an idea of your own or one from the
[issues](../../issues), build it, and send a pull request. You don't need to ask first.

- **Something doesn't work, or you have an idea?** [Open an issue](../../issues/new/choose). A short form asks for what we need.
- **You like flying approaches?** Test something from the list above, and tell us how it went.
- **You want to build something?** [CONTRIBUTING.md](CONTRIBUTING.md) explains how, and the few rules there are.

### Help wanted: jump straight to a waypoint

Waypoint by number works by pressing the HSI's waypoint arrow for you, about ten times a second, the shorter way round.
The numbers in between flash by, and a long jump takes up to about 4 seconds.

**Do you know a way to select a waypoint directly in the DCS F/A-18C from a cockpit Lua script?** For example a command
or parameter that takes the waypoint's number. We only found commands that go one up or one down. If you know of one,
please [open an issue](../../issues/new/choose).

## More

- [Pilot guide](docs/GUIDE.md): how to use everything, and what to check when something doesn't work
- [Page by page](docs/PAGES.md): a picture of every page, and what each part does
- [Contributing](CONTRIBUTING.md): how to send a change
- [Changelog](CHANGELOG.md): what changed in each version
- [Installing](docs/INSTALL.md): options, and what the installer changes
- [Development](docs/DEVELOPMENT.md): how it works, building, testing and making a release

## Licence

[MIT](LICENSE). Not made or endorsed by Eagle Dynamics. No Eagle Dynamics files are included.
