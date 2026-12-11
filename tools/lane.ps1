# tools/lane.ps1
# The Godot lane broker: see who holds the lane, wait for it instead of
# failing, and run several scenes under one acquisition.
#
#   pwsh -File tools/lane.ps1 status
#   pwsh -File tools/lane.ps1 run -Scene res://tests/X.tscn -LogPath <log> [-Runner serial|long]
#        [-WaitMinutes 30] [-TimeoutSeconds N] [-ExtraArgs @(...)] [-Windowed] [-ShotDir <dir>]
#   pwsh -File tools/lane.ps1 batch -BatchFile <runs.json> [-WaitMinutes 30] [-ContinueOnFailure]
#
# The lane also carries other work that needs the whole GPU, such as image
# generation (art/tools/imagegen.py). A batch entry with "gpu": [exe, args...]
# instead of a Godot scene runs that command while holding the lane, with its
# output in "log", under "timeout" seconds (default 900; 124 on the ceiling).
#
# The lane is and stays the Windows named mutex
# Global\OrisonGodotSingleInstance plus the Godot process census. This broker
# never bypasses either: it WAITS for both to be free, takes the mutex, and
# then calls the ordinary runners in its own thread. A Windows mutex is
# re-entrant for the thread that owns it, so the runner's own WaitOne(0)
# succeeds for this caller and fails for everyone else, and the lane is held
# across a whole batch instead of being released and raced for between
# scenes. Every run still goes through the runner, so every run still gets
# its log, its exit-code contract and its receipt.
#
# Waiting agents register a small record under %LOCALAPPDATA%\Orison\waiters.
# The lane is first come, first served: only the oldest live record may try for
# it, and a runner started directly refuses with 73 while anyone is queued.
# There is no priority and no pre-emption. See Get-OrisonLaneQueue.
#
# Batch file: a JSON array of objects
#   {"scene": "res://tests/X.tscn", "log": "C:/.../x.log",
#    "runner": "serial"|"long", "timeout": 120, "extra_args": ["--import"],
#    "windowed": false, "shot_dir": ""}
# "scene" may be empty for an import run.
# An optional "class" ("test", "capture", "render" or "lora") states the run's
# priority level: test high, capture and render medium, lora low. Without it the
# scene name decides, as before, so a res:// film states "capture" to stay medium.
# Admission stays first come, first served; the level decides only whom a batch
# yields to between its runs, and what a viewer (Omni) shows.
# "timeout" may be "auto": tools/lane_timeouts.py suggests a ceiling from the scene's
# passing history (p95 x 1.5 within the runner's bounds). Thin, missing or unreadable
# history passes no ceiling, so the runner's own default stands; a numeric or absent
# timeout behaves exactly as before.
# An optional "environment" object scopes string values (or null to unset)
# to that run, then restores the broker environment, including on failure.
#
# Hosts (order w8286ec452a9d, Optimus C). A batch entry may instead be a recipe run,
#   {"recipe": "gate-board-static", "commit": "<40 hex>", "log": "C:/.../board.log", "host": "Optimus"?}
# (commit defaults to this checkout's HEAD; host is optional). A batch with a recipe run asks
# tools/lane_hosts.py where to run, by the batch's stated needs: scenes and GPU commands always stay on this PC;
# an all-recipe batch goes to the first remote host in tools/lane_hosts.json that is ready (Omni worker up, not
# paused, recipes deployed, commits on origin), else this PC. -TargetHost names the host instead. Each host is its
# own lane: one job at a time, first come first served, with its own queue and holder record (lane_common.ps1);
# this PC's mutex, census and queue are unchanged and a remote batch never takes them. The run's receipt
# (<log>.receipt.json) names the host. A batch with no recipe run never consults the host table.
#
# Exit codes: run returns the runner's exit code; batch returns 0 if every
# run exited 0, else the first non-zero exit; 73 if the lane was not free
# within -WaitMinutes; 64 usage error.
[CmdletBinding()]
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet("status", "run", "batch")]
    [string]$Command,
    [string]$Scene = "",
    [string]$ProjectPath = "",
    [string]$LogPath = "",
    [ValidateSet("serial", "long")]
    [string]$Runner = "serial",
    [int]$TimeoutSeconds = 0,
    [string[]]$ExtraArgs = @(),
    [switch]$Windowed,
    [string]$ShotDir = "",
    [string]$BatchFile = "",
    [double]$WaitMinutes = 30,
    [switch]$ContinueOnFailure,
    [switch]$Json,
    [string]$TargetHost = "",
    [string]$Class = ""
)

