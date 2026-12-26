# Pilot guide

How to use the F/A-18C ILS VOR Mod in the cockpit. To install it, see [INSTALL.md](INSTALL.md).

The mod adds VOR and ILS to the DCS F/A-18C, based on the CF-18's receiver. It isn't an exact copy:
[how it differs](#how-it-differs-from-the-real-cf-18).

**Want to know what's on a page?** [Page by page](PAGES.md) has a picture of every UFC, HSI and HUD page.

**Contents:** [Words used here](#words-used-here) ·
[Land on an ILS runway](#land-on-an-ils-runway) ·
[The UFC page](#the-ufc-page) ·
[Read the HUD](#read-the-hud) ·
[Use VOR](#use-vor) ·
[Set a course](#set-a-course-for-ils-vor-or-tacan) ·
[Go to a waypoint by number](#go-to-a-waypoint-by-number) ·
[Carrier ILS and TACAN](#carrier-ils-and-tacan) ·
[If something doesn't work](#if-something-doesnt-work) ·
[What has been flown](#what-has-been-flown) ·
[How it differs from the real CF-18](#how-it-differs-from-the-real-cf-18)

## Words used here

| Word | Meaning |
|---|---|
| **ILS** | Radio signals from a runway that show you the way down to it |
| **Localizer** | The left/right part of the ILS |
| **Glideslope** | The up/down part of the ILS |
| **Back course** | The localizer's signal at the far end of the runway. It has no usable glideslope |
| **VOR** | A radio beacon on the ground. It gives you a bearing and a course to fly |
| **UFC** | The keypad below the HUD |
| **Scratchpad** | The top line of the UFC, where your typing appears |
| **HSI** | The map-like compass page, usually on the centre display |
| **Boxed** | An HSI button with a box around its label: it is selected |
| **Velocity vector** | The small HUD symbol with wings. It shows where the jet is going |

## Land on an ILS runway

**Before you start, find two numbers** for the runway end you will land on: its ILS frequency and its
magnetic course. The DCS mission editor and the airfield charts list them. Each end of a runway has its own.

1. On the UFC, press **ILS**. The [ILS page](#the-ufc-page) opens.
2. Press **ON/OFF**. `ON` appears on the left of the scratchpad. The receiver is off at the start of every mission.
3. Type the frequency as five digits without the point, then press **ENT**. For 110.30, type `11030`.
   You can leave out zeros at the end: `1103` works too.
   If you used VOR before, press option button 2, **ILS**, first.
4. On the HSI's main menu, press the button beside **ILS** on the left side. A box appears around it.
5. Set the runway's course with the cockpit's course switch. The [course line](#course-line-on-the-hsi) on the HSI
   then shows the way to the runway.
6. Within range, the needles appear on the HUD. Fly towards them. Stay level until the horizontal needle comes
   down to the velocity vector, then follow it down.

**If you installed the [steering circle](#steering-circle-optional):** after step 3 the UFC asks for the course.
Type it, such as `126`, and press **ENT**. That replaces step 5. Then fly the velocity vector into the circle. Stay level until the tick
appears on the circle, then follow it down.

**To practise:** Batumi on the Caucasus map, runway 13, frequency `11030`, course `126`. Start about 12 NM out
at 2,500 ft.

## The UFC page

![The UFC with the land ILS page open](images/ufc-ils-page.svg)

| Button | Label | What it does |
|---|---|---|
| 1 | `VOR` | Selects VOR |
| 2 | `ILS` | Selects ILS. It is selected at the start of a mission |
| 3 | `CRS` | With the optional steering circle, ILS only: type the runway's magnetic course |
| 4 | `STRG` | With the optional steering circle, ILS only: turns it on or off. It starts on |
| 5 | `ICLS` | Closes this page and opens the stock carrier ILS page |

- **No `CRS` and `STRG`**, as in the picture? Then the steering circle isn't installed, and buttons 3 and 4 do nothing.
- **To tune, just type.** The frequency goes to the selected one. **ON/OFF** can come before or after.
- **The `:` marks what is in use.** In the picture, ILS is in use.
- **Frequencies:** ILS runs from 108.10 to 111.95 with an odd first decimal (110.30, not 110.20). VOR runs from
  108.00 to 111.85 with an even first decimal, and from 112.00 to 117.95.
- **`ERROR`** flashes when the number isn't valid. Wait a moment and type it again.
- **CLR** clears what you typed. Press it with nothing typed to close the page.
- **DCS's own pages come first.** Pull COM 1 or COM 2, or press `UFC` on the HSI, and the VOR/ILS page closes so you
  can see DCS's page. Press **ILS** to come back.
- **The page closes by itself** 30 seconds after your last press. You can also press **ILS** again. The receiver
  stays on and tuned.
- **VOR and ILS share one receiver**, so only one works at a time. Each remembers its frequency until the
  mission ends.
- **Key bind:** `ILS Power Toggle`, under the category `Land Navigation` in the DCS controls, does the same as **ON/OFF**.

## Read the HUD

### Needles

Fly towards the needles. When they cross on the velocity vector, you are on course and on the glideslope.

| You see | You are | Do this |
|---|---|---|
| Vertical needle to the left | Right of course | Turn left |
| Vertical needle to the right | Left of course | Turn right |
| Horizontal needle low | Too high | Descend more |
| Horizontal needle high | Too low | Descend less |

**The SARI has the same needles.** That is the round standby attitude indicator on the instrument panel. They show by themselves
once the ILS is on and tuned. The HUD needs **ILS** boxed on the HSI.

Each needle shows only while its signal is received:

| Signal | Where it works | Needle all the way out |
|---|---|---|
| Localizer | Within 18 NM and 10° of the centreline, or within 10 NM and 35°, and no more than 7° above the antenna | 2.5° off course |
| Glideslope | Within 10 NM and 8° of the centreline | 0.7° off the glideslope |

These are the areas a real ILS has to cover. **Without the localizer, the ILS shows nothing:** no needles, distance, ident,
HSI line or dot. So it stays blank beside the runway, on the downwind leg abeam it, and high above the approach. 7° is about
3,700 ft above the runway at 5 NM, and 7,500 ft at 10 NM. The same area exists behind the runway, for the
[back course](#back-course).

### Steering circle (optional)

> [!CAUTION]
> **Experimental and untested in this version.** Don't rely on it: check it against the needles and your altitude, and
> leave it out if you want the parts that have been flown.

The real Hornet doesn't have this. It is modelled on the F-16, and the installer asks if you want it. The needles and
the HSI's [course line](#course-line-on-the-hsi) stay as they are, and the circle comes on top. To add or remove it later, close DCS and run `Install.cmd` again.

![What the steering circle looks like in four situations](images/hud-steering.svg)

*The colours are only for this picture: on the HUD everything is green.*

The needles show where you are. The circle shows where to fly. It turns you onto the localizer at up to 45°,
then rolls you out on the course you set.

It appears when **all** of these are true:

- You chose it in the installer.
- ILS is on, and boxed on the HSI.
- You have set a course: with `CRS` on the UFC, or as `CSEL` on the HSI. A new frequency stops the circle until you
  set the course again.
- `STRG` has a `:` beside it.
- You receive the localizer. On the back course you must be flying in, and the circle then steers left and right only.

A small caret under the heading scale shows where the course is, compared with the direction you are moving over
the ground. Wind is allowed for.

> [!IMPORTANT]
> The circle believes the course you set. A wrong course steers you wrong. The needles don't use it, so check
> one against the other.

### Distance and markers

- The lower right of the HUD shows the distance and the station's ident, such as `2.1 ILU`, while you receive the localizer.
- `OM` or `MM` shows below it while you fly over the outer or middle marker beacon. On a normal approach `OM`
  stays for about 8 seconds and `MM` for about 4.
- The mod uses the marker beacons DCS has on the map. Persian Gulf, Nevada, Sinai, Afghanistan, the Marianas and the
  Falklands have none. Most ILS runways on Caucasus have both, such as Tbilisi (110.30), and so do a few on Germany.

### Course line on the HSI

As on the real jet, the HSI shows the course you set as `CSEL` at the lower right, and as a line with an arrow
through the ILS station. A dot marks the station. You see them while **ILS** is boxed.

- **The line and the dot** need you to receive the localizer. The dot also has to be on the map scale.
- **With the steering circle installed** there is one ILS course. `CRS` on the UFC and `CSEL` on the HSI both set it, for
  the line and the circle.
- **Set it with the cockpit's course switch.** One press is 1°, and holding it turns faster.
- **Or type it:** hold the course switch for one second. `CSEL` opens on the UFC. Type the course, such as `126`, and
  press **ENT**.
- **The needles don't use it.** They follow the ILS signal, even if the course is wrong.
- **Boxing TCN or WYPT unboxes ILS.** The needles, the line and the dot go away, and the switch sets the TACAN's or
  waypoint's course. The ILS stays on and tuned. Box **ILS** again and it all comes back, with the course you had.

### ILS data on the HSI

While the ILS is on and you receive the localizer, the bottom left of the HSI shows its distance and
ident. **ILS** doesn't have to be boxed. There is no bearing, because a real ILS signal doesn't give one.

The distance is the same as on the HUD. It counts to the ILS's distance beacon, usually near the touchdown point, so the
dot is further away than the number.

### Back course

> **Not fully tested yet.** Don't rely on it for an approach.

If you fly towards the runway from the wrong end, you are on the back course:

- `BC` shows at the lower right of the HUD, below the distance and ident.
- **Steer towards the vertical needle, as usual.** The mod corrects it while you fly in. Real jets such as the Navy's
  T-45A leave it reversed.
- There is no glideslope. Descend by altitude and distance.
- The needle is more sensitive than usual, because the antenna stands at your end of the runway. The correction ends
  as you pass the antenna, just before the runway, so look outside by then.
- For the line on the HSI, set the runway's normal ILS course. On a runway with ILS course 126 you fly in on 306, and set
  126. If you set 306, the line is in the same place, with its arrow the other way.
- The steering circle, if you installed it, takes either of the two courses. It steers left and right only.

If you didn't mean to be there, tune the ILS for the end you are landing on.

## Use VOR

1. On the UFC, press **ILS**, then option button 1, **VOR**. Type the frequency and press **ENT**.
2. If `ON` isn't in the scratchpad, press **ON/OFF**. The HSI shows the station's bearing, distance, time to go
   and ident at the top left, with a `V`. A hexagon marks the station if it is on the map scale.
3. On the HSI, press the button beside **VOR**, the second from the top on the left side. It is the button that reads
   `ILS` while you use the ILS. It gets a box.
4. Press the cockpit's course switch. The course line, `CSEL` and the HUD arrow appear. After that one press is 1°, and
   holding it turns faster.
5. Turn towards the HUD arrow until it sits on the velocity vector. You are then on the course line. The dots
   are 2.5° and 5° off course. (DCS's own, for TACAN, are 4° and 8°.)

**To type the course:** hold the course switch for one second. `CSEL` opens on the UFC. Type the course, such as
`045`, and press **ENT**.

- As with TCN and WYPT, the line is hidden again each time you box **VOR**. The course is remembered: the first press
  of the switch brings it back unchanged.
- Range depends on your height: about 130 NM at 10,000 ft, and 200 NM at most.
- Some stations send no distance. You then get the bearing and ident only.

## Set a course for ILS, VOR or TACAN

All three use the cockpit's course switch. It sets the course of the one you **boxed** on the HSI.

| Boxed | Line runs through | `CSEL` is |
|---|---|---|
| `ILS` | The ILS station (a dot) | The mod's own, kept for the ILS. It also steers the circle, if that is installed |
| `VOR` | The VOR station (a hexagon) | The mod's own, kept for VOR |
| `TCN` | The TACAN station | DCS's own, unchanged |

The switch is DCS's own unless **ILS** or **VOR** is on and boxed. Then DCS doesn't see it, so its course for `TCN` and
`WYPT` stays as it was. One exception: `TGT` stays boxed beside ILS or VOR, and if its course line is showing, the switch
turns that one.

There is only ever one line, because only one of `ILS`, `VOR`, `TCN` and `WYPT` can be boxed. Boxing one unboxes the
others, but they stay on and tuned.

VOR keeps its own course, separate from the TACAN's. It is `000°` until you set it.
The old TACAN course can flash briefly when you switch from `TCN`. DCS does the same between `TCN` and `WYPT`.

## Go to a waypoint by number

1. On the HSI, press **DATA**.
2. Hold **WYPT**, or one of the waypoint arrows, for one second. `WYPT` opens on the UFC.
3. Type a number from 0 to 59 and press **ENT**.

The jet goes straight to that waypoint, and it becomes the one you steer to. This breaks the integrity check, like the rest of
the mod.

It works from a mark point too.

On a DCS version other than 2.9.34.31370 the mod presses the waypoint arrow for you instead, the shorter way round. You see
the numbers in between go by, which takes up to about 4 seconds. Pressing another button on that display stops it.

- If it has to use the arrows and a sequence is boxed, you can only reach the waypoints in that sequence.
- Mark points can't be typed.

## Carrier ILS and TACAN

| | Land ILS (this mod) | Carrier ILS (stock) |
|---|---|---|
| Use it for | Runways with an ILS | Aircraft carriers |
| Turn it on | UFC **ILS**, **ON/OFF** | UFC **ILS**, option 5 **ICLS**, **ON/OFF** |
| Tune it | Frequency | Channel |
| Show the needles | Box **ILS** on the HSI | Box **ILS** on the HSI |

- **Land ILS or carrier ILS:** turning one on turns the other off. `ACL` on the HSI, the button at the bottom of the left
  side, turns the carrier ILS on as well, so the land ILS or VOR goes off. Switching one of those on
  unboxes `ACL`, if the HSI is on a display.
- **VOR and TACAN** can both be on, and the HSI shows both. TACAN's data is at the top left and the VOR's at the bottom left
  (`V` and the bearing, the distance, the ident). Without TACAN data the VOR's moves to the top left, with time to go. Around the rose, TACAN has its arrow and the VOR a hexagon.
- **One course line:** it belongs to the one you box.
- **VOR and ILS** share one receiver and one button on the HSI, which names the one in use. Pick it on the UFC with
  option button 1 or 2, then box it.
- **Steering:** only one of ILS, VOR, TCN and WYPT can be boxed, as on the real CF-18. The last one you press wins. TACAN
  stays on and tuned, but you can't steer to it or a waypoint with the land ILS needles up. If the button reads `TGT`
  instead of `WYPT`, it stays boxed, because unboxing it could drop your target. The carrier ILS works as DCS has it.

## If something doesn't work

| Problem | Check |
|---|---|
| No needles | `ON` is in the scratchpad, the frequency is right, **ILS** is boxed on the HSI, and you are in the [localizer's area](#needles): not beside the runway or too high |
| No ILS needles on the SARI, the standby attitude indicator | `ON` is in the scratchpad, the frequency is right, and you are in the localizer's area. The SARI doesn't need **ILS** boxed |
| Needles, but no circle | You chose it in the installer (the UFC then shows `CRS` and `STRG`), you typed a course, and `STRG` has a `:` |
| Needle all the way to one side, no circle | You may have tuned the ILS of the other runway end |
| Vertical needle only | You are outside the glideslope's area, or the runway has no glideslope |
| No **ILS** button on the HSI | The receiver is on, and the HSI shows its main menu, not a sub-menu |
| No VOR data on the HSI | VOR is on and tuned, and you are high and close enough |
| No carrier ILS needles | The mission's carrier has "Activate ICLS" set, and you are on its channel |
| UFC **ILS** opens the stock page | A DCS update may have undone the mod. Close DCS and run **Update ILS VOR Mod** from the Start menu |
| A multiplayer server won't let you in | The mod breaks the integrity check (IC). Uninstall it, or disable it in OvGME, first |

Still stuck? Press **ILS** on the UFC in the jet, then open `Saved Games\DCS\Logs\dcs.log` and search for
`CF188_ILS`. The press writes a `receiver:` line with the station, distance and signals.
Then [open an issue](https://github.com/Pidgeon04/FA-18C-ILS-VOR-Mod/issues/new/choose) and paste those lines.

## What has been flown

| Feature | Status |
|---|---|
| Land ILS, needles, course entry | Flown |
| Steering circle | Experimental. Tried on test build 0.11.0, untested since |
| Carrier ILS beside the land ILS | Flown |
| VOR on the UFC, HSI and HUD | Flown |
| VOR on the HSI's `ILS` button, and TACAN staying on beside it | Flown |
| VOR and TACAN data on the HSI at the same time | Flown |
| Number blinking after **ENT** on the ILS and VOR pages, and for their `CSEL` | Flown |
| Typing a frequency without selecting ILS or VOR again | Flown |
| Waypoint by number, with the arrows | Flown |
| Waypoint by number, straight there, from a mark point too | Flown |
| ILS showing only inside the approach's area | Flown |
| ILS needles coming in at their real place | Flown |
| Fuel left at a VOR, from the total on the fuel gauge | Not checked |
| ILS button on the centre display and right DDI | Flown |
| ILS button on the left DDI | Not checked |
| ILS bars on the DDI's attitude page (ADI) | Not checked |
| ILS needles on the SARI (standby attitude indicator) | Flown |
| Carrier ILS on the SARI's needles, with the mod | Flown |
| ILS station dot, course line and `CSEL` on the HSI | Flown, without the steering circle |
| The same, with the steering circle | Not checked |
| ILS distance and ident on the HSI | Flown, with a bearing beside them. Not checked since it was removed |
| VOR course line waiting for the course switch | Flown |
| Boxing TCN unboxing ILS and VOR | Flown |
| ILS and VOR dots on the HUD | Flown, without the steering circle |
| Course switch, DCS's UFC pages and `ACL` beside the mod's | Flown |
| The updater | Tested with test downloads, not on a full DCS install |
| Leaving out the zeros at the end of a frequency | Flown |
| Marker beacon cues | Not checked |
| Flying a back course all the way in, with `BC` and the corrected needle | Not checked |
| OvGME archives | Not checked |

Flown something that is marked "Not checked"? Please
[tell us how it went](https://github.com/Pidgeon04/FA-18C-ILS-VOR-Mod/issues/new/choose).

## How it differs from the real CF-18

The mod works inside the displays of the DCS jet, whose own buttons and pages are closed to mods. So it aims for the
same use, not the same picture.

| On the HSI | Real jet | This mod |
|---|---|---|
| Buttons down the left side | `TCN`, `VOR`, `ILS`, `DME` and `VEC`, all at the same time | `TCN`, and one button that reads `ILS` or `VOR`, whichever the receiver is set to. The others are taken: DCS uses them for `MODE`, `VEC` and `ACL`, the carrier's automatic landing |
| Distance | Turned on with `DME` | Shows by itself |
| TACAN and VOR data | We don't know what shows when both are on | Both, with one course line for the one you box |

Other differences:

- The optional steering circle, `CRS` and `STRG` come from the F-16. The real UFC page only has `VOR` and `ILS`.
- The two dots on the HUD stand for 1.25° and 2.5° off the localizer. Where they stand and which side they are on follows DCS's TACAN dots.
- `ICLS` on option 5 is our addition, so one page reaches both the land and the carrier ILS.
- How strongly the circle steers, and the `OM` cue, are our own choices.
- `BC` and the corrected back course needle are our additions, to make it easier to fly.
