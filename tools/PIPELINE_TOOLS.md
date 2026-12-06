# Pipeline tools

These instruments turn the dispatch-and-verify loop from typed claims
into files. Each one reads, runs through the existing lane, or writes
into a directory you name. None merges or pushes. The candidate verifier's
default mode creates and removes temporary worktrees; use its in-place mode
for work restricted to the canonical checkout.

| tool | answers | typical time |
|---|---|---:|
| `gate_board.py` | Did any static gate or tools test get worse? | 25 s |
| `run_receipt.py` (called by the runners) | What exactly did this Godot run do, against which tree? | automatic |
| `verify_candidate.py` | Is this commit a merge candidate, checked the way management checks? | 2-4 min, more with Godot suites |
| `lint_design_doc.py` | Does this design document say what the ledger will treat it as? | 1 s |
| `lane.ps1` | Who holds the Godot lane, and can I wait for it instead of failing? | - |
| `lanes.py` | Where does every worktree and branch stand against main? | 6 s |
| `check_rulings.py` | Is every RUL-nnn citation real, sourced and current? | 1 s |
| `preflight_spatial_test_bindings.py` | Are every spatial receipt's inherited test dependencies declared before Godot starts? | <1 s |
| `publish_v2_spatial_packet.py` | Publish already executed played-room proof with checked sources/logs and a preserved previous packet? | source-size dependent |
| `artifact_retention.py` | How much report output exists, and which owner-released visual files can be retired safely? | report-size dependent |
| `test_census.py` | Which Godot test scenes are alive, what do they cost, and how fast does the world start? | 10-60 s (reads every receipt) |

## Import descriptor cleanup

Before restoring a generated `.import` change, compare its UID, source, parameters,
remap paths and destination files. Equal parameters alone do not make a rewrite
safe to discard: VRAM imports can replace a plain `.ctex` remap with `.bptc.ctex`
and `.astc.ctex` paths. Restoring an older descriptor can then break resource loads
while every source image and import setting remains correct.

Archive exact bytes and hashes first. Verify that the descriptor being retained
points to existing cache outputs for the current renderer; preserve valid engine-
generated remap repairs with unchanged UID/settings as named-path changes. Never
copy or rename compressed cache bytes to pretend another format exists. If a
restored descriptor needs reimport, schedule it through the lane before runtime
verification and inspect the loaded resource. Do not restore descriptors during a
source-bound run or relabel its receipt after changing them.

## Regenerated Harukiya pet textures

The serial and long Godot runners call **prepare_harukiya_pet_maps.py** before
launch. It restores missing ignored PNGs from the exact embedded Judge/Lafitte
GLB bytes, preserving the tracked PNG import settings. Different existing PNGs
are refused and preserved. **<log>.pet_maps.json** records sources, map hashes
and any retired scene-import freshness markers, including their prior bytes.

Use two lane imports in a clean checkout. Each import refreshes only the two pet
scene freshness markers, allowing the second pass to bind the already imported
PNG textures. It also updates only the scene descriptor timestamp so the editor
actually checks those freshness markers; descriptor bytes/UID/settings stay exact.
This avoids the pinned4.7.1 importer skipping missing PNG extraction
because the tracked sidecar's generator hash matches, or retaining a scene with
embedded unmipped textures from the first scan. Runtime refuses a missing import
cache; cache presence alone does not prove loaded mips. Keep the actual surface
or focused loaded-texture check as the qualification authority.

**python tools/prepare_harukiya_pet_maps.py --project game --check** audits map
bytes without changing them. The ordinary command restores them but does not
launch Godot, alter models/import descriptors or grant runtime proof. Do not copy
another worktree's cache as the clean-checkout restoration process.

## Staff standing-column source bindings

