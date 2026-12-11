[CmdletBinding()]
param(
    [string]$OutputDir = "",
    # "Windows Demo" carries the "demo" feature: the prologue demo that ends at
    # the first fare (design/DEMO_BUILD_SCOPE_2026-11-30.md).
    [ValidateSet("Windows", "Windows Demo")]
    [string]$Preset = "Windows",
    [ValidateRange(0, 720)]
    [double]$WaitMinutes = 30,
    [ValidateRange(1, 1500)]
    [int]$ExportTimeoutSeconds = 600
)

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path -LiteralPath (Split-Path $PSScriptRoot -Parent)).Path
$project = Join-Path $repoRoot "game"

function Get-SourceChanges {
    $changes = @()
    # Keep Git's Windows line-ending advisory out of captured filename output.
    # This changes no comparison: unstaged content is still checked with
    # --ignore-cr-at-eol, and staged/untracked source remains fatal.
    $changes += @(& git -c core.safecrlf=false -C $repoRoot diff --name-only --ignore-cr-at-eol)
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect unstaged source changes." }
    $changes += @(& git -c core.safecrlf=false -C $repoRoot diff --cached --name-only)
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect staged source changes." }
    $untracked = @(& git -c core.safecrlf=false -C $repoRoot ls-files --others --exclude-standard)
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect untracked source paths." }
    $changes += @($untracked | Where-Object {
        $_ -notmatch '^game/.+\.(gd|gdshader|gdshaderinc|gdextension)\.uid$'
    })
    return @($changes | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
        Sort-Object -Unique)
}