. (Join-Path $PSScriptRoot "lane_common.ps1")
# ORISON_LANE_TEST_MUTEX isolates the queue test from the real lane and its census.
$MUTEX_NAME = if ($env:ORISON_LANE_TEST_MUTEX) { $env:ORISON_LANE_TEST_MUTEX } else { "Global\OrisonGodotSingleInstance" }
$EXIT_LANE_BUSY = 73
$EXIT_USAGE = 64
$LaneHost = "this-pc"

function Set-LaneHost {
    # Each host is its own lane: this PC keeps its mutex; a remote host gets one of its own on this PC.
    param([string]$Name)
    $script:LaneHost = if ($Name) { $Name } else { "this-pc" }
    if ($script:LaneHost -ne "this-pc") {
        $null = Get-OrisonLaneHostDir -LaneHost $script:LaneHost  # validates the name
        $script:MUTEX_NAME = if ($env:ORISON_LANE_TEST_MUTEX) { "$($env:ORISON_LANE_TEST_MUTEX)-$($script:LaneHost)" } else { "Global\OrisonLane-$($script:LaneHost)" }
    }
}

function Select-LaneHost {
    # Where a batch runs. Only a batch with a recipe run (or a named -TargetHost) asks tools/lane_hosts.py.
    param([object[]]$Runs)
    $hasRecipe = @($Runs | Where-Object { $_.recipe }).Count -gt 0
    if (-not $hasRecipe) {
        if ($TargetHost -and $TargetHost -ne "this-pc") { throw "only recipe runs can go to $TargetHost" }
        return [ordered]@{ host = "this-pc"; reasons = @() }
    }
    $payload = @($Runs | ForEach-Object {
        $run = [ordered]@{}
        foreach ($k in @("recipe", "commit", "scene", "gpu", "host", "skip")) { if ($_.ContainsKey($k) -and $null -ne $_[$k]) { $run[$k] = $_[$k] } }
        if ($TargetHost) { $run.host = $TargetHost }
        $run
    })
    $raw = ConvertTo-Json -InputObject $payload -Depth 5 -Compress | & python (Join-Path $PSScriptRoot "lane_hosts.py") choose
    if ($LASTEXITCODE -ne 0) { throw "host choice failed (exit $LASTEXITCODE)" }
    return ($raw | ConvertFrom-Json)
}

