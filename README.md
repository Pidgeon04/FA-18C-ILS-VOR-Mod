# CF-188 Mod for the DCS F/A-18C

Adds a land ILS and a VOR receiver to the DCS World F/A-18C, as Canadian and Australian Hornets had.
The stock jet only has the carrier ILS (ICLS).

**New here? Read the [pilot guide](docs/GUIDE.md).** It explains every button, from tuning to landing.

![The UFC with the land ILS page open](docs/images/ufc-ils-page.svg)

## What you get

| Feature | In short |
|---|---|
| **Land ILS** | Needles on the HUD that lead you down to a runway |
| **Steering circle** | A circle on the HUD to fly into, as in the F-16. It is an extra: the real Hornet doesn't have it |
| **VOR** | Bearing, distance and a course line to a ground beacon, shown like TACAN |
| **Waypoint by number** | Hold **WYPT**, type a number on the UFC, and the jet steps to that waypoint |

The carrier ILS and TACAN still work.

## Install

You need DCS World for Windows with the F/A-18C module.

1. Close DCS.
2. Download `CF-188-Mod-<version>.zip` from [Releases](../../releases) and unzip it.
3. Double-click **`Install.cmd`**.

**Update or repair:** do the same again. A DCS update can undo the mod's changes, and this puts them back.
**Remove:** double-click **`Uninstall.cmd`**, or use Windows Settings > Apps. Your stock files are put back.

More detail: [docs/INSTALL.md](docs/INSTALL.md).

> [!WARNING]
> The mod changes stock cockpit files, so servers that require unmodified files won't let you in.
> Uninstall it before you join one.

## First approach in two minutes

At Batumi (Caucasus), about 12 NM out for runway 13, at 2,500 ft:

1. On the UFC, press **ILS**, then **ON/OFF**. `ON` appears.
2. Press option button 2 (**ILS**), type `11030`, press **ENT**.
3. Type the runway course `126`, press **ENT**.
4. On the HSI, press the button beside **ILS**. A box appears around it.
5. Fly the velocity vector into the circle on the HUD.

![What the steering circle looks like in four situations](docs/images/hud-steering.svg)

## Known limits

- Not checked in the jet yet: marker beacon cues, a full back course approach, the ADI bars, and the HSI's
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
