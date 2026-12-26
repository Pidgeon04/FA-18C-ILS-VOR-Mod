<#
.SYNOPSIS
    Installs, updates or removes the F/A-18C ILS VOR Mod in a DCS World install.

.DESCRIPTION
    - Copies CF188_Core.dll and the Cockpit\Scripts\CF188 folder into Mods\aircraft\FA-18C.
    - Adds the small hook lines to the stock files, each wrapped in
      "-- CF188-MOD BEGIN <id>" / "-- CF188-MOD END <id>" markers, so re-running replaces
      them instead of duplicating them, and -Uninstall removes exactly what was added.
    - Keeps a backup of every file it edits (<file>.cf188-backup). -Uninstall deletes a backup
      once the file is the same as it again.
    - Adds "ILS VOR Mod" to Windows' list of installed apps, so it can be removed from there too, and
      "Update ILS VOR Mod" to the Start menu.
    - Checks everything first: if a stock file is missing or not as expected, nothing is changed.

    Works from a release package (Install.cmd next to a Mods\ folder) or from a repo
    checkout after a local build (uses build\Release\CF188_Core.dll and mod\).

.PARAMETER DcsPath
    DCS World install folder. If omitted, common Steam and standalone locations are tried.

.PARAMETER Uninstall
    Remove the mod's files and hook lines.

.PARAMETER Update
    Looks on GitHub for a newer published release, and after a yes downloads and installs it with the choices made
    before. Also puts the mod back if a DCS update has undone it.

.PARAMETER Yes
    With -Update: don't ask, just do it.

.PARAMETER ReleaseUrl
    With -Update: where to ask for the newest release. Only the tests change this.

.PARAMETER SteeringCircle
    On or Off: the optional F-16 style steering circle on the HUD. If omitted, the installer asks, and
    offers what is installed now. Where it can't ask, it keeps that, or leaves the circle off.

.PARAMETER NoKeybinds
    Don't add the optional ILS key binds to the Input files.

.PARAMETER NoBindMigration
    Don't move your existing UFC button binds (Saved Games\DCS\Config\Input) over to the mod.

.PARAMETER SavedGamesPath
    DCS Saved Games folder(s). If omitted, Saved Games\DCS and Saved Games\DCS.openbeta are used.

.PARAMETER MakeOvGME
    Changes nothing in DCS. Writes two mod archives for OvGME into this folder: FA-18C-ILS-VOR-Mod.zip, and
    FA-18C-ILS-VOR-Mod-Steering-Circle.zip, which has the steering circle too. They are made from this PC's own DCS
    files, because OvGME replaces whole files where this script adds lines.

.PARAMETER DryRun
    Show what would change without writing anything.

.PARAMETER Pause
    Wait for Enter at the end (used when Windows starts this in a window of its own).

.EXAMPLE
    .\install.ps1
.EXAMPLE
    .\install.ps1 -DcsPath "D:\DCS World" -Uninstall
