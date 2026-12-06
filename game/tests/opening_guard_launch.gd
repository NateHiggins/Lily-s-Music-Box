extends "res://tests/title_continue_actual_launch_test.gd"
## Opening guard (order w3c84dda485d3, slice D): the real title's Begin to
## ordinary bedroom control, watched for regressions while other sessions polish
## the opening (transitions, title and text, look, load path).
##
## The reviewed launch test is not edited (its host-clock anchors are bound to
## its exact text by tools/audit_systemic_situation_authority.py). Like the
## golden opening stage, this subclass launches its fresh-title Begin path with
## an observer that extends the original LaunchObserver. It takes the original's
## bounded wait for bedroom control (measure_bedroom_control, which also sends
## real look and move input), never its fixed-timer branch.
##
## Every claim is read from live state, polled once per frame, with bounded
## waits. Frame numbers only order beats that land together; no check counts
## frames or seconds. The receipt is a schema-2 runtime_contract:
## SHOT_DIR/opening_guard.runtime.json.

const CONTRACT_NAME := "opening_guard.runtime.json"
const SCENE_PATH := "res://tests/OpeningGuard.tscn"
const TEST_PATH := "res://tests/opening_guard_launch.gd"
const PARENT_PATH := "res://tests/title_continue_actual_launch_test.gd"
## Beats from Begin to control, in the order the player meets them. Beats that
## land on the same frame keep this order.
const BEATS: Array[String] = ["title_retired", "loading_veil_up", "world_built",
	"dream_shot", "loading_veil_lifted", "dream_veil_lifted", "death_skyline",
	"skyline_returned", "awakening", "wake_line", "bedroom_exploration", "bedroom_control"]
const VOICE_BUSES: Array[String] = ["Voice", "Dialogue", "Telephone"]
const SOURCE_SNAPSHOT_CODE := """import json,sys
from pathlib import Path
root=Path(sys.argv[1]);sys.path.insert(0,str(root/'tools'))
from v2_surface_evidence import file_hash,test_dependency_paths
from run_receipt import runtime_inputs_sha256
paths=test_dependency_paths(root,[root/p for p in sys.argv[2:]])
print(json.dumps({'runtime_inputs_sha256':runtime_inputs_sha256(root),
                  'test_dependencies':{p.relative_to(root).as_posix():file_hash(p) for p in sorted(paths)}}))
"""

const Waking := preload("res://scripts/game/prologue_waking.gd")

var _capture := ScriptErrorCapture.new()


## Everything the engine reports as a SCRIPT ERROR (what stderr prints under
## that prefix) from this test's start to its receipt.
class ScriptErrorCapture extends Logger:
	var script_errors: Array[String] = []
	var other_errors: Array[String] = []
	var error_guard := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		var text := "%s:%d %s %s %s" % [file, line, function, code, rationale]
		error_guard.lock()
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			script_errors.append(text)
		elif other_errors.size() < 64:
			other_errors.append(text)
		error_guard.unlock()