function Assert-GeneratedUidSeal {
    $manifestPath = Join-Path $project ".godot\.orison_import_uids.json"
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw "Generated UID seal is absent; warm this release checkout again."
    }
    $expected = @(Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json)
    $actualPaths = @(& git -c core.safecrlf=false -C $repoRoot `
            ls-files --others --exclude-standard |
        Where-Object { $_ -match '^game/.+\.(gd|gdshader|gdshaderinc|gdextension)\.uid$' } |
        Sort-Object)
    $expectedPaths = @($expected | ForEach-Object { $_.path } | Sort-Object)
    if ((Compare-Object $actualPaths $expectedPaths).Count -ne 0) {
        throw "Generated UID set differs from the sealed cold import."
    }
    foreach ($record in $expected) {
        $actualHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath (Join-Path $repoRoot $record.path)).Hash.ToLowerInvariant()
        if ($actualHash -ne $record.sha256) {
            throw "Generated UID changed after cold import: $($record.path)"
        }
    }
}
if ([string]::IsNullOrWhiteSpace($OutputDir)) {
    $OutputDir = Join-Path $repoRoot $(if ($Preset -eq "Windows Demo") { "build\windows_demo" } else { "build\windows" })
}
$OutputDir = [IO.Path]::GetFullPath($OutputDir)
$allowedRoot = [IO.Path]::GetFullPath((Join-Path $repoRoot "build"))
if (-not $OutputDir.StartsWith(
        $allowedRoot + [IO.Path]::DirectorySeparatorChar,
        [StringComparison]::OrdinalIgnoreCase)) {
    throw "OutputDir must resolve beneath the repository build directory."
}

$dirty = @(Get-SourceChanges)
if ($dirty.Count -ne 0) {
    throw "Friends exports require a clean checkout; found $($dirty.Count) dirty or untracked paths."
}
$templateChecker = Join-Path $PSScriptRoot "build_godot_reflection_fix.py"
& python -B $templateChecker --check-template
if ($LASTEXITCODE -ne 0) {
    throw "Friends exports require the hash-bound patched Windows release template."
}
$templateManifestPath = Join-Path $project ".godot\orison_templates\manifest.json"
$templateManifestHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $templateManifestPath).Hash
$templateManifest = Get-Content -LiteralPath $templateManifestPath -Raw | ConvertFrom-Json
Assert-GeneratedUidSeal
$commit = (& git -C $repoRoot rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $commit -notmatch '^[0-9a-f]{40}$') {
    throw "Cannot resolve the exact source commit."
}
$importMarker = Join-Path $project ".godot\.orison_import_ready"
if (-not (Test-Path -LiteralPath $importMarker -PathType Leaf) -or
        (Get-Content -LiteralPath $importMarker -Raw).Trim() -ne $commit) {
    throw "Release checkout is not warmed for $commit; run tools/warm_release_checkout.ps1 first."
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$exe = Join-Path $OutputDir "PleaseRemainOnTheLine.exe"
$pck = Join-Path $OutputDir "PleaseRemainOnTheLine.pck"
$nativeDllName = "orison_hose_math.windows.x86_64.dll"
$nativeDll = Join-Path $OutputDir $nativeDllName
$nativeSource = Join-Path $project "native/hose_math/bin/$nativeDllName"
$manifestPath = Join-Path $OutputDir ".orison_export.json"
# One exporter per checkout can hold project.godot read-only and seal results.
# Windows releases the file handle if this process exits or is interrupted.
$exportLockPath = Join-Path $project ".godot/.orison_windows_export.lock"
try {
    $exportLock = [IO.File]::Open(
        $exportLockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
} catch [IO.IOException] {
    throw "Cannot claim the Windows export slot for this checkout. Collect the active export or resolve the lock error: $($_.Exception.Message)"
}
try {
    foreach ($target in @($exe, $pck, $nativeDll, $manifestPath)) {
        if (Test-Path -LiteralPath $target) {
            throw "Export output already exists: $target. Use a fresh output directory."
        }
    }
    $relativeExe = [IO.Path]::GetRelativePath($project, $exe).Replace('\', '/')
    $attempt = [DateTime]::UtcNow.ToString("yyyyMMddTHHmmss") + "_" + [Guid]::NewGuid().ToString("N").Substring(0, 8)
    $log = Join-Path $OutputDir "export_$($commit.Substring(0, 8))_$attempt.log"
    $lane = Join-Path $PSScriptRoot "lane.ps1"

    # Imported glTF/GDScript sources are stripped in templates. Validate their
    # reviewed bindings here; runtime checks the compiled profile JSON seal.
    & python -B (Join-Path $PSScriptRoot "audit_staff_standing_columns.py") --root $repoRoot --check
    if ($LASTEXITCODE -ne 0) {
        throw "Staff standing-column source/profile binding is stale; export refused."
    }

    $bakeDir = Join-Path $OutputDir "arcade_bake_$attempt"
    $buildProfile = Join-Path $OutputDir "arcade_profile_$attempt"
    $bakeLog = Join-Path $OutputDir "arcade_bake_$attempt.log"
    $batchFile = Join-Path $OutputDir "arcade_release_$attempt.json"
    $exportEnvironment = @{ ORISON_ARCADE_BAKE_DIR = $bakeDir; APPDATA = $buildProfile }
    $demoStoryDir = $null
    if ($Preset -eq "Windows Demo") {
        $demoStoryDir = Join-Path $OutputDir "demo_story_$attempt"
        $demoStoryTool = Join-Path $PSScriptRoot "project_demo_story.py"
        & python -B $demoStoryTool prepare --project $project --out $demoStoryDir
        if ($LASTEXITCODE -ne 0) {
            throw "Windows Demo story projection could not be prepared."
        }
        $exportEnvironment.ORISON_DEMO_STORY_DIR = $demoStoryDir
    }
    $runs = @(
        @{
            scene = "res://tests/ArcadeStreamBake.tscn"
            project = $project
            log = $bakeLog
            timeout = 180
            windowed = $true
            extra_args = @("--resolution", "640x360")
            environment = @{ ORISON_ARCADE_BAKE_DIR = $bakeDir; APPDATA = $buildProfile }
        },
        @{
            project = $project
            runner = "long"
            timeout = $ExportTimeoutSeconds
            log = $log
            # The shader baker needs a rendering device; a headless export skips it.
            windowed = $true
            extra_args = @("--export-release", $Preset, $relativeExe)
            environment = $exportEnvironment
        }
    )
    ConvertTo-Json -InputObject $runs -Depth 6 | Set-Content -LiteralPath $batchFile -Encoding utf8
    # A windowed editor re-saves project.godot on every export (dropping its
    # comments and any setting equal to its default), which would change a
    # hash-bound arcade bake input mid-export. Its refused save is expected.
    # Hold it read-only for the run and prove it unchanged afterwards.
    $projectFile = Get-Item -LiteralPath (Join-Path $project "project.godot")
    $projectHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $projectFile.FullName).Hash
    $projectWasReadOnly = $projectFile.IsReadOnly
    $projectFile.IsReadOnly = $true
    try {
        & $lane batch -BatchFile $batchFile -WaitMinutes $WaitMinutes
        $engineExit = $LASTEXITCODE
    } finally {
        $projectFile.IsReadOnly = $projectWasReadOnly
        # The refused save logs "Safe save failed" and leaves project.godot<pid>.tmp.
        Get-ChildItem -LiteralPath $project -Filter "project.godot*.tmp" -File |
            Remove-Item -Force
    }
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $projectFile.FullName).Hash -ne $projectHash) {
        throw "The export changed game/project.godot; restore it and export again."
    }
    $filtered = @()
    if (Test-Path -LiteralPath $log) {
        $filtered += Get-Content -LiteralPath $log |
            Where-Object { $_ -match 'export|ERROR|FAIL|parse error|SCRIPT ERROR|timeout' }
    }
    if (Test-Path -LiteralPath "$log.stderr") {
        $filtered += Get-Content -LiteralPath "$log.stderr" |
            Where-Object { $_ -match 'export|ERROR|FAIL|parse error|SCRIPT ERROR|timeout' }
    }
    foreach ($line in $filtered) { Write-Output $line }
    if ($engineExit -ne 0) {
        throw "Arcade bake or Windows export failed with exit $engineExit. See $bakeLog and $log."
    }
    if (-not (Select-String -LiteralPath $log -Pattern '^ARCADE STREAM PACKAGE: [1-9][0-9]* verified scene pieces$' -Quiet)) {
        throw "Windows export did not include a verified arcade bake."
    }
    $postExportDirty = @(Get-SourceChanges)
    if ($postExportDirty.Count -ne 0) {
        throw "Godot changed $($postExportDirty.Count) tracked or untracked paths during export; no source manifest will be written."
    }
    Assert-GeneratedUidSeal
    & python -B $templateChecker --check-template
    if ($LASTEXITCODE -ne 0 -or
            (Get-FileHash -Algorithm SHA256 -LiteralPath $templateManifestPath).Hash -ne $templateManifestHash) {
        throw "Patched runtime template changed during export; no source manifest will be written."
    }
    foreach ($required in @($exe, $pck, $nativeDll)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
            throw "Windows export did not produce $required"
        }
    }
    if ($demoStoryDir) {
        if (-not (Select-String -LiteralPath $log -Pattern '^DEMO STORY PACKAGE: [1-9][0-9]* verified resources$' -Quiet)) {
            throw "Windows Demo export did not include the prepared story projection."
        }
        & python -B $demoStoryTool verify --pck $pck --projection $demoStoryDir
        if ($LASTEXITCODE -ne 0) {
            throw "Windows Demo story audit failed; no source manifest will be written."
        }
    }
    $packVerifier = Join-Path $PSScriptRoot "windows_release_pck.py"
    $packVerificationJson = & python -B $packVerifier $pck
    if ($LASTEXITCODE -ne 0) {
        throw "Windows PCK member verification failed; no source manifest will be written."
    }
    $packVerification = $packVerificationJson | ConvertFrom-Json
    Write-Output "WINDOWS PCK INTEGRITY PASS: $($packVerification.member_count) verified directory entries"

    $nativeHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $nativeDll).Hash.ToLowerInvariant()
    if ($nativeHash -ne (Get-FileHash -Algorithm SHA256 -LiteralPath $nativeSource).Hash.ToLowerInvariant()) {
        throw "Exported native extension does not match the project binary: $nativeDllName"
    }

    $manifest = [ordered]@{
        schema_version = 2
        commit = $commit
        preset = $Preset
        exported_utc = [DateTime]::UtcNow.ToString("o")
        exe_sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $exe).Hash.ToLowerInvariant()
        pck_sha256 = $packVerification.sha256
        pck_integrity = [ordered]@{
            member_count = $packVerification.member_count
            verified_payload_bytes = $packVerification.verified_payload_bytes
        }
        native_dll_sha256 = $nativeHash
        template = [ordered]@{
            base = $templateManifest.base
            target = $templateManifest.target
            runtime_sha256 = $templateManifest.binaries.runtime
            console_sha256 = $templateManifest.binaries.console
            source_archives = $templateManifest.source_archives
            local_patches = $templateManifest.local_patches
            release_options = $templateManifest.release_options
        }
    }
    $finalCommit = (& git -C $repoRoot rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $finalCommit -ne $commit) {
        throw "The source commit changed during export; no source manifest will be written."
    }
    if ($demoStoryDir) {
        $manifest.demo_story_manifest_sha256 = (Get-FileHash -LiteralPath (Join-Path $demoStoryDir "manifest.json")).Hash.ToLowerInvariant()
    }
    $manifest | ConvertTo-Json | Set-Content -LiteralPath $manifestPath -Encoding utf8NoBOM
    Write-Output "EXPORT PASS commit=$commit"
    Write-Output "manifest=$manifestPath"
} finally {
    $exportLock.Dispose()
}