#>
[CmdletBinding()]
param(
    [string]$DcsPath,
    [switch]$Uninstall,
    [switch]$Update,
    [switch]$Yes,
    [string]$ReleaseUrl = 'https://api.github.com/repos/Pidgeon04/FA-18C-ILS-VOR-Mod/releases/latest',
    [ValidateSet('On', 'Off')][string]$SteeringCircle,
    [switch]$NoKeybinds,
    [switch]$NoBindMigration,
    [string[]]$SavedGamesPath,
    [string]$MakeOvGME,
    [switch]$DryRun,
    [switch]$Pause
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Aircraft = 'Mods/aircraft/FA-18C'
$Marker = 'CF188-MOD'
$OnWindows = $env:OS -eq 'Windows_NT'

function Write-Step($msg) { Write-Host "  $msg" }
function Write-Ok($msg) { Write-Host "  [ok] $msg" -ForegroundColor Green }
function Write-Warn2($msg) { Write-Host "  [!] $msg" -ForegroundColor Yellow }

# --- Locate DCS ------------------------------------------------------------------
function Find-Dcs {
    $candidates = @(
        "${env:ProgramFiles(x86)}\Steam\steamapps\common\DCSWorld",
        "$env:ProgramFiles\Eagle Dynamics\DCS World",
        "$env:ProgramFiles\Eagle Dynamics\DCS World OpenBeta",
        'C:\Program Files (x86)\Steam\steamapps\common\DCSWorld',
        'C:\Program Files\Eagle Dynamics\DCS World'
    )
    # Standalone installer writes its path to the registry.
    foreach ($key in 'HKCU:\Software\Eagle Dynamics\DCS World', 'HKCU:\Software\Eagle Dynamics\DCS World OpenBeta') {
        try {
            $p = (Get-ItemProperty -Path $key -ErrorAction Stop).Path
            if ($p) { $candidates = @($p) + $candidates }
        } catch { }
    }
    # Steam libraries on other drives.
    $vdf = "${env:ProgramFiles(x86)}\Steam\steamapps\libraryfolders.vdf"
    if (Test-Path $vdf) {
        foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
            $candidates += (Join-Path ($m.Groups[1].Value -replace '\\\\', '\') 'steamapps\common\DCSWorld')
        }
    }
    foreach ($c in $candidates) {
        if ($c -and (Test-Path (Join-Path $c "$Aircraft/Cockpit/Scripts/device_init.lua"))) { return (Resolve-Path $c).Path }
    }
    return $null
}

# --- Locate the payload (release package or repo checkout) -------------------------
function Find-Payload {
    $here = $PSScriptRoot
    $pkg = Join-Path $here $Aircraft
    if (Test-Path (Join-Path $pkg 'bin/CF188_Core.dll')) {
        $version = Join-Path $here 'version.txt'
        return @{ Dll = Join-Path $pkg 'bin/CF188_Core.dll'; Scripts = Join-Path $pkg 'Cockpit/Scripts/CF188'
            Version = $(if (Test-Path $version) { (Get-Content $version -Raw).Trim() } else { 'unknown' }) }
    }
    $repo = Split-Path $here -Parent
    $modScripts = Join-Path $repo "mod/$Aircraft/Cockpit/Scripts/CF188"
    foreach ($cfg in 'Release', 'RelWithDebInfo', 'Debug') {
        $dll = Join-Path $repo "build/$cfg/CF188_Core.dll"
        if ((Test-Path $dll) -and (Test-Path $modScripts)) { return @{ Dll = $dll; Scripts = $modScripts; Version = 'local build' } }
    }
    return $null
}

# --- Text helpers: keep each file's encoding and line endings ------------------------
function Read-Text($path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $text = [Text.Encoding]::UTF8.GetString($bytes, ($(if ($bom) { 3 } else { 0 })), $bytes.Length - $(if ($bom) { 3 } else { 0 }))
    $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    return @{ Text = $text; Bom = $bom; NL = $nl }
}

function Write-Text($path, $doc) {
    if ($DryRun) { return }
    $enc = New-Object Text.UTF8Encoding($doc.Bom)
    [IO.File]::WriteAllText($path, $doc.Text, $enc)
}

# $fresh: the file has nothing of ours in it, so it is the state to go back to. That replaces an
# older backup, e.g. from before a DCS update.
function Save-Backup($path, $fresh) {
    if ($MakeOvGME) { return } # works on copies
    $bak = "$path.cf188-backup"
    if (-not $DryRun -and ($fresh -or -not (Test-Path $bak))) { Copy-Item $path $bak -Force }
}

# After an uninstall: a backup that equals the file has done its job. Any other is left alone.
function Remove-Backup($path) {
    $bak = "$path.cf188-backup"
    if (-not (Test-Path $bak)) { return }
    if ((Test-Path $path) -and (Get-FileHash $bak).Hash -eq (Get-FileHash $path).Hash) {
        if (-not $DryRun) { Remove-Item $bak -Force }
    } else {
        Write-Step "kept $bak (differs from the file now, e.g. after a DCS update or new binds)"
    }
}

# Blocks are stored so that removing them gives back the original bytes exactly
# (that matters for the multiplayer integrity check after an uninstall):
#   'end' blocks are "<newline>-- BEGIN ... -- END" appended with no trailing newline,
#   inserted blocks are "-- BEGIN ... -- END<newline>" placed at the start of a line.
function Remove-Block($text, $id, $where) {
    $eid = [regex]::Escape($id)
    if ($where -eq 'end') {
        $pattern = "(?s)\r?\n-- $Marker BEGIN $eid .*?-- $Marker END $eid(?=\r?\n|$)"
    } else {
        $pattern = "(?ms)^-- $Marker BEGIN $eid .*?^-- $Marker END $eid\r?\n"
    }
    return [regex]::Replace($text, $pattern, '')
}

function Make-Block($id, [string[]]$lines, $nl, $where) {
    $all = @("-- $Marker BEGIN $id (added by the CF-188 mod installer, do not edit)") + $lines + @("-- $Marker END $id")
    if ($where -eq 'end') { return $nl + ($all -join $nl) }
    return ($all -join $nl) + $nl
}

# Where: 'end' appends; 'before-return-res' inserts before the last "return res".
function Set-Hook($relPath, $id, [string[]]$lines, $where) {
    $path = Join-Path $Hornet $relPath
    if (-not (Test-Path $path)) { Write-Warn2 "$relPath not found, skipped"; return }
    $doc = Read-Text $path
    $eid = [regex]::Escape($id)
    $existing = [regex]::Match($doc.Text, "(?ms)^-- $Marker BEGIN $eid .*?^-- $Marker END $eid\r?\n")
    $text = Remove-Block $doc.Text $id $where
    if ($lines) {
        $block = Make-Block $id $lines $doc.NL $where
        if ($where -ne 'end' -and $existing.Success) {
            # Update in place, so several blocks in one file keep their order on re-runs.
            $at = $existing.Index
            $text = $text.Substring(0, $at) + $block + $text.Substring($at)
        } elseif ($where -eq 'before-return-res') {
            $m = [regex]::Matches($text, '(?m)^[ \t]*return\s+res\b')
            if ($m.Count -eq 0) { Write-Warn2 "$relPath has no 'return res', skipped"; return }
            $at = $m[$m.Count - 1].Index
            $text = $text.Substring(0, $at) + $block + $text.Substring($at)
        } else {
            $text += $block
        }
    }
    if ($text -ne $doc.Text) {
        if ($lines) { Save-Backup $path (-not $doc.Text.Contains("-- $Marker BEGIN ")) }
        $doc.Text = $text
        Write-Text $path $doc
        Write-Ok ($(if ($lines) { "hooked $relPath" } else { "unhooked $relPath" }))
    } else {
        Write-Step "$relPath already up to date"
    }
}

# --- Hooks ------------------------------------------------------------------------------
$Hooks = @(
    @{ File = 'Cockpit/Scripts/devices.lua'; Id = 'device'; Where = 'end'; Lines = @(
        'devices["CF188_ILS"]                = counter()') },
    @{ File = 'Cockpit/Scripts/device_init.lua'; Id = 'creator'; Where = 'end'; Lines = @(
        'creators[devices.CF188_ILS] = {"avLuaDevice", LockOn_Options.script_path.."CF188/ILS/ils_device.lua"}') },
    @{ File = 'Cockpit/Scripts/UFC/indicator/UFC_init.lua'; Id = 'ufc-page'; Where = 'end'; Lines = @(
        'page_subsets[id_pagesubset.MAIN] = LockOn_Options.script_path.."CF188/UFC/cf188_ufc_stock_page.lua"',
        'page_subsets[1] = LockOn_Options.script_path.."CF188/UFC/cf188_ufc_ils_page.lua"',
        'pages[id_Page.PAGE_MAIN] = {id_pagesubset.MAIN, 1}') },
    @{ File = 'Cockpit/Scripts/clickabledata.lua'; Id = 'clickables'; Where = 'end'; Lines = @(
        'dofile(LockOn_Options.script_path.."CF188/UFC/clickables_patch.lua")') },
    # HUD needles, HSI ILS button and ADI bars: extra drawing files on the stock pages.
    @{ File = 'Cockpit/Scripts/Multipurpose_Display_Group/Common/indicator/Common_init.lua'; Id = 'hud-ils'; Where = 'end'; Lines = @(
        'dofile(LockOn_Options.script_path.."CF188/common_init_patch.lua")') },
    # ILS needles on the SARI (standby attitude indicator). pcall: installing 0.12.0 or older on top
    # leaves this line behind without its file, and the cockpit must still load.
    @{ File = 'Cockpit/Scripts/mainpanel_init.lua'; Id = 'sari'; Where = 'end'; Lines = @(
        'pcall(dofile, LockOn_Options.script_path.."CF188/mainpanel_patch.lua")') }
)
$KeybindLines = @(
    'join(res.keyCommands, {',
    "    {down = 10001, cockpit_device_id = devices.CF188_ILS, value_down = 1.0, name = _('ILS Power Toggle'),       category = _('Land Navigation')},",
    '})'
)
# Key binds and HOTAS/WinWing buttons bound to UFC buttons go to the stock UFC device
# directly, which skips the ILS page. Point them at CF188_ILS instead; it passes every
# press it doesn't use on to the stock UFC.
$UfcRerouteLines = @(
    'do',
    '    local cf188_ufc = {',
    '        [UFC_commands.FuncSwAP] = true, [UFC_commands.FuncSwIFF] = true, [UFC_commands.FuncSwTCN] = true,',
    '        [UFC_commands.FuncSwILS] = true, [UFC_commands.FuncSwDL] = true, [UFC_commands.FuncSwBCN] = true,',
    '        [UFC_commands.FuncSwOnOff] = true,',
    '        [UFC_commands.OptSw1] = true, [UFC_commands.OptSw2] = true, [UFC_commands.OptSw3] = true,',
    '        [UFC_commands.OptSw4] = true, [UFC_commands.OptSw5] = true,',
    '        [UFC_commands.KbdSw0] = true, [UFC_commands.KbdSw1] = true, [UFC_commands.KbdSw2] = true,',
    '        [UFC_commands.KbdSw3] = true, [UFC_commands.KbdSw4] = true, [UFC_commands.KbdSw5] = true,',
    '        [UFC_commands.KbdSw6] = true, [UFC_commands.KbdSw7] = true, [UFC_commands.KbdSw8] = true,',
    '        [UFC_commands.KbdSw9] = true, [UFC_commands.KbdSwCLR] = true, [UFC_commands.KbdSwENT] = true,',
    '    }',
    # The course switch gets numbers of our own: the UFC has the same ones as the left DDI.
    '    local cf188_course = {[MDI_commands.MDI_Left_CRS_Positive] = 10011, [MDI_commands.MDI_Left_CRS_Negative] = 10012}',
    '    if devices.CF188_ILS and res and res.keyCommands then',
    '        for _, k in ipairs(res.keyCommands) do',
    '            if k.cockpit_device_id == devices.UFC and cf188_ufc[k.down] then',
    '                k.cockpit_device_id = devices.CF188_ILS',
    '            elseif k.cockpit_device_id == devices.MDI_LEFT and cf188_course[k.down] then',
    '                k.down = cf188_course[k.down]',
    '                k.up = k.down',
    '                k.cockpit_device_id = devices.CF188_ILS',
    '            end',
    '        end',
    '    end',
    'end'
)
foreach ($kind in 'keyboard', 'joystick') {
    $Hooks += @{ File = "Input/FA-18C/$kind/default.lua"; Id = 'keybinds'; Where = 'before-return-res'; Lines = $KeybindLines; Optional = $true }
    $Hooks += @{ File = "Input/FA-18C/$kind/default.lua"; Id = 'ufc-reroute'; Where = 'before-return-res'; Lines = $UfcRerouteLines }
}

# --- Move the user's existing UFC binds --------------------------------------------------
# DCS saves binds in Saved Games\DCS\Config\Input\FA-18C_hornet\<kind>\*.diff.lua, keyed by
# command and device, e.g. "d3004pnilu3004cd25vd1vpnilvu0" = UFC (device 25) ILS button.
# Once the UFC binds point at CF188_ILS the keys change, so rename them to keep the binds.
# UFC_commands ids (command_defs.lua, counter starts at 3000): function buttons 3001-3007,
# option select 3010-3014, keypad 0-9/CLR/ENT 3018-3029.
$UfcCommandIds = @(3001..3007) + @(3010..3014) + @(3018..3029)

function Get-DeviceId($name) {
    $path = Join-Path $Scripts 'devices.lua'
    if (-not (Test-Path $path)) { return $null }
    $n = 0
    foreach ($line in ((Read-Text $path).Text -split "\r?\n")) {
        if ($line -match '^\s*devices\[\s*"([^"]+)"\s*\]\s*=\s*counter\(\)') {
            $n++
            if ($Matches[1] -eq $name) { return $n }
        }
    }
    return $null
}

# The names DCS saves our binds under, for the stock devices or for ours, in the same order. $dev is the
# stock UFC's number or ours. The course switch is on the left DDI: 3006 = more, 3007 = less.
function Get-BindKeys($dev) {
    foreach ($id in $UfcCommandIds) { 'd{0}pnilu{0}cd{1}vd1vpnilvu0' -f $id, $dev }
    $ddi = Get-DeviceId 'MDI_LEFT'
    if (-not $ddi) { return }
    if ($dev -eq (Get-DeviceId 'UFC')) {
        "d3006pnilu3006cd${ddi}vd1vpnilvu0"
        "d3007pnilu3007cd${ddi}vd-1vpnilvu0"
    } else {
        "d10011pnilu10011cd${dev}vd1vpnilvu0"
        "d10012pnilu10012cd${dev}vd-1vpnilvu0"
    }
}

# The device number our binds were last given. Kept with the mod's files: a DCS update can take our
# line out of devices.lua, or add devices so that ours gets another number.
function Get-LastDeviceId {
    $note = Join-Path $Scripts 'CF188/device-id.txt'
    if (Test-Path $note) { return [int](Get-Content $note -Raw).Trim() }
    return Get-DeviceId 'CF188_ILS'
}

function Get-SavedGamesDirs {
    if ($SavedGamesPath) { return @($SavedGamesPath | Where-Object { Test-Path $_ }) }
    $root = $null
    try {
        $root = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders' -ErrorAction Stop).'{4C5C32FF-BB9D-43b0-B5B4-2D72E54EAAA4}'
    } catch { }
    if (-not $root -and $env:USERPROFILE) { $root = Join-Path $env:USERPROFILE 'Saved Games' }
    if (-not $root) { return @() }
    return @('DCS', 'DCS.openbeta' | ForEach-Object { Join-Path $root $_ } | Where-Object { Test-Path $_ })
}

function Move-UfcBinds($fromDev, $toDev) {
    if ($NoBindMigration -or -not $fromDev -or -not $toDev) { return }
    $fromKeys = @(Get-BindKeys $fromDev)
    $toKeys = @(Get-BindKeys $toDev)
    foreach ($sg in (Get-SavedGamesDirs)) {
        foreach ($plane in 'FA-18C_hornet', 'FA-18C_hornet_easy') {
            $dir = Join-Path $sg "Config/Input/$plane"
            if (-not (Test-Path $dir)) { continue }
            foreach ($file in (Get-ChildItem $dir -Recurse -Filter '*.diff.lua' -File)) {
                $doc = Read-Text $file.FullName
                $text = $doc.Text
                $moved = 0
                for ($i = 0; $i -lt $fromKeys.Count; $i++) {
                    $old = '"{0}"' -f $fromKeys[$i]
                    $new = '"{0}"' -f $toKeys[$i]
                    if ($text.Contains($old) -and -not $text.Contains($new)) {
                        $text = $text.Replace($old, $new)
                        $moved++
                    }
                }
                if ($moved -gt 0) {
                    if (-not $Uninstall) { Save-Backup $file.FullName $false }
                    $doc.Text = $text
                    Write-Text $file.FullName $doc
                    Write-Ok "moved $moved bind(s) in $plane/$($file.Directory.Name)/$($file.Name)"
                }
            }
        }
    }
}

# --- OvGME archive ------------------------------------------------------------------------------
# Each zip and the folder in it must have the same name. Both are the whole mod, so only one is enabled.
$OvGMEArchives = @(
    @{ Name = 'FA-18C-ILS-VOR-Mod'; Circle = 'Off'
        About = 'Without the steering circle. Closest to the real jet.' }
    @{ Name = 'FA-18C-ILS-VOR-Mod-Steering-Circle'; Circle = 'On'
        About = 'The same, plus the optional F-16 style steering circle on the HUD. EXPERIMENTAL and untested in this version.' }
)
$OvGMENote = Join-Path $Aircraft 'Cockpit/Scripts/CF188/ovgme.txt' # only there while OvGME has it enabled

# OvGME can't edit Saved Games. So each UFC bind is saved twice, for the stock UFC and for our device:
# DCS uses the one whose command exists, and ignores the other. The binds then work with the mod
# enabled and disabled.
function Copy-UfcBinds($stockDev, $ourDev) {
    if ($NoBindMigration -or -not $stockDev -or -not $ourDev) { return }
    $stockKeys = @(Get-BindKeys $stockDev)
    $ourKeys = @(Get-BindKeys $ourDev)
    foreach ($sg in (Get-SavedGamesDirs)) {
        foreach ($plane in 'FA-18C_hornet', 'FA-18C_hornet_easy') {
            $dir = Join-Path $sg "Config/Input/$plane"
            if (-not (Test-Path $dir)) { continue }
            foreach ($file in (Get-ChildItem $dir -Recurse -Filter '*.diff.lua' -File)) {
                $doc = Read-Text $file.FullName
                $copied = 0
                for ($i = 0; $i -lt $stockKeys.Count; $i++) {
                    $keys = @($stockKeys[$i], $ourKeys[$i])
                    foreach ($pair in @($keys[0], $keys[1]), @($keys[1], $keys[0])) {
                        if ($doc.Text.Contains("[""$($pair[1])""]")) { continue }
                        # The whole entry: on one line, or up to the closing brace at the same indent.
                        $m = [regex]::Match($doc.Text, "(?ms)^([ \t]*)\[""$($pair[0])""\] = \{(?:\}|[ \t]*\r?\n.*?^\1\}),?[ \t]*\r?\n")
                        if (-not $m.Success) { continue }
                        $entry = $m.Value.TrimEnd().TrimEnd(',').Replace($pair[0], $pair[1]) + ',' + $doc.NL
                        $doc.Text = $doc.Text.Insert($m.Index, $entry)
                        $copied++
                    }
                }
                if ($copied -gt 0) {
                    $bak = "$($file.FullName).cf188-backup"
                    if (-not (Test-Path $bak)) { Copy-Item $file.FullName $bak }
                    Write-Text $file.FullName $doc
                    Write-Ok "copied $copied bind(s) in $plane/$($file.Directory.Name)/$($file.Name)"
                }
            }
        }
    }
}

function Add-ZipEntry($zip, $name, $bytes) {
    $stream = $zip.CreateEntry($name).Open()
    try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
}

# Written entry by entry: Windows PowerShell's own zip command can put backslashes in the names.
function Write-OvGMEZip($root, $version, $archive, $path) {
    Add-Type -AssemblyName System.IO.Compression
    $readme = @(
        'F/A-18C ILS VOR Mod: land navigation for the DCS Hornet.'
        'BREAKS the integrity check (IC): disable it before you join a multiplayer server that enforces it.'
        $archive.About
        'There are two archives, with and without the circle. Each is the whole mod: enable only one.'
        "Made on $(Get-Date -Format 'yyyy-MM-dd') from this PC's own DCS files. Don't share it: it holds Eagle Dynamics' files."
        'Before a DCS update: disable it. After the update: run Make-OvGME.cmd again, then enable the new one.'
    ) -join "`r`n"
    $part = "$path.part"
    $file = [IO.File]::Create($part)
    try {
        $zip = New-Object IO.Compression.ZipArchive($file, [IO.Compression.ZipArchiveMode]::Create)
        try {
            Add-ZipEntry $zip 'VERSION.txt' ([Text.Encoding]::ASCII.GetBytes($version))
            Add-ZipEntry $zip 'README.txt' ([Text.Encoding]::ASCII.GetBytes($readme))
            [void]$zip.CreateEntry("$($archive.Name)/")
            $base = (Get-Item $root).FullName.TrimEnd('\', '/').Length + 1
            foreach ($item in (Get-ChildItem $root -Recurse | Sort-Object FullName)) {
                $name = "$($archive.Name)/" + $item.FullName.Substring($base).Replace('\', '/')
                if ($item.PSIsContainer) { [void]$zip.CreateEntry("$name/") }
                else { Add-ZipEntry $zip $name ([IO.File]::ReadAllBytes($item.FullName)) }
            }
        } finally { $zip.Dispose() }
    } finally { $file.Dispose() }
    Move-Item $part $path -Force
}

# --- Checks before anything is changed ---------------------------------------------------------
function Test-StockFiles {
    foreach ($h in $Hooks) {
        $path = Join-Path $Hornet $h.File
        if (-not (Test-Path $path)) { throw "Nothing was changed: $($h.File) is missing. Repair DCS, then run this again." }
        if ($h.Where -eq 'before-return-res' -and (Read-Text $path).Text -notmatch '(?m)^[ \t]*return\s+res\b') {
            throw "Nothing was changed: $($h.File) isn't as expected (no 'return res'). A DCS update may have changed it."
        }
    }
}

function Test-CanWrite {
    foreach ($dir in $Hornet, $Scripts) {
        $probe = Join-Path $dir "cf188-write-test-$PID.tmp"
        try { [IO.File]::WriteAllText($probe, ''); Remove-Item $probe -Force } catch { return $false }
    }
    return $true
}

# Runs this script again with the same choices, as administrator.
function Start-Elevated {
    $quote = { param($s) "'" + ($s -replace "'", "''") + "'" }
    $call = "& $(& $quote $PSCommandPath) -Pause -DcsPath $(& $quote $DcsPath)"
    foreach ($s in 'Uninstall', 'NoKeybinds', 'NoBindMigration') {
        if ((Get-Variable $s -ValueOnly)) { $call += " -$s" }
    }
    if ($SteeringCircle) { $call += " -SteeringCircle $SteeringCircle" }
    $folders = @(Get-SavedGamesDirs | ForEach-Object { & $quote $_ })
    if ($folders.Count) { $call += " -SavedGamesPath $($folders -join ',')" }
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($call))
    Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encoded"
}

function Copy-Payload($payload) {
    New-Item -ItemType Directory -Force (Split-Path $DllDest -Parent) | Out-Null
    Copy-Item $payload.Dll $DllDest -Force
    if (Test-Path $ScriptsDest) { Remove-Item $ScriptsDest -Recurse -Force }
    Copy-Item $payload.Scripts $ScriptsDest -Recurse -Force
    Write-Options
}

function Set-AllHooks {
    foreach ($h in $Hooks) {
        $isOptional = $h.ContainsKey('Optional') -and $h.Optional
        if ($isOptional -and $NoKeybinds) { Set-Hook $h.File $h.Id $null $h.Where }
        else { Set-Hook $h.File $h.Id $h.Lines $h.Where }
    }
}

# --- Optional features ------------------------------------------------------------------------------
function Get-InstalledCircle {
    $options = Join-Path $ScriptsDest 'options.lua'
    if (Test-Path $options) { $now = (Get-Content $options -Raw) -match 'steering_circle\s*=\s*true' }
    else { $now = Test-Path (Join-Path $ScriptsDest 'ILS/ils_steering.lua') } # 0.11, where everybody had it
    return $(if ($now) { 'On' } else { 'Off' })
}

function Get-SteeringCircle {
    $keep = Get-InstalledCircle
    $now = $keep -eq 'On'
    if ($DryRun -or [Console]::IsInputRedirected) { return $keep }
    Write-Host ''
    Write-Host '  Optional: a steering circle on the HUD that you fly into on an ILS approach, as in the F-16.'
    Write-Host "  The real Hornet doesn't have it. EXPERIMENTAL and untested in this version: don't rely on it."
    Write-Host '  The ILS needles on the HUD and the course line on the HSI are there either way.'
    while ($true) {
        $answer = (Read-Host "  Add the steering circle? Y or N (Enter = $(if ($now) { 'Y' } else { 'N' }))").Trim()
        if (-not $answer) { return $keep }
        if ($answer -match '^y(es)?$') { return 'On' }
        if ($answer -match '^no?$') { return 'Off' }
    }
}

function Write-Options {
    $path = Join-Path $ScriptsDest 'options.lua'
    $doc = Read-Text $path
    $doc.Text = $doc.Text -replace '(?<=steering_circle\s*=\s*)(true|false)', $(if ($SteeringCircle -eq 'On') { 'true' } else { 'false' })
    Write-Text $path $doc
}

# --- Windows' list of installed apps --------------------------------------------------------------
# Per user, so it needs no administrator. The uninstaller is a copy of this script outside the
# package, so the package folder can be deleted.
$UpdateShortcut = 'Update ILS VOR Mod.lnk'
$AppKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\CF188Mod'

function Register-App($version) {
    if (-not $OnWindows -or $DryRun) { return }
    $dir = Join-Path $env:LOCALAPPDATA 'CF188\uninstall'
    $script = Join-Path $dir 'install.ps1'
    New-Item -ItemType Directory -Force $dir | Out-Null
    if ($PSCommandPath -ne $script) { Copy-Item $PSCommandPath $script -Force }
    New-Item $AppKey -Force | Out-Null
    $command = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$script`" -Uninstall -Pause -DcsPath `"$DcsPath`""
    $values = @{ DisplayName = 'ILS VOR Mod for DCS F/A-18C'; DisplayVersion = $version; Publisher = 'F/A-18C ILS VOR Mod'
        InstallLocation = $DcsPath; UninstallString = $command }
    foreach ($name in $values.Keys) { New-ItemProperty $AppKey -Name $name -Value $values[$name] -Force | Out-Null }
    foreach ($name in 'NoModify', 'NoRepair') { New-ItemProperty $AppKey -Name $name -Value 1 -PropertyType DWord -Force | Out-Null }
    Write-Ok 'listed in Windows Settings > Apps as "ILS VOR Mod for DCS F/A-18C"'
    try {
        $link = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) $UpdateShortcut))
        $link.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $link.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Update -Pause -DcsPath `"$($DcsPath.TrimEnd('\'))`""
        $link.Description = 'Looks for a new version of the F/A-18C ILS VOR Mod and installs it'
        $link.Save()
        Write-Ok 'added "Update ILS VOR Mod" to the Start menu'
    } catch { Write-Warn2 "couldn't add the updater to the Start menu: $($_.Exception.Message)" }
}

