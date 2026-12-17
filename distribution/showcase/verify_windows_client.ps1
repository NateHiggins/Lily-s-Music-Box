# Offline, read-only check. Does not launch the game or collect player data.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Client,
    [Parameter(Mandatory=$true)][string]$Manifest,
    [string]$Installer,
    [switch]$CheckShortcut
)
$ErrorActionPreference = 'Stop'
$base = (Resolve-Path -LiteralPath $Client).Path
$manifestHash = (Get-FileHash -LiteralPath $Manifest -Algorithm SHA256).Hash
$expected = Get-Content -Raw -LiteralPath $Manifest | ConvertFrom-Json
$problems = @()
$checked = 0
$expectedFiles = @($expected.files.PSObject.Properties)
if ($expectedFiles.Count -ne 15) { throw 'Unexpected client manifest' }
foreach ($item in $expectedFiles) {
    if ($item.Name -ne [IO.Path]::GetFileName($item.Name) -or $item.Value -notmatch '^[a-f0-9]{64}$') {
        throw 'Invalid client record'
    }
    $file = Join-Path $base $item.Name
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        $problems += "Missing $($item.Name)"
    } elseif ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $item.Value) {
        $problems += "Modified $($item.Name)"
    } else { $checked += 1 }
}
$extras = @(Get-ChildItem -LiteralPath $base -Force | Where-Object {
    $_.Name -notin $expectedFiles.Name -and $_.Name -notmatch '^unins[0-9]{3}\.(exe|dat)$'
})
if ($extras.Count) { $problems += 'Extra files or folders found. Use a fresh client-only installation.' }
$installerHash = if ($Installer) { (Get-FileHash -LiteralPath $Installer -Algorithm SHA256).Hash }
if ($Installer -and $installerHash -ne $expected.installer_sha256) {
    $problems += 'Installer mismatch'
}
$productVersion = $null
if ($Installer) {
    $info = (Get-Item -LiteralPath $Installer).VersionInfo
    $productVersion = $info.ProductVersion.Trim()
    if ($info.ProductName.Trim() -ne 'Please Stay on the Line' -or $productVersion -ne $expected.release) {
        $problems += 'Installer product or version mismatch'
    }
}
if ($CheckShortcut) {
    $link = Join-Path ([Environment]::GetFolderPath('Programs')) 'Please Stay on the Line/Please Stay on the Line.lnk'
    if (-not (Test-Path -LiteralPath $link)) {
        $problems += 'Shortcut missing'
    } else {
        $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
        if ($sc.TargetPath -ne (Join-Path $base 'Orison.exe') -or $sc.WorkingDirectory -ne $base -or $sc.Arguments) {
            $problems += 'Unexpected shortcut target, working directory or arguments'
        }
    }
}
[ordered]@{
    release=$expected.release
    client_files=$checked
    manifest_sha256=$manifestHash
    installer_sha256=$installerHash
    installer_checked=[bool]$Installer
    installer_version=$productVersion
    shortcut_checked=[bool]$CheckShortcut
    issues=$problems
    passed=($problems.Count -eq 0)
} | ConvertTo-Json
if ($problems.Count) { exit 1 }