`python tools/audit_staff_standing_columns.py --check` validates the four sampled
Stacy/Lily standing profiles, their68 source/import-parameter bindings and the
compiled profile seal. It is read-only and runs before the friends Windows export.
The runtime checks the sealed JSON plus actual person/model/parts/pose; source
projects also hash the source inputs. Export templates use the compiled seal
because imported glTF and GDScript source bytes are stripped from the pack.
Direct exports that bypass this preflight are not qualified by this workflow.

`--generate-binding` is an explicit operation after profile review, not a way to
accept changed geometry against old measurements. It refuses stale source pins.
Changed geometry, poses or displacement require renewed measurement/review first.
This source check does not establish native clearance, full pose coverage, export
startup, occupied gameplay or artistic acceptance. Keep their receipts separate.

## Test census

```
python tools/test_census.py [--reports C:/ov/reports] [--out DIR] [--json]
```

Reads every run receipt under the reports root and every scene in
`game/tests`, and writes `census.json` and `census.md`: per scene its runs,
lane seconds, timeouts, last outcome and idle days (or that it never ran); the
scenes costing the most lane time; and world startup by week, from each run's
own `[ORISON V2 RUNTIME] ready startup_ms=` line. A startup regression shows
as a step in that table. It runs nothing. A receipt's `exit-0` says the
process ended cleanly, not that the test's contract passed.

## Report artifact retention

At closeout, keep the source-bound evidence packet and release only named
scratch previews or rejected seeds. Check the terminal and custody records,
queued work, open reviews, linked reports, published evidence, comic picks and
training inputs. Treat an unknown consumer as a hold. A completed failed run
still needs its original failure evidence. Reuse a case's verified evidence
when it already exists and give a new run a fresh output directory.

The retention tool defaults to a read-only inventory of **C:/ov/reports**.
Inventory sizes are logical file lengths. Use a separate retirement review
for worktrees, Godot caches and Git storage. Leave tracked art, authored
sources, saves, model weights, training assets and anything tied to an active
job in their existing custody.

```powershell
python tools/artifact_retention.py inventory
python tools/artifact_retention.py record example_case --owner owner_name --terminal TERMINAL.json --preview scratch/test-preview.png --confirm-closed-and-unreferenced
python tools/artifact_retention.py plan example_case
python tools/artifact_retention.py quarantine example_case --approve FULL_PLAN_ID
python tools/artifact_retention.py restore FULL_PLAN_ID
# After the quarantine wait, with approval of the exact plan
python tools/artifact_retention.py purge --approve FULL_PLAN_ID
```

`record` creates one immutable release manifest in the case. Repeat
`--preview`, `--rejected-seed` and `--pin` for individual files. The person
closing the case owns the external consumer check. The tool also checks
local metadata for candidate names and hashes. A match holds the file for
review. For a log or job index that only lists outputs it produced, the
owner may name it with `--producer-record`. Its exact hash is checked again
at quarantine and purge. Keep consumer manifests and evidence out of this
exemption. After release, producers use a fresh case for any further work.
Visual output becomes eligible after 14 days for previews and 30 days for
rejected seeds. A mixed release waits for its longest retention period.

Mutation requires an idle Godot lane and refuses existing queued work. It
uses the same mutex during file operations. CPU-only users of a case rely on
the owner's closure check. Quarantine keeps the exact bytes on the same
volume under **.orison-quarantine**, so space is reclaimed only at purge.
The journal records the plan and lifecycle. An interrupted transfer can
resume with the same ID or restore from the actual file locations. A leftover
`.pending` journal file calls for manual inspection before continuing. Purge
requires a separate approval after 14 days in quarantine and keeps the journal.
Any file change, link, collision or changed terminal record stops the operation.

## Played-room packet publication

After a completed windowed spatial run, use **publish_v2_spatial_packet.py** with
**--packet**, **--receipt**, **--destination** and **--archive**. The destination
must be a named packet under **art/renders/orison_v2**; the fresh archive belongs
under **art/reviews**. The tool validates source-bound room witnesses, additional
typed connection/region claims, matching wrapper provenance and original raw-log
hashes before publication. It copies the original contract and wrapper bytes,
compresses unchanged log bytes and installs the contract last. It cannot create
or repin a runtime receipt. Failed runs and changed sources are refused.