function Unregister-App {
    if (-not $OnWindows -or $DryRun -or -not (Test-Path $AppKey)) { return }
    if ((Get-ItemProperty $AppKey).InstallLocation -ne $DcsPath) { return } # another DCS install's
    Remove-Item $AppKey -Recurse -Force
    $dir = Join-Path $env:LOCALAPPDATA 'CF188\uninstall'
    $link = Join-Path ([Environment]::GetFolderPath('Programs')) $UpdateShortcut
    foreach ($p in $dir, $link) { if (Test-Path $p) { Remove-Item $p -Recurse -Force } }
    Write-Ok 'removed from Windows Settings > Apps'
}

# --- Update from GitHub -----------------------------------------------------------------------------
# The DLL names its own version, so this also works for a mod that an older installer or OvGME put there.
function Get-InstalledVersion {
    if (-not (Test-Path $DllDest)) { return $null }
    $m = [regex]::Match([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($DllDest)), 'CF188_Core (\d+\.\d+\.\d+)')
    return [version]$(if ($m.Success) { $m.Groups[1].Value } else { '0.0.0' })
}

# A DCS update or repair can put stock files back, or delete ours.
function Test-Intact {
    if (-not (Test-Path $DllDest) -or -not (Test-Path $ScriptsDest)) { return $false }
    foreach ($h in $Hooks) {
        if ($h.ContainsKey('Optional') -and $h.Optional) { continue }
        $path = Join-Path $Hornet $h.File
        if (-not (Test-Path $path) -or -not (Read-Text $path).Text.Contains("-- $Marker BEGIN $($h.Id) ")) { return $false }
    }
    return $true
}

