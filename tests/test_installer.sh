#!/usr/bin/env bash
# Installer round trip on a synthetic DCS tree (no ED files needed). On Windows run it from Git Bash.
# Checks: install hooks every file, a second run changes nothing, uninstall restores every stock
# file byte for byte and leaves nothing behind, and a missing or unexpected file changes nothing.
# Also the OvGME archive: enabling and disabling it as OvGME does, and that it equals an install.
# And the updater, against a release served from this PC.
# PS picks the PowerShell, e.g. PS="powershell -ExecutionPolicy Bypass". On Windows this writes the
# real entry in the list of installed apps, so don't run it where the mod is installed.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
PS="${PS:-pwsh}"
WINDOWS=; [ "${OS:-}" = Windows_NT ] && WINDOWS=1
APP='HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\CF188Mod'
listed() { MSYS2_ARG_CONV_EXCL='*' reg query "$APP" > /dev/null 2>&1; }
SERVER=
trap '[ -z "$SERVER" ] || kill "$SERVER" 2> /dev/null || true; rm -rf "$WORK"' EXIT

DCS="$WORK/dcs"; H="$DCS/Mods/aircraft/FA-18C"
mkdir -p "$H/Cockpit/Scripts/UFC/indicator" "$H/Cockpit/Scripts/Multipurpose_Display_Group/Common/indicator" "$H/Input/FA-18C/keyboard" "$H/Input/FA-18C/joystick"
{ printf 'local count = 0\r\nlocal function counter()\r\n\tcount = count + 1\r\n\treturn count\r\nend\r\ndevices = {}\r\n'
  for i in $(seq 1 23); do printf 'devices["DEV%d"] = counter()\r\n' "$i"; done; printf 'devices["MDI_LEFT"] = counter()\r\n'
  printf 'devices["UFC"] = counter()--25'; } > "$H/Cockpit/Scripts/devices.lua"
printf 'creators = {}\r\ncreators[1] = {"avSimple"}\r\n' > "$H/Cockpit/Scripts/device_init.lua"
printf 'elements = {}\r\n' > "$H/Cockpit/Scripts/clickabledata.lua"
printf 'SAI_vertical_pointer = {}\r\nneed_to_be_closed = true\r\n' > "$H/Cockpit/Scripts/mainpanel_init.lua"
printf 'page_subsets = {}\npage_subsets[1] = "a"\npages = {}\nPAGE_HUD_NAV = 1\npages[PAGE_HUD_NAV] = {1}\n' > "$H/Cockpit/Scripts/Multipurpose_Display_Group/Common/indicator/Common_init.lua"
printf 'page_subsets = {}\r\npages = {}\r\nid_Page = {PAGE_MAIN = 1}\r\nid_pagesubset = {MAIN = 0}' > "$H/Cockpit/Scripts/UFC/indicator/UFC_init.lua"
for k in keyboard joystick; do
  printf 'local res = {keyCommands = {}}\r\njoin(res.keyCommands,{\r\n})\r\n\r\nreturn res\r\n' > "$H/Input/FA-18C/$k/default.lua"
done
# Saved Games binds: ILS (3004) and ENT (3029) on the UFC (25), the course switch (3006, 3007) on the left DDI (24),
# plus two that must not move (3017 EMCON, and the heading switch, 3004 on the DDI).
SG="$WORK/sg/DCS";  B="$SG/Config/Input/FA-18C_hornet/joystick"; mkdir -p "$B"
printf 'local diff = {\n\t["keyDiffs"] = {\n\t\t["d3004pnilu3004cd25vd1vpnilvu0"] = {},\n\t\t["d3017pnilu3017cd25vd1vpnilvu0"] = {},\n\t\t["d3029pnilu3029cd25vd1vpnilvu0"] = {},\n\t\t["d3006pnilu3006cd24vd1vpnilvu0"] = {},\n\t\t["d3007pnilu3007cd24vd-1vpnilvu0"] = {},\n\t\t["d3004pnilu3004cd24vd1vpnilvu0"] = {},\n\t},\n}\nreturn diff\n' > "$B/WinWing UFC.diff.lua"
cp -r "$DCS" "$WORK/orig"; cp -r "$WORK/sg" "$WORK/orig_sg"

