extends Node
## Golden stages 2 on: the previous stage's native save is put where the game
## keeps it, the real title offers CONTINUE and is pressed, and the installed
## world runs this stage's leads in tree order by the same drivers the
## uninterrupted run used. Each lead's native save is kept; the last one is the
## next stage's input.
##
## GOLDEN_STAGE names the stage (see STAGES); GOLDEN_INPUT_SAVE is the save it
## starts from. SHOT_DIR receives <stage>.runtime.json and the saves.
const Common := preload("res://tests/golden/golden_common.gd")
## Each stage's leads: [driver, walk, the driver's own closing check].
const STAGES := {
	"golden_middle": [
		["res://tests/golden/stage_notebook.gd", "walk_notebook", "the native save keeps four filings and reconciles Jonah's fare with the allowance"],
		["res://tests/golden/stage_drama.gd", "walk_drama", "the native save retains five filings and the broadcast deduction"],
		["res://tests/golden/stage_button.gd", "walk_button", "the native save retains six filings and opens the duplicate lead"]],
	"golden_late": [
		["res://tests/golden/stage_duplicate.gd", "walk_duplicate", "the native save retains seven filings including the negative"],
		["res://tests/golden/stage_drain.gd", "walk_drain", "the native save retains eight filings and the glove deduction"],
		["res://tests/golden/stage_bench.gd", "walk_bench", "the native save retains nine filings and the deed deduction"],
		["res://tests/golden/stage_plate.gd", "walk_plate", "the native save retains ten filings and unlocks the last box"],
		["res://tests/golden/stage_box.gd", "walk_box", "the native save retains eleven filings and the finished case"]],
	"golden_finished": [
		["res://tests/golden/stage_last_night.gd", "walk_last_night", "the native save records the printed finished ending and all eleven clues"]],
	"golden_left": [
		["res://tests/golden/stage_left.gd", "walk_last_night", "the native save records the printed left ending and all eleven clues"]],
}
const SCOPES := {
	"golden_middle": "Continue from the opening's save; notebook, drama and button leads, each filed and strung, in one installed world.",
	"golden_late": "Continue from the middle's save; duplicate, drain, bench, plate and box leads through the closed case, in one installed world.",
	"golden_finished": "Continue from the late save; LAST, the roof, M6 at 23:40, the 23:57 choice kept as choice_checkpoint.json, the finished line sent, the neon finale and the finished epilogue.",
	"golden_left": "Continue from the finished stage's 23:57 choice checkpoint; the keyboard left untouched, the left epilogue at closure.",
}

var label := ""
var folder := ""
var failures: Array[String] = []
var checks := {}


func _check(ok: bool, text: String) -> bool:
	checks[text] = ok
	if not ok:
		failures.append(text)
		push_error("GOLDEN: " + text)
	return ok


func _ready() -> void:
	Engine.max_physics_steps_per_frame = Common.PHYSICS_STEPS
	_run.call_deferred()


func _until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().process_frame
	return bool(condition.call())


## The story rulings of 2026-11-30, checked where each stage ends.
func _story_checks(world: Node) -> void:
	var loop: Node = world.temporal_loop
	# copies_by_deduction_20261130: M1 on first entering 4B, M2-M5 after the 1st-4th deduction filed.
	var want := mini(5, 1 + (loop.ledger().deductions as Array).size())
	var printed := func() -> Array:
		var seen: Array = []
		for number: Variant in loop.ledger().arc.get("copies", []):
			if float(number) <= 5.0:
				seen.append(int(number))
		seen.sort()
		return seen
	var expected: Array = range(1, want + 1)
	_check(await _until(func() -> bool: return printed.call() == expected, 8.0),
			"received copies M1-M%d have printed for %d deductions (%s)" % [want, (loop.ledger().deductions as Array).size(), str(printed.call())])
	# ending_4b_mail_20261130: after the finale, box 4B holds the played ending's epilogue.
	if label in ["golden_finished", "golden_left"]:
		var bank: Node = null
		for node: Node in world.find_children("*", "", true, false):
			if node is MailBankProp:
				bank = node
		var ids: Array = []
		if bank != null:
			for item: Dictionary in bank.pending():
				ids.append(str(item.id))
		if label == "golden_finished":
			_check("epilogue_finished" in ids and not "epilogue_left" in ids,
					"box 4B holds the finished epilogue as a letter after the finale (%s)" % str(ids))
		else:
			# ending_left_4b_box_20261130: the left ending posts nothing.
			_check(bank != null and not ids.any(func(id: String) -> bool: return id.begins_with("epilogue_")),
					"box 4B holds no epilogue letter after the left ending (%s)" % str(ids))