An archive is tied to one incoming contract. Retrying the same publication is
safe; a subsequent new run needs a fresh archive. Optional **--images** accepts
plain PNG/JPEG/WebP filenames from that capture directory. These remain capture
records, not human appearance or gameplay acceptance. First-slice authority
contracts use their separate authority validator; this publisher covers played
room, connection and regional access only.

## Gate board

Owner preference, 2026-10-26: automated checks must not interfere with the
owner's mouse. Use headless checks where valid. A windowed scene that requests
capture, confinement or cursor warping must wait until it can run without
interfering, or the owner explicitly makes room for that input check. Do not
substitute headless or noncapturing diagnostics for required windowed
grab/motion/release evidence. A private desktop on the same Windows window
station is insufficient: the capture probe changed the active cursor clip
rectangle. Merely hiding, minimizing or unfocusing a window is not a capture
isolation guarantee. Noncapturing optical benches remain usable; inspect their
actual startup/teardown paths, since even closing a reading panel may capture
the cursor. Keep every Godot launch inside the existing shared-lane wrappers.

Before long spatial-contract runs, use
`python tools/preflight_spatial_test_bindings.py --all`, or pass individual
receipt-writing scripts under **game/tests**. This read-only check follows
transitive test references and rejects missing files or omitted **SOURCES**
bindings before Godot starts. It does not generate or qualify runtime evidence.

RUL-012 adds three surface gates: **v2_surface_imports** checks complete
mipmap/HQ GPU-compression bindings, **v2_mesh_uv_imports** keeps the seven
measured UV-precision overrides, and **v2_surface_qualification** requires a
current composed inventory, test-written runtime contract and reviewed image
hashes. New rendering inputs invalidate the qualification; a red baseline
cannot waive it. See **design/V2_SURFACE_REQUIREMENTS_2026-10-11.md**.

Run **OrisonV2SurfaceInventory.tscn** windowed through the serial runner with
**SHOT_DIR** set to the review directory. It checks the whole loaded world and
takes the close-up/room images in one process. Evaluate an inventory alone
with **python tools/audit_v2_surfaces.py --inventory <file> --out <report>**.
The independent saved-packet gate is **python tools/v2_surface_evidence.py**.
For a combined physical renewal and city-geometry diagnostic in one composed
world, set **ORISON_SURFACE_PHYSICAL_ONLY=1** and **ORISON_SURFACE_CITY_REVIEW=1**;
leave city-only/fire-only off. The schema-2 contract records the additional city
diagnostic's checks/failures separately. Physical coverage remains exhaustive;
this does not run or accept the skipped interaction/save programmes. Use the
existing city-only mode for iteration when no physical renewal is needed.
Before either city mode, run **python tools/city_elevation_probe_fixture.py --check**
to reject stale native wall targets without composing the world. These targets
check source correspondence; they do not establish architectural or artistic approval.


Both lane runners accept **ExtraArgs**, and the long runner accepts an empty
scene for imports. In PowerShell invoke the script directly with **&** when
passing an argument array; a nested **pwsh -File** does not preserve the array
as one parameter. For example:

```powershell
& tools/lane.ps1 run -Runner long -ExtraArgs @('--import') -LogPath tmp/import.log
& tools/lane.ps1 run -ExtraArgs @('--headless','--editor','--quit') -LogPath tmp/import-refresh.log
```

```
python tools/gate_board.py --out C:/ov/boards/main          # a board for main
python tools/gate_board.py --out <dir> --baseline C:/ov/boards/main/board.json
python tools/gate_board.py --compare-only old/board.json new/board.json
python tools/gate_board.py --only ledger --only reader --no-tests
```