PKG="$WORK/pkg"; mkdir -p "$PKG/Mods/aircraft/FA-18C/bin"
echo "CF188_Core 1.2.3" > "$PKG/Mods/aircraft/FA-18C/bin/CF188_Core.dll"
cp -r "$REPO/mod/Mods/aircraft/FA-18C/Cockpit" "$PKG/Mods/aircraft/FA-18C/"
cp "$REPO/installer/install.ps1" "$PKG/"
echo 1.2.3 > "$PKG/version.txt"
win() { if [ -n "$WINDOWS" ]; then cygpath -w "$1"; else echo "$1"; fi; }
export SG_WIN="$(win "$SG")"
run() { $PS -NoProfile -File "$(win "$PKG/install.ps1")" -DcsPath "$(win "$DCS")" -SavedGamesPath "$(win "$SG")" "$@" < /dev/null; }
O="$H/Cockpit/Scripts/CF188/options.lua"
steering() { grep -q "steering_circle = $1," "$O" || { echo "steering circle isn't $1: $2"; exit 1; }; }
same_as_before() {
  diff -r "$WORK/orig" "$DCS" && diff -r "$WORK/orig_sg" "$WORK/sg" || { echo "$1"; exit 1; }
}

# Nothing is touched when a stock file is missing or not as expected.
K="$H/Input/FA-18C/keyboard/default.lua"
mv "$K" "$WORK/k"
if run > "$WORK/out0.txt"; then echo "installed without $K"; exit 1; fi
grep -q 'Nothing was changed' "$WORK/out0.txt"; cp "$WORK/k" "$K"
printf 'local res = {}\r\n' > "$K"
if run > "$WORK/out0.txt"; then echo "installed on an unexpected file"; exit 1; fi
grep -q 'Nothing was changed' "$WORK/out0.txt"; cp "$WORK/k" "$K"
run -DryRun > /dev/null
same_as_before "refusing or a dry run changed something"

# The OvGME archive. Making it changes nothing in DCS. The binds are saved for both devices.
OV="$WORK/ov"; PLAIN=FA-18C-ILS-VOR-Mod; CIRCLE=FA-18C-ILS-VOR-Mod-Steering-Circle
ovgme() { run -MakeOvGME "$(win "$OV")" "$@"; }
ovgme -DryRun > /dev/null; test ! -e "$OV"
same_as_before "a dry run of the archive changed something"
ovgme -NoBindMigration > /dev/null
same_as_before "making the archive changed something"
ovgme > /dev/null
diff -r "$WORK/orig" "$DCS"
for d in 25 26; do for c in 3004 3029; do
  test "$(grep -c "\"d${c}pnilu${c}cd${d}vd1vpnilvu0\"" "$B/WinWing UFC.diff.lua")" -eq 1 || { cat "$B/WinWing UFC.diff.lua"; echo "bind $c isn't there once for device $d"; exit 1; }
done; done
for key in d3006pnilu3006cd24vd1vpnilvu0 d3007pnilu3007cd24vd-1vpnilvu0 d10011pnilu10011cd26vd1vpnilvu0 d10012pnilu10012cd26vd-1vpnilvu0; do
  test "$(grep -c "\"$key\"" "$B/WinWing UFC.diff.lua")" -eq 1 || { cat "$B/WinWing UFC.diff.lua"; echo "$key isn't there once"; exit 1; }
done
if command -v luac5.1 >/dev/null; then luac5.1 -p "$B/WinWing UFC.diff.lua"; fi
cp "$B/WinWing UFC.diff.lua" "$WORK/binds"
ovgme > /dev/null; cmp "$WORK/binds" "$B/WinWing UFC.diff.lua"
test "$(ls "$OV" | wc -l)" -eq 2
for NAME in $PLAIN $CIRCLE; do
Z="$OV/$NAME.zip"
# OvGME wants the folder in the zip to be called like the zip.
# (orig_filename: Python would turn backslashes into slashes on Windows.)
"$(command -v python3 || command -v python)" - "$(win "$Z")" "$(win "$WORK/un")" << 'PY' | tr -d '\r' > "$WORK/names"
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    print("\n".join(i.orig_filename for i in z.infolist()))
    z.extractall(sys.argv[2])