function Get-LatestRelease {
    # Windows PowerShell may still offer only TLS 1.0, which GitHub refuses.
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    try { $r = Invoke-RestMethod $ReleaseUrl -UseBasicParsing -TimeoutSec 30 }
    catch { throw "Nothing was changed: couldn't ask GitHub for the newest version ($($_.Exception.Message)). Check your internet connection and try again." }
    $zips = @($r.assets | Where-Object { $_.name -like '*.zip' })
    if ($r.tag_name -notmatch '^v?(\d+\.\d+\.\d+)$' -or $zips.Count -ne 1) {
        throw "Nothing was changed: the newest release isn't as expected. Get it by hand from $($r.html_url)"
    }
    return @{ Version = [version]$Matches[1]; Page = $r.html_url; Notes = "$($r.body)"; Url = $zips[0].browser_download_url
        Digest = $(if ($zips[0].PSObject.Properties['digest']) { "$($zips[0].digest)" } else { '' }) }
}

# Downloads the package into $dir, checks it, and returns its installer.
function Get-Package($release, $dir) {
    New-Item -ItemType Directory -Force $dir | Out-Null
    $zip = Join-Path $dir 'package.zip'
    Write-Step "downloading $($release.Url)"
    try { Invoke-WebRequest $release.Url -OutFile $zip -UseBasicParsing }
    catch { throw "Nothing was changed: the download failed ($($_.Exception.Message)). Try again, or get it from $($release.Page)" }
    if ($release.Digest -ne "sha256:$((Get-FileHash $zip -Algorithm SHA256).Hash)") {
        throw "Nothing was changed: the download doesn't match the checksum on GitHub. Try again, or get it from $($release.Page)"
    }
    Expand-Archive $zip (Join-Path $dir 'package')
    $installer = @(Get-ChildItem (Join-Path $dir 'package') -Recurse -File -Filter 'install.ps1')
    $version = @($installer | ForEach-Object { Join-Path $_.DirectoryName 'version.txt' } | Where-Object { Test-Path $_ })
    if ($installer.Count -ne 1 -or $version.Count -ne 1 -or (Get-Content $version[0] -Raw).Trim() -ne "$($release.Version)") {
        throw "Nothing was changed: the downloaded package isn't as expected. Get it by hand from $($release.Page)"
    }
    Write-Ok 'downloaded and checked'
    return $installer[0].FullName
}

