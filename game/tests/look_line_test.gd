extends Node
## Lily's look lines in the production V2 world (slice F of the 4B prologue work, order w900c267cb96c). The approved
## lines resolve to the objects they describe; none carries a year; resting the eyes on a described thing from where
## a player would stand shows exactly its approved line, with or without the carried set; looking straight back does
## not repeat it. Headless.

const DATA := "res://data/p4b_descriptions.json"
## Rows on fixtures the survey records by name: each must resolve in the composed world.
const REQUIRED := ["F04_4B_SHOWER_01", "F04_4B_SINK_01", "F04_4B_MIRROR_01", "4B_wc", "F04_B_BATH_SWITCH",
	"F04_B_BATH_LT_FLUSH_DOME", "F04_B_BATH_DOOR", "ManualSave_bedside_alarm", "F04_B_ALCOVE_SWITCH",
	"F04_B_STOVE_01", "F04_B_STOVE_01_BROILER", "F04_B_FRIDGE_01", "F04_4B_KITCHEN_SINK_01", "4B_prep_cabinet",
	"F04_B_TOASTER_01", "KitchenPrep_4B", "Cookbook", "F04_B_KITCHEN_SWITCH", "F04_B_LAMP_01", "F04_B_RADIATOR_01",
	"F04_B_CLOCK_01", "DomesticRadio_4B", "ManualSave_day_ledger", "NightManKeyBook", "F04_B_MAIN_SWITCH",
	"F04_B_HALL_DOOR", "F04_B_CLOSET_DOOR", "F04_B_PRIVATE_HALL_SWITCH"]
## Where a player stands to look at a thing: the layout's own stance for it.
const GAZES := [["F04_4B_SHOWER_01", "F04_4B_SHOWER_01_STANCE"], ["F04_B_STOVE_01", "F04_B_STOVE_01_STANCE"],
	["F04_B_RADIATOR_01", "F04_B_RADIATOR_STANCE"]]

var checks := 0
var failures: Array[String] = []
var world: OrisonV2RuntimeRoot


func check(ok: bool, label: String) -> void:
	checks += 1
	print(("  [PASS] " if ok else "  [FAIL] ") + label)
	if not ok:
		failures.append(label)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var lines: Dictionary = data.lines
	check(lines.size() == 91, "the four approved batches hold 91 look lines (%d)" % lines.size())
	var dated: Array[String] = []
	var year := RegEx.create_from_string("\\b1[89]\\d\\d\\b")
	for id: String in lines:
		if year.search(str(lines[id].look)) != null:
			dated.append(id)
	check(dated.is_empty(), "no look line names a year, so each holds from the prologue through the whole year %s" % str(dated))

	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var selector := preload("res://scripts/building/building_root_selector.gd")
	selector.reset_for_tests("v2")
	world = (load(selector.scene_path()) as PackedScene).instantiate() as OrisonV2RuntimeRoot
	add_child(world)
	while not world.startup_failed and world.startup_ms <= 0.0:
		await get_tree().process_frame
	check(not world.startup_failed and world.player != null, "the production V2 world starts with its player")
	if world.startup_failed or world.player == null:
		_finish()
		return
	var director: LookLineDirector = world.look_lines
	check(director != null, "the world carries the look-line director")
	if director == null:
		_finish()
		return
	for i in 10:
		await get_tree().process_frame
	print("LOOK LINES: %d of %d resolve; unresolved %s" % [director.objects.size(), lines.size(), str(director.unresolved)])
	var missing: Array[String] = []
	for id: String in REQUIRED:
		if not director.objects.has(id):
			missing.append(id)
	check(missing.is_empty(), "every row on a named 4B fixture resolves to its object %s" % str(missing))

	print("LOOK LINES: surfaces %d attached; kept out %s" % [director.surfaces.size(), str(director.surfaces_out)])
	# Reworded under Lily's ruling p4b_card_wording_f3_20261204: V2 builds no picture rail, so neither line names one.
	for id: String in ["F04_B_MAIN:millwork", "F04_B_ALCOVE:millwork"]:
		var look := str(director.surfaces.get(id, {}).get("look", ""))
		check(director.surfaces.has(id) and not look.to_lower().contains("picture rail"),
				"%s is released, attaches to the room's millwork and names no picture rail (%s)" % [id, look])
	var main_missing: Array[String] = []
	for part: String in ["walls", "floor", "ceiling"]:
		if not director.surfaces.has("F04_B_MAIN:" + part):
			main_missing.append(part)
	check(main_missing.is_empty(), "the main room's walls, floor and ceiling carry the material keys their lines name %s" % str(main_missing))
	check(director.surfaces.has("F04_B_BATH:wear"), "the bathroom's worn patches attach to the wear the blockout lays there")

	var player := world.player
	player.set_physics_process(false)
	player.call_locked = false
	for gaze: Array in GAZES:
		var id: String = gaze[0]
		var stance := world.adapter.root.get_node_or_null(str(gaze[1])) as Node3D
		if stance == null or not director.objects.has(id):
			check(false, "%s: its stance and its line are both present" % id)
			continue
		player.global_position = stance.global_position
		var row: Dictionary = director.objects[id]
		var point: Vector3 = (row.nodes[0] as Node3D).global_transform * (row.centres[0] as Vector3)
		player.camera.look_at(point)
		await _seconds(LookLineDirector.DWELL_SECONDS + 0.5)
		check(director.subtitle.text() == str(lines[id].look) and director.last_shown == id,
				"resting the eyes on %s shows her approved line (\"%s\")" % [id, director.subtitle.text()])
		# Look away, then straight back: the same line does not come again so soon.
		player.camera.look_at(point + Vector3.UP * 5.0)
		await _seconds(0.4)
		director.last_shown = ""
		player.camera.look_at(point)
		await _seconds(LookLineDirector.DWELL_SECONDS + 0.5)
		check(director.last_shown != id, "%s: looking straight back does not repeat the line" % id)
	# A surface: from the middle of the main room, looking straight up at a bare ceiling.
	var review := world.adapter.root.get_node_or_null("F04_B_MAIN_REVIEW") as Node3D
	if review != null and director.surfaces.has("F04_B_MAIN:ceiling"):
		player.global_position = review.global_position
		player.camera.look_at(player.camera.global_position + Vector3.UP * 4.0 + Vector3(0.01, 0.0, 0.0))
		await _seconds(LookLineDirector.SURFACE_DWELL_SECONDS + 0.6)
		check(director.last_shown == "F04_B_MAIN:ceiling", "looking up at the main room's ceiling shows its line (%s)" % director.last_shown)
	_finish()


func _seconds(duration: float) -> void:
	var end := Time.get_ticks_msec() + int(duration * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _finish() -> void:
	print("[LOOK LINES] RESULT: %s (%d checks, %d failures)" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	if world != null:
		world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