PY
if grep -vE '^('"$NAME"'/.*|VERSION\.txt|README\.txt)$' "$WORK/names"; then echo "unexpected names in the archive"; exit 1; fi
if grep -F '\' "$WORK/names"; then echo "backslashes in the archive"; exit 1; fi
test "$(cat "$WORK/un/VERSION.txt")" = 1.2.3
M="$WORK/un/$NAME"
test -z "$(find "$M" -name '*.cf188-backup')"
done
# The two differ in the steering circle only.
P="$WORK/un/$PLAIN"; M="$WORK/un/$CIRCLE"
diff -rq "$P" "$M" > "$WORK/differ" || true
test "$(wc -l < "$WORK/differ")" -eq 1 && grep -q 'options.lua' "$WORK/differ" || { cat "$WORK/differ"; echo "the archives differ in more than the options"; exit 1; }
cp -r "$P/." "$DCS/"; steering false "the archive without the circle"
rm -rf "$DCS"; cp -r "$WORK/orig" "$DCS"
# Enable it the way OvGME does. The installer then keeps its hands off.
cp -r "$M/." "$DCS/"; steering true "the archive with the circle"
for a in "" -Uninstall "-MakeOvGME $(win "$OV")"; do
  # shellcheck disable=SC2086
  if run $a > "$WORK/ov2.txt"; then echo "ran '$a' while OvGME has it enabled"; exit 1; fi
  grep -q 'Disable it in OvGME' "$WORK/ov2.txt"
done
diff -r "$M/Mods" "$DCS/Mods"
# Disable: OvGME puts back what it replaced and deletes what it added.
rm -rf "$DCS"; cp -r "$WORK/orig" "$DCS"
rm -rf "$WORK/sg"; cp -r "$WORK/orig_sg" "$WORK/sg"
# An install gives the same files, but for each way's own notes. No archive is made on top of it.
run -SteeringCircle On > /dev/null
diff -r -x '*.cf188-backup' -x device-id.txt -x ovgme.txt "$M/Mods" "$DCS/Mods"
if ovgme > "$WORK/ov3.txt"; then echo "made an archive from hooked files"; exit 1; fi
grep -q 'Run Uninstall.cmd first' "$WORK/ov3.txt"
run -Uninstall > /dev/null; rmdir "$H/bin"
same_as_before "uninstall after the archive test"

run > "$WORK/out1.txt"
test -f "$H/bin/CF188_Core.dll"
grep -q "Version: 1.2.3" "$WORK/out1.txt"
steering false "nobody chose it"
[ -z "$WINDOWS" ] || listed || { echo "not in the list of installed apps"; exit 1; }
test -f "$H/Cockpit/Scripts/CF188/ILS/ils_device.lua"
for f in Cockpit/Scripts/devices.lua Cockpit/Scripts/device_init.lua Cockpit/Scripts/clickabledata.lua Cockpit/Scripts/mainpanel_init.lua \
         Cockpit/Scripts/Multipurpose_Display_Group/Common/indicator/Common_init.lua \
         Cockpit/Scripts/UFC/indicator/UFC_init.lua Input/FA-18C/keyboard/default.lua Input/FA-18C/joystick/default.lua; do
  grep -q "CF188-MOD BEGIN" "$H/$f" || { echo "not hooked: $f"; exit 1; }
  if command -v luac5.1 >/dev/null; then luac5.1 -p "$H/$f"; fi
done
# An older version installed on top leaves this hook without its file: it must not stop the main panel.
grep -q '^pcall(dofile, .*mainpanel_patch' "$H/Cockpit/Scripts/mainpanel_init.lua" || { echo "main panel hook isn't safe"; exit 1; }
grep -q 'return res' "$H/Input/FA-18C/keyboard/default.lua"
grep -q 'ufc-reroute' "$H/Input/FA-18C/joystick/default.lua"
grep -q '"d3004pnilu3004cd26vd1vpnilvu0"' "$B/WinWing UFC.diff.lua" || { cat "$B/WinWing UFC.diff.lua"; echo "ILS bind not moved"; exit 1; }
grep -q '"d3029pnilu3029cd26vd1vpnilvu0"' "$B/WinWing UFC.diff.lua"
grep -q '"d3017pnilu3017cd25vd1vpnilvu0"' "$B/WinWing UFC.diff.lua"
for key in d10011pnilu10011cd26vd1vpnilvu0 d10012pnilu10012cd26vd-1vpnilvu0 d3004pnilu3004cd24vd1vpnilvu0; do
  grep -q "\"$key\"" "$B/WinWing UFC.diff.lua" || { cat "$B/WinWing UFC.diff.lua"; echo "course switch bind not moved, or too much: $key"; exit 1; }
done

run -SteeringCircle On > "$WORK/out2.txt"; steering true "chosen"
test "$(grep -c 'already up to date' "$WORK/out2.txt")" -eq 10 || { cat "$WORK/out2.txt"; echo "second run changed files"; exit 1; }

