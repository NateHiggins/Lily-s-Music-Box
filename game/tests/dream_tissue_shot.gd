extends Node3D
## render review for the dream surface repair (order w65a5d3561684, PR 292) after Lily's
## ruling dream_tissue_look_20261115 ("lose the moss colony"). On the dream stage it lets the margin grow and the
## hero work, then puts a waking cell crawling on the floor with the stage's residue, and photographs the palps,
## a residue patch and the cell with its trail residue. Each view is shot twice under a raking directional light:
## with the tissue normal maps at their depth and with normal_depth 0 (the flat control), so the relief's
## direction can be judged against the light. SHOT_DIR receives the frames. Not a test.

const StageScript := preload("res://tests/dream_stage.gd")

class StubColony:
	var seed := 23
	var source_id := "tissue_shot"

var stage: Node3D
var moss: DreamMossColonyRenderer
var out := ""


func _ready() -> void:
	var notice := get_node_or_null("/root/SaveStatusNotice")
	if notice is CanvasLayer:
		(notice as CanvasLayer).visible = false
	out = OS.get_environment("SHOT_DIR")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Set a writable SHOT_DIR")
		get_tree().quit(2)
		return
	stage = StageScript.new()
	add_child(stage)
	_run.call_deferred()


func _run() -> void:
	var rake := DirectionalLight3D.new()
	rake.rotation_degrees = Vector3(-14, 70, 0)
	rake.light_energy = 1.6
	rake.light_color = Color(1.0, 0.96, 0.9)
	add_child(rake)
	# The cell crawls on the open floor in front of the camera, leaving the stage's residue.
	moss = DreamMossColonyRenderer.new()
	moss.colony = StubColony.new()
	moss.residue = stage.residue
	moss.arc_enabled = false
	moss.crawl_bounds = Rect2(0.2, -1.6, 2.4, 3.2)
	add_child(moss)
	moss.position = Vector3(1.3, 0.0, 0.2)
	moss.set_process(false)
	moss._build_waking()
	moss._arc = moss.WakingArc.ROAMING
	moss._arc_out = 1.0
	Engine.time_scale = 3.0
	var t := 0.0
	while t < 45.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		moss._clock += dt
		moss._animate_waking()
		moss._animate_touch(dt)
	Engine.time_scale = 1.0
	print("TISSUE SHOT: palps %d drawn of %d, residue %s, cell residue %d, travelled %.2f m" % [
		stage.palps.drawn, stage.margin.palps.size(), str(stage.residue.census()), moss._residue_laid, moss._crawl_travelled])
	# Fresh trail residue on the trail behind the cell, through the cell's own path, caught crystallising.
	var cell_at := moss.waking_cell_position()
	var behind := Vector3.INF
	for mark: Dictionary in moss._trail_marks:
		var at_w: Vector3 = moss.to_global(mark.at)
		var d := at_w.distance_to(cell_at)
		if d > 0.55 and d < 0.9:
			behind = mark.at
	if behind != Vector3.INF:
		moss._residue_last = Vector3.INF
		moss._lay_trail_residue(behind)
	for i in 20:
		await get_tree().process_frame
		moss._clock += get_process_delta_time()
		moss._animate_waking()
	var camera: Camera3D = stage.camera
	stage.lamp.visible = false
	var views: Array = []
	# A palp on the hero's wall (-X), facing into the room, nearest the wall's middle height; seen from 0.75 m.
	# The longest grown palp among those drawn, framed from its side round the middle of anchor to tip.
	var best := {}
	var best_len := 0.0
	for palp: Dictionary in stage.margin.palps:
		if not stage.palps.drawn_ids.has(int(palp.id)):
			continue
		var reach := (palp.tip as Vector3).distance_to(palp.anchor) * float(palp.get("grow", 0.0))
		if reach > best_len:
			best_len = reach
			best = palp
	if not best.is_empty():
		var mid: Vector3 = ((best.anchor as Vector3) + (best.tip as Vector3)) * 0.5
		var along: Vector3 = ((best.tip as Vector3) - (best.anchor as Vector3)).normalized()
		var side := along.cross(Vector3.UP).normalized() if absf(along.y) < 0.9 else Vector3.RIGHT
		if (mid + side).length() > (mid - side).length():
			side = -side
		views.append(["palps", mid + side * maxf(0.5, best_len * 1.1) + Vector3.UP * 0.1, mid])
	views.append(["cell", cell_at + Vector3(0.9, 0.55, 0.7), cell_at + Vector3(0, 0.08, 0)])
	if behind != Vector3.INF:
		var p_at := moss.to_global(behind)
		var away := (p_at - cell_at).normalized()
		views.append(["residue", p_at + away * 0.45 + Vector3.UP * 0.5, p_at])
	get_tree().paused = true
	for view: Array in views:
		camera.global_position = view[1]
		camera.look_at(view[2], Vector3.UP)
		stage.lamp.visible = view[0] == "palps"
		for depth_name: String in ["mapped", "flat"]:
			_set_depth(depth_name == "mapped")
			for i in 6:
				await RenderingServer.frame_post_draw
			_write_picture(out.path_join("shot_%s_%s.png" % [view[0], depth_name]))
	_set_depth(true)
	print("TISSUE SHOT: done %d views" % views.size())
	get_tree().quit(1 if _failed_capture else 0)


func _set_depth(mapped: bool) -> void:
	for material: ShaderMaterial in [stage.palps.material, stage.residue.material]:
		material.set_shader_parameter("normal_depth", 0.6 if mapped else 0.0)

var _failed_capture := false


func _write_picture(path: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		push_error("Failed to capture " + path)
		_failed_capture = true
