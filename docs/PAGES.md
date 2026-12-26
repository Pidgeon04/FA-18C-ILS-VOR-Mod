# Page by page

Every page the mod adds or changes, what is on it, and what each part does. For the steps from start to landing, see the
[pilot guide](GUIDE.md).

*These are drawings, not screenshots. **Yellow** is what the mod adds, **green** is DCS's own. In the jet they all have
the display's own colour. The blue numbers belong to the table under each picture.*

| UFC (keypad below the HUD) | HSI (compass page) | HUD and ADI |
|---|---|---|
| [ILS page](#ufc-ils-page) | [ILS boxed](#hsi-ils-boxed) | [ILS needles](#hud-ils-needles) |
| [VOR page](#ufc-vor-page) | [VOR boxed](#hsi-vor-boxed) | [Back course](#hud-back-course) |
| [Course for the steering circle](#ufc-course-for-the-steering-circle) | [TACAN and VOR together](#hsi-tacan-and-vor-together) | [VOR steering](#hud-vor-steering) |
| [Typing a course (CSEL)](#ufc-typing-a-course-csel) | [DATA page, waypoints](#hsi-data-page-waypoints) | [ILS bars on the ADI](#adi-ils-bars) |
| [Typing a waypoint (WYPT)](#ufc-typing-a-waypoint-wypt) | | |

# UFC pages

## UFC: ILS page

**Use it to** tune a runway's ILS and switch the receiver on. **Open it:** press **ILS**. If VOR is selected, press option button 2 too.

![The UFC page with ILS selected](images/pages/ufc-ils.svg)

| | Part | What it does |
|---|---|---|
| 1 | `ON` | The receiver is on. Empty means off |
| 2 | Scratchpad | The tuned frequency, or what you are typing. Type five digits without the point, `10910` for 109.10, then **ENT**. Zeros at the end can be left out. The number blinks once when it is taken. `ERROR` flashes if it isn't a valid ILS frequency |
| 3 | Option 1, `VOR` | Changes to the [VOR page](#ufc-vor-page) |
| 4 | Option 2, `:ILS` | Selects ILS. The `:` marks the one in use |
| 5 | Option 5, `ICLS` | Goes to DCS's own page for the carrier ILS. This page stays until that one is up, a second at most as a rule. One press is enough |
| 6 | **ILS** key | Opens and closes the page |
| 7 | **ON/OFF** key | Switches the receiver on or off. Off clears the box on the HSI |

- Options 3 and 4 are empty unless you installed the [steering circle](#ufc-course-for-the-steering-circle).
- **CLR** clears what you typed. Press it again to close the page. It also closes 30 seconds after your last press, and
  the receiver stays on.

## UFC: VOR page

**Use it to** tune a VOR beacon. **Open it:** press **ILS**. If ILS is selected, press option button 1 too.

![The UFC page with VOR selected](images/pages/ufc-vor.svg)

| | Part | What it does |
|---|---|---|
| 1 | `ON` | The receiver is on |
| 2 | Scratchpad | The tuned frequency. Type `11690` for 116.90, then **ENT** |
| 3 | Option 1, `:VOR` | VOR is the one in use |

VOR and ILS share one receiver, so only one works at a time. Each remembers its own frequency. After a change between them,
box the new one on the HSI.

## UFC: course for the steering circle

> [!CAUTION]
> The steering circle is optional, **experimental and untested** in this version.

**Use it to** tell the circle which way the runway points. **Open it:** it comes up by itself after you type an ILS
frequency, or press option button 3.

![The UFC page asking for the course](images/pages/ufc-crs.svg)

| | Part | What it does |
|---|---|---|
| 1 | Scratchpad | The runway's magnetic course. Type three digits, then **ENT** |
| 2 | Option 3, `:CRS` | You are typing the course. It is the same course as `CSEL` on the HSI |
| 3 | Option 4, `:STRG` | The circle on or off. The `:` means on |

## UFC: typing a course (CSEL)

**Use it to** set the course of the ILS or VOR without turning the switch. **Open it:** box **ILS** or **VOR** on the
HSI, then hold the cockpit's course switch for one second.

![The UFC while a course is typed](images/pages/ufc-csel.svg)

| | Part | What it does |
|---|---|---|
| 1 | Scratchpad | The course, 0 to 360. Press **ENT**: it blinks once, and the UFC goes back to what it showed before |
| 2 | Option 5, `CSEL` | Tells you that you are typing a course |

A short press on the switch changes the course by 1°. With **TCN** or **WYPT** boxed, the switch works DCS's own course
instead.

## UFC: typing a waypoint (WYPT)

**Use it to** go to a waypoint by its number. **Open it:** on the [HSI DATA page](#hsi-data-page-waypoints), hold **WYPT**
or a waypoint arrow for one second.

![The UFC while a waypoint number is typed](images/pages/ufc-wypt.svg)

| | Part | What it does |
|---|---|---|
| 1 | Scratchpad | The waypoint, 0 to 59. Press **ENT** to go there |
| 2 | Option 5, `WYPT` | Tells you that you are typing a waypoint |

# HSI pages

## HSI: ILS boxed

**Use it to** line up with the runway. **Get it:** switch the ILS on, then press the second button from the top on the
left.

![The HSI with ILS boxed](images/pages/hsi-ils.svg)

| | Part | What it does |
|---|---|---|
| 1 | `ILS` | Shows while the receiver is on and set to ILS. Boxed: the needles, the line and the dot show |
| 2 | Dot | The ILS station, at the far end of the runway |
| 3 | Line with an arrow | Your course, drawn through the station. Get onto the line and fly along the arrow |
| 4 | `CSEL` | The course you set. Match it to the runway |
| 5 | `ACL` | DCS's own button. It turns the carrier ILS on and **the land ILS or VOR off**. Switching one of those on unboxes it |
| 6 | ILS data | The distance as on the HUD, and the ident. Shows without boxing `ILS` too |

The data, the line and the dot show while you receive the localizer, and the dot also has to be on the map scale.

The distance is to the ILS's distance beacon, usually near the touchdown point. The dot is at the far end of the runway, so
it is further away than the number says: about 1.7 NM at Nellis.

Boxing **ILS** unboxes **TCN** and **WYPT**, and boxing one of those unboxes **ILS**. Whatever loses its box stays on and
tuned.

## HSI: VOR boxed

**Use it to** fly to a VOR beacon along a course. **Get it:** switch the VOR on, then press the second button from the top
on the left.

![The HSI with VOR boxed and no TACAN data](images/pages/hsi-vor.svg)

| | Part | What it does |
|---|---|---|
| 1 | `VOR` | The same button as `ILS`. It reads whichever the receiver is set to |
| 2 | Data | Bearing and distance, time to go, `V` and the ident, and the fuel you will have left there. Like TACAN's, it is the total on the fuel gauge less the present fuel flow for the time to go, so it moves with the throttle |
| 3 | Hexagon with a dot | The VOR station, if it is on the map scale |
| 4 | Small hexagon | The direction to the station, outside the compass. A small circle marks the opposite side |
| 5 | `6.2C` | How far you are off the course line, in nautical miles |
| 6 | `CSEL` | The VOR's own course. Like the line, it is hidden after boxing **VOR** until you press the course switch |

Some stations send no distance. You then get the bearing and ident, but no hexagon on the map.

## HSI: TACAN and VOR together

**Use it to** follow one and keep an eye on the other. **Get it:** switch both on, then box the one you want to follow.

![The HSI with TACAN and VOR on, TCN boxed](images/pages/hsi-tacan-vor.svg)

| | Part | What it does |
|---|---|---|
| 1 | `TCN` boxed | You follow the TACAN: the course line and `CSEL` are the TACAN's |
| 2 | TACAN data | DCS's own, always at the top left |
| 3 | `VOR` not boxed | It stays on and tuned. Press it to follow the VOR instead. That unboxes `TCN` |
| 4 | VOR data | While TACAN data shows, it moves to the bottom left: `V` and the bearing, the distance, the ident |
| 5 | Hexagon | The VOR station stays on the map |
| 6 | `CSEL` | Belongs to the one that is boxed |

There is only ever one box among **ILS**, **VOR**, **TCN** and **WYPT**. The last one you press wins.

## HSI: DATA page, waypoints

**Use it to** jump to a waypoint by number. **Get it:** press **DATA** on the HSI, then **WYPT** if it isn't boxed.

![The HSI DATA page for waypoints](images/pages/hsi-data-waypoint.svg)

| | Part | What it does |
|---|---|---|
| 1 | `WYPT` | Hold it for one second: `WYPT` [opens on the UFC](#ufc-typing-a-waypoint-wypt) |
| 2 | Arrows | A short press goes one waypoint up or down, as always. Holding one for a second also opens the UFC |
| 3 | Number | The waypoint you are on. It is also the one you steer to |

After **ENT**, the jet goes straight to your number. It does so from a mark point too. If it can't (another DCS version), the mod presses the
arrow for you, the shorter way round. That takes up to about 4 seconds, and pressing another button on that display stops it. If a sequence is boxed
then, you can only reach the waypoints in it.

Mark points can't be typed.

# HUD and ADI

## HUD: ILS needles

**Shows when** ILS is boxed on the HSI and you receive the station.

![The HUD on an ILS approach](images/pages/hud-ils.svg)

| | Part | What it does |
|---|---|---|
| 1 | Vertical needle | The runway's centreline. Here it is to the right, so turn right |
| 2 | Horizontal needle | The way down. Here it is low, so you are too high: descend more |
| 3 | Distance and ident | Nautical miles to the station, while you receive the localizer |
| 4 | `OM` or `MM` | You are over the outer or middle marker beacon. Few airfields have them |
| 5 | Dots | The vertical needle's scale. They stand still, on the needle's side. Needle on the inner dot: 1.25° off the centreline. On the outer dot: 2.5° or more |

Fly the velocity vector, the small symbol with wings, to where the needles cross. If you installed the
[steering circle](GUIDE.md#steering-circle-optional), it shows here too.

## HUD: back course

**Shows when** you fly towards the runway from the wrong end, with ILS boxed. Back course approaches aren't fully tested yet.

![The HUD on a back course approach](images/pages/hud-back-course.svg)

| | Part | What it does |
|---|---|---|
| 1 | Vertical needle | Steer **towards** it, as usual. The mod corrects it for you |
| 2 | Distance and ident | As on a normal approach |
| 3 | `BC` | You are on the back course. There is no horizontal needle: descend by altitude and distance |

## HUD: VOR steering

**Shows when** VOR is boxed on the HSI and you receive the station. It looks like DCS's own TACAN steering. The arrow and its
dots show once you have pressed the course switch.

![The HUD with VOR boxed](images/pages/hud-vor.svg)

| | Part | What it does |
|---|---|---|
| 1 | Arrow | Where the course line is, and which way it runs. Turn towards it until it sits on the velocity vector |
| 2 | Dots | 2.5° and 5° off course. They turn with the arrow and disappear when you are nearly on it |
| 3 | Distance and ident | Nautical miles to the VOR station |

## ADI: ILS bars

> **This is the attitude page on a DDI screen, not the SARI**, the round standby attitude indicator on the instrument panel.
> The SARI has ILS needles too. They move like the ones on the HUD,
> but show as soon as the ILS is on and tuned, without boxing **ILS** on the HSI.

**Shows when** ILS is boxed, on the attitude display page of a DDI. Not checked in the jet yet.

![The ILS bars on the attitude display](images/pages/adi-ils.svg)

| | Part | What it does |
|---|---|---|
| 1 | Vertical bar | The same as the vertical needle on the HUD |
| 2 | Horizontal bar | The same as the horizontal needle on the HUD |