# A DCS update replaces a hooked file: installing again hooks it and backs up the new one.
printf 'elements = {}\r\nelements.new = 1\r\n' | tee "$WORK/orig/Mods/aircraft/FA-18C/Cockpit/Scripts/clickabledata.lua" > "$H/Cockpit/Scripts/clickabledata.lua"
# It also adds a device, so ours gets the next number, and the binds follow.
{ cat "$WORK/orig/Mods/aircraft/FA-18C/Cockpit/Scripts/devices.lua"; printf '\r\ndevices["NEW"] = counter()'; } > "$WORK/devices"
cp "$WORK/devices" "$WORK/orig/Mods/aircraft/FA-18C/Cockpit/Scripts/devices.lua"
cp "$WORK/devices" "$H/Cockpit/Scripts/devices.lua"
run > /dev/null; steering true "an update keeps the choice"
run -SteeringCircle Off > /dev/null; steering false "switched off again"
rm "$O"; run > /dev/null; steering true "0.11 had it without a choice"
grep -q "CF188-MOD BEGIN" "$H/Cockpit/Scripts/clickabledata.lua"
grep -q '"d3004pnilu3004cd27vd1vpnilvu0"' "$B/WinWing UFC.diff.lua" || { echo "binds didn't follow the device"; exit 1; }
grep -q '"d10012pnilu10012cd27vd-1vpnilvu0"' "$B/WinWing UFC.diff.lua" || { echo "course bind didn't follow the device"; exit 1; }
# Uninstalling right after an update, with our line gone from devices.lua, still gives them back.
cp "$WORK/devices" "$H/Cockpit/Scripts/devices.lua"
echo symbols > "$H/bin/CF188_Core.pdb"

if [ -n "$WINDOWS" ]; then
  # What Settings > Apps runs, without the wait at the end.
  $PS -NoProfile -Command '$c = (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\CF188Mod").UninstallString; if ($c -notmatch "-Pause") { exit 1 }; cmd /c ($c.Replace(" -Pause", "") + " -SavedGamesPath `"" + $env:SG_WIN + "`""); exit $LASTEXITCODE'
  if listed; then echo "still in the list of installed apps"; exit 1; fi
else
  run -Uninstall > /dev/null
fi
rmdir "$H/bin" # the stock folder has FA18C.dll in it
same_as_before "uninstall didn't restore everything"

# A file changed since the install keeps its backup.
run > /dev/null; echo '-- mine' >> "$H/Cockpit/Scripts/devices.lua"; run -Uninstall > "$WORK/out3.txt"
grep -q 'kept .*devices.lua.cf188-backup' "$WORK/out3.txt"
test -f "$H/Cockpit/Scripts/devices.lua.cf188-backup"

# --- Updater ---
rm -rf "$DCS" "$WORK/sg"; cp -r "$WORK/orig" "$DCS"; cp -r "$WORK/orig_sg" "$WORK/sg"
PY="$(command -v python3 || command -v python)"
WEB="$WORK/web"; mkdir "$WEB"
# release <version> <version in the package> [digest]: what GitHub would answer, and the zip.
release() {
  rm -rf "$WORK/next"; mkdir "$WORK/next"; cp -r "$PKG" "$WORK/next/Mod-$1"
  echo "CF188_Core $2" > "$WORK/next/Mod-$1/Mods/aircraft/FA-18C/bin/CF188_Core.dll"; echo "$2" > "$WORK/next/Mod-$1/version.txt"
  "$PY" - "$(win "$WEB")" "$(win "$WORK/next")" "$1" "$PORT" "${3:-}" << 'PY'
import hashlib, json, os, shutil, sys
web, src, version, port, digest = sys.argv[1:]
data = open(shutil.make_archive(os.path.join(web, "mod"), "zip", src), "rb").read()
url = "http://127.0.0.1:%s/" % port
json.dump({"tag_name": "v" + version, "html_url": url + "releases/tag/v" + version, "body": "**Install:** by hand\n\n- A **new** thing",
           "assets": [{"name": "mod.zip", "browser_download_url": url + "mod.zip",
                       "digest": digest or "sha256:" + hashlib.sha256(data).hexdigest()}]},
          open(os.path.join(web, "latest.json"), "w"))
PY
}
PORT="$("$PY" -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])' | tr -d '\r')"
"$PY" -m http.server "$PORT" --bind 127.0.0.1 --directory "$(win "$WEB")" > /dev/null 2>&1 & SERVER=$!
update() { run -Update -ReleaseUrl "http://127.0.0.1:$PORT/latest.json" "$@" > "$WORK/up.txt"; }
says() { grep -qF "$1" "$WORK/up.txt" || { cat "$WORK/up.txt"; echo "the updater didn't say: $1"; exit 1; }; }
installed() { grep -q "CF188_Core $1" "$H/bin/CF188_Core.dll" || { cat "$WORK/up.txt"; echo "$1 isn't installed"; exit 1; }; }
release 1.2.3 1.2.3
for _ in $(seq 50); do "$PY" -c "import urllib.request as u; u.urlopen('http://127.0.0.1:$PORT/latest.json')" 2> /dev/null && break; sleep 0.2; done