func _run() -> void:
	label = OS.get_environment("GOLDEN_STAGE")
	folder = OS.get_environment("SHOT_DIR")
	var input := OS.get_environment("GOLDEN_INPUT_SAVE")
	if not STAGES.has(label) or folder.is_empty() or not FileAccess.file_exists(input):
		push_error("GOLDEN: GOLDEN_STAGE, SHOT_DIR and an existing GOLDEN_INPUT_SAVE are required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var input_sha := FileAccess.get_sha256(input)
	var input_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(input))
	# The previous stage's save, where the game keeps its own.
	var seeded := FileAccess.open(RealityState.SAVE_PATH, FileAccess.WRITE)
	if seeded == null:
		get_tree().quit(2)
		return
	seeded.store_buffer(FileAccess.get_file_as_bytes(input))
	seeded.close()
	RealityState.save_path = RealityState.SAVE_PATH
	RealityState.load_game()
	_check(RealityState.load_status().get("status", "") == "loaded" and FileAccess.get_sha256(RealityState.SAVE_PATH) == input_sha,
			"the game loads the previous stage's native save as its own")
	CampaignTime.set_frozen_for_tests(true)
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	var title := preload("res://scenes/ui/title_screen.tscn").instantiate() as OrisonTitleScreen
	get_tree().root.add_child(title)
	get_tree().current_scene = title
	await get_tree().process_frame
	var records := {}
	var world: Node = null
	if _check(title._primary_button.text == "CONTINUE", "the real title offers CONTINUE for that save"):
		title._primary_button.pressed.emit()
		var loaded := func() -> bool:
			var shell := get_tree().current_scene as CampaignShell
			return shell != null and shell.active_world is OrisonV2RuntimeRoot and shell.active_world.startup_ms > 0.0 \
					and shell.active_world._opening_placed and not shell.owns_opening_veil(shell.active_world) \
					and shell.active_world.player.is_on_floor()
		if _check(await _until(loaded, 255.0), "ordinary Continue reaches the installed world"):
			world = (get_tree().current_scene as CampaignShell).active_world
			_check(Common.lineage(RealityState.data) == Common.lineage(input_doc) and not Common.lineage(input_doc).is_empty(),
					"the continued campaign is the same one (dream seed)")
	var prior_sha := input_sha
	if world != null and failures.is_empty():
		var world_id := world.get_instance_id()
		var player_id: int = world.player.get_instance_id()
		for spec: Array in STAGES[label]:
			var lead := str(spec[1]).trim_prefix("walk_") if label != "golden_left" else "left"
			print("GOLDEN START ", label, " ", lead, " at ", world.adapter.root.to_local(world.player.global_position))
			var record: Dictionary = await Common.run_driver(self, world, str(spec[0]), str(spec[1]), records.is_empty() and label != "golden_left")
			record.input_sha256 = prior_sha
			record.output_sha256 = Common.keep_save(folder, lead + "_save.json")
			record.same_owners = is_instance_valid(world) and world.get_instance_id() == world_id \
					and world.player.get_instance_id() == player_id
			record.passed = record.failures.is_empty() and bool(record.checks.get(str(spec[2]), false)) and record.same_owners \
					and not str(record.output_sha256).is_empty()
			records[lead] = record
			print("GOLDEN ", label, " ", lead, ": ", "PASS" if record.passed else "FAIL ", record.failures)
			if not record.passed:
				failures.append(lead)
				break
			prior_sha = record.output_sha256
	if world != null and failures.is_empty():
		await _story_checks(world)
	var output_sha := Common.keep_save(folder, label + "_save.json") if failures.is_empty() else ""
	var choice_sha := FileAccess.get_sha256(folder.path_join("choice_checkpoint.json")) \
			if FileAccess.file_exists(folder.path_join("choice_checkpoint.json")) else ""
	var passed := failures.is_empty() and records.size() == (STAGES[label] as Array).size()
	var extra: Array = []
	for spec: Array in STAGES[label]:
		extra.append(str(spec[0]))
	Common.write_contract(folder, label, {
		"scope_stage": SCOPES[label], "source_hashes": Common.source_hashes(extra),
		"contracts": {label: {"attempted": true, "executed": not records.is_empty(), "passed": passed}},
		"input_save": input, "input_save_sha256": input_sha, "output_save": label + "_save.json",
		"output_save_sha256": output_sha, "choice_checkpoint_sha256": choice_sha,
		"lineage": Common.lineage(RealityState.data), "input_lineage": Common.lineage(input_doc),
		"checks": checks, "failures": failures, "leads": records})
	if is_instance_valid(world):
		world.shutdown_for_tests()
		world.free()
		await get_tree().physics_frame
	print("GOLDEN STAGE ", label, ": ", "PASS" if passed else "FAIL", " leads=", records.size(), " failures=", failures)
	get_tree().quit(0 if passed else 1)