function Get-GodotProcesses {
    $procs = @(Get-Process -Name "Godot*" -ErrorAction SilentlyContinue)
    foreach ($p in $procs) {
        $cmd = $null
        try {
            $cmd = (Get-CimInstance Win32_Process -Filter "ProcessId = $($p.Id)" -ErrorAction Stop).CommandLine
        } catch {}
        $started = $null
        try { $started = $p.StartTime.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") } catch {}
        [ordered]@{
            pid = $p.Id
            name = $p.ProcessName
            window = $p.MainWindowTitle
            started_utc = $started
            editor = [bool]($cmd -and ($cmd -match '(^|\s)(-e|--editor)(\s|$)' -or -not ($cmd -match '\.tscn|--import|--script')))
            command_line = $cmd
        }
    }
}

function Get-LaneRecord {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        $record = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -DateKind String
        # Live only if that pid's process started before the record was stamped, the rule
        # Get-OrisonLaneQueue uses: after a reboot Windows reuses pids, and a dead record
        # must not read as live because an unrelated process now holds its number.
        $process = Get-Process -Id $record.pid -ErrorAction SilentlyContinue
        $stamp = if ($record.since_utc) { $record.since_utc } else { $record.started_utc }
        $alive = $false
        if ($process -and $stamp) {
            $at = [datetime]::Parse([string]$stamp, [cultureinfo]::InvariantCulture,
                [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal)
            $alive = $process.StartTime.ToUniversalTime() -le $at.AddSeconds(5)
        }
        elseif ($process) { $alive = $true }
        $record | Add-Member -NotePropertyName alive -NotePropertyValue $alive -Force
        return $record
    }
    catch { return $null }
}

function Test-MutexFree {
    # Probe without holding: take it if free and release at once. An
    # abandoned mutex counts as free (its owner died); the probe clears it.
    $m = [System.Threading.Mutex]::new($false, $MUTEX_NAME)
    try {
        $owned = $false
        try { $owned = $m.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $owned = $true }
        if ($owned) { $m.ReleaseMutex() }
        return $owned
    }
    finally { $m.Dispose() }
}

function Get-LaneStatus {
    $waitDir = Get-OrisonLaneWaitDir -LaneHost $LaneHost
    $waiters = @()
    if (Test-Path -LiteralPath $waitDir) {
        foreach ($f in Get-ChildItem -LiteralPath $waitDir -Filter *.json) {
            $w = Get-LaneRecord -Path $f.FullName
            if ($w) { $waiters += $w }
        }
    }
    $holder = Get-LaneRecord -Path (Get-OrisonLaneHolderPath -LaneHost $LaneHost)
    $godot = if ($LaneHost -eq "this-pc") { @(Get-GodotProcesses) } else { @() }
    $mutexFree = Test-MutexFree
    [ordered]@{
        host = $LaneHost
        lane_free = ($mutexFree -and $godot.Count -eq 0)
        mutex_free = $mutexFree
        holder = $holder
        holder_note = if ($holder -and -not $holder.alive) { "stale record: that process is gone" }
                      elseif (-not $mutexFree -and -not $holder) { "mutex held by a process that predates holder records, or by another tool" }
                      else { $null }
        godot_processes = $godot
        waiters = $waiters
    }
}

function Write-LaneStatus {
    param($Status)
    if ($Json) { $Status | ConvertTo-Json -Depth 5; return }
    "lane: " + $(if ($Status.lane_free) { "FREE" } else { "BUSY" }) + $(if ($Status.host -ne "this-pc") { " (host $($Status.host))" } else { "" })
    "  mutex: " + $(if ($Status.mutex_free) { "free" } else { "held" })
    if ($Status.holder) {
        $h = $Status.holder
        "  holder: pid $($h.pid) ($($h.runner)) scene '$($h.scene)' since $($h.started_utc) from $($h.worktree)" +
            $(if ($h.level) { " level=$($h.level)" } else { "" }) +
            $(if (-not $h.alive) { " [STALE: process gone]" } else { "" })
    }
    if ($Status.holder_note) { "  note: $($Status.holder_note)" }
    foreach ($g in $Status.godot_processes) {
        "  godot: pid $($g.pid) $($g.name)" + $(if ($g.editor) { " [editor]" } else { "" }) +
            $(if ($g.window) { " '$($g.window)'" } else { "" }) + " since $($g.started_utc)"
        if ($g.command_line) { "         $($g.command_line)" }
    }
    foreach ($w in $Status.waiters) {
        "  waiting: pid $($w.pid) for '$($w.scene)' since $($w.since_utc)" +
            $(if ($w.level) { " level=$($w.level)" } else { "" }) + $(if (-not $w.alive) { " [STALE]" } else { "" })
    }
}

function Get-RunSummary {
    param([hashtable]$Spec)
    [ordered]@{ scene = [string]$Spec.scene; runner = [string]$Spec.runner; log = [string]$Spec.log
        windowed = [bool]$Spec.windowed; timeout = $Spec.timeout; skip = [bool]$Spec.skip
        recipe = [string]$Spec.recipe; host = $LaneHost; class = [string]$Spec.class }
}

function Read-LaneBatch {
    # The runs in a batch file, validated; throws on anything malformed.
    param([string]$Path)
    $out = @()
    foreach ($item in (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json)) {
        $h = @{}
        foreach ($prop in $item.PSObject.Properties) { $h[$prop.Name] = $prop.Value }
        if (-not $h.log) { throw "every batch entry needs a log" }
        if ($h.recipe) {
            if ($h.gpu -or $h.scene) { throw "a recipe run is neither a scene nor a gpu command" }
            if ("$($h.recipe)" -notmatch '^[a-z0-9][a-z0-9-]{0,63}$') { throw "bad recipe name: $($h.recipe)" }
            if ($h.commit -and "$($h.commit)" -notmatch '^[0-9a-f]{40}$') { throw "a recipe run's commit must be 40 hex" }
            $h.scene = "recipe:$($h.recipe)"
        }
        $null = Get-RunEnvironment -Spec $h
        if ($h.ContainsKey('class')) { $h['class'] = ConvertTo-LaneClass ([string]$h['class']) }
        $out += $h
    }
    return ,$out
}

$LANE_CLASSES = @("test", "capture", "render", "lora")
$LANE_LEVEL_NAMES = @("high", "medium", "low")

function ConvertTo-LaneClass {
    # One spelling for -Class and batch entries: any case is accepted and stored lower-case;
    # anything else throws, which the callers turn into the usage exit (64) before a run starts.
    param([string]$Class)
    $c = "$Class".Trim().ToLowerInvariant()
    if ($c -ne "" -and $LANE_CLASSES -notcontains $c) { throw "class must be one of: $($LANE_CLASSES -join ', ')" }
    return $c
}

function Get-LanePriority {
    # Lily's ruling (2026-11-06), the same classification as homebrew-tools/lane_priority.py:
    # tests high (0), renders medium (1), LoRA training low (2). A stated class decides;
    # without one, the scene name does, exactly as before.
    param([string]$Scene, [string]$Class = "")
    switch -CaseSensitive ($Class) { "test" { return 0 } "capture" { return 1 } "render" { return 1 } "lora" { return 2 } }
    $s = "$Scene".Trim().Trim("'")
    if ($s.StartsWith("lora ") -or $s.StartsWith("lora:")) { return 2 }
    if ($s.StartsWith("res://") -or $s -match '^\d+ runs?$' -or $s -match 'Test|Bench' -or $s -match '--import' -or $s -eq "") { return 0 }
    if ($s.StartsWith("recipe:")) { return 0 }  # recipes are pre-checks: tests
    return 1
}

function Get-SpecPriority {
    param([hashtable]$Spec)
    return Get-LanePriority -Scene $Spec.scene -Class ([string]$Spec.class)
}

function Get-QueuePriority {
    # A waiter's level as its broker recorded it; a record from an older broker has none.
    param($Entry)
    $i = [array]::IndexOf($LANE_LEVEL_NAMES, [string]$Entry.level)
    if ($i -ge 0) { return $i }
    return Get-LanePriority -Scene $Entry.scene
}

function Add-LaneRunHistory {
    # One line per finished run, so a viewer can estimate how long a job will take.
    param([hashtable]$Spec, [datetime]$Started, [int]$Exit)
    try {
        $line = [ordered]@{ scene = [string]$Spec.scene; runner = [string]$Spec.runner; windowed = [bool]$Spec.windowed; host = $LaneHost
            class = [string]$Spec.class; worktree = (Split-Path $PSScriptRoot -Parent); started_utc = $Started.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
            seconds = [math]::Round(((Get-Date) - $Started).TotalSeconds, 1); exit = $Exit } | ConvertTo-Json -Compress
        Add-Content -LiteralPath (Join-Path (Get-OrisonLaneStateDir) "run_history.jsonl") -Value $line -Encoding utf8
    }
    catch { Write-Warning "run history not written: $_" }
}

function Wait-ForLane {
    # Returns an owned Mutex, or $null if the deadline passed. Ownership
    # requires BOTH the mutex and an empty Godot census, exactly as the
    # runners require; the mutex is released again while Godot is still
    # running elsewhere so a waiting broker never blocks the lane itself.
    param([double]$Minutes, [string]$What, [object[]]$Runs = @(), [string]$BatchPath = "", [string]$SinceUtc = "", [int]$Level = 0)
    $deadline = (Get-Date).AddMinutes($Minutes)
    $waitDir = Get-OrisonLaneWaitDir -LaneHost $LaneHost
    New-Item -ItemType Directory -Force -Path $waitDir | Out-Null
    $waitFile = Join-Path $waitDir "$PID.json"
    $stamp = "$waitFile.tmp"
    # Each run is listed so a queue viewer (Omni) can show and edit it; a batch rereads
    # its file when its turn comes (Read-LaneBatch), so edits made while it waits apply.
    [ordered]@{ pid = $PID; scene = $What; worktree = (Split-Path $PSScriptRoot -Parent); host = $LaneHost
                since_utc = $(if ($SinceUtc) { $SinceUtc } else { (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") })
                level = $LANE_LEVEL_NAMES[$Level]
                batch_file = $BatchPath; runs = @($Runs | ForEach-Object { Get-RunSummary -Spec $_ }) } |
        ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $stamp -Encoding utf8
    Move-Item -LiteralPath $stamp -Destination $waitFile -Force
    $announced = $false
    try {
        while ($true) {
            $queue = @(Get-OrisonLaneQueue -LaneHost $LaneHost)
            if ($queue.Count -gt 0 -and $queue[0].pid -eq $PID) {
                $m = [System.Threading.Mutex]::new($false, $MUTEX_NAME)
                $owned = $false
                $remaining = [int][math]::Max(0, ($deadline - (Get-Date)).TotalMilliseconds)
                try { $owned = $m.WaitOne([math]::Min($remaining, 1000)) }
                catch [System.Threading.AbandonedMutexException] { $owned = $true }
                if ($owned) {
                    # The Godot census is this PC's; a remote host's lane is its mutex and queue alone.
                    $census = if ($env:ORISON_LANE_TEST_MUTEX -or $LaneHost -ne "this-pc") { 0 } else { @(Get-Process -Name "Godot*" -ErrorAction SilentlyContinue).Count }
                    if ($census -eq 0) {
                        return $m
                    }
                    $m.ReleaseMutex()
                }
                $m.Dispose()
            }
            if ((Get-Date) -ge $deadline) { return $null }
            if (-not $announced) {
                Write-Host "[LANE] busy; waiting up to $Minutes min for '$What'"
                Write-LaneStatus (Get-LaneStatus) | ForEach-Object { Write-Host $_ }
                $announced = $true
            }
            # Only the head of the queue asks for the mutex.
            # Unrelated projects can release/reacquire Godot between short
            # runs while this mutex is free. A five-second poll repeatedly
            # misses those gaps. Keep both ownership checks above intact.
            Start-Sleep -Milliseconds 200
        }
    }
    finally {
        Remove-Item -LiteralPath $waitFile -Force -ErrorAction SilentlyContinue
    }
}

function Resolve-AutoTimeout {
    # A suggestion only (order w2b7826e54163): seconds from the scene's passing history, or $null to keep the default.
    param([hashtable]$Spec)
    $runnerName = if ($Spec.runner) { [string]$Spec.runner } else { "serial" }
    $history = Join-Path (Get-OrisonLaneStateDir) "run_history.jsonl"
    $toolArgs = @((Join-Path $PSScriptRoot "lane_timeouts.py"), "--history", $history, "resolve",
        "--scene", [string]$Spec.scene, "--runner", $runnerName)
    if ($Spec.windowed) { $toolArgs += "--windowed" }
    $seconds = $null
    try {
        $out = & python @toolArgs 2>$null
        if ($LASTEXITCODE -eq 0 -and "$out".Trim() -match '^\d+$') { $seconds = [int]"$out".Trim() }
    }
    catch { $seconds = $null }
    if ($seconds) { Write-Host "[LANE] auto ceiling for '$($Spec.scene)': $seconds s from its passing history" }
    else { Write-Host "[LANE] auto ceiling for '$($Spec.scene)': no usable history; the default ceiling stands" }
    return $seconds
}

function Get-SpecTimeout {
    # The spec's ceiling in seconds, or $null for the path's own default. "auto" is for Godot scene
    # runs only: a GPU task or recipe keeps its own default whatever its scene label says.
    param([hashtable]$Spec, [switch]$SceneRun)
    if (-not $Spec.timeout) { return $null }
    if ("$($Spec.timeout)" -eq "auto") {
        if (-not $SceneRun) {
            Write-Host "[LANE] auto ceiling applies to scene runs only; '$($Spec.scene)' keeps its default"
            return $null
        }
        return Resolve-AutoTimeout -Spec $Spec
    }
    return [int]$Spec.timeout
}

function Invoke-GpuTask {
    param([hashtable]$Spec)
    Write-OrisonLaneHolder -Runner "lane/gpu" -Scene $Spec.scene -Worktree (Split-Path $PSScriptRoot -Parent) -LaneHost $LaneHost
    $ceiling = Get-SpecTimeout -Spec $Spec
    $limit = if ($ceiling) { $ceiling } else { 900 }
    $request = @{command = [string[]]$Spec.gpu; log = [string]$Spec.log; timeout = $limit}
    $raw = $request | ConvertTo-Json -Compress -EscapeHandling EscapeNonAscii |
        & python (Join-Path $PSScriptRoot 'lane_owned_process.py')
    $launcherExit = $LASTEXITCODE
    $result = $raw | ConvertFrom-Json
    if ($launcherExit -ne 0 -or $null -eq $result.exit) {
        throw "Cannot supervise lane task (launcher exit $launcherExit): $($result.error)"
    }
    if ($result.timed_out) {
        Write-Host "[LANE] gpu task killed at its $limit-second ceiling"
    }
    return [int]$result.exit
}

function Invoke-RecipeRun {
    # A recipe run on this lane's host: tools/lane_hosts.py runs it (remote through the host's Omni worker, or here)
    # and writes <log>.receipt.json naming the host.
    param([hashtable]$Spec)
    Write-OrisonLaneHolder -Runner "lane/recipe" -Scene $Spec.scene -Worktree (Split-Path $PSScriptRoot -Parent) -LaneHost $LaneHost
    $run = [ordered]@{ recipe = [string]$Spec.recipe; log = [string]$Spec.log }
    if ($Spec.commit) { $run.commit = [string]$Spec.commit }
    $run | ConvertTo-Json -Compress | & python (Join-Path $PSScriptRoot "lane_hosts.py") run --host $LaneHost --wait-minutes $WaitMinutes | Out-Host
    return $LASTEXITCODE
}

function Invoke-OneRunBody {
    param([hashtable]$Spec)
    if ($Spec.recipe) { return Invoke-RecipeRun -Spec $Spec }
    if ($Spec.gpu) { return Invoke-GpuTask -Spec $Spec }
    $runnerName = if ($Spec.runner) { $Spec.runner } else { "serial" }
    $script = Join-Path $PSScriptRoot $(if ($runnerName -eq "long") { "run_godot_long_suite.ps1" } else { "run_godot_serial.ps1" })
    $project = if ($Spec.project) { $Spec.project } elseif ($ProjectPath) { $ProjectPath } else { Join-Path (Split-Path $PSScriptRoot -Parent) "game" }
    $params = @{ ProjectPath = $project; LogPath = $Spec.log }
    if ($Spec.scene) { $params.Scene = $Spec.scene }
    $ceiling = Get-SpecTimeout -Spec $Spec -SceneRun
    if ($ceiling) { $params.TimeoutSeconds = $ceiling }
    if ($Spec.windowed) { $params.Windowed = $true }
    if ($Spec.shot_dir) { $params.ShotDir = $Spec.shot_dir }
    if ($Spec.extra_args) { $params.ExtraArgs = [string[]]$Spec.extra_args }
    Write-OrisonLaneHolder -Runner "lane/$runnerName" -Scene $Spec.scene -Worktree (Split-Path $PSScriptRoot -Parent) -LaneHost $LaneHost
    & $script @params | Out-Host
    return $LASTEXITCODE
}

function Get-RunEnvironment {
    param([hashtable]$Spec)
    $values = @{}
    if (-not $Spec.ContainsKey('environment')) { return $values }
    if ($Spec.environment -isnot [System.Management.Automation.PSCustomObject]) {
        throw 'environment must be a JSON object of string or null values'
    }
    foreach ($property in $Spec.environment.PSObject.Properties) {
        $name = $property.Name
        if ($name -notmatch '^[A-Za-z_][A-Za-z0-9_]*$' -or
            $name -like 'ORISON_LANE_*' -or $name -ieq 'LOCALAPPDATA') {
            throw "environment cannot override lane state or invalid name: $name"
        }
        if ($null -ne $property.Value -and $property.Value -isnot [string]) {
            throw "environment values must be strings or null: $name"
        }
        $values[$name] = $property.Value
    }
    return $values
}

function Invoke-OneRun {
    param([hashtable]$Spec)
    $values = Get-RunEnvironment -Spec $Spec
    $saved = @{}
    try {
        foreach ($name in $values.Keys) {
            $saved[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
            $value = if ($null -eq $values[$name]) { [NullString]::Value } else { $values[$name] }
            [Environment]::SetEnvironmentVariable($name, $value, 'Process')
        }
        return Invoke-OneRunBody -Spec $Spec
    }
    finally {
        foreach ($name in $saved.Keys) {
            $value = if ($null -eq $saved[$name]) { [NullString]::Value } else { $saved[$name] }
            [Environment]::SetEnvironmentVariable($name, $value, 'Process')
        }
    }
}

switch ($Command) {
    "status" {
        try { Set-LaneHost -Name $TargetHost } catch { Write-Error $_; exit $EXIT_USAGE }
        Write-LaneStatus (Get-LaneStatus)
        exit 0
    }
    "run" {
        try { $Class = ConvertTo-LaneClass $Class } catch { Write-Error $_; exit $EXIT_USAGE }
        if (-not $LogPath) { Write-Error "run needs -LogPath (receipts are written beside it)"; exit $EXIT_USAGE }
        $runs = @(@{ scene = $Scene; log = $LogPath; runner = $Runner; timeout = $TimeoutSeconds
                     extra_args = $ExtraArgs; windowed = [bool]$Windowed; shot_dir = $ShotDir; class = $Class })
    }
    "batch" {
        if (-not $BatchFile -or -not (Test-Path -LiteralPath $BatchFile)) {
            Write-Error "batch needs -BatchFile <runs.json>"; exit $EXIT_USAGE
        }
        $BatchFile = (Resolve-Path -LiteralPath $BatchFile).Path
        try { $runs = Read-LaneBatch -Path $BatchFile }
        catch { Write-Error $_; exit $EXIT_USAGE }
    }
}

try {
    $choice = Select-LaneHost -Runs $runs
    Set-LaneHost -Name $choice.host
}
catch { Write-Error "LANE HOST: $_"; exit $EXIT_USAGE }
if ($choice.reasons) { Write-Host "[LANE] host $LaneHost ($(@($choice.reasons) -join '; '))" }
$label = if ($runs.Count -eq 1) { $runs[0].scene } else { "$($runs.Count) runs" }
# A batch's own priority is its most urgent run's (a batch of tests stays high).
$queuedLevel = (@($runs | Where-Object { -not $_.skip } | ForEach-Object { Get-SpecPriority $_ }) + @(2) | Measure-Object -Minimum).Minimum
$mutex = Wait-ForLane -Minutes $WaitMinutes -What $label -Runs $runs -BatchPath $(if ($Command -eq "batch") { $BatchFile } else { "" }) -Level $queuedLevel
if ($null -eq $mutex) {
    Write-Error "LANE BUSY: not free within $WaitMinutes min; nothing was started."
    Write-LaneStatus (Get-LaneStatus) | ForEach-Object { Write-Host $_ }
    exit $EXIT_LANE_BUSY
}
if ($Command -eq "batch") {
    # Take any edits made while this batch waited (reordered or skipped runs). A file
    # that no longer reads keeps the runs as queued, so a bad edit never loses the turn.
    try { $runs = Read-LaneBatch -Path $BatchFile }
    catch { Write-Warning "batch file edit unreadable, running it as queued: $_" }
}
$runs = @($runs | Where-Object { -not $_.skip })
$final = 0
$results = @()
$env:ORISON_LANE_BROKER = "$PID"
$batchLevel = (@($runs | ForEach-Object { Get-SpecPriority $_ }) + @(2) | Measure-Object -Minimum).Minimum
# A batch that states any class is ranked by the runs it still has to do, so a test at its head does
# not keep a later film high. An unclassified batch keeps its whole-batch level, as before.
$classified = @($runs | Where-Object { $_.class }).Count -gt 0
try {
    for ($i = 0; $i -lt $runs.Count; $i++) {
        $spec = $runs[$i]
        $began = Get-Date
        # The runners' holder record carries this, so a viewer shows the running job's real level.
        $env:ORISON_LANE_LEVEL = $LANE_LEVEL_NAMES[(Get-SpecPriority $spec)]
        $code = Invoke-OneRun -Spec $spec
        Add-LaneRunHistory -Spec $spec -Started $began -Exit $code
        $results += [ordered]@{ scene = $spec.scene; log = $spec.log; exit = $code; host = $LaneHost }
        Write-Host "[LANE] $($spec.scene) exit=$code"
        if ($code -ne 0 -and $final -eq 0) { $final = $code }
        if ($code -ne 0 -and -not $ContinueOnFailure) { break }
        if ($code -ne 0 -and "$($spec.scene)" -match 'CompileChangedScripts') {
            # Nothing after a failed compile check can run correctly; continuing past failures would only let the
            # dependent runs spend the lane up to their ceilings (11-07, about 30 minutes lost).
            Write-Host "[LANE] compile check failed: the remaining $($runs.Count - $i - 1) run(s) are not started"
            break
        }
        if ($i -lt $runs.Count - 1) {
            # Between runs, give the lane to anyone waiting who outranks this batch, then rejoin right
            # behind the first of them (ahead of lower-priority work that queued later).
            if ($classified) {
                $batchLevel = (@($runs[($i + 1)..($runs.Count - 1)] | ForEach-Object { Get-SpecPriority $_ }) + @(2) | Measure-Object -Minimum).Minimum
            }
            $outranks = @(Get-OrisonLaneQueue -LaneHost $LaneHost | Where-Object { $_.pid -ne $PID -and (Get-QueuePriority $_) -lt $batchLevel })
            if ($outranks.Count) {
                $first = $outranks[0]
                Write-Host "[LANE] yielding to '$($first.scene)' (pid $($first.pid)) before $($runs.Count - $i - 1) more run(s)"
                Clear-OrisonLaneHolder -LaneHost $LaneHost
                try { $mutex.ReleaseMutex() } catch {}
                $mutex.Dispose()
                $mutex = $null
                $rest = @($runs[($i + 1)..($runs.Count - 1)])
                $since = $first.since.AddSeconds(1).ToString("yyyy-MM-ddTHH:mm:ssZ")
                $mutex = Wait-ForLane -Minutes $WaitMinutes -What "$($rest.Count) runs" -Runs $rest -BatchPath $(if ($Command -eq "batch") { $BatchFile } else { "" }) -SinceUtc $since -Level $batchLevel
                if ($null -eq $mutex) {
                    Write-Error "LANE BUSY after yielding: not free within $WaitMinutes min; $($rest.Count) run(s) not started."
                    $final = $EXIT_LANE_BUSY
                    break
                }
            }
        }
    }
}
finally {
    Clear-OrisonLaneHolder -LaneHost $LaneHost
    $env:ORISON_LANE_LEVEL = $null
    if ($null -ne $mutex) {
        try { $mutex.ReleaseMutex() } catch {}
        $mutex.Dispose()
    }
}
if ($Json) { $results | ConvertTo-Json -Depth 3 }
exit $final
