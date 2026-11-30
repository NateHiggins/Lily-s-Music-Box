extends Node3D
## Visual review of the Harukiya frontage lantern in the production world.
## Camera-only: it stands at real pavement stations in front of the bar sign
## and photographs the frontage and the lantern at three civil times. The
## venue's own hours director lights or darkens the lantern. Captures are for
## human review; this is not a runtime contract.
const SHOTS := [
	# label, minute of day, expected bar state (0 open, 1 after hours)
	["evening_open", 19 * 60 + 20, 0],
	["night_open", 21 * 60 + 30, 0],
	["after_hours", 3 * 60, 1],
]
var failures: Array[String] = []
var checks := 0
var out := ""
var camera: Camera3D
var finished := false

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok: failures.append(label); push_error("LANTERN REVIEW: " + label)
	return ok

func _ready() -> void:
	get_tree().create_timer(400).timeout.connect(func():
		if not finished: push_error("LANTERN REVIEW: incomplete"); get_tree().quit(1))
	_run.call_deferred()

func _run() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless": get_tree().quit(2); return
	DirAccess.make_dir_recursive_absolute(out)
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var world := preload("res://scenes/building/orison_v2_runtime.tscn").instantiate() as OrisonV2RuntimeRoot
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not check(not world.startup_failed and world.player != null, "production world starts"): _finish(world); return
	world.player.set_physics_process(false)
	# The camera is the reviewer; the player's own body stays out of frame.
	for body: Node in world.player.get_children():
		if body is Node3D and body is not Camera3D: (body as Node3D).visible = false
	world.service_set_carrier.set_capture_hidden(true)
	for layer: CanvasLayer in world.find_children("*", "CanvasLayer", true, false): layer.hide()
	var factory: RefCounted = world.adapter.root.get_meta("v2_native_signage")
	var bar := factory.installed.F01_BAR_SIGNAGE.actor.get_ref() as HarukiyaSignageProp
	if not check(bar != null, "installed Harukiya sign"): _finish(world); return
	camera = Camera3D.new(); camera.name = "LanternReviewCamera"; add_child(camera)
	var lantern: Vector3 = bar.to_global(Vector3(1.42, -0.21, 0.32))
	var manifest: Array = []
	for shot: Array in SHOTS:
		check(world.campaign_clock.configure_date(1929, 6, 14, int(shot[1])), "clock " + str(shot[0]))
		# The venue's director re-reads the hours every seven seconds.
		var deadline := Time.get_ticks_msec() + 16000
		while Time.get_ticks_msec() < deadline and bar._bar_state != int(shot[2]): await get_tree().process_frame
		for frame in 90: await get_tree().process_frame
		check(bar._bar_state == int(shot[2]), "venue hours set the sign state for " + str(shot[0]))
		for view: Array in [["frontage", Vector2(1.9, 2.2), 64.0], ["lantern", Vector2(1.9, 2.2), 17.0]]:
			var station := _station(world, bar, view[1])
			if not check(station.is_finite(), "pavement station " + str(view[0])): continue
			# The player stands there too, so street residency follows the view.
			world.player.global_position = station + Vector3.UP * 0.03; world.player.velocity = Vector3.ZERO
			camera.global_position = station + Vector3.UP * 1.6
			camera.look_at(lantern if view[0] == "lantern" else bar.to_global(Vector3(0.5, -0.45, 0.1)), Vector3.UP)
			camera.fov = view[2]; camera.make_current()
			for frame in 20: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path := out.path_join("%s_%s.png" % [shot[0], view[0]])
			check(get_viewport().get_texture().get_image().save_png(path) == OK, "capture " + path)
			manifest.append({"shot": path.get_file(), "minute": shot[1], "bar_state": bar._bar_state, "camera": [camera.global_position.x, camera.global_position.y, camera.global_position.z], "fov": camera.fov})
	FileAccess.open(out.path_join("lantern_review.json"), FileAccess.WRITE).store_string(JSON.stringify({"evidence_class": "INERT", "checks": checks, "failures": failures, "shots": manifest}, "\t"))
	_finish(world)

## A real standing point in front of the sign, found by dropping a ray. In
## front of the bar it lands on the stair structure's top, about 2.6 m up;
## from the pavement that structure hides the lantern.
func _station(world: OrisonV2RuntimeRoot, bar: Node3D, offset: Vector2) -> Vector3:
	for dx in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var top := bar.to_global(Vector3(offset.x + dx, 1.5, offset.y))
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 8.0, 1, [world.player.get_rid()]))
		if not hit.is_empty(): return hit.position
	return Vector3.INF

func _finish(world: Node) -> void:
	finished = true
	print("LANTERN REVIEW: ", "PASS" if failures.is_empty() else "FAIL", "; ", checks, " checks; ", failures)
	if is_instance_valid(world): world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
