extends Node
## Films the demo opening as a first-time player meets it: the real title scene with no save, a real click on
## BEGIN THE NIGHT, the loading veil, the waking shot, and on until the player has bedroom control (plus a short
## tail of free play). Presentation review only: it asserts nothing about the story and changes nothing.
##
## Run it windowed with `--fixed-fps 24 --write-movie <abs>.avi`, and with APPDATA pointed at an empty folder so
## the title offers Begin and nothing touches a real save. It writes `opening_timeline.json` to SHOT_DIR: one row
## per frame (movie time, scene, veil, phase, waking age, who owns the view, the master bus peak) plus an event list,
## so rough spots can be named by timestamp.

const TITLE := "res://scenes/ui/title_screen.tscn"
const TITLE_DWELL := 3.0
const TAIL_SECONDS := 10.0
const FILM_FPS := 24.0
const WALL_CEILING_MS := 1_200_000


class Observer extends Node:
	var directory := ""
	var frame := 0
	var rows: Array = []
	var events: Array = []
	var clicked_at := -1
	var control_at := -1
	var started_ms := 0
	var _last := {}

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		started_ms = Time.get_ticks_msec()

	func t() -> float:
		return frame / FILM_FPS

	func event(name: String, detail := "") -> void:
		events.append({"t": snappedf(t(), 0.001), "frame": frame, "event": name, "detail": detail})
		print("[OPENING FILM] %7.3f s  %s %s" % [t(), name, detail])

	func _process(_delta: float) -> void:
		frame += 1
		var scene := get_tree().current_scene
		var row := {"t": snappedf(t(), 0.001), "scene": scene.name if scene != null else ""}
		row.peak_db = snappedf(maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)), 0.1)
		if scene is OrisonTitleScreen and clicked_at < 0 and t() >= TITLE_DWELL:
			_click(scene as OrisonTitleScreen)
		if scene is CampaignShell:
			var shell := scene as CampaignShell
			row.veil = shell._opening_veil != null and is_instance_valid(shell._opening_veil)
			row.slip = row.veil and shell._opening_veil.get_node_or_null("LoadingSlip") != null
			var world := shell.active_world as OrisonV2RuntimeRoot
			if world != null and is_instance_valid(world):
				row.world_ms = world.startup_ms
				var director: Node = world.prologue_director
				if director != null:
					row.phase = str(director.state.get("phase", ""))
					var waking: Node = director.waking
					row.waking = snappedf(float(waking.age), 0.01) if is_instance_valid(waking) else -1.0
					row.sky = is_instance_valid(director.temporal_sky) and bool(director.temporal_sky.active)
					row.text = str(director.writing.current_text) if director.writing != null else ""
				var player := world.player
				if player != null:
					var owner: Object = player.text_input_owner
					row.view = "player" if player.camera.is_current() else str(get_viewport().get_camera_3d().name if get_viewport().get_camera_3d() != null else "none")
					row.owner = "" if owner == null else str(owner.get_class() if not (owner is Node) else (owner as Node).name)
					row.control = owner == null and player.camera.is_current() and not player.call_locked \
							and not player.mouse_released and row.get("phase", "") == "bedroom_exploration" and not row.veil
		rows.append(row)
		_note_changes(row)
		if row.get("control", false) and control_at < 0:
			control_at = frame
			event("bedroom_control")
		if control_at >= 0 and frame - control_at >= int(TAIL_SECONDS * FILM_FPS):
			_finish("control plus tail")
		elif Time.get_ticks_msec() - started_ms > WALL_CEILING_MS:
			_finish("wall ceiling")

	func _note_changes(row: Dictionary) -> void:
		for key: String in ["scene", "veil", "slip", "phase", "sky", "view", "owner", "text"]:
			if row.has(key) and _last.get(key) != row[key]:
				event(key, str(row[key]).substr(0, 120))
		if row.has("waking") and float(row.waking) >= 0.0 and float(_last.get("waking", -1.0)) < 0.0:
			event("waking_shot")
		if row.has("world_ms") and float(row.world_ms) > 0.0 and float(_last.get("world_ms", 0.0)) <= 0.0:
			event("world_started", "%d ms" % int(row.world_ms))
		_last = row

	func _click(title: OrisonTitleScreen) -> void:
		var button: Button = title._primary_button
		if button == null or not button.is_visible_in_tree() or button.text != "BEGIN THE NIGHT":
			event("no_begin", button.text if button != null else "")
			_finish("no begin offered")
			return
		var at := button.get_global_rect().get_center()
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		Input.parse_input_event(motion)
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = at
			click.global_position = at
			Input.parse_input_event(click)
		clicked_at = frame
		event("begin_clicked")

	func _finish(reason: String) -> void:
		set_process(false)
		event("finish", reason)
		var file := FileAccess.open(directory.path_join("opening_timeline.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"fps": FILM_FPS, "reason": reason, "events": events, "rows": rows}))
			file.close()
		print("[OPENING FILM] RESULT: %s (%d frames, %.1f s of film)" % ["PASS" if control_at >= 0 else "FAIL", frame, t()])
		get_tree().quit(0 if control_at >= 0 else 1)


func _ready() -> void:
	var observer := Observer.new()
	observer.name = "OpeningFilmObserver"
	observer.directory = OS.get_environment("SHOT_DIR")
	if observer.directory.is_empty() or FileAccess.file_exists(RealityState.save_path):
		push_error("The opening film needs SHOT_DIR and an empty APPDATA (found a save at %s)" % RealityState.save_path)
		observer.free()
		get_tree().quit(2)
		return
	get_tree().root.add_child.call_deferred(observer)
	get_tree().change_scene_to_file.call_deferred(TITLE)
