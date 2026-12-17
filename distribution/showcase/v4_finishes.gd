extends "v4_walk.gd"

func story_scope():
	return ["v4_finishes", "Windows surfaces, floor dependencies and studio light"]

func run():
	var stage = Node3D.new()
	root.add_child(stage)
	var camera = Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(4.6, 8.7 * root.size.y / root.size.x)
	camera.position.z = 6.
	camera.current = true
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#242733")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .48
	camera.environment = env
	var key = DirectionalLight3D.new()
	stage.add_child(key)
	key.rotation_degrees = Vector3(-35, -35, 0)
	key.light_energy = 1.8
	var names = ["bakelite","chrome","lacquer_red","vinyl_oxblood","bar_wall","bar_wall_red","stairwell_teal","felt_violet"]
	for i in names.size():
		var textures = []
		for kind in ["albedo","normal","rough"]:
			var path = "res://assets/building/textures/T_ai_materials_%s_b_%s.png" % [names[i],kind]
			var tex = load(path)
			verify(tex is Texture2D and tex.get_size() == Vector2(1024,1024), path)
			textures.append(tex)
		var m = StandardMaterial3D.new()
		m.albedo_texture = textures[0]
		m.normal_enabled = true
		m.normal_texture = textures[1]
		m.roughness_texture = textures[2]
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		var ball = MeshInstance3D.new()
		ball.mesh = SphereMesh.new()
		ball.scale = Vector3.ONE * 1.92
		ball.material_override = m
		stage.add_child(ball)
		ball.position = Vector3((i % 4 - 1.5) * 2.15, 1.1 if i < 4 else -1.1, 0)
	await process_frame
	await shot("key")
	key.rotation_degrees = Vector3(-8, 67, 0)
	await shot("rake")
	for scene in ["res://.godot/imported/floor_01.gltf-bf4c33bf9f8385d0a54b5d29fe87eaae.scn","res://.godot/imported/orison_f01_interior.gltf-e84f79c4f9d1207e3ae3f3149033ce0e.scn"]:
		var packed = load(scene)
		verify(packed is PackedScene and packed.can_instantiate(), scene)
	stage.queue_free()
	await process_frame
	_save_checks()
	quit(0 if failures == 0 else 1)
