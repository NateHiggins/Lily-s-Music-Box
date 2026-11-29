extends Node3D
## Visual review of the Harukiya stage, its neon and the street sign.
## Detached camera only: the installed bar, its fixtures and its hours run
## as they do in play. Writes PNGs to SHOT_DIR; certifies nothing.
var bar: OrisonV2BarRegion
var camera: Camera3D
var rig: LightRig
var clock := CampaignClock.new()
var failures: Array[String] = []
var prior_mode: int
var prior_frozen: bool
var preview_owned := false

const VIEWS := {
	"stage_wide": [Vector3(-0.7,-31.4,-1.15), Vector3(-0.7,-37.3,-1.55), 72.0],
	"stage_close": [Vector3(-0.7,-34.4,-1.35), Vector3(-0.7,-37.5,-1.2), 70.0],
	"stage_angle": [Vector3(2.6,-33.4,-1.25), Vector3(-1.0,-37.2,-1.55), 70.0],
	"sign_close": [Vector3(-0.7,-35.6,-0.9), Vector3(-0.7,-37.55,-0.45), 62.0],
	"street_sign": [Vector3(4.875,-21.5,1.65), Vector3(4.875,-28.3,2.6), 60.0],
	"street_sign_close": [Vector3(3.2,-25.0,2.1), Vector3(4.875,-28.3,2.85), 55.0],
	"street_blade": [Vector3(1.6,-26.6,2.5), Vector3(5.9,-28.0,2.75), 55.0],
	"stage_house": [Vector3(-1.3,-29.6,-1.2), Vector3(-1.5,-37.0,-1.4), 62.0],
	"stage_left": [Vector3(-3.2,-33.2,-1.3), Vector3(-3.2,-37.2,-1.9), 70.0],
	"gallery_hanger": [Vector3(-1.0,-33.0,1.5), Vector3(0.56,-35.85,0.9), 70.0],
}

func check(ok: bool, label: String) -> bool:
	if not ok: failures.append(label); push_error("STAGE REVIEW: " + label)
	return ok

func _ready() -> void: run.call_deferred()

func wait_seconds(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until: await get_tree().process_frame

func view(spec: Array) -> void:
	var at: Vector3 = spec[0]; var target: Vector3 = spec[1]
	camera.global_position = bar.to_global(GameBoot.b2g([at.x, at.y, at.z]))
	camera.look_at(bar.to_global(GameBoot.b2g([target.x, target.y, target.z])), Vector3.UP)
	camera.fov = spec[2]; camera.make_current()

func run() -> void:
	var directory := OS.get_environment("SHOT_DIR")
	if not check(not directory.is_empty() and DirAccess.make_dir_recursive_absolute(directory) == OK, "explicit SHOT_DIR"):
		get_tree().quit(2); return
	prior_mode = GameBoot.launch_mode; prior_frozen = CampaignTime._frozen_for_tests
	preview_owned = RealityState.begin_preview_campaign(self)
	if not check(preview_owned, "nonpersistent preview"): get_tree().quit(2); return
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC; CampaignTime.set_frozen_for_tests(true)
	check(clock.configure_date(1929, 6, 14, 1260), "Friday 21:00")
	var environment := WorldEnvironment.new(); environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(.035, .04, .05)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(.7, .72, .76)
	environment.environment.ambient_light_energy = .18
	add_child(environment); get_viewport().use_taa = true
	camera = Camera3D.new(); add_child(camera); camera.make_current()
	bar = OrisonV2BarRegion.new(); bar.name = "ProductionHarukiya"; add_child(bar)
	if not check(not bar.startup_failed and bar.hours != null, "bar pipeline starts"): await finish(); return
	preload("res://scripts/building/v2_legacy_material_stock.gd").apply(bar)
	rig = LightRig.new(); add_child(rig)
	await wait_seconds(8.5)
	check(bar.hours._state == HarukiyaStateDirector.BarState.OPEN, "bar open at 21:00")
	var only := OS.get_environment("STAGE_REVIEW_ONLY")
	for label: String in VIEWS:
		if not only.is_empty() and not label in only.split(","): continue
		view(VIEWS[label])
		await wait_seconds(1.2)
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		check(image != null and image.save_png(directory.path_join(label + ".png")) == OK, "capture " + label)
	await finish()

func finish() -> void:
	if rig != null: rig.free()
	if bar != null: bar.shutdown(); bar.free()
	await get_tree().process_frame
	if preview_owned: RealityState.end_preview_campaign(self)
	CampaignTime.set_frozen_for_tests(prior_frozen); GameBoot.launch_mode = prior_mode
	print("STAGE REVIEW: ", "PASS" if failures.is_empty() else "FAIL " + str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)
