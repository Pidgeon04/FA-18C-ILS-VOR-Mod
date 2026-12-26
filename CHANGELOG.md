# Changelog

What changed for the pilot in each version, newest first. How to use each feature: [pilot guide](docs/GUIDE.md).

## [1.2.0] - 2026-12-26

**New**

- **Straight to a waypoint:** a waypoint typed on the UFC is now selected at once, without stepping through the ones in between.
  It works from a mark point too. It breaks the integrity check, like the rest of the mod.
  On a DCS version other than 2.9.34.31370 the mod presses the arrows as before.

**Changed**

- **The land ILS only shows while you are in the approach's area, as a real one does.** Distance, ident and the HSI's line and
  dot now come and go with the localizer. They used to show anywhere within 18 NM.
- **No localizer more than 7° above its antenna:** if you are too high for the approach, the ILS is blank until you descend.
- **The mod is closed source from this version on.** It stays free to use. The [licence](LICENSE) says what you may do with it.

**Fixed**

- **The ILS needles come in where they belong.** When the glideslope or localizer was picked up, its needle started in the middle, as if
  you were on it, and took about a second to move to its real place.
- **The fuel you will have left at a VOR now starts from the total on the jet's fuel gauge (IFEI)**, as DCS's own TACAN
  figure does. It used to start from the weight of all fuel in the tanks, and showed too much: 126 lb on a flight with air
  refuelling, about 16 lb otherwise. Not checked in the jet yet.

## [1.1.0] - 2026-12-23

A big overhaul since 1.0.1: the mod now works side by side with DCS's own UFC pages, course switch and carrier ILS.

**New**

- **Updater:** run **Update ILS VOR Mod** from the Start menu, or `Update.cmd`. It looks for a new release, shows what is
  new, and installs it if you say yes. It also puts the mod back after a DCS update undid it.
  To get this version from 1.0.0 or 1.0.1, download it once more by hand.
- **Two dots on the HUD with ILS**, 1.25° and 2.5° off the localizer. They stand where DCS's TACAN dots do, and the
  vertical needle swings across them, three times as far as before.
- Zeros at the end of a VOR or ILS frequency can be left out, as on the real CF-18: `1103` and **ENT** tunes 110.30.

**Changed**

- **The VOR arrow and its dots turn around the velocity vector with the course**, as DCS's TACAN steering does. The dots
  used to stay level. They are now 2.5° and 5° off course instead of 4° and 8°.
- **Only one steering mode at a time.** Boxing **ILS** on the HSI unboxes **TCN** and **WYPT**, and boxing one of those
  unboxes **ILS**, as on the real CF-18. VOR already did this. TACAN and the ILS stay on and tuned, so one press on the
  HSI brings either back.
- **Setting a VOR or ILS course leaves DCS's own course alone.** The cockpit's course switch is still DCS's, except
  while **ILS** or **VOR** is on and boxed. Then it sets our course only: DCS doesn't see the switch and doesn't open its
  own `CSEL` page. If a target's (`TGT`) course line is showing, the switch stays DCS's. The installer moves your course
  switch binds along with your UFC binds, and back when you uninstall.
- **`ACL` and the land ILS or VOR switch each other off.** `ACL` needs the carrier ILS, which uses the same receiver. Boxing
  it switches ours off at once, and switching ours on unboxes it. That needs the HSI on one of the displays. The two
  buttons are no longer drawn over each other for a few seconds.
- `ERROR` on the UFC now flashes, as on the real CF-18. How fast is our own choice.

**Fixed**

- **DCS's own UFC pages now come into view.** Pulling COM 1 or COM 2, or pressing `UFC` on the HSI, opened DCS's page
  behind the VOR/ILS page, where you couldn't see it. Now the VOR/ILS page closes for anything DCS puts on the UFC, and
  so do the course and waypoint entries. **ILS** brings it back, on a clear UFC: the DCS page before it is closed.
- **`ICLS` on option 5 opens the carrier ILS page every time**, also right after a COM or other DCS page. The press could
  get lost while that page was still being cleared. Our page stays on the UFC until DCS's is up, and one press is enough.
  **TCN** pressed from our page works the same way.
- `ERROR` now reaches a WinWing UFC, whose number digits can't show ordinary letters. The decimal point no longer
  shows between the flashes.

## [1.0.1] - 2026-12-22

- The ILS no longer shows a bearing on the HSI, because a real ILS signal doesn't give one. Its distance and ident stay at
  the bottom left.

## [1.0.0] - 2026-12-22

The first release, as the **F/A-18C ILS VOR Mod**: VOR and ILS for the DCS Hornet, based on the CF-18's receiver but
not an exact copy of it. The pilot guide lists the differences.

> **Breaks DCS's integrity check (IC).** Multiplayer servers that enforce it won't let you in while the mod is installed.

- **Land ILS** on the UFC, HSI, HUD and ADI, using the map's own ILS stations.
- **ILS needles on the SARI**, the round standby attitude indicator. They show by themselves once the ILS is on and tuned.
  The carrier ILS still works on them too.
- **VOR** on the UFC, HSI and HUD, shown like TACAN. Both can be on and show on the HSI at the same time. As with TCN and
  WYPT, the course line appears when you use the course switch.
- **ILS data on the HSI:** bearing, distance and ident of the station, at the bottom left.
- **Back course approaches:** `BC` on the HUD, and a needle you steer towards as usual. **Not fully tested yet.**
- **Waypoint by number:** hold **WYPT** on the HSI DATA page and type it on the UFC.
- **Steering circle** on the HUD, as in the F-16. The real Hornet doesn't have it, so it is optional: the installer
  asks if you want it. **It is experimental and untested in this version.**
- **ILS course line** and `CSEL` on the HSI, with a dot at the station, as on the real jet.
- **Installer** that checks your files first, and puts them back when you uninstall.
- **OvGME:** `Make-OvGME.cmd` makes two mod archives for it from your own DCS files, with and without the steering circle.

Known limits:

- Back course approaches haven't been fully tested. Don't rely on them yet.
- The glideslope is 3 degrees at every runway, as DCS's map data gives no angle.
- Not checked in the jet: the steering circle together with the ILS course line, marker beacon cues, the ADI bars, the left
  DDI's ILS button and the OvGME archives.

**Join in:** report problems and ideas on the [Issues page](https://github.com/Pidgeon04/FA-18C-ILS-VOR-Mod/issues).

## Versions before the first release

These were test builds, under the name CF-188 Mod.

### [0.12.0 to 0.14.0] - 2026-12-22

- **ILS data on the HSI.** The bearing (marked `I`), distance and ident of the ILS show at the bottom left, where the VOR's
  are beside TACAN. They show as soon as the ILS is on and receives the station, without boxing **ILS**.
- The course switch only turns the VOR's course while **VOR** is boxed. Before, it could turn it along with the TACAN's.
- **The VOR's course line waits for the course switch**, as with TCN and WYPT. Each time you box **VOR** the line, `CSEL` and
  the HUD arrow stay hidden until you press the switch. That first press brings back the course you had.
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
