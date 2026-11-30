extends RefCounted
## Shared contract writing for the golden playthrough stages.
##
## Every stage writes a schema-2 runtime_contract with the same honest scope
## note, the sha256 of the native save it started from and the one it left,
## and the campaign's dream seed, so tools/check_golden_lineage.py can prove
## the stages are one campaign handed on by the game's own save and Continue.

const SCOPE := "Scripted input through the real title, keyboard, hand and walking owners; not human pacing. " \
		+ "Visit clocks and allowance days are fixture-positioned, as in the route suites. " \
		+ "Engine.max_physics_steps_per_frame is raised from the project's 2 to 8 for this harness only, " \
		+ "because at the lane's ~15 fps the cap of 2 runs game time at about half speed against the routes' wall-clock walk limits."
const PHYSICS_STEPS := 8
const SOURCES: Array[String] = [
	"res://tests/golden/golden_common.gd", "res://tests/golden/golden_opening.gd",
	"res://tests/golden/golden_opening_launch.gd",
	"res://tests/golden/golden_resume.gd", "res://tests/golden/route_first_clue.gd",
	"res://tests/golden/route_second_clue.gd", "res://tests/golden/route_lead.gd",
	"res://tests/golden/route_stairs.gd", "res://tests/orison_v2_vertical_route_test.gd",
	"res://tests/title_continue_actual_launch_test.gd"]


## LF-normalized sha256 of each source text, so a fresh checkout agrees.
static func source_hashes(extra: Array = []) -> Dictionary:
	var hashes := {}
	for path: String in SOURCES + extra:
		hashes[path] = FileAccess.get_file_as_string(path).replace("\r\n", "\n").sha256_text()
	return hashes


## The campaign this save belongs to: fixed when Begin made it.
static func lineage(document: Variant) -> String:
	return str(document.get("dream_seed", "")) if document is Dictionary else ""


## Copy the live native save to `folder/name` and return its sha256 ("" on failure).
static func keep_save(folder: String, name: String) -> String:
	RealityState.flush_background_saves()
	var bytes := FileAccess.get_file_as_bytes(RealityState.save_path)
	var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
	if file == null or bytes.is_empty():
		return ""
	file.store_buffer(bytes)
	file.close()
	return FileAccess.get_sha256(folder.path_join(name))


static func write_contract(folder: String, label: String, body: Dictionary) -> bool:
	var contract := {"schema_version": 2, "evidence_kind": "runtime_contract", "selector": "v2",
			"production_runtime": true, "suite": "GoldenPlaythrough", "stage": label, "scope": SCOPE,
			"human_pacing": false, "physics_steps_per_frame": Engine.max_physics_steps_per_frame}
	contract.merge(body, true)
	var file := FileAccess.open(folder.path_join(label + ".runtime.json"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(contract, "\t"))
	file.close()
	return true


## Continue wakes her at the bed end of 4B; the stages start where the one-session
## run left her, at the hall end of the flat. These are the authored 4B points
## from the bed to there (the first seven of the last-night path).
const FROM_BED: Array[Vector3] = [Vector3(-11.95,9.6,7.25), Vector3(-9.8,9.6,7.25), Vector3(-9.8,9.6,5.5),
		Vector3(-10.05,9.6,4), Vector3(-10.05,9.6,2.25), Vector3(-10.8,9.6,2.25), Vector3(-10.8,9.6,0)]


## Run one stage driver to its end in the installed world. Returns its record.
## With `from_bed`, the driver first walks her from the bed end to the hall end.
static func run_driver(host: Node, world: Node, path: String, walk: String, from_bed := false) -> Dictionary:
	var driver: Node = (load(path) as Script).new()
	driver.externally_managed = true
	driver.world = world
	driver.player = world.player
	host.get_tree().root.add_child(driver)
	var walked := true
	if from_bed:
		walked = await driver._walk_all(FROM_BED)
		driver.checks["Continue's bed end of 4B is walked to the hall end"] = walked
		if not walked:
			driver.failures.append("the walk from the bed end of 4B")
	if walked:
		await driver.call(walk)
	var record := {"driver": path, "walk": walk, "from_bed": from_bed, "checks": driver.checks.duplicate(true),
			"failures": driver.failures.duplicate(), "waypoints": driver.trace.size()}
	driver.queue_free()
	return record
