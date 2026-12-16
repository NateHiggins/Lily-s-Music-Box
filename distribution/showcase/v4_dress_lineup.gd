extends SceneTree
## Packaged fittings without loading the street. The camera and light never
## rotate, so each angle exposes the same cut under the same light.
const TRIO = ["stacy", "lily", "adela_voss"]
const STAGE = ["p_top", "p_feet", "p_head"]
const AREAS = ["arms", "chest", "feet", "hands", "head", "hips", "legs", "trunk"]
const ANGLES = {"front": 0, "quarter": 45, "side": 90, "back": 180}
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var photos = []
var staff
var finish
var couture
var panel = SubViewport.new()
var lens = Camera3D.new()
var cast = []


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func check(ok, claim):
	print("SHOWCASE CHECK ", claim, " ", ok)
	checks.append({"passed": bool(ok), "claim": claim})
	if not ok:
		failures += 1
	return ok


func run():
	create_timer(100.).timeout.connect(_abort)
	staff = load("res://scripts/characters/harukiya_staff_body.gd")
	finish = load("res://showcase/human_skin.gd")
	couture = load("res://showcase/stage_couture.gd")
	studio()
	if check(staff and finish and couture, "loaded presenter, skin finish and couture"):
		for person in TRIO:
			fit(person)
	if check(cast.size() == 3, "all performers ready"):
		for i in 4:
			await process_frame
		for body in cast:
			inspect(body)
			body.process_mode = Node.PROCESS_MODE_DISABLED
		for name in ANGLES:
			for body in cast:
				body.rotation_degrees.y = ANGLES[name]
				body.reset_physics_interpolation()
			await photograph(name, .85, 1.95, Vector2i(2304, 1728))
			await photograph(name + "_detail", 1.16, 1.05, Vector2i(2688, 1120))
		await company()
	check(photos.size() == 9, "four full-length, four bodice studies and the lit trio")
	panel.queue_free()
	await process_frame
	save_checks()
	quit(failures)


func _abort():
	check(false, "lineup time budget")
	save_checks()
	quit(4)


func company():
	# A second exposure with coloured stage lights and a visible floor line.
	# Preserve the unmodified performers, clothing and materials under both rigs.
	for child in panel.get_children():
		if child is DirectionalLight3D:
			child.visible = false
	var env = lens.environment
	env.background_color = Color("100c1b")
	env.ambient_light_color = Color("bbb0e0")
	env.ambient_light_energy = .22
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	lamp(-31., -26., .76, "ffe1ca", true)
	lamp(-17., 54., .38, "8ac3dc", false)
	lamp(-19., 128., 1.58, "ffc07e", true)
	lamp(-17., -120., 1.18, "66dede", false)
	var floor_line = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(10., 7.)
	floor_line.mesh = plane
	var polish = StandardMaterial3D.new()
	polish.albedo_color = Color("2b2133")
	polish.roughness = .39
	polish.metallic = .31
	floor_line.material_override = polish
	panel.add_child(floor_line)
	for i in 3:
		var actor = cast[i]
		actor.position.x = [-.59, .59, 0.][i]
		actor.position.z = [-.08, .09, -.26][i]
		actor.rotation_degrees.y = [24., -30., -8.][i]
		actor.reset_physics_interpolation()
		var pool = SpotLight3D.new()
		panel.add_child(pool)
		pool.position = Vector3(actor.position.x, 2.8, actor.position.z - .36)
		pool.look_at(actor.position + Vector3(0., 0., .17))
		pool.spot_angle = 14.
		pool.spot_range = 3.8
		pool.light_energy = .99
		pool.light_color = Color(["f19dcf", "69fdff", "ffbd75"][i])
		pool.shadow_enabled = true
	lens.look_at_from_position(Vector3(0., 1.16, 5.), Vector3(0., .85, 0.))
	await photograph("midnight", 1.16, 1.96, Vector2i(2160, 1920))


func lamp(pitch, yaw, energy, tone, shadows):
	light(pitch, yaw, energy, shadows)
	panel.get_child(-1).light_color = Color(tone)


