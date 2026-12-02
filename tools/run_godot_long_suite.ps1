# tools/run_godot_long_suite.ps1
# Committed launcher for the ONE suite that legitimately exceeds
# tools/run_godot_serial.ps1's 180-second ceiling: the M11C2 production matrix
# (four complete production cycles, four CampaignShell reconstructions and two
# collision-bearing routes; about 15 minutes). It reproduces the serial
# runner's lane contract exactly - the same Global\OrisonGodotSingleInstance
# mutex, the same Godot process census, headless launch, separate
# stdout/stderr logs, exit 73 lane busy / 124 timeout kill / suite exit code
# otherwise - with a 1,500-second default ceiling. Used for the M11C2 close on
# 2026-09-13:
#   pwsh -File tools/run_godot_long_suite.ps1 `
#        -Scene res://tests/orison_v2_m11c2_production_matrix.tscn `
#        -ProjectPath game `
#        -LogPath art/renders/orison_v2/m11c2_floor01_production_cut_01/runtime/m11c2_production_matrix_stdout.log
# with M11C2_MATRIX_RECEIPT set to the packet's runtime receipt path.
# Do not use it to stretch a suite that the serial runner can already run.
# Writes <LogPath>.receipt.json after a launched run (tools/run_receipt.py)
# and the advisory lane holder record (tools/lane_common.ps1).
[CmdletBinding()]
param(
    [string]$Scene = "",
    [Parameter(Mandatory = $true)][string]$ProjectPath,
    [Parameter(Mandatory = $true)][string]$LogPath,
    [int]$TimeoutSeconds = 1500,
    # Same two switches as the serial runner. A screenshot pass over the whole
    # prop shed (PropWarehouseShot: 50-odd specimens, five bearings each) is the
    # second legitimate long suite, and it needs a real window: headless
    # rendering never fires frame_post_draw, so it writes nothing and exits 0.
    [switch]$Windowed,
    [string]$ShotDir = "",
    [string[]]$ExtraArgs = @()
)
$ErrorActionPreference = "Stop"
# Lane holder record and run receipts. On a tree that predates them the
# runner works exactly as before, without either.
$laneCommon = Join-Path $PSScriptRoot "lane_common.ps1"
if (Test-Path -LiteralPath $laneCommon) {
    . $laneCommon
}
else {
    function Write-OrisonLaneHolder { param($Runner, $Scene, $Worktree) }
    function Clear-OrisonLaneHolder { }
    function Write-OrisonRunReceipt { param($LogPath, $Scene, $Runner, $ProjectPath, $ExitCode,
                                            $TimedOut, $StartedUtc, $Windowed, $ShotDir) }
}
$previousShotDir = $env:SHOT_DIR
# Evidence runs start from nobody's user folder. The surface packet and the
# first slice once rendered whatever the last person to run the game had left
# in %APPDATA%\PleaseRemainOnTheLine (a toaster flipped to nickel, 2026-12-01),
# and an empty folder alone is not enough: without a saved settings file the
# soft cel look is the default, so the look is pinned to stock as well.
$evidenceScenes = @(
    "res://tests/orison_v2_first_slice_contract_test.tscn",
    "res://tests/OrisonV2SurfaceInventory.tscn"
)
$evidenceUser = $null
$evidenceSaved = @{}
$mutex = [System.Threading.Mutex]::new($false, "Global\OrisonGodotSingleInstance")
$owns = $false
$exitCode = 1
$process = $null
$timedOut = $false
$launchedExit = $null
$startedUtc = $null
try {
    if ((Get-Command Test-OrisonLaneQueueAhead -ErrorAction SilentlyContinue) -and (Test-OrisonLaneQueueAhead)) {
        throw [System.InvalidOperationException]::new("LANE BUSY: other runs are queued; use tools/lane.ps1 run -WaitMinutes N to join the queue")
    }
    try { $owns = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $owns = $true }
    if (-not $owns) { throw [System.InvalidOperationException]::new("LANE BUSY (mutex)") }
    $active = Get-Process -Name "Godot*" -ErrorAction SilentlyContinue
    if ($active) {
        $summary = ($active | ForEach-Object { "$($_.ProcessName):$($_.Id)" }) -join ", "
        throw [System.InvalidOperationException]::new("LANE BUSY: Godot already active ($summary)")
    }
    Write-OrisonLaneHolder -Runner "long" -Scene $Scene -Worktree (Split-Path $PSScriptRoot -Parent)
    $ProjectPath = (Resolve-Path -LiteralPath $ProjectPath).Path
    Initialize-OrisonGeneratedPetMaps -ProjectPath $ProjectPath -LogPath $LogPath -Importing:($ExtraArgs -contains '--import')
    $godot = Resolve-OrisonGodot
    $logParent = Split-Path -Parent $LogPath
    if ($logParent) { New-Item -ItemType Directory -Force -Path $logParent | Out-Null }
    Remove-Item -LiteralPath "$LogPath.receipt.json" -Force -ErrorAction SilentlyContinue
    $arguments = @()
    if (-not $Windowed) { $arguments += "--headless" }
    $arguments += @("--path", $ProjectPath)
    $arguments += $ExtraArgs
    if (-not [string]::IsNullOrWhiteSpace($Scene)) { $arguments += $Scene }
    if (-not [string]::IsNullOrWhiteSpace($ShotDir)) { $env:SHOT_DIR = $ShotDir }
    if ($evidenceScenes -contains $Scene) {
        $evidenceUser = Join-Path ([System.IO.Path]::GetTempPath()) ("orison_evidence_user_" + [guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Force -Path $evidenceUser | Out-Null
        foreach ($name in @("APPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "ORISON_WORLD_LOOK")) {
            $evidenceSaved[$name] = [Environment]::GetEnvironmentVariable($name)
        }
        if ($evidenceSaved["ORISON_WORLD_LOOK"] -and $evidenceSaved["ORISON_WORLD_LOOK"] -ne "stock") {
            Write-Warning "evidence scene ${Scene}: ORISON_WORLD_LOOK=$($evidenceSaved["ORISON_WORLD_LOOK"]) replaced by stock"
        }
        $env:APPDATA = $evidenceUser
        $env:XDG_DATA_HOME = $evidenceUser
        $env:XDG_CONFIG_HOME = $evidenceUser
        $env:ORISON_WORLD_LOOK = "stock"
        Write-Output "[EVIDENCE] $Scene runs from an empty user folder ($evidenceUser) in the stock look"
    }
    $started = Get-Date
    $startedUtc = $started.ToUniversalTime()
    . (Join-Path $PSScriptRoot "hidden_desktop.ps1")
    $clipsBefore = [Orison.HiddenDesktop]::ReleasedClips
    if ($Windowed -and (Test-OrisonHiddenGodot)) {
        $process = Start-OrisonHiddenGodot -Godot $godot -Arguments $arguments -LogPath $LogPath -ErrorPath "$LogPath.stderr"
    } else {
        $process = Start-Process -FilePath $godot -ArgumentList $arguments `
            -NoNewWindow -PassThru -RedirectStandardOutput $LogPath -RedirectStandardError "$LogPath.stderr"
    }
    $null = $process.Handle
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        try { $process.Kill($true) } catch {}
        $timedOut = $true
        Write-Error "TIMEOUT KILL after $TimeoutSeconds s" -ErrorAction Continue
        $exitCode = 124
    }
    else {
        $process.WaitForExit()
        $exitCode = $process.ExitCode
        $launchedExit = $exitCode
        $elapsed = [int]((Get-Date) - $started).TotalSeconds
        Write-Output "[LONG RUNNER] scene=$Scene exit=$exitCode elapsed_s=$elapsed ceiling_s=$TimeoutSeconds"
    }
    # After a normal exit or a timeout kill alike: a killed Godot never lets go of its clip.
    [Orison.HiddenDesktop]::Settle()
    $clipsReleased = [Orison.HiddenDesktop]::ReleasedClips - $clipsBefore
    if ($clipsReleased -gt 0) { Write-Host "[CURSOR] released $clipsReleased cursor clip(s) the hidden Godot set on the owner's screen" }
}
catch [System.InvalidOperationException] {
    Write-Error $_.Exception.Message -ErrorAction Continue
    $exitCode = 73
}
finally {
    $env:SHOT_DIR = $previousShotDir
    foreach ($name in $evidenceSaved.Keys) {
        [Environment]::SetEnvironmentVariable($name, $evidenceSaved[$name])
    }
    if ($evidenceUser -and (Test-Path -LiteralPath $evidenceUser)) {
        Remove-Item -LiteralPath $evidenceUser -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($process -and $startedUtc) {
        Write-OrisonRunReceipt -LogPath $LogPath -Scene $Scene -Runner "long" `
            -ProjectPath $ProjectPath -ExitCode $launchedExit -TimedOut $timedOut `
            -StartedUtc $startedUtc -Windowed ([bool]$Windowed) -ShotDir $ShotDir
    }
    if ($owns) {
        Clear-OrisonLaneHolder
        try { $mutex.ReleaseMutex() } catch {}
    }
    $mutex.Dispose()
}
exit $exitCode
