# CF-188 Mod: upgraded avionics for the DCS F/A-18C

Adds a land ILS and a VOR receiver to the DCS World F/A-18C. The stock jet only has the carrier ILS (ICLS).

**This is an avionics upgrade, not an exact copy of the CF-18.** It is based on the equipment Canadian and Australian
Hornets had, fitted into the displays the DCS jet already has. Some pages and buttons
[differ from the real jet](docs/GUIDE.md#how-it-differs-from-the-real-cf-18).

**New here? Read the [pilot guide](docs/GUIDE.md).** It explains every button, from tuning to landing.

![The UFC with the land ILS page open](docs/images/ufc-ils-page.svg)

## What you get

| Feature | In short |
|---|---|
| **Land ILS** | Needles on the HUD that lead you down to a runway |
| **ILS course line** | A dot on the HSI marks the ILS station, and the course you set is drawn as a line with an arrow through it |
| **VOR** | Bearing, distance and a course line to a ground beacon, shown like TACAN. The HSI's `ILS` button reads `VOR` while you use it |
| **Courses for ILS, VOR and TACAN** | Box one on the HSI, then set its course with the cockpit's course switch. [How it works](docs/GUIDE.md#set-a-course-for-ils-vor-or-tacan) |
| **Waypoint by number** | Hold **WYPT**, type a number on the UFC, and the jet steps to that waypoint |
| **Steering circle** (optional) | **Experimental and untested.** A circle on the HUD to fly into, as in the F-16. The real Hornet doesn't have it |

The carrier ILS and TACAN still work. TACAN can stay on beside the VOR or the ILS, and the HSI shows both.

## Install

You need DCS World for Windows with the F/A-18C module.

1. Close DCS.
2. Download `CF-188-Mod-<version>.zip` from [Releases](../../releases) and unzip it.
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
| `CF-188-Mod.zip` | The whole mod, **without** the steering circle. Closest to the real jet |
| `CF-188-Mod-Steering-Circle.zip` | The same, **plus** the F-16 style steering circle on the HUD |

Both show the ILS dot, course line and `CSEL` on the HSI. [How to use them](docs/INSTALL.md#with-ovgme).

**Update, repair, or change your mind about the steering circle:** run `Install.cmd` again (with OvGME, see the link above). A DCS update can undo the mod's changes, and this puts them back.
**Remove:** double-click **`Uninstall.cmd`**, or use Windows Settings > Apps. Your stock files are put back.

More detail: [docs/INSTALL.md](docs/INSTALL.md).

> [!WARNING]
> The mod changes stock cockpit files, so servers that require unmodified files won't let you in.
> Uninstall it before you join one.

## First approach in two minutes

At Batumi (Caucasus), about 12 NM out for runway 13, at 2,500 ft:

1. On the UFC, press **ILS**, then **ON/OFF**. `ON` appears.
2. Press option button 2 (**ILS**), type `11030`, press **ENT**.
3. On the HSI, press the button beside **ILS**. A box appears around it.
4. Hold the course switch for a second, type the runway course `126`, press **ENT**. The HSI shows it
   as a line through the dot that marks the ILS station.
5. Fly towards the needles on the HUD. Where they cross is the way down to the runway.

**With the optional steering circle**, the UFC asks for the runway course after step 2: type `126`, press **ENT**.
That sets the HSI's course line too, so skip step 4. Then fly the velocity vector into the circle.

![What the steering circle looks like in four situations](docs/images/hud-steering.svg)

## Known limits

- Not checked in the jet yet: VOR and TACAN data together on the HSI, the steering circle together with the ILS course line, marker beacon cues, a full back course approach, the ADI bars, and the HSI's
  ILS button on the left DDI.
- The glideslope is always 3 degrees, because the DCS map data gives no angle.
- Going to a waypoint steps through the ones in between, up to about 4 seconds. Mark points can't be typed.
- Last flown with DCS 2.9.34.31370. A later DCS update may need a new version of the mod.

## More

- [Pilot guide](docs/GUIDE.md): how to use everything, and what to check when something doesn't work
- [Changelog](CHANGELOG.md): what changed in each version
- [Installing](docs/INSTALL.md): options, and what the installer changes
- [Development](docs/DEVELOPMENT.md): how it works, building, testing and making a release

## Licence

[MIT](LICENSE). Not made or endorsed by Eagle Dynamics. No Eagle Dynamics files are included.