func studio():
	panel.own_world_3d = true
	panel.size = Vector2i(2304, 1728)
	panel.msaa_3d = Viewport.MSAA_4X
	panel.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(panel)
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.keep_aspect = Camera3D.KEEP_HEIGHT
	lens.position = Vector3(0., .85, 4.)
	lens.size = 1.95
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("65686e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .48
	lens.environment = env
	panel.add_child(lens)
	lens.make_current()
	light(-32., -36., 1.8, true)
	light(-12., 47., .68, false)
	light(-20., 147., 1.35, false)


func light(pitch, yaw, energy, shadows):
	var lamp = DirectionalLight3D.new()
	lamp.light_energy = energy
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 8.
	lamp.rotation_degrees = Vector3(pitch, yaw, 0.)
	panel.add_child(lamp)


func fit(person):
	var body = staff.new()
	var path = "cast/" if person == "adela_voss" else ""
	var model = "res://assets/characters/%s%s/%s.gltf" % [path, person, person]
	var stance = "at_ease" if person == "stacy" else "weight_on_one_leg"
	body.configure(person, model, STAGE, stance)
	body.position.x = (TRIO.find(person) - 1) * .82
	panel.add_child(body)
	if not check(body.ready_ok and body.errors.is_empty(), person + " ready"):
		return
	check(body.load_standing_profiles(), person + " standing profile")
	if person != "adela_voss":
		check(body.set_makeup("stage"), person + " stage paint")
	var rig = body.skeleton
	var outfit = body.worn_parts()
	finish.apply(body)
	var parts = body.model.find_children("Skin_*", "MeshInstance3D", true, false)
	check(parts.size() == 8, person + " eight skin partitions")
	for area in AREAS:
		var skin = body.model.find_child("Skin_" + area, true, false)
		check(skin and skin_ok(skin, rig), person + " " + area + " skin and loaded maps")
	couture.apply(body)
	check(body.skeleton == rig and rig.get_bone_count() == 76 and body.face.can_speak_shapes()
		and outfit == body.worn_parts() and "p_top" in outfit, person + " rig, speech and wardrobe")
	cast.append(body)


func skin_ok(draw, rig):
	if not draw.mesh or draw.mesh.get_surface_count() != 1 or not draw.skin:
		return false
	var mat = draw.get_surface_override_material(0)
	var src = draw.mesh.surface_get_material(0)
	return (draw.get_node_or_null(draw.skeleton) == rig and mat is StandardMaterial3D
		and src is StandardMaterial3D and mat != src and mat == draw.get_active_material(0)
		and mat.albedo_texture and mat.albedo_texture == src.albedo_texture
		and mat.albedo_color == src.albedo_color and mat.resource_name == src.resource_name
		and mat.normal_enabled and mat.normal_texture and mat.roughness_texture
		and mat.subsurf_scatter_enabled and mat.subsurf_scatter_skin_mode
		and mat.subsurf_scatter_strength > 0.)


func inspect(body):
	var prefix = body.person_id + " "
	var dress = body.get_node_or_null("Midnight")
	if not check(dress and dress.is_visible_in_tree(), prefix + "Midnight fitted"):
		return
	for piece in ["Bodice", "Skirt", "Seated", "Pumps"]:
		var draw = dress.get_node_or_null(piece)
		check(draw is MeshInstance3D and draw.skin and draw.mesh
			and draw.mesh.get_surface_count() > 0 and draw.get_node_or_null(draw.skeleton) == body.skeleton
			and draw.is_visible_in_tree() == (piece != "Seated"), prefix + piece + " standing fit")
	var old = body.skeleton.find_children("p_*", "MeshInstance3D", false, false)
	var muted = 0
	for mesh in old:
		if mesh.name.begins_with("p_top_") or mesh.name.begins_with("p_feet_"):
			check(mesh.layers == 0, prefix + mesh.name + " out of shot")
			muted += 1
	check(muted >= 5, prefix + "base costume preserved under fit")
	var paint = body.model.find_child("Skin_head", true, false).material_overlay
	if body.person_id == "adela_voss":
		check(not paint, prefix + "unpainted head")
	else:
		check(paint and paint.albedo_texture and not paint.subsurf_scatter_enabled
			and paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, prefix + "stage makeup")


func photograph(label, height, span, pixels):
	panel.size = pixels
	lens.position.y = height
	lens.size = span
	lens.reset_physics_interpolation()
	for i in 2:
		panel.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var image = panel.get_texture().get_image()
	if not check(image and image.get_size() == pixels and lens.is_current(), label + " frame"):
		return
	var backdrop = image.get_pixel(2, 2)
	var order = [TRIO[0], TRIO[2], TRIO[1]] if label == "midnight" else TRIO
	for i in 3:
		var seen = 0
		var third = pixels.x / 3
		for x in range(i * third, (i + 1) * third, 16):
			for y in range(0, pixels.y, 16):
				var d = image.get_pixel(x, y) - backdrop
				if abs(d.r) + abs(d.g) + abs(d.b) > .16:
					seen += 1
		check(seen > 90, label + " figure visible in " + order[i] + " column")
	var path = folder + "/" + label + ".png"
	if check(image.save_png(path) == OK, label + " saved"):
		photos.append({"file": path.get_file(), "sha256": FileAccess.get_sha256(path)})


func save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_dress_lineup",
		"scope": "Three packaged stage costumes in neutral and coloured light. Visual review required.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"columns": TRIO, "midnight_columns": [TRIO[0], TRIO[2], TRIO[1]], "photos": photos,
		"checks": checks, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	file.close()
