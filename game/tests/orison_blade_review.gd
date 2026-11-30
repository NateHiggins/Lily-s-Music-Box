extends Node3D
## Visual review of the Orison's neon blade in the production world.
## Camera-only: it stands at real pavement points along the street and looks
## at the blade from down the pavement (how a blade is meant to be read) and
## from close below it, at three civil times. Captures are for human review;
## this is not a runtime contract.
const SHOTS := [
	["evening", 19 * 60 + 20],
	["night", 21 * 60 + 30],
	["after_hours", 3 * 60],
]
## label, local station on the street (x along the street, z out from the
## wall), the local point looked at, field of view.
const VIEWS := [
	["frontage", Vector2(-9.0, 1.6), Vector3(0.0, 0.0, 0.76), 40.0],
	["closeup", Vector2(-3.4, 2.6), Vector3(0.0, 0.6, 0.76), 62.0],
	["crest", Vector2(-3.4, 2.6), Vector3(0.0, 2.25, 0.76), 22.0],
	["foot", Vector2(-3.4, 2.6), Vector3(0.0, -2.15, 0.76), 22.0],
]
var failures: Array[String] = []
var checks := 0
var out := ""
var camera: Camera3D
var finished := false

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok: failures.append(label); push_error("BLADE REVIEW: " + label)
	return ok

func _ready() -> void:
	get_tree().create_timer(400).timeout.connect(func():
		if not finished: push_error("BLADE REVIEW: incomplete"); get_tree().quit(1))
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
	var blade := factory.installed.F01_NEON_BLADE.actor.get_ref() as NeonSignProp
	if not check(blade != null, "installed Orison blade"): _finish(world); return
	camera = Camera3D.new(); camera.name = "BladeReviewCamera"; add_child(camera)
	var manifest: Array = []
	for shot: Array in SHOTS:
		check(world.campaign_clock.configure_date(1929, 6, 14, int(shot[1])), "clock " + str(shot[0]))
		var settle := Time.get_ticks_msec() + 9000
		while Time.get_ticks_msec() < settle: await get_tree().process_frame
		for view: Array in VIEWS:
			var station := _station(world, blade, view[1])
			if not check(station.is_finite(), "pavement station " + str(view[0])): continue
			world.player.global_position = station + Vector3.UP * 0.03; world.player.velocity = Vector3.ZERO
			camera.global_position = station + Vector3.UP * 1.6
			camera.look_at(blade.to_global(view[2]), Vector3.UP)
			camera.fov = view[3]; camera.make_current()
			for frame in 24: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path := out.path_join("%s_%s.png" % [shot[0], view[0]])
			check(get_viewport().get_texture().get_image().save_png(path) == OK, "capture " + path)
			manifest.append({"shot": path.get_file(), "minute": shot[1], "camera": [camera.global_position.x, camera.global_position.y, camera.global_position.z], "fov": camera.fov})
	FileAccess.open(out.path_join("blade_review.json"), FileAccess.WRITE).store_string(JSON.stringify({"evidence_class": "INERT", "checks": checks, "failures": failures, "shots": manifest}, "\t"))
	_finish(world)

## A real pavement point, found by dropping a ray at the local street point.
func _station(world: OrisonV2RuntimeRoot, blade: Node3D, offset: Vector2) -> Vector3:
	for dz in [0.0, 0.4, -0.4, 0.8]:
		var at := blade.to_global(Vector3(offset.x, 0.0, offset.y + dz))
		var top := Vector3(at.x, world.adapter.root.global_position.y + 2.5, at.z)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 8.0, 1, [world.player.get_rid()]))
		if not hit.is_empty(): return hit.position
	return Vector3.INF

func _finish(world: Node) -> void:
	finished = true
	print("BLADE REVIEW: ", "PASS" if failures.is_empty() else "FAIL", "; ", checks, " checks; ", failures)
	if is_instance_valid(world): world.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