Repeat **--only** for each requested id; **--only test** selects the tools-test
family. An unknown selection, including a comma-separated list, exits3 before
running gates or writing a board. Inspect actual rows, not just the process exit.

Gates: ledger, spatial, systemic, period, reader, carriers, rulings and every
`tools/tests/test_*.py`. Each row keeps the gate's real exit code, a
severity (PASS, INCOMPLETE, FAIL, ERROR) and the named defects behind its
counts. With `--baseline` the exit is 1 on any regression: severity rose, a
defect count rose, a named defect appeared, a ledger requirement fell or
vanished, or a test file ran fewer tests. main's known reds (ledger
INCOMPLETE, the two clock "Hold E" prompts) are not regressions while they
stay the same.

The reader gate compares by name whether or not a tree has the frozen
baseline `tools/data_consumption_baseline.json`. It holds 1,308 known findings
(2026-09-19: 1,302 at 6b5dc29, plus seven trivia-deck fields made visible when
the file became strict JSON, minus its MALFORMED entry). It is debt, not
permission.

## Run receipts

Both Godot runners write `<LogPath>.receipt.json` after any launched run:
completed, exit code, timed out, elapsed, commit, tree, dirty paths, the
scene's root test script and its SHA-256, the runtime-inputs digest (the
ledger's own algorithm), log hashes, PASS and FAIL lines, and a stale-cache
flag. Refusals (73) write none, because nothing ran.

```
python tools/run_receipt.py verify <log>.receipt.json   # BINDS / STALE / MALFORMED
python tools/run_receipt.py digest                      # the runtime-inputs digest
```

`evidence_kind` is `suite_run`. A test that writes its own schema-2
`runtime_contract` receipt may copy the `execution` and `source` blocks
verbatim; the wrapper never grants runtime proof.

## Candidate verifier

```
python tools/verify_candidate.py <sha|branch> [--base origin/main]
    [--suite res://tests/X.tscn ...] [--long-suite res://tests/Y.tscn ...]
    [--windowed-suite res://tests/Z.tscn ...]
    [--windowed-long-suite res://tests/W.tscn ...]
    [--report reports/<task>.json] [--no-godot] [--keep]
    [--in-place --baseline-board <clean-merge-base-board.json>]
    [--accept-regression "blockers.FIRST_SLICE_TECHNICAL"]
```

Suites whose contract involves the pointer, mouse capture, the pause menu
or screenshots must be passed as `--windowed-suite`: headless Godot cannot
capture a mouse, so `Input.mouse_mode` stays VISIBLE however the suite sets
it and those checks fail for the harness's reason, not the code's.
For a suite that also legitimately exceeds 180 seconds, such as the
connected world's two complete room-switch passes, use
`--windowed-long-suite`. It retains the same lane and receipt contract and
uses the long runner's 1,500-second ceiling.

Checks, in order: fresh checkout clean under the machine's autocrlf; this
tree's gate board in candidate and merge-base, compared; changed gate files
flagged for review; changed design documents linted; the protected paths and
selector V2; optional Godot imports and suites through this tree's runners
with receipt verification; optional report sidecar compared claim by claim.
Output goes to `C:/ov/reports/<sha12>/verification.{md,json}`. The last line
is `MERGE-CANDIDATE <sha>` or `BLOCKED <reasons>`. `--accept-regression`
records an owner-ruled recount, such as a gate hardening, instead of
blocking on it.

For development restricted to the canonical checkout, capture a full board
before editing, then commit and run with `--in-place --baseline-board <path>`.
The candidate must be the clean current HEAD; the baseline must name the
merge-base commit and tree, have no dirty paths, use the current board version,
and include every static gate and tools test present at that commit. This mode
never creates, switches or removes a checkout, and reports that fresh-checkout
autocrlf behavior was not verified. Give `--out` an ignored directory under the
canonical checkout, for example `tmp/v2-cutover/verification`.

