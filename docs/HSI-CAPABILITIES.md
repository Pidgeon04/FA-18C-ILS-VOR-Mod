# What the mod can do with the HSI

Made from `CF188/CAP/registry` by `lua5.1 tools/registry.lua doc`. Don't edit it by hand.

**Verified** means seen working in the running jet. Everything else is **inferred**:
`script` = the name or number is in the installed cockpit files, `guide` = only in a manual,
`unavailable` = looked for in the running jet and not there.

| Feature | State | Weakest evidence |
|---|---|---|
| [Go to waypoint 0 to 59 by number](#hsiselect_waypoint) | Works, flown | flown |
| [Know which waypoint is selected](#hsiread_waypoint) | Built, passes the tests, not flown | script |
| [Read position, grid and elevation of the selected waypoint](#hsiread_waypoint_data) | Built, passes the tests, not flown | script |
| [Create or change a waypoint from given coordinates](#hsiedit_waypoint) | Not built | guide |
| [Go to a waypoint by number without the arrows](#hsiselect_waypoint_absolute) | Not possible with what DCS offers | unavailable |
| [Go to a waypoint through a sequence that holds only that one](#hsiselect_by_sequence) | Not built | flown |
| [Read a waypoint that is not selected, or the whole list](#hsiread_any_waypoint) | Not possible with what DCS offers | unavailable |
| [Know which display shows the HSI, and whether it is the main page, a sub-menu or DATA](#hsiread_page) | Built, passes the tests, not flown | script |
| [Open the waypoint DATA page from the HSI](#hsishow_waypoint_page) | Built, passes the tests, not flown | script |
| [Bring the HSI up on a display](#hsishow) | Not built | script |
| [Set the map scale to a given range](#hsiscale) | Not built | script |
| [Know what is boxed: TCN, WYPT, carrier ILS, land ILS, VOR; and the selected course](#hsiread_boxes) | Built, passes the tests, not flown | script |
| [Keep only one of TCN, WYPT and VOR boxed](#hsione_steering_box) | Works, flown | flown |
| [Our own symbols and buttons on the HSI](#hsiown_drawing) | Works, flown | flown |

## hsi.select_waypoint

Go to waypoint 0 to 59 by number. Works, flown.

- **Stands on:**
  - Verified `read.ampcd`: list_indication(4): the text of the AMPCD's page
  - Verified `element.data_wypt`: WYPT_Grid_label: only on the DATA page's WYPT format
  - Verified `element.waypoint_number`: WYPT_Page_Number: the selected waypoint, on the DATA page and on the HSI main page
  - Verified `press.ampcd_arrows`: GetDevice(devices.AMPCD):performClickableAction(AMPCD_PB_12 up / AMPCD_PB_13 down, 1 then 0), one press per 0.05 s
  - Verified `argument.ampcd_buttons`: get_cockpit_draw_argument_value(183..202): AMPCD buttons 1 to 20, pressed by any means
- **Our code:** `ILS/wypt_entry.lua` (`function self.go_to`), `ILS/ils_device.lua` (`CF188_WyptEntry(`), `CAP/commands/hsi.lua` (`hsi.select_waypoint`)
- **Readback:** WYPT_Page_Number shows the number asked for, read after the presses
- **If it can't:** Outside the boxed sequence it goes back to where it was and tells the pilot
- **Tests:** `cockpit_device`, `capabilities`
- **In the jet:** Flown on the AMPCD with core 0.9.3 by typing on the UFC. With 0.9.6 one run of 24 presses, 1 to 25, was taken in full, 3.0 s. Still open: on a DDI, with SEQ boxed, and a request from a behaviour (same code after the check)

## hsi.read_waypoint

Know which waypoint is selected. Built, passes the tests, not flown.

- **Stands on:**
  - Verified `read.ampcd`: list_indication(4): the text of the AMPCD's page
  - Inferred (script) `read.ddi`: list_indication(2) left DDI, (3) right DDI
  - Verified `element.waypoint_number`: WYPT_Page_Number: the selected waypoint, on the DATA page and on the HSI main page
- **Our code:** `CAP/sources/hsi.lua` (`read_waypoint`), `ILS/wypt_entry.lua` (`local function shown`)
- **Readback:** Fact hsi.waypoint
- **If it can't:** Keeps the last number and its age while no display shows the HSI
- **Tests:** `capabilities`
- **In the jet:** On the HSI main page, step to waypoint 3 with the arrow: dcs.log must say hsi.waypoint 0 -> 3

## hsi.read_waypoint_data

Read position, grid and elevation of the selected waypoint. Built, passes the tests, not flown.

- **Stands on:**
  - Verified `read.ampcd`: list_indication(4): the text of the AMPCD's page
  - Inferred (script) `read.ddi`: list_indication(2) left DDI, (3) right DDI
  - Verified `element.data_wypt`: WYPT_Grid_label: only on the DATA page's WYPT format
  - Verified `element.waypoint_fields`: WYPT_Latitude, WYPT_Longitude, WYPT_Grid, WYPT_Elev: the selected waypoint only
- **Our code:** `CAP/sources/hsi.lua` (`hsi.waypoint.details`)
- **Readback:** Fact hsi.waypoint.details, as the text on the page
- **If it can't:** Unknown until the DATA page has been shown
- **Tests:** `capabilities`
- **In the jet:** Open DATA on a waypoint with a position and compare the fields with the page

## hsi.edit_waypoint

Create or change a waypoint from given coordinates. Not built.

- **Stands on:**
  - Inferred (guide) `press.data_ufc`: Button 5 (UFC) on DATA/WYPT, then POSN, GRID or ELEV, keypad and ENT on the UFC
  - Verified `element.waypoint_fields`: WYPT_Latitude, WYPT_Longitude, WYPT_Grid, WYPT_Elev: the selected waypoint only
- **Readback:** The WYPT_ fields show the new position
- **If it can't:** Type it in by hand
- **Tests:** none
- **In the jet:** First by hand, with the log on: DATA, UFC (button 5), POSN, type a position. Shows the UFC's option names and the format it wants

## hsi.select_waypoint_absolute

Go to a waypoint by number without the arrows. Not possible with what DCS offers.

- **Stands on:**
  - Unavailable `none.waypoint_setter`: A device function, command or cockpit parameter that holds or sets the waypoint number
  - Unavailable `none.arrow_hold`: A number entry of DCS's own on the UFC (WYPT, MRKP) after holding a waypoint arrow for a second, as a forum post of 2019 describes for the real jet
- **Readback:** Would be WYPT_Page_Number and the WYPT_ fields
- **If it can't:** hsi.select_waypoint, which works the arrows
- **Tests:** none
- **In the jet:** Holding an arrow was flown with 0.9.7 and is not it. The nearest thing to a direct choice is hsi.select_by_sequence, one arrow press

## hsi.select_by_sequence

Go to a waypoint through a sequence that holds only that one. Not built.

- **Stands on:**
  - Verified `press.sequence_ufc`: Button 1 (SEQ UFC) on DATA/WYPT, then INS or DEL, a waypoint number and ENT on the UFC; button 15 selects and boxes a sequence
  - Verified `element.sequence`: WYPT_SequenceData: the waypoints of the selected sequence, on the DATA page
  - Verified `read.ufc`: list_indication(6): DCS's own UFC page, also while ours covers it
  - Verified `element.waypoint_number`: WYPT_Page_Number: the selected waypoint, on the DATA page and on the HSI main page
- **Our code:** `CAP/sources/hsi.lua` (`hsi.sequence`), `CAP/sources/ufc.lua` (`ufc.stock`)
- **Readback:** WYPT_Page_Number shows the number asked for
- **If it can't:** hsi.select_waypoint
- **Tests:** none
- **In the jet:** Done by hand with 0.9.7: with only 27 in the sequence one up arrow went from 1 to 27. Still open: how button 15 goes through the sequences and their boxes. It overwrites a sequence; so the arrow stepping stays

## hsi.read_any_waypoint

Read a waypoint that is not selected, or the whole list. Not possible with what DCS offers.

- **Stands on:**
  - Unavailable `none.waypoint_list`: Data of a waypoint that is not selected
- **Readback:** None
- **If it can't:** Select it, then hsi.read_waypoint_data
- **Tests:** none
- **In the jet:** None

## hsi.read_page

Know which display shows the HSI, and whether it is the main page, a sub-menu or DATA. Built, passes the tests, not flown.

- **Stands on:**
  - Verified `read.ampcd`: list_indication(4): the text of the AMPCD's page
  - Inferred (script) `read.ddi`: list_indication(2) left DDI, (3) right DDI
  - Verified `element.hsi_main`: CSELData_Label and HSELData_Label: on the HSI page and its sub-menus
  - Inferred (script) `element.hsi_main_menu`: CF188_HSI_ILS_Menu, our own element: there while the main menu is up, gone in MODE, VEC, ...
  - Verified `element.data_wypt`: WYPT_Grid_label: only on the DATA page's WYPT format
- **Our code:** `CAP/sources/hsi.lua` (`hsi.page.`)
- **Readback:** Facts hsi.page.left, .right and .ampcd
- **If it can't:** Unknown while a display is off; other DATA formats count as "other"
- **Tests:** `capabilities`
- **In the jet:** Put the HSI on each display in turn, open MODE, go back, open DATA: dcs.log must follow

## hsi.show_waypoint_page

Open the waypoint DATA page from the HSI. Built, passes the tests, not flown.

- **Stands on:**
  - Verified `read.ampcd`: list_indication(4): the text of the AMPCD's page
  - Inferred (script) `read.ddi`: list_indication(2) left DDI, (3) right DDI
  - Inferred (script) `element.hsi_main_menu`: CF188_HSI_ILS_Menu, our own element: there while the main menu is up, gone in MODE, VEC, ...
  - Verified `element.data_wypt`: WYPT_Grid_label: only on the DATA page's WYPT format
  - Inferred (script) `press.data`: Button 10, DATA, on the HSI main menu
- **Our code:** `CAP/commands/hsi.lua` (`hsi.show_waypoint_page`), `ILS/ils_device.lua` (`local function press_display`)
- **Readback:** WYPT_Grid_label appears on that display
- **If it can't:** Reports a timeout and presses nothing more; the pilot presses DATA
- **Tests:** `capabilities`
- **In the jet:** Press DATA by hand and see in dcs.log if data_wypt comes up straight away. If so set this to flown

## hsi.show

Bring the HSI up on a display. Not built.

- **Stands on:**
  - Inferred (script) `press.menu`: Button 18 (MENU), then button 2 (HSI) on the SUPT menu
  - Verified `element.hsi_main`: CSELData_Label and HSELData_Label: on the HSI page and its sub-menus
- **Readback:** Fact hsi.page.<display> becomes main
- **If it can't:** The pilot selects it
- **Tests:** none
- **In the jet:** Press MENU on the AMPCD from several pages and note when SUPT comes up

## hsi.scale

Set the map scale to a given range. Not built.

- **Stands on:**
  - Inferred (script) `press.scale`: Button 8 on the HSI main menu steps the scale
  - Verified `element.scale`: "SCL/40" on button 8: the map scale
- **Our code:** `CAP/sources/hsi.lua` (`hsi.scale`)
- **Readback:** Fact hsi.scale, already read
- **If it can't:** The pilot presses the button
- **Tests:** none
- **In the jet:** Step through the scales with button 8 and note the order in dcs.log

## hsi.read_boxes

Know what is boxed: TCN, WYPT, carrier ILS, land ILS, VOR; and the selected course. Built, passes the tests, not flown.

- **Stands on:**
  - Verified `read.ampcd`: list_indication(4): the text of the AMPCD's page
  - Inferred (script) `read.ddi`: list_indication(2) left DDI, (3) right DDI
  - Inferred (script) `element.hsi_main_menu`: CF188_HSI_ILS_Menu, our own element: there while the main menu is up, gone in MODE, VEC, ...
  - Verified `element.tcn_box`: TCN_1_box: listed only while TCN is boxed
  - Inferred (script) `element.wypt_box`: WYPT_1_box: listed only while WYPT is boxed
  - Verified `element.icls_box`: ILS_1_box outside our own elements: the carrier ILS is boxed
  - Verified `element.course`: CSELData: the selected course, absent while there is none
- **Our code:** `CAP/sources/hsi.lua` (`read_main`), `ILS/stock_steering.lua` (`function self.sample`)
- **Readback:** Facts hsi.*_boxed and hsi.course
- **If it can't:** Keeps the last state while the main menu is not shown
- **Tests:** `capabilities`
- **In the jet:** Box and unbox TCN, WYPT and the carrier ILS: dcs.log must follow each

## hsi.one_steering_box

Keep only one of TCN, WYPT and VOR boxed. Works, flown.

- **Stands on:**
  - Verified `read.ampcd`: list_indication(4): the text of the AMPCD's page
  - Verified `element.tcn_box`: TCN_1_box: listed only while TCN is boxed
  - Verified `press.ampcd_steering`: The same for AMPCD_PB_5 (TCN)
- **Our code:** `ILS/stock_steering.lua` (`CF188_StockSteering`)
- **Readback:** The stock box is gone from the page
- **If it can't:** One try, then it is left alone until the box is seen off
- **Tests:** `cockpit_device`
- **In the jet:** TCN and VOR flown on the AMPCD: each unboxes the other and both stay on. Still open: WYPT, and the DDIs

## hsi.own_drawing

Our own symbols and buttons on the HSI. Works, flown.

- **Stands on:**
  - Verified `draw.page_subset`: Extra drawing files added to the HSI pages through one hook in Common_init.lua
  - Verified `argument.ampcd_buttons`: get_cockpit_draw_argument_value(183..202): AMPCD buttons 1 to 20, pressed by any means
- **Our code:** `common_init_patch.lua` (`add_subset`), `MPD/hsi_ils_button.lua` (`cf188_add_hsi_ils_button`)
- **Readback:** Our elements are listed by list_indication
- **If it can't:** Without our device the stock page shows as usual
- **Tests:** `hsi_stock_page`, `cockpit_device`
- **In the jet:** ILS button flown on the AMPCD, with its course line and dot. VOR at button 4 flown too. Still open: the VOR data beside TACAN's, and the DDIs

## Interfaces

| Interface | Evidence | Where from |
|---|---|---|
| `read.ampcd` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `read.ddi` | script | Indicator order in device_init.lua. Both were read in flight, but never with the HSI on them |
| `element.hsi_main` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `element.hsi_main_menu` | script | Main menu seen in dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada); that it goes away in a sub-menu follows from MPD_HSI_PB_Label_Main_PB_1_5 |
| `element.data_wypt` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `element.waypoint_number` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada); the main page only showed 0 there |
| `element.waypoint_fields` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada), for an empty waypoint |
| `element.tcn_box` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `element.icls_box` | flown, DCS 2.9.34.31370 | Flight of 2026-12-21 23:31Z. That log is gone, so the test sample is made up |
| `element.wypt_box` | script | Named like the TCN box; not in the logs kept |
| `element.scale` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `element.course` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `argument.ampcd_buttons` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada): holding button 7, and buttons 4 and 5 |
| `argument.ddi_buttons` | script | clickabledata.lua |
| `read.ufc` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `element.sequence` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `press.ampcd_arrows` | flown, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada): every press taken; 15 in one tick moved only 8 |
| `press.ampcd_steering` | flown, DCS 2.9.34.31370 | The box taken off again after each VOR press in dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `press.data` | script | HSI_MAIN.lua. The AMPCD went from the HSI straight to the waypoint page in dcs.log of 2026-12-22 02:41Z (core 0.9.6), pressed by the pilot, not yet by us |
| `press.menu` | script | Menu_SUPT.lua and CautAdvAndMenuPage.lua |
| `press.scale` | script | HSI_MAIN.lua gives the button the scale label |
| `press.data_ufc` | guide | ED's Hornet guide for the steps, HSI_DATA_WYPT.lua for the button label |
| `press.sequence_ufc` | flown, DCS 2.9.34.31370 | ED's Hornet guide p. 133 for the steps, HSI_DATA_WYPT.lua for the buttons. Flown by hand on 2026-12-22 02:47Z (core 0.9.7): the UFC showed GSPD, TGT, TOT, INS, DEL; INS, 27, ENT made the sequence "27" and left the selected waypoint at 1. Flown again at 04:03Z: with "27" as the sequence one press of the up arrow went from 1 to 27, further presses stayed on 27, and after changing to another sequence the arrows stepped on from 27. That button 15 boxed it follows from this, the box itself was not logged |
| `draw.page_subset` | flown, DCS 2.9.34.31370 | Our ILS and VOR buttons in dcs.log of 2026-12-22 02:09Z (core 0.9.3, Nevada) |
| `none.spare_button` | unavailable, DCS 2.9.34.31370 | dcs.log of 2026-12-22 13:21Z (core 0.12.0): a press on button 1 boxed ACL and switched the carrier ILS on. The label is in HSI_BACKUP_COMMON.lua, not in HSI_MAIN.lua |
| `none.waypoint_setter` | unavailable, DCS 2.9.34.31370 | Core 0.9.1 listed MC1, MC2, DMC, MDI, AMPCD, UFC, MUX, MDL and INS (only SetCommand, listen_*, link and performClickableAction) and 421 parameters (only fuel changed with the waypoint). Also not in the 2.9.34 cockpit Lua or the default key bindings |
| `none.arrow_hold` | unavailable, DCS 2.9.34.31370 | dcs.log of 2026-12-22 02:47Z (core 0.9.7): up arrow held for at least a second on DATA, DCS's UFC page stayed empty. ED forum topic 282345 says the same |
| `none.waypoint_list` | unavailable, DCS 2.9.34.31370 | The DATA page has one waypoint page and its controllers take no waypoint number (HSI_DATA_WYPT.lua) |