class GuardObserver extends LaunchObserver:
	var beats: Dictionary = {}        # beat -> {"frame", "usec"}
	var voiced: Array[Dictionary] = []
	var house_hold: Dictionary = {}
	var source_before: Dictionary = {}
	var source_after: Dictionary = {}
	var guard_checks: Dictionary = {}
	var contract_written := false
	var _players: Array[Node] = []
	var _playing: Dictionary = {}     # player instance id -> index into voiced
	var _shell: CampaignShell
	var _world: OrisonV2RuntimeRoot
	var _run_checks: Dictionary = {}
	var _measured := false
	var capture: ScriptErrorCapture

	func _ready() -> void:
		process_priority = -100
		get_tree().node_added.connect(_watch_node)
		for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
			for node: Node in get_tree().root.find_children("*", kind, true, false):
				_watch_node(node)

	func _watch_node(node: Node) -> void:
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
			_players.append(node)

	func _beat(id: String) -> void:
		if not beats.has(id):
			beats[id] = {"frame": Engine.get_process_frames(), "usec": Time.get_ticks_usec()}
			print("[OPENING GUARD] beat %s" % id)

	func _process(delta: float) -> void:
		if action_usec > 0 and not contract_written:
			_track()
		super(delta)

	func _track() -> void:
		var tree := get_tree()
		if tree.root.find_child("PrimaryCampaignAction", true, false) == null:
			_beat("title_retired")
		var shell := tree.current_scene as CampaignShell
		if shell == null:
			return
		_shell = shell
		var veil := shell.get_node_or_null("OpeningLoadingVeil")
		if veil != null and not veil.is_queued_for_deletion():
			_beat("loading_veil_up")
		elif beats.has("loading_veil_up"):
			_beat("loading_veil_lifted")
		var world := shell.active_world as OrisonV2RuntimeRoot
		if world == null or world.startup_ms <= 0.0 or world.startup_failed:
			return
		if _world != world:
			_world = world
			house_hold = _hold_house_haunts(world)
		_beat("world_built")
		var opening: Node = world.prologue_director
		if not is_instance_valid(opening):
			return
		var phase: String = opening.state.phase
		var waking: Node = opening.waking
		if is_instance_valid(waking) and waking.active:
			var camera: Camera3D = waking.camera
			if phase == "dream" and is_instance_valid(camera) and camera.is_current():
				_beat("dream_shot")
			var shade: Variant = waking.get("_veil")
			if beats.has("dream_shot") and shade is ColorRect and is_instance_valid(shade) \
					and (shade as ColorRect).color.a <= 0.02 and float(waking.age) < Waking.SKY_AT:
				_beat("dream_veil_lifted")
			var sky: Variant = waking.get("_sky")
			if sky is Node and is_instance_valid(sky) and bool((sky as Node).get("active")):
				_beat("death_skyline")
			elif beats.has("death_skyline"):
				_beat("skyline_returned")
		if phase == "awakening":
			_beat("awakening")
		if str(opening.message_id) == "wake_passed":
			_beat("wake_line")
		if phase == "bedroom_exploration":
			_beat("bedroom_exploration")
			if owns_bedroom_control(shell, world):
				_beat("bedroom_control")
		_track_voices()

	## A voiced line is any player on a voice bus while it plays. Its caption is
	## any visible, non-empty subtitle or caption label seen while it plays.
	func _track_voices() -> void:
		var live: Array[Node] = []
		for node: Node in _players:
			if not is_instance_valid(node):
				continue
			live.append(node)
			var key := node.get_instance_id()
			var playing := bool(node.get("playing")) and str(node.get("bus")) in VOICE_BUSES
			if playing and not _playing.has(key):
				var stream: Resource = node.get("stream")
				_playing[key] = voiced.size()
				voiced.append({"node": str(node.get_path()), "bus": str(node.get("bus")),
					"stream": stream.resource_path if stream != null else "",
					"frame": Engine.get_process_frames(), "caption": ""})
			elif not playing:
				_playing.erase(key)
			if _playing.has(key) and str(voiced[_playing[key]].caption).is_empty():
				voiced[_playing[key]].caption = _visible_caption()
		_players = live

	func _visible_caption() -> String:
		for owner: Node in _caption_owners():
			for label: Node in owner.find_children("*", "Label", true, false):
				if (label as Label).is_visible_in_tree() and not (label as Label).text.strip_edges().is_empty():
					return (label as Label).text.strip_edges()
			for label: Node in owner.find_children("*", "RichTextLabel", true, false):
				if (label as RichTextLabel).is_visible_in_tree() and not (label as RichTextLabel).get_parsed_text().strip_edges().is_empty():
					return (label as RichTextLabel).get_parsed_text().strip_edges()
		return ""

	func _caption_owners() -> Array[Node]:
		var owners: Array[Node] = []
		for node: Node in get_tree().get_nodes_in_group("caption_stack_peers"):
			owners.append(node)
		for node: Node in get_tree().root.find_children("*", "", true, false):
			if node in owners:
				continue
			if node is AudioCaptionLayer or node is VantrySubtitle or node is LookLineSubtitle:
				owners.append(node)
		return owners

	func _verify(shell: CampaignShell) -> void:
		shell.tree_exiting.connect(_write_contract, CONNECT_ONE_SHOT)
		await super(shell)

	## The original's bounded wait for control and its real look and move input,
	## then the guard's own claims, added to the same checks the original prints.
	func measure_bedroom_control(shell: CampaignShell, world: OrisonV2RuntimeRoot, checks: Dictionary) -> void:
		await super(shell, world, checks)
		_measured = true
		_run_checks = checks
		_track()
		var order_ok := true
		var last := -1
		var missing: Array[String] = []
		for id: String in BEATS:
			if not beats.has(id):
				missing.append(id)
				order_ok = false
				continue
			if int(beats[id].frame) < last:
				order_ok = false
			last = int(beats[id].frame)
		guard_checks["opening_beats_all_reached"] = missing.is_empty()
		guard_checks["opening_beats_in_order"] = order_ok
		guard_checks["loading_veil_lifts"] = beats.has("loading_veil_lifted") \
			and shell.get_node_or_null("OpeningLoadingVeil") == null and not shell.owns_opening_veil(world)
		guard_checks["dream_veil_lifts"] = beats.has("dream_veil_lifted") \
			and not is_instance_valid(world.prologue_director.waking)
		var uncaptioned := voiced.filter(func(line: Dictionary) -> bool: return str(line.caption).is_empty())
		guard_checks["every_voiced_line_captioned"] = uncaptioned.is_empty()
		capture.error_guard.lock()
		var script_count := capture.script_errors.size()
		var script_list := capture.script_errors.duplicate()
		capture.error_guard.unlock()
		guard_checks["no_script_error_through_control"] = script_count == 0
		guard_checks["player_gains_bedroom_control"] = bool(checks.get("real_bedroom_releases_all_control_owners", false)) \
			and bool(checks.get("normal_mouse_look_reaches_player", false)) \
			and bool(checks.get("ordinary_movement_reaches_player_without_recovery", false))
		guard_checks["house_held_quiet"] = bool(house_hold.get("held", false))
		print("[OPENING GUARD] beats %s" % JSON.stringify(beats))
		print("[OPENING GUARD] voiced lines %d, uncaptioned %d" % [voiced.size(), uncaptioned.size()])
		if script_count > 0:
			print("[OPENING GUARD] script errors %s" % JSON.stringify(script_list))
		checks.merge(guard_checks, true)

	## Hold the house quiet as PR 824 does for the fabrication validation: the
	## sanity director's intrusions do not reach the house's tells while the
	## opening is watched, and any tell already live is restored first.
	func _hold_house_haunts(world: OrisonV2RuntimeRoot) -> Dictionary:
		var held := {"held": false, "connections": [], "live_tells": []}
		var witnesses: Node = world.get("domestic_witnesses")
		if witnesses == null or not witnesses.has_method("_on_intruded"):
			held.held = witnesses == null
			return held
		for connection: Dictionary in witnesses.get_incoming_connections():
			if (connection.callable as Callable).get_method() == "_on_intruded":
				(connection.signal as Signal).disconnect(connection.callable)
				held.connections.append(connection)
		for tell: Variant in witnesses.tells.values():
			if is_instance_valid(tell) and bool(tell.get("busy")):
				held.live_tells.append(str(tell.name))
		witnesses.restore_all()
		held.held = true
		return held

	func _release_house_haunts() -> void:
		for connection: Dictionary in house_hold.get("connections", []):
			if not (connection.signal as Signal).is_connected(connection.callable):
				(connection.signal as Signal).connect(connection.callable)

	func snapshot_source() -> Dictionary:
		var root: String = ProjectSettings.globalize_path("res://..").simplify_path()
		var seeds: Array[String] = []
		for path: String in [TEST_PATH, SCENE_PATH, PARENT_PATH]:
			seeds.append("game/" + path.trim_prefix("res://"))
		var output: Array = []
		if OS.execute("python", ["-B", "-c", SOURCE_SNAPSHOT_CODE, root] + seeds, output) != 0 or output.is_empty():
			return {}
		var data: Variant = JSON.parse_string(str(output[0]))
		return data if data is Dictionary and str(data.get("runtime_inputs_sha256", "")).length() == 64 else {}

	func _write_contract() -> void:
		if contract_written:
			return
		contract_written = true
		_release_house_haunts()
		source_after = snapshot_source()
		var checks: Dictionary = _run_checks.duplicate() if _measured else {"bedroom_control_measured": false}
		checks["sources_fixed_through_run"] = not source_before.is_empty() and source_before == source_after
		var failures := checks.values().filter(func(value: Variant) -> bool: return value != true).size()
		var passed := _measured and failures == 0
		var dependencies: Dictionary = source_before.get("test_dependencies", {})
		var test := "game/" + TEST_PATH.trim_prefix("res://")
		var scene := "game/" + SCENE_PATH.trim_prefix("res://")
		capture.error_guard.lock()
		var errors := {"script": capture.script_errors.duplicate(), "other": capture.other_errors.duplicate()}
		capture.error_guard.unlock()
		var record: Dictionary = {
			"schema_version": 2, "evidence_kind": "runtime_contract", "selector": "v2", "production_runtime": true,
			"scope": "Actual title Begin on a fresh campaign through the loading veil, the dream shot, the death skyline, the wake line and ordinary bedroom control with real look and move input. House haunts held quiet. Captions are required for every player heard on a voice bus.",
			"execution": {"completed": true, "exit_code": 0 if passed else 1, "timed_out": false},
			"source": {"test_path": test, "test_sha256": dependencies.get(test, ""), "scene_path": SCENE_PATH,
				"scene_sha256": dependencies.get(scene, ""), "script_node_path": "/root/OpeningGuard",
				"test_dependencies": dependencies, "runtime_inputs_sha256": source_before.get("runtime_inputs_sha256", "")},
			"programme": {"completed": passed, "checks": checks, "beat_order": BEATS, "beats": beats,
				"voiced_lines": voiced, "errors": errors,
				"house_hold": {"held": house_hold.get("held", false), "connections": (house_hold.get("connections", []) as Array).size(),
					"live_tells_at_entry": house_hold.get("live_tells", [])},
				"settings": {"reduce_flashing": GameBoot.settings.get("reduce_flashing", false),
					"reduce_camera_roll": GameBoot.settings.get("reduce_camera_roll", false),
					"sound_captions": GameBoot.settings.get("gameplay_sound_captions", null)},
				"source_after": source_after, "startup_ms": _world.startup_ms if is_instance_valid(_world) else -1.0},
			"contracts": {"opening_guard": {"attempted": action_usec > 0, "executed": _measured, "passed": passed}}}
		var path := OS.get_environment("SHOT_DIR").path_join(CONTRACT_NAME)
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			push_error("Opening guard contract could not be opened")
			return
		file.store_string(JSON.stringify(record, "\t", true, true))
		file.close()
		print("[OPENING GUARD] contract %s passed=%s failures=%d" % [path, passed, failures])