The owner authorized the V1-to-V2 default on 2026-09-21. The verifier permits
only that exact selector literal change while retaining the historical
17-path receipt. It reports 16 unchanged paths plus one authorized change at
cutover, and rejects any other selector or protected-path edit.

V1 and its rollback were removed on 2026-11-11 by the owner's ruling
v1r_rollback_20261109. The verifier permits that one further selector edit
(the V1 entry leaves `PATHS`) and accepts the absence of the ten protected
paths that were V1's upper-floor geometry (`floor_02` to `floor_06`, glTF and
buffer). A candidate that removes them reports six unchanged, one
authorized selector change and ten removed with V1; later candidates report
17/17, the ten counted as settled because neither side has them. Any other
change to a protected path still blocks. `ORISON_BUILDING_ROOT=v1` now warns
and runs V2; the selector is not persisted into saves.

The release performance matrix (`run_release_performance_matrix.ps1`) measured
the V1 building and left with it. V2 has no release performance matrix yet.

### Report sidecar (`orison.dispatch-report.v1`)

A developer may commit this beside the prose report, for example at
`reports/<task-id>.json`. Every key is optional; each one present is checked.

```json
{
  "schema": "orison.dispatch-report.v1",
  "task": "ORISON-V2-M12A",
  "head": "<40-char candidate sha>",
  "merge_base": "<40-char sha>",
  "selector": "v2",
  "protected": "17/17",
  "ledger_before": {"FIRST_SLICE_TECHNICAL": 7, "GOLDEN_SHIFT_V2": 8,
                    "FULL_BUILDING_STRUCTURAL": 84, "FULL_BUILDING_RUNTIME": 52,
                    "PRODUCTION_CUTOVER": 107, "V1_RETIREMENT": 109},
  "ledger_after": {"...": "same six scopes"},
  "requirements_changed": [],
  "gates": {"ledger": 2, "spatial": 0, "reader": 0, "test:test_orison_v2_completeness": 0},
  "suites": {"res://tests/OrisonV2BlockoutTest.tscn": 0},
  "last_line": "MERGE-CANDIDATE <sha>"
}
```

A sidecar cannot name the commit that contains it. When the sidecar is
changed in the candidate commit itself, the verifier also accepts that
commit's parent as `head` and in `last_line`.

## Design-doc lint

```
python tools/lint_design_doc.py design/FOO.md
python tools/lint_design_doc.py --staged
python tools/lint_design_doc.py --changed-since origin/main
python tools/lint_design_doc.py --print-hook     # opt-in pre-commit body
```

ERROR when the `Evidence class:` header and the filename disagree about
whether the ledger admits the document. WARN on a missing or unclassified
header, and on id-like backticks in an inert document. For evidence
documents it prints the ledger's `--evidence-impact`.

## Texture audit

```
python tools/audit_textures.py --out C:/ov/reports/x
python tools/audit_textures.py --repo C:/ov/tree --out C:/ov/reports/x --trace a.log --trace b.log
```

The audit is read-only and covers every texture the export presets ship. For
each one it reports:

