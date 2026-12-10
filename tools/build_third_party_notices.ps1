[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$OutputPath
)

# Writes THIRD_PARTY_NOTICES.txt for every build. It carries the licence text or
# credit of each third-party component the game ships: the engine, the native
# hose library's runtimes, every font family under game/assets/fonts, the
# Freesound recordings, the ESO sky, NASA's lunar imagery, the Yale Bright Star
# Catalogue and the MakeHuman/MPFB2 assets. Loose .txt/.md licence files are not
# packed into the .pck (export_filter all_resources), so this file is the only
# place those notices reach a player. Inventory: section 1.2 and 6 of
# design/RELEASE_PROVENANCE_AUDIT_2026-11-30.md.

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path -LiteralPath (Split-Path $PSScriptRoot -Parent)).Path
$utf8 = [Text.UTF8Encoding]::new($false)

function Read-Required([string]$relative, [string[]]$mustContain) {
    $path = Join-Path $repoRoot $relative
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Required third-party notice source is absent: $relative"
    }
    $text = [IO.File]::ReadAllText($path, $utf8)
    foreach ($needle in $mustContain) {
        if (-not $text.Contains($needle)) {
            throw "Notice source $relative does not contain its expected text: $needle"
        }
    }
    return $text.TrimEnd()
}

function Section([string]$title, [string]$body) {
    $rule = "=" * 74
    return "$rule`n$title`n$rule`n`n$($body.TrimEnd())"
}

