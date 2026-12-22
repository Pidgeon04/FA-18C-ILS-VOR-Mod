# Changelog

What changed for the pilot in each version, newest first. How to use each feature: [pilot guide](docs/GUIDE.md).

## [0.11.1] - 2026-12-22

The first release. It holds everything built so far:

- **Land ILS** on the UFC, HSI, HUD and ADI, using the map's own ILS stations.
- **Steering circle** on the HUD, as in the F-16. Type the runway course after the frequency.
- **VOR** on the UFC, HSI and HUD, shown like TACAN.
- **Waypoint by number:** hold **WYPT** on the HSI DATA page and type it on the UFC.
- **Installer** that checks your files first, and puts them back when you uninstall.

Known limits:

- Marker beacon cues, a full back course approach, the ADI bars and the left DDI's ILS button haven't been
  checked in the jet.
- Servers that require unmodified files won't let you in while it is installed.

Changed since 0.11.0:

- Removed the debugging code and its extra lines in `dcs.log`. This version itself hasn't been flown.

## Versions before the first release

These were test builds.

### [0.11.0] - 2026-12-22

- Added the steering circle, tick, X and heading caret on the HUD, with `CRS` and `STRG` on the UFC.
- Removed the ILS course line and `CSEL` from the HSI, which 0.10.0 had added. VOR keeps both.

### [0.9.9] - 2026-12-22

- The installer checks every file before it changes anything, asks for administrator rights when needed, and
  lists the mod in Windows Settings > Apps. Uninstalling also deletes its backups.

### [0.9.0 to 0.9.7] - 2026-12-22

- Added going to a waypoint by number.
- VOR and TACAN switch each other off.
- Picking VOR or ILS brings back its last frequency.
- The UFC page closes 30 seconds after the last press, like the stock pages.
- Removed the test text on the screen.

### [0.7.0 to 0.8.0] - 2026-12-22

- VOR looks like TACAN on the HSI, which shows one or the other.
- Only one of TCN, WYPT and VOR is boxed at a time.
- Added the ILS distance and ident on the HUD, marker beacon cues, and the back course.
- **CLR** with nothing typed closes the UFC page.

### [0.6.0 to 0.6.4] - 2026-12-22

- Added VOR, and typing its course on the UFC.
- Added `Build.cmd`, which builds and installs in one go.
- Fixed the carrier ILS page, which 0.5.1 had broken.

### [0.1.0 to 0.5.1] - 2026-12-21

- Added the land ILS receiver, tuning from the UFC's **ILS** button, the HUD needles and the HSI button.
- Land ILS and carrier ILS switch each other off.
- UFC buttons bound to a keyboard, HOTAS or WinWing UFC work with the page.
- Added the installer.
