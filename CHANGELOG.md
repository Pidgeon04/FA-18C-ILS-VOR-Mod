# Changelog

What changed for the pilot in each version, newest first. How to use each feature: [pilot guide](docs/GUIDE.md).

## [0.13.1] - 2026-12-22

The first release, as the **F/A-18C Land Navigation Mod**: VOR and ILS for the DCS Hornet, based on the CF-18's receiver but
not an exact copy of it. The pilot guide lists the differences.

> **Breaks DCS's integrity check (IC).** Multiplayer servers that enforce it won't let you in while the mod is installed.

- **Land ILS** on the UFC, HSI, HUD and ADI, using the map's own ILS stations.
- **ILS needles on the SARI**, the round standby attitude indicator. They show by themselves once the ILS is on and tuned.
- **VOR** on the UFC, HSI and HUD, shown like TACAN. Both can be on and show on the HSI at the same time.
- **Waypoint by number:** hold **WYPT** on the HSI DATA page and type it on the UFC.
- **Steering circle** on the HUD, as in the F-16. The real Hornet doesn't have it, so it is optional: the installer
  asks if you want it. **It is experimental and untested in this version.**
- **ILS course line** and `CSEL` on the HSI, with a dot at the station, as on the real jet.
- **Installer** that checks your files first, and puts them back when you uninstall.
- **OvGME:** `Make-OvGME.cmd` makes two mod archives for it from your own DCS files, with and without the steering circle.

Known limits:

- The carrier ILS on the SARI's needles hasn't been checked in the jet with the mod.
- The glideslope is 3 degrees at every runway, as DCS's map data gives no angle.
- The steering circle together with the ILS course line, marker beacon cues, a full back course approach, the ADI bars and the left DDI's ILS button haven't been
  checked in the jet.

Changed since the last test build:

- There is one course line on the HSI. With **ILS** and **TCN** both boxed, only DCS's own line shows, once `TCN` has a course.
- Going from **TCN** to **VOR**, the TACAN's course no longer shows on the VOR for a moment.
- The SARI's needles follow the land ILS, without boxing **ILS** on the HSI. The installer changes one more DCS file for this,
  `mainpanel_init.lua`. Uninstalling puts it back.
- With the VOR/ILS page open on the UFC, just type the frequency. It goes to the receiver you selected, ILS or VOR, and
  **ON/OFF** can come before or after.
- The steering circle is optional. Without it, the UFC doesn't ask for a course and options 3 and 4 are blank.
- The ILS course line and `CSEL` are back on the HSI. A dot marks the ILS station, and the line runs through it. With the
  steering circle, they share one course with it.
- VOR and TACAN no longer switch each other off. The HSI shows both, with one course line for the one you box. The button under `TCN`
  reads `ILS` or `VOR`, whichever the receiver is set to.
- The carrier ILS coming on with `ACL` on the HSI switches the land ILS or VOR off, so the two are no longer drawn on
  top of each other.
- The number blinks when you press **ENT** on the ILS and VOR pages, and when you type a
  `CSEL` for them, so you can see it was taken.
- Back course approaches: `BC` on the HUD, a needle you steer towards as usual, and left and right steering from the
  circle, if it is installed.
- The ILS station dot, course line and `CSEL` have been flown, without the steering circle.

## Versions before the first release

These were test builds, under the name CF-188 Mod.

### [0.11.1] - 2026-12-22

- Removed the debugging code and its extra lines in `dcs.log`.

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
