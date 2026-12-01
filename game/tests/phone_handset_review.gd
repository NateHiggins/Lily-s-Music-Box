extends Node3D
## Appearance review only: the handset's surface plates from front, rear and
## close in, lit as phone_3d_viewer lights it. No input, OS or save claim.
var phone: Phone3D
var camera: Camera3D
var failures := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OS.get_environment("SHOT_DIR"))
	get_tree().create_timer(120).timeout.connect(func(): push_error("Phone review exceeded its time"); get_tree().quit(1))
	_run.call_deferred()

func _run() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("07060a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("2a2436"); env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	phone = Phone3D.new(); add_child(phone)
	var key := DirectionalLight3D.new(); key.light_color = Color("cfd6e8"); key.light_energy = 1.5
	key.rotation_degrees = Vector3(-38, 34, 0); key.shadow_enabled = true; add_child(key)
	var fill := DirectionalLight3D.new(); fill.light_color = Color("6a5f7a"); fill.light_energy = 0.5
	fill.rotation_degrees = Vector3(-16, -58, 0); add_child(fill)
	var back := DirectionalLight3D.new(); back.light_color = Color("e8dccb"); back.light_energy = 1.1
	back.rotation_degrees = Vector3(-30, 160, 0); add_child(back)
	camera = Camera3D.new(); camera.fov = 34.0; camera.near = 0.005; add_child(camera); camera.make_current()
	for frame in 20: await RenderingServer.frame_post_draw
	var views := {
		"front": [Vector3(0, 0.012, 0.20), Vector3(0, 0.005, 0)],
		"front_keys": [Vector3(0.01, -0.02, 0.075), Vector3(0, -0.03, 0.009)],
		"front_screen": [Vector3(0, 0.03, 0.07), Vector3(0, 0.025, 0.012)],
		"three_quarter": [Vector3(0.13, 0.05, 0.15), Vector3(0, 0, 0)],
		"edge": [Vector3(0.16, 0.0, 0.02), Vector3(0, 0, 0)],
		"rear": [Vector3(0.02, 0.01, -0.20), Vector3(0, 0.005, 0)],
		"rear_guts": [Vector3(0.015, 0.01, -0.085), Vector3(0, 0.0, -0.004)],
		"rear_low": [Vector3(-0.02, -0.04, -0.075), Vector3(0, -0.03, -0.004)],
	}
	for name: String in views:
		camera.position = views[name][0]; camera.look_at(views[name][1])
		for frame in 4: await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join(name + ".png")) != OK: failures += 1
	print("PHONE REVIEW views=", views.size(), " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