run -SteeringCircle On -NoKeybinds > /dev/null
cp -r "$DCS" "$WORK/before"
unchanged() { diff -r "$WORK/before" "$DCS" || { cat "$WORK/up.txt"; echo "$1"; exit 1; }; }
update -Yes; says 'You have the newest version.'; unchanged "updated to the same version"
release 1.2.2 1.2.2; update -Yes; says 'newer than the newest release'; unchanged "went back to an older version"
release 1.10.0 1.10.0; update; says 'A new thing'; says 'Nothing was changed'; unchanged "updated without a yes"
update -Yes -DryRun; says 'would install 1.10.0'; unchanged "a dry run updated"
release 1.10.0 1.10.0 sha256:00; if update -Yes; then echo "took a damaged download"; exit 1; fi; says "doesn't match the checksum"; unchanged "a damaged download changed something"
release 1.10.0 1.9.0; if update -Yes; then echo "took the wrong package"; exit 1; fi; says "isn't as expected"; unchanged "the wrong package changed something"
mv "$WEB/latest.json" "$WORK/latest.json"; if update -Yes; then echo "no release, but no error"; exit 1; fi; says "couldn't ask GitHub"; unchanged "no answer changed something"
# The update itself keeps the steering circle and the missing key binds as they were.
release 1.10.0 1.10.0; update -Yes; says 'Version 1.10.0 is installed.'; installed 1.10.0; steering true "the update keeps the choice"
if grep -q 'BEGIN keybinds' "$H/Input/FA-18C/keyboard/default.lua"; then echo "the update added key binds"; exit 1; fi
# A DCS update that undoes a hook is noticed, and repaired without a new version.
cp "$WORK/orig/Mods/aircraft/FA-18C/Cockpit/Scripts/clickabledata.lua" "$H/Cockpit/Scripts/clickabledata.lua"
update; says 'parts of it are missing'
update -Yes; says 'Version 1.10.0 is installed.'; grep -q 'CF188-MOD BEGIN' "$H/Cockpit/Scripts/clickabledata.lua"
# With OvGME it only explains what to do.
touch "$H/Cockpit/Scripts/CF188/ovgme.txt"; release 1.11.0 1.11.0; update -Yes; says 'Disable the mod in OvGME'; installed 1.10.0
rm "$H/Cockpit/Scripts/CF188/ovgme.txt"
if [ -n "$WINDOWS" ]; then
  LINK="$(cygpath -u "$($PS -NoProfile -Command "[Environment]::GetFolderPath('Programs')" | tr -d '\r')")/Update ILS VOR Mod.lnk"
  test -f "$LINK" || { echo "the updater isn't in the Start menu"; exit 1; }
fi
# A failing installer in the new package is reported.
release 1.11.0 1.11.0; mv "$H/Input/FA-18C/joystick/default.lua" "$WORK/k"
if update -Yes; then echo "a failed update looked fine"; exit 1; fi; says "didn't finish"; installed 1.10.0
mv "$WORK/k" "$H/Input/FA-18C/joystick/default.lua"
run -Uninstall > /dev/null; rmdir "$H/bin"
if [ -n "$WINDOWS" ] && [ -e "$LINK" ]; then echo "the updater is still in the Start menu"; exit 1; fi
same_as_before "uninstall after an update"
# Without the mod, it installs the newest one.
update -Yes; says 'not installed'; installed 1.11.0; steering false "nobody chose it"
run -Uninstall > /dev/null
# LIVE=1: once more with the real newest release. Only a warning, because it needs GitHub and a published release.
if [ -n "${LIVE:-}" ]; then
  if run -Update -Yes > "$WORK/up.txt" && grep 'is installed\.' "$WORK/up.txt"; then echo "Updated from GitHub."
  else echo "::warning::the updater couldn't install the newest release from GitHub"; cat "$WORK/up.txt"; fi
  run -Uninstall > /dev/null
fi
echo "Installer round trip passed."
