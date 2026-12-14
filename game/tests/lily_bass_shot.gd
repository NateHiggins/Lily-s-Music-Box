extends "res://tests/harukiya_backstage_access_test.gd"
## Lily in her stage look at the bass on the Harukiya bandstand (stage polish order
## w15226f6e41d4; Lily's ruling stage_polish_r1_20261114). Render only: mounts the real bar, places her at
## spec.standing_positions[bass_performer] (Codex, bridge a0f333b5), the house bass beside her. SHOT_DIR, optional BASS override.
const Presentation := preload("res://scripts/characters/cast_model_presentation.gd")

func _ready() -> void:
	# Captures show the look, not the save state: the save-recovery notice (a protected save in the shared
	# user folder) is hidden in this scene only; the save itself is left alone.
	var notice := get_node_or_null("/root/SaveStatusNotice")
	if notice is CanvasLayer:
		(notice as CanvasLayer).visible = false
	_shoot.call_deferred()

func _shoot() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Set a writable SHOT_DIR")
		get_tree().quit(2)
		return
	var owned := RealityState.begin_preview_campaign(self)
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	campaign_clock.configure_date(1929, 6, 14, 21 * 60)
	adapter = OrisonV2AnchorAdapter.new(self)
	var bar := OrisonV2BarRegion.new(); add_child(bar)
	if bar.startup_failed or bar.destination == null:
		print("BASS SHOT: bar did not mount"); get_tree().quit(2); return
	var destination: Node3D = bar.destination
	var spec: Dictionary = destination.get("spec")
	var at := Vector3.ZERO
	var found := false
	for row: Dictionary in spec.get("standing_positions", []):
		if str(row.get("id", "")) == "bass_performer":
			at = destination.to_global(GameBoot.b2g(row.at)); found = true
	if not found:
		print("BASS SHOT: no bass_performer row"); get_tree().quit(3); return
	for i in 30: await get_tree().process_frame
	var lily := Presentation.new()
	lily.name = "LilyAtTheBass"
	lily.configure("lily", "res://assets/characters/lily/lily.gltf", ["p_top", "p_feet", "p_head"], "at_ease")
	add_child(lily)
	for i in 10: await get_tree().process_frame
	if lily.has_method("set_makeup"): lily.call("set_makeup", "stage")
	# She faces the room: toward the destination's own centre, level.
	var centre := destination.global_position
	centre.y = at.y
	lily.global_position = at
	if centre.distance_to(at) > 0.2:
		lily.look_at(centre, Vector3.UP, true)
	# The bass stands at her right hand, leaning back a little toward her.
	var source := OS.get_environment("BASS")
	var bass: Node3D
	if source.is_empty():
		bass = preload("res://scripts/props/harukiya_bass_visual.gd").instantiate()
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(source, state) == OK:
			bass = doc.generate_scene(state)
	if bass:
		add_child(bass)
		var right := -lily.global_transform.basis.x.normalized()
		var fwd := lily.global_transform.basis.z.normalized()
		bass.global_position = at + right * 0.42 + fwd * 0.18
		bass.look_at(bass.global_position - fwd, Vector3.UP)
		bass.rotate_object_local(Vector3.RIGHT, deg_to_rad(-10.0))
	else:
		push_error("BASS SHOT: bass prop failed to load")
		if owned: RealityState.end_preview_campaign(self)
		get_tree().quit(4)
		return
	var fill := OmniLight3D.new(); fill.light_energy = 1.4; fill.omni_range = 6.0
	add_child(fill)
	var camera := Camera3D.new(); add_child(camera); camera.make_current(); camera.fov = 42.0
	var face := lily.global_transform.basis.z.normalized()   # look_at(..., true) turns the model front (+Z) to the room
	for view: Array in [["front", 0.0, 2.5], ["three_quarter", 30.0, 2.4], ["close", 15.0, 1.5]]:
		var dir := face.rotated(Vector3.UP, deg_to_rad(float(view[1])))
		var target := at + Vector3(0, 1.05 if view[0] != "close" else 1.35, 0)
		camera.global_position = target + dir * float(view[2]) + Vector3(0, 0.15, 0)
		fill.global_position = camera.global_position + Vector3(0.6, 0.8, 0)
		camera.look_at(target, Vector3.UP)
		for i in 12: await get_tree().process_frame
		_write_picture(out.path_join("lily_bass_%s.png" % view[0]))
	print("BASS SHOT: done")
	if owned: RealityState.end_preview_campaign(self)
	get_tree().quit(1 if _failed_capture else 0)

var _failed_capture := false


func _write_picture(path: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		push_error("Failed to capture " + path)
		_failed_capture = true