- source size, and imported size (which needs the checkout's `.godot` cache)
- pixel size and channel mode
- import settings
- exact duplicates
- how it is referenced: by `res://` path or uid, by file stem only, by folder
  only, or not at all

Each `--trace` is a Godot log from a run with `extra_args: ["--verbose"]`.
Godot prints `Loading resource:` for every load, including paths built at
runtime, so a texture missing from every trace was never loaded on those
routes. That is the only evidence of deprecation that the texture plan
(`design/TEXTURE_LIBRARY_OPTIMIZATION_PLAN_2026-11-09.md`) accepts.

UI, book, arcade and audio folders are marked `not_traced`. A route trace never
calls them dead.

The audit writes `texture_audit.json` (schema `orison.texture-audit.v1`) and
`never_loaded.txt`.

## Lane broker

```
pwsh -File tools/lane.ps1 status
pwsh -File tools/lane.ps1 run -Scene res://tests/X.tscn -LogPath C:/ov/logs/x.log -WaitMinutes 20
pwsh -File tools/lane.ps1 batch -BatchFile runs.json -WaitMinutes 30
```

`status` names the holder, each Godot process with its command line, and
each waiter. `run` and `batch` wait for the mutex and an empty process
census, then call the ordinary runners in the owning thread, so the lane is
held across a batch and every run keeps its receipt. 73 if the lane stays
busy past the deadline.

Batch entries may add **environment**, an object of string values or null to
unset a variable for that run. Values are restored after each run, including a
failed run. Lane-state names (**ORISON_LANE_*** and **LOCALAPPDATA**) cannot be
overridden. Invalid objects are rejected before queueing. For a matched pair,
keep both entries in one batch lease, for example:

```json
[
  {"scene":"res://tests/V2CityTransportRoute.tscn","log":"C:/ov/logs/before.log","environment":{"ORISON_CITY_ROUTE_SCOPE":"stutter_probe","ORISON_CITY_STUTTER_PREPARE_RENDER":null}},
  {"scene":"res://tests/V2CityTransportRoute.tscn","log":"C:/ov/logs/after.log","environment":{"ORISON_CITY_ROUTE_SCOPE":"stutter_probe","ORISON_CITY_STUTTER_PREPARE_RENDER":"entry"}}
]
```

Add the actual runner, ceiling, windowed capture paths and engine arguments
needed by the test. This scopes configuration; it does not establish a completed
run or performance improvement. FIFO order and the existing batch mutex are
unchanged.

### History ceilings and reuse

```
python tools/lane_timeouts.py suggest [--scene Probe]
python tools/lane_reuse.py checkouts [--branch origin/main]
python tools/lane_reuse.py receipts --scene res://tests/X.tscn [--worktree C:/ov/vw]
```

A batch entry may set **"timeout": "auto"**. The broker asks
`lane_timeouts.py resolve` for a ceiling from that scene's passing runs on this
PC with the same runner and windowed flag in `run_history.jsonl`: p95 x 1.5,
at least 60 s (serial) or 180 s (long), at most the runner's own ceiling. Fewer
than three passing runs, or a missing or unreadable history, passes no ceiling, and
the runner default stands. Only `res://` scenes resolve. An absent or numeric
timeout behaves exactly as before. `suggest` prints the table and the 124-kill
minutes each ceiling would have saved.

`lane_reuse.py checkouts` lists this repository's worktrees with their warm import
cache, engine pin, real (not line-ending-only) changes, untracked files, lane
claims and recent lane use. It names candidates to `git switch` instead of paying a fresh worktree's
double import. A candidate still needs its owner's word: an idle checkout can be
held for a later stage. `receipts` finds completed, passing receipts with the same
scene, test digest and runtime-input digest; both digests must exist on each side.
A receipt does not record the scene file, the test's transitive dependencies,
extra arguments, environment or engine identity, so a match is something to read,
not a skipped run. Both are read-only.

## Lane ledger

```
python tools/lanes.py [--ledger] [--fetch] [--out C:/ov/lanes]
```

Every worktree and origin branch with ahead/behind main, merged, dirty count,
last commit and a disposition: merged-clean (removable), merged-dirty,
unmerged-active, unmerged-stale, missing. `--ledger` adds each worktree's own
blocker counts. It suggests; it never removes.

## Material registry

`art/data/material_registry.json` is the one authority for material ids: catalogue
values, texture source set, whether the game catalogue carries the id, the phase 0
trace status of its maps, and its import tier. `art/data/material_catalog.json`,
`game/data/material_catalog.json` and `art/textures/catalog_mapping.json` are
generated from it. Fixtures pin those three by hash, so the generated bytes must
not change by accident.

```
python art/tools/material_registry.py --check   # generated tables match the registry
python art/tools/material_registry.py --write   # after editing the registry
```

Do not edit the three tables by hand; `--check` and `tools/tests/test_material_registry.py`
fail when they drift. `legacy_order` keeps the mapping's old key order until the
texture registry pass renews the pinned fixtures.

## Rulings

`design/RULINGS.json` is an append-only index of standing rulings with their
sources. Cite `RUL-nnn` in briefs, critiques and reviews instead of restating
the rule.

```
python tools/check_rulings.py
python tools/check_rulings.py --show RUL-006
```

## Publishing a completed surface review

**python tools/publish_v2_surface_packet.py --packet <capture-dir> --archive <review-dir>**
publishes a packet that already passes **v2_surface_evidence.py**, including its
test-written contract, wrapper, raw compressed logs and reviewed image hashes.
It preserves the preceding packet, validates its inventory/log/image bindings,
and stages atomic file replacements with the contract installed last. Both the
source and published packet must qualify. Windows sharing failures receive a
bounded retry; failed staging leaves the prior target file intact.

A publication failure alone does not justify another Godot run. Reuse the
completed capture while its bound rendering inputs remain unchanged. This tool
does not author, promote or repin runtime evidence.

**Evidence runs start from an empty user folder.** When
**tools/run_godot_long_suite.ps1** runs **OrisonV2SurfaceInventory.tscn** or
**orison_v2_first_slice_contract_test.tscn**, it points APPDATA,
XDG_DATA_HOME and XDG_CONFIG_HOME at a fresh temporary folder, pins
ORISON_WORLD_LOOK=stock, prints an **[EVIDENCE]** line and removes the folder
afterwards. On 2026-12-01 the shared %APPDATA%\PleaseRemainOnTheLine turned a
surface frame's toaster nickel, and an empty folder without the pin draws the
soft cel look, because cel_shading defaults to on. The empty folder adds about
40 s of shader compilation to a run.

## Physical service input binding

**python tools/v2_physical_inputs.py [--json]** records authored mesh triangle
positions, winding, morph positions, node frames, material slot names and mesh
import parameters. Identical expanded triangles survive vertex repacking for
new UVs or normals. Texture pixels are qualified separately by the surface
packet. Animated, compressed and unsupported geometry is conservatively hashed
in full, including local buffers. The output is input provenance, not proof of
play or appearance acceptance.

First-slice receipts containing **physical_service_round** must bind this
digest as well as their root test and production code/data. The test measures
all three before and after execution; the ledger independently rechecks them.
A geometry edit invalidates the old physical pass, including same-size edits
with restored timestamps. Reuse a gameplay run after an optical-only change
only while its physical and production input bindings remain current.

## Roughness import cap

`art/tools/cap_roughness_imports.py` imports every square VRAM roughness map at half
its albedo's longer side, rounded down to a multiple of four (ruling
`tex_orm_resolution_20261109`). It owns only `process/size_limit` on those
sidecars; `fix_runtime_texture_imports.py` owns the other keys. Dream plates and
the two fixture-pinned sidecars are left alone. Run `--check` before committing
new roughness maps, then re-import twice.

