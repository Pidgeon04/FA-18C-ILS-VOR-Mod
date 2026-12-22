# HSI readouts from a real flight

What `list_indication()` returned, copied from `dcs.log` (2026-12-22 02:09Z, DCS 2.9.34.31370,
core 0.9.3, Nevada). `tests/test_capabilities.lua` replays them.

The code that wrote these blocks (`dump_indications`) was removed in 0.11.1. To record them again after a
DCS update, bring it back from commit 50640b0 (`CF188/ILS/ils_device.lua`), press ILS on the UFC with the
HSI in each of these states, and replace the files. A failing test then shows what ED changed.

`ampcd_main` has nothing boxed. Not from a flight: the boxed carrier ILS, boxed WYPT, mark points and the HSI on a DDI. The test
makes those up from the files here.