function Update-Mod {
    $ProgressPreference = 'SilentlyContinue' # the progress bar makes Windows PowerShell download very slowly
    $now = Get-InstalledVersion
    $release = Get-LatestRelease
    $new = $release.Version
    Write-Host "  Installed: $(if (-not $now) { 'not installed' } elseif ($now -eq [version]'0.0.0') { 'unknown version' } else { $now })"
    Write-Host "  Newest release: $new"
    Write-Host ''
    if (Test-Path (Join-Path $DcsPath $OvGMENote)) {
        if ($now -ge $new) { Write-Host 'You have the newest version.'; return }
        Write-Host "Version $new is out. OvGME has the mod enabled, so it can't be updated from here:"
        Write-Host '  1. Disable the mod in OvGME.'
        Write-Host "  2. Download and unzip the new package: $($release.Page)"
        Write-Host '  3. Run Make-OvGME.cmd in it, then import and enable the new archive.'
        return
    }
    $intact = Test-Intact
    if ($now -gt $new) {
        Write-Host 'Your version is newer than the newest release. Nothing to update.'
        if (-not $intact) { Write-Warn2 'Parts of the mod are missing, e.g. after a DCS update. Run Install.cmd from the package you installed.' }
        return
    }
    if ($now -eq $new -and $intact) { Write-Host 'You have the newest version.'; return }
    if ($now -eq $new) {
        Write-Host 'You have the newest version, but parts of it are missing, e.g. after a DCS update.'
        $question = 'Put them back now?'
    } else {
        Write-Host "What's new in ${new}:"
        foreach ($line in ($release.Notes -split "\r?\n")) {
            if ($line.Trim() -and $line -notmatch '^\*\*(Install|How to use it):') { Write-Host "  $($line -replace '\*\*|`', '')" }
        }
        Write-Host "  All versions: $($release.Page -replace '/tag/.*$', '')"
        $question = $(if ($now) { "Update to $new now?" } else { "Install $new now?" })
    }
    Write-Host ''
    if ($DryRun) { Write-Step "would install $new"; return }
    if (-not $Yes) {
        if ([Console]::IsInputRedirected) { Write-Host 'Nothing was changed. Add -Yes to install it without a question.'; return }
        if ((Read-Host "  $question Y or N (Enter = Y)").Trim() -notmatch '^(y(es)?)?$') { Write-Host 'Nothing was changed.'; return }
    }

    # The new package's own installer does the work, with the choices made before.
    $choices = @{ DcsPath = $DcsPath }
    if ($SteeringCircle) { $choices.SteeringCircle = $SteeringCircle }
    elseif (Test-Path $ScriptsDest) { $choices.SteeringCircle = Get-InstalledCircle }
    $keys = (Read-Text (Join-Path $Hornet 'Input/FA-18C/keyboard/default.lua')).Text
    if ($NoKeybinds -or ($keys.Contains("-- $Marker BEGIN ufc-reroute ") -and -not $keys.Contains("-- $Marker BEGIN keybinds "))) { $choices.NoKeybinds = $true }
    if ($NoBindMigration) { $choices.NoBindMigration = $true }
    if ($SavedGamesPath) { $choices.SavedGamesPath = $SavedGamesPath }
    $dir = Join-Path ([IO.Path]::GetTempPath()) "cf188-update-$([guid]::NewGuid().ToString('N'))"
    try {
        $installer = Get-Package $release $dir
        $global:LASTEXITCODE = 0
        & $installer @choices
        $failed = $LASTEXITCODE -ne 0
    } finally {
        if (Test-Path $dir) { Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue }
    }
    # It may have run as administrator in another window, so look at the result itself. A newer version may
    # hook other files than this one knows, so those are only checked for the same version.
    if ($failed -or (Get-InstalledVersion) -ne $new -or ($now -eq $new -and -not (Test-Intact))) { throw "The update to $new didn't finish. The reason is in the installer's messages." }
    Write-Host ''
    Write-Host "Version $new is installed." -ForegroundColor Green
}