## V2 performance matrix

`game/tests/V2PerformanceMatrix.tscn` measures the composed V2 world with the real
player and renderer, vsync off: startup time, then frame time, draw calls and
memory at eleven named stations, four headings each. It needs a real window, so
run it `-Windowed` (hidden desktop) through the lane with the long runner and a
`-ShotDir`; it writes `performance_matrix.json` there and judges nothing.

`python tools/v2_performance_matrix.py --admit <shot dir>/performance_matrix.json
--run-receipt <log>.receipt.json` checks the samples, binds them to the lane run's
commit and judges them against the budgets in that tool. It writes the receipt at
`art/renders/orison_v2/performance_matrix/performance_matrix.json`. A run on a
dirty checkout, a failed run, a headless run or a missing station is recorded as
a defect, not admitted clean. The gate board's `v2_performance_matrix` gate runs
`--check`: exit 0 within budget, 1 over budget or invalid, 2 when no receipt is
committed.

The receipt is a measurement of one commit on one machine at one resolution. It
is not bound to source hashes, so it does not expire when a file changes; read
its commit and date before leaning on it, and measure again after work that
could move the frame. The only blocking budget is the frame median at each
station's worst heading: 33.3 ms, by the owner's ruling `v2_frame_target_20261113`
(30 frames a second at 1440p for now, 60 later). The later target, 16.6 ms, is
reported as a note. Startup and memory are recorded with no budget until the
owner rules one.

