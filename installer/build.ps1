<#
.SYNOPSIS
    Builds the mod with Visual Studio's C++ tools and puts a ready-to-install package together.

.DESCRIPTION
    Compiles CF188_Core.dll, runs the tests, and writes the package to <repo>\package
    (Install.cmd, Update.cmd, Uninstall.cmd, Make-OvGME.cmd, install.ps1, version.txt, the docs and the Mods folder). Then offers to install it.

    Compiling happens in %LOCALAPPDATA%\CF188, so OneDrive doesn't sync build files. If
    Windows refuses to write the DLL into the repo folder (Controlled Folder Access protects
    Documents), the package in %LOCALAPPDATA%\CF188\package is used instead.

.PARAMETER NoInstall
    Build only, don't ask.
#>
[CmdletBinding()]
param([switch]$NoInstall)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Repo = Split-Path $PSScriptRoot -Parent
$Work = Join-Path $env:LOCALAPPDATA 'CF188'
$Build = Join-Path $Work 'build'
$PackageFiles = 'installer\install.ps1', 'installer\Install.cmd', 'installer\Update.cmd', 'installer\Uninstall.cmd', 'installer\Make-OvGME.cmd', 'CHANGELOG.md', 'LICENSE'
$PackageDocs = 'GUIDE.md', 'PAGES.md', 'INSTALL.md', 'images'

# Checked before the build, so a file that is missing isn't mistaken for a package that can't be written.
$missing = @($PackageFiles + ($PackageDocs | ForEach-Object { "docs\$_" }) | Where-Object { -not (Test-Path (Join-Path $Repo $_)) })
if ($missing) { throw "These files are missing from ${Repo}: $($missing -join ', '). Copy the mod's folder again, then run this again." }

function Invoke-Tool($exe, [string[]]$arguments) {
    & $exe @arguments
    if ($LASTEXITCODE -ne 0) { throw "$(Split-Path $exe -Leaf) failed (exit code $LASTEXITCODE). The reason is in the lines above." }
}

# --- Visual Studio ------------------------------------------------------------------
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = $null
if (Test-Path $vswhere) {
    $vs = & $vswhere -latest -prerelease -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
}
if (-not $vs) {
    throw 'Visual Studio''s C++ tools were not found. Open "Visual Studio Installer", choose Modify, tick "Desktop development with C++", then run this again.'
}
$tools = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin'
if (-not (Test-Path (Join-Path $tools 'cmake.exe'))) {
    $onPath = Get-Command cmake.exe -ErrorAction SilentlyContinue
    if (-not $onPath) { throw 'CMake was not found. In "Visual Studio Installer", Modify, add "C++ CMake tools for Windows".' }
    $tools = Split-Path $onPath.Source -Parent
}
Write-Host "Visual Studio: $vs"

# --- Build and test -----------------------------------------------------------------
# CMake refuses a build folder made for another source path, e.g. after the repo folder is renamed.
$cache = Join-Path $Build 'CMakeCache.txt'
if (Test-Path $cache) {
    $line = Select-String -Path $cache -Pattern '^CMAKE_HOME_DIRECTORY:INTERNAL=(.*)$' | Select-Object -First 1
    if (-not $line -or $line.Matches[0].Groups[1].Value.Replace('/', '\') -ne $Repo) {
        Write-Host 'The repo folder has moved since the last build: starting a clean build.'
        Remove-Item $Build -Recurse -Force
    }
}
Invoke-Tool (Join-Path $tools 'cmake.exe') @('-S', $Repo, '-B', $Build, '-A', 'x64')
Invoke-Tool (Join-Path $tools 'cmake.exe') @('--build', $Build, '--config', 'Release', '--parallel')
Invoke-Tool (Join-Path $tools 'ctest.exe') @('--test-dir', $Build, '-C', 'Release', '--output-on-failure')

# --- Package ------------------------------------------------------------------------
function Write-Package($dst) {
    $hornet = Join-Path $dst 'Mods\aircraft\FA-18C'
    $scripts = Join-Path $hornet 'Cockpit\Scripts'
    New-Item -ItemType Directory -Force (Join-Path $hornet 'bin'), $scripts | Out-Null
    $old = Join-Path $scripts 'CF188'
    if (Test-Path $old) { Remove-Item $old -Recurse -Force }
    Copy-Item (Join-Path $Repo 'mod\Mods\aircraft\FA-18C\Cockpit\Scripts\CF188') $scripts -Recurse -Force
    foreach ($f in $PackageFiles) {
        Copy-Item (Join-Path $Repo $f) $dst -Force
    }
    $docs = Join-Path $dst 'docs'
    foreach ($f in $docs, (Join-Path $dst 'INSTALL.md')) { if (Test-Path $f) { Remove-Item $f -Recurse -Force } }
    New-Item -ItemType Directory -Force $docs | Out-Null
    foreach ($f in $PackageDocs) { Copy-Item (Join-Path $Repo "docs\$f") $docs -Recurse -Force }
    Copy-Item (Join-Path $Build 'Release\CF188_Core.dll') (Join-Path $hornet 'bin') -Force
    $core = Get-Content (Join-Path $Repo 'src\lua\cf188_core.cpp') -Raw
    if ($core -notmatch 'kVersion = "CF188_Core ([\d.]+)"') { throw 'No kVersion in src\lua\cf188_core.cpp' }
    Set-Content (Join-Path $dst 'version.txt') $Matches[1] -Encoding ASCII
}
$package = Join-Path $Repo 'package'
try {
    Write-Package $package
} catch {
    Write-Host "Couldn't write the package to $package" -ForegroundColor Yellow
    Write-Host "  $($_.Exception.Message)" -ForegroundColor Yellow
    $package = Join-Path $Work 'package'
    Write-Package $package
}
Write-Host ''
Write-Host "Package ready: $package" -ForegroundColor Green

if (-not $NoInstall) {
    if ((Read-Host 'Install it into DCS now? Close DCS first. (Y/N)') -match '^[yY]') {
        & (Join-Path $package 'install.ps1')
    }
}