$sections = [Collections.Generic.List[string]]::new()
$sections.Add(@"
PLEASE STAY ON THE LINE - THIRD-PARTY NOTICES

These notices cover third-party components distributed with the game. The
game's original work is all rights reserved; see LICENSE.txt. Nothing there
limits the rights the licences below give you.
"@.TrimEnd())

# --- Engine and native runtimes ------------------------------------------------
# These are the upstream LICENSE.txt and COPYRIGHT.txt from the pinned Godot
# 4.7.1-stable template source. Update them alongside the engine version.
$engineNotices = "tools\licenses\godot\4.7.1"
$engineLicense = Read-Required "$engineNotices\LICENSE.txt" @("Godot Engine contributors", "Permission is hereby granted")
$sections.Add((Section "GODOT ENGINE" @"
Godot Engine is distributed under the MIT License.
https://godotengine.org/license/

$engineLicense
"@))
$sections.Add((Section "GODOT ENGINE THIRD-PARTY COPYRIGHT AND LICENSES" (Read-Required "$engineNotices\COPYRIGHT.txt" @("Exhaustive licensing information", "Files: thirdparty/"))))

$nativeDir = "game\native\hose_math\licenses"
$sections.Add((Section "GODOT-CPP (hose_math native library)" (Read-Required "$nativeDir\godot-cpp-LICENSE.md" @("MIT License"))))
foreach ($runtime in @("libcxx", "libcxxabi", "libunwind")) {
    $sections.Add((Section "LLVM $runtime (hose_math native library)" (Read-Required "$nativeDir\$runtime-LICENSE.txt" @("Apache License", "LLVM Exceptions"))))
}

# --- Fonts: every family directory carries its own licence file ----------------
$fontRoot = Join-Path $repoRoot "game\assets\fonts"
$families = @(Get-ChildItem -LiteralPath $fontRoot -Directory | Sort-Object Name)
$fontCount = 0
foreach ($family in $families) {
    $fonts = @(Get-ChildItem -LiteralPath $family.FullName -File |
        Where-Object { $_.Extension -in @(".ttf", ".otf", ".woff", ".woff2") })
    if ($fonts.Count -eq 0) { continue }
    $licence = @("OFL.txt", "LICENSE.txt") |
        ForEach-Object { Join-Path $family.FullName $_ } |
        Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
        Select-Object -First 1
    if (-not $licence) {
        throw "Font family $($family.Name) ships $($fonts.Count) font file(s) without OFL.txt or LICENSE.txt."
    }
    $relative = $licence.Substring($repoRoot.Length + 1)
    $expected = if ([IO.Path]::GetFileName($licence) -eq "OFL.txt") { "SIL OPEN FONT LICENSE Version 1.1" } else { "Apache License" }
    $files = ($fonts | ForEach-Object { $_.Name }) -join ", "
    $sections.Add((Section "FONT: $($family.Name) ($files)" (Read-Required $relative @($expected))))
    $fontCount++
}
if ($fontCount -lt 13) {
    throw "Expected at least 13 font families with licences, found $fontCount."
}

# --- Sound ----------------------------------------------------------------------
$sections.Add((Section "FREESOUND SOURCES" (Read-Required "game\assets\audio\freesound\ATTRIBUTION.md" @("CC BY 4.0", "CC0"))))

# --- Sky, Moon and stars --------------------------------------------------------
$eso = Read-Required "game\assets\building\textures\sky\eso_gigagalaxy_galactic_half_dome_4k.source.md" @("ESO/S. Brunier")
$sections.Add((Section "MILKY WAY PANORAMA" @"
"The Milky Way panorama" (eso0932a), credit: ESO/S. Brunier.
https://www.eso.org/public/images/eso0932a/
Licensed under the Creative Commons Attribution 4.0 International License
(https://creativecommons.org/licenses/by/4.0/). Resized to 4096x2048 and
remapped to the observer's sky; not endorsed by ESO.
"@))
$null = $eso

$null = Read-Required "game\assets\environment\lroc_color_poles_1k.source.md" @("NASA Scientific Visualization Studio")
$sections.Add((Section "LUNAR IMAGERY" @"
Moon colour and elevation maps: NASA's Scientific Visualization Studio, CGI
Moon Kit (https://svs.gsfc.nasa.gov/4720), from Lunar Reconnaissance Orbiter
LROC WAC and LOLA data. Visualizer: Ernie Wright (USRA); scientist: Noah Petro
(NASA/GSFC). NASA imagery is not subject to copyright in the United States;
credit as requested by NASA. Use does not imply NASA endorsement.
"@))

$sections.Add((Section "STAR CATALOGUE" @"
Star positions, magnitudes and colours: the Yale Bright Star Catalogue, 5th
revised edition (Hoffleit and Warren, 1991), catalogue V/50, retrieved from
CDS/VizieR (https://cdsarc.cds.unistra.fr/viz-bin/cat/V/50).
"@))

# --- Characters -----------------------------------------------------------------
$sections.Add((Section "MAKEHUMAN / MPFB2 ASSETS" @"
Character bodies, skins and clothing are built from MakeHuman and MPFB2 core
assets, released under CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/).
Thanks to the MakeHuman community (https://static.makehumancommunity.org/).
"@))

$parent = Split-Path -Parent $OutputPath
if (-not [string]::IsNullOrWhiteSpace($parent)) {
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
}
$text = (($sections -join "`n`n") -replace "`r?`n", [Environment]::NewLine) + [Environment]::NewLine
[IO.File]::WriteAllText($OutputPath, $text, $utf8)

$written = Get-Content -LiteralPath $OutputPath -Raw
foreach ($requiredText in @(
        "https://godotengine.org/license/",
        "Copyright 2015 The Courier Prime Project Authors",
        "SIL OPEN FONT LICENSE Version 1.1",
        "LLVM Exceptions",
        "ESO/S. Brunier",
        "svs.gsfc.nasa.gov",
        "Hoffleit",
        "CC BY 4.0",
        "CC0")) {
    if (-not $written.Contains($requiredText)) {
        throw "Generated notices lost required text: $requiredText"
    }
}

Write-Output "THIRD-PARTY NOTICES PASS"
Write-Output "font_families=$fontCount"
Write-Output "output=$OutputPath"