## Local image generation

`art/tools/imagegen.py` runs SDXL base 1.0 on this machine's RTX 4080. Every agent
may use it; nothing is uploaded and there is no per-image cost.

- **Run it with any Python.** It re-launches itself in the environment at
  `C:/devkit/imagegen` (venv and model cache, outside the repository).
- **One image or a batch.** `--prompt "..." --out <dir> --seeds 4`, or `--batch
  jobs.json --out <dir>`. Finished images are skipped, so a stopped batch resumes.
- **Provenance.** Each PNG gets a JSON sidecar with its prompt, seed and model.
- **It is a lane task.** Each slice of 24 images takes the Godot lane through
  `tools/lane.ps1` (a batch entry with `"gpu"`), so it queues with Godot runs and
  never shares video memory with one. `lane.ps1 status` shows it as `lane/gpu`.
  The queue is first come, first served, so a batch goes to the back after every slice. Logs land in `<out>/logs`.
- **Results are drafts.** Look at each one. SDXL invents lettering; RUL-008 still
  forbids it. Reference photographs stay out (RUL-007).
- **Rebuilding the environment.** `uv venv --python 3.12 C:/devkit/imagegen/venv`,
  install `torch` from the PyTorch cu124 index, then `diffusers transformers
  accelerate safetensors sentencepiece pillow huggingface_hub`. Download the model
  with `HF_HOME=C:/devkit/imagegen/hf`, fp16 files only.

## The lane queue

`tools/lane.ps1` is first come, first served. A waiting broker writes a record under
`%LOCALAPPDATA%/Orison/waiters`, and only the oldest live record asks for the mutex.
A record whose process is gone, or started after the record was stamped, does not
count. A runner started directly exits 73 while anyone is queued. The mutex and the
Godot census still decide ownership; the queue only decides whose turn it is. A
broker running an older copy of the script ignores the queue until its checkout
has this change. `tools/tests/test_lane_queue.py` races real brokers on a private
mutex.

### GPU task deadline

For a `gpu` batch entry, the broker uses Python to start the command suspended,
assign it to an owned Windows job, and resume it. The declared deadline covers
the command and its descendants. Stdout and stderr go directly to the task log
in write order. On a timeout, the helper terminates the job, verifies rundown
within a short bounded cleanup period, and the broker returns 124. Output
already written remains in the log. Windows launch or cleanup failures are
reported as supervisor errors. Godot batch entries use their usual runners.

The original November 3 reproduction and the November 16 bounded-drain
mitigation are retained. [Whole-job deadline, private FIFO and NVENC receipts](C:/ov/reports/lane_pipe_drain_20261103/install_deadline_01).

### Candidate gate resource controls

`verify_candidate.py --gate-jobs N --gate-timeout SECONDS` forwards the existing
gate-board controls to each newly generated board; defaults remain6jobs/600s.
Both values must be positive. The verification JSON records **gate_execution**
and the Markdown report displays it. A validated supplied baseline is reused
unchanged. These settings change scheduling/ceilings only: no gate is omitted,
no assertion is relaxed, and every timeout still blocks. After an observed
resource-contention timeout, use a bounded lower-concurrency retry and preserve
the failed result. This does not change Godot lane admission or suite limits.