# --- Main -----------------------------------------------------------------------------------
$Changing = $false
Write-Host ''
try {
if (-not $DcsPath) { $DcsPath = Find-Dcs }
if (-not $DcsPath -or -not (Test-Path (Join-Path $DcsPath "$Aircraft/Cockpit/Scripts/device_init.lua"))) {
    if ($Uninstall -and $DcsPath) { Unregister-App }
    throw "Couldn't find DCS World with the F/A-18C. Run again with -DcsPath ""<your DCS World folder>""."
}
$Hornet = Join-Path $DcsPath $Aircraft
$Scripts = Join-Path $Hornet 'Cockpit/Scripts'

Write-Host "F/A-18C ILS VOR Mod: $(if ($MakeOvGME) { 'archive for OvGME' } elseif ($Uninstall) { 'uninstall' } elseif ($Update) { 'update' } else { 'install' })$(if ($DryRun) { ' (dry run)' })"
Write-Host "  DCS: $DcsPath"

if (Get-Process -Name 'DCS' -ErrorAction SilentlyContinue) {
    throw 'DCS is running. Exit DCS first (Windows locks the mod DLL while DCS is open).'
}

$DllDest = Join-Path $Hornet 'bin/CF188_Core.dll'
$PdbDest = [IO.Path]::ChangeExtension($DllDest, '.pdb')
$ScriptsDest = Join-Path $Scripts 'CF188'

if ($Update) { Update-Mod; return }

if (Test-Path (Join-Path $DcsPath $OvGMENote)) {
    throw 'Nothing was changed: OvGME has the mod enabled. Disable it in OvGME first.'
}

if (-not $Uninstall -and -not $MakeOvGME -and -not $SteeringCircle) { $SteeringCircle = Get-SteeringCircle }

if ($MakeOvGME) {
    $payload = Find-Payload
    if (-not $payload) { throw 'No mod files found. Run this from the unzipped release package.' }
    Test-StockFiles
    $files = @($Hooks | ForEach-Object { $_.File } | Select-Object -Unique)
    if ((Test-Path $ScriptsDest) -or ($files | Where-Object { (Read-Text (Join-Path $Hornet $_)).Text.Contains("-- $Marker BEGIN ") })) {
        throw 'Nothing was changed: the mod is installed with Install.cmd. Run Uninstall.cmd first, so OvGME starts from the stock files.'
    }
    if ($DryRun) { Write-Step 'would write the archives'; return }
    $target = (New-Item -ItemType Directory -Force $MakeOvGME).FullName
    $root = Join-Path ([IO.Path]::GetTempPath()) "cf188-ovgme-$PID"
    try {
        # From here on everything goes to copies of the stock files.
        $stock = $Hornet
        $Hornet = Join-Path $root $Aircraft
        $Scripts = Join-Path $Hornet 'Cockpit/Scripts'
        $ScriptsDest = Join-Path $Scripts 'CF188'
        $DllDest = Join-Path $Hornet 'bin/CF188_Core.dll'
        foreach ($f in $files) {
            New-Item -ItemType Directory -Force (Split-Path (Join-Path $Hornet $f) -Parent) | Out-Null
            Copy-Item (Join-Path $stock $f) (Join-Path $Hornet $f)
        }
        $SteeringCircle = 'Off'
        Copy-Payload $payload
        Set-Content (Join-Path $root $OvGMENote) 'Enabled through OvGME. Install.cmd and Uninstall.cmd check for this file.' -Encoding ASCII
        Set-AllHooks
        foreach ($a in $OvGMEArchives) {
            $SteeringCircle = $a.Circle
            Write-Options
            Write-OvGMEZip $root $payload.Version $a (Join-Path $target "$($a.Name).zip")
        }
        Copy-UfcBinds (Get-DeviceId 'UFC') (Get-DeviceId 'CF188_ILS')
    } finally {
        if (Test-Path $root) { Remove-Item $root -Recurse -Force }
    }
    Write-Host ''
    Write-Host "Done. The archives are in $target"
    foreach ($a in $OvGMEArchives) { Write-Host "  $($a.Name).zip"; Write-Host "      $($a.About)" }
    Write-Host 'Each is the whole mod, so enable only one of them.'
    Write-Host ''
    Write-Host "In OvGME, use a configuration whose root folder is $DcsPath"
    Write-Host 'Then Mods > Import mods, pick the one you want, and enable it.'
    Write-Host 'Disable it before a DCS update, and make new archives after it.'
    return
}

if ($OnWindows -and -not $DryRun -and -not (Test-CanWrite)) {
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($admin) { throw "Nothing was changed: Windows doesn't allow writing to $Hornet. Check Controlled folder access in Windows Security." }
    Write-Host '  This DCS folder needs administrator rights. Windows will ask, and it goes on in a new window.'
    Start-Elevated
    return
}

if ($Uninstall) {
    $Changing = -not $DryRun
    # Give the binds back to the stock UFC, while the number of our device is still known.
    Move-UfcBinds (Get-LastDeviceId) (Get-DeviceId 'UFC')
    foreach ($h in $Hooks) { Set-Hook $h.File $h.Id $null $h.Where }
    foreach ($file in ($Hooks | ForEach-Object { $_.File } | Select-Object -Unique)) { Remove-Backup (Join-Path $Hornet $file) }
    foreach ($sg in (Get-SavedGamesDirs)) {
        foreach ($bak in @(Get-ChildItem (Join-Path $sg 'Config/Input') -Recurse -Filter '*.diff.lua.cf188-backup' -File -ErrorAction SilentlyContinue)) {
            Remove-Backup ($bak.FullName -replace '\.cf188-backup$', '')
        }
    }
    foreach ($p in $DllDest, $PdbDest, $ScriptsDest) {
        if (Test-Path $p) {
            if (-not $DryRun) { Remove-Item $p -Recurse -Force }
            Write-Ok "removed $($p.Substring($DcsPath.Length + 1))"
        }
    }
    Unregister-App
    Write-Host ''
    Write-Host 'Done. The mod is removed and the stock Hornet is back.'
    return
}

$payload = Find-Payload
if (-not $payload) {
    throw 'No mod payload found. Run this from the release package, or build the repo first (build\Release\CF188_Core.dll).'
}
Write-Host "  Version: $($payload.Version)"
Write-Host "  From: $(Split-Path $payload.Dll -Parent)"
Test-StockFiles
$Changing = -not $DryRun

$lastId = Get-LastDeviceId

# 1. Files
if (-not $DryRun) {
    Copy-Payload $payload
    $pdb = [IO.Path]::ChangeExtension($payload.Dll, '.pdb')
    if (Test-Path $pdb) { Copy-Item $pdb $PdbDest -Force }
}
Write-Ok 'copied CF188_Core.dll'
Write-Ok 'copied Cockpit\Scripts\CF188'
Write-Ok "steering circle: $($SteeringCircle.ToLower()) (run the installer again to change it)"

# 2. Hooks
Set-AllHooks

# 3. Existing UFC binds (WinWing UFC, HOTAS, keyboard) follow the buttons to CF188_ILS
$id = Get-DeviceId 'CF188_ILS'
Move-UfcBinds (Get-DeviceId 'UFC') $id
if ($lastId -ne $id) { Move-UfcBinds $lastId $id }
if ($id -and -not $DryRun) { Set-Content (Join-Path $ScriptsDest 'device-id.txt') $id -Encoding ASCII }

# 4. Windows' list of installed apps
Register-App $payload.Version

Write-Host ''
Write-Host 'Done. Start DCS and fly the F/A-18C. Press ILS on the UFC to open the land ILS page.'
Write-Host 'New version, or a DCS update undid the mod? Run "Update ILS VOR Mod" from the Start menu, or Update.cmd.'
Write-Host 'To remove it: Uninstall.cmd, or Windows Settings > Apps > ILS VOR Mod.'
Write-Host 'It breaks the integrity check (IC): uninstall it before you join a multiplayer server that enforces it.' -ForegroundColor Yellow
} catch {
    Write-Host ''
    Write-Host "  Failed: $($_.Exception.Message)" -ForegroundColor Red
    if ($Changing) { Write-Host '  It stopped halfway. Run it again, or run Uninstall.cmd to go back to the stock Hornet.' -ForegroundColor Red }
    exit 1
} finally {
    if ($Pause) { [void](Read-Host 'Press Enter to close') }
}