func _ready() -> void:
	OS.add_logger(_capture)
	if OS.get_environment("SHOT_DIR").is_empty() or DisplayServer.get_name() == "headless":
		push_error("The opening guard needs a windowed run and SHOT_DIR")
		get_tree().quit(2)
		return
	OS.set_environment("TITLE_ACTUAL_ACTION", "begin")
	for variable: String in ["PROLOGUE_TITLE_FULL_SEQUENCE", "TITLE_ACTUAL_THROUGH_S01", "TITLE_ACTUAL_HARUKIYA",
			"TITLE_ACTUAL_TIMED_BEDROOM", "TITLE_ACTUAL_PACKED_WASHER", "TITLE_ACTUAL_NOOK_CONTINUE"]:
		OS.unset_environment(variable)
	super._ready()


## The original _launch, reduced to the fresh-title Begin path, with the guard
## observer in place of LaunchObserver. The observer takes the original's
## bedroom-control route (timed_bedroom) without its isolated-profile timing.
func _launch(action: String, _clock: CampaignClock, timed_bedroom: bool, packed_washer := false) -> void:
	if action != "begin" or timed_bedroom or packed_washer or _harukiya != null or not _nook_export.is_empty():
		push_error("The opening guard runs only the fresh-title Begin path")
		get_tree().quit(2)
		return
	var observer := GuardObserver.new()
	observer.capture = _capture
	observer.action = action
	observer.timed_bedroom = true
	observer.nook_export = _nook_export
	observer.packed_washer = false
	observer.expected = {}
	observer.expected_absolute = 13 * 60 + 27
	observer.expected_bytes = PackedByteArray()
	observer.source_before = observer.snapshot_source()
	if observer.source_before.is_empty():
		observer.free()
		push_error("The opening guard could not bind its sources")
		get_tree().quit(2)
		return
	get_tree().root.add_child.call_deferred(observer)
	var title := load("res://scenes/ui/title_screen.tscn").instantiate() as OrisonTitleScreen
	add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame
	if title._primary_button.text != "BEGIN THE NIGHT":
		get_tree().quit(1)
		return
	observer.mark("title_action")
	observer.action_usec = observer.timing.title_action
	title._primary_button.pressed.emit()
