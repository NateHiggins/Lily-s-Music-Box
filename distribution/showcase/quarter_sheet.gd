extends SceneTree
var studies = "--study" in OS.get_cmdline_user_args()
var company = "--company" in OS.get_cmdline_user_args()
var folder = OS.get_environment("ORISON_SHOWCASE_QA")


func _initialize():
	run.call_deferred()


func run():
	var q = load("res://showcase/quarter.gd").new()
	var music = load("res://showcase/ink_city.gd").new()
	music.deck = Node3D.new()
	root.add_child(music.deck)
	q.setup(music)
	if studies:
		var doc = GLTFDocument.new()
		var state = GLTFState.new()
		if (
			doc.append_from_buffer(
				FileAccess.get_file_as_bytes(folder.get_base_dir() + "/ink/studies.glb"), "", state
			)
			!= OK
		):
			quit(1)
			return
		var lib = doc.generate_scene(state)
		for draw in lib.find_children("*", "MeshInstance3D", true, false):
			draw.mesh.surface_set_material(0, music.parts.toon_mouse[0].surface_get_material(0))
			music.parts[str(draw.name)] = [draw.mesh]
		lib.free()
	if "--motion" in OS.get_cmdline_user_args():
		await motion(q)
	else:
		await lineup(q)
	music.neighbours.free()
	music.tread.free()
	music.player.free()
	q.free()
	music.free()
	quit()


func lineup(q):
	var stage_view = SubViewport.new()
	stage_view.size = Vector2i(1920, 512)
	stage_view.world_3d = World3D.new()
	stage_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage_view.msaa_3d = Viewport.MSAA_4X
	root.add_child(stage_view)
	var cam = Camera3D.new()
	stage_view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.6
	cam.position = Vector3(0, 1.15, 5.)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color(.79, .77, .72)
	cam.current = true
	for slot in range(11, 45) if company else range(11 if studies else q.TYPES.size()):
		var i = slot if not company or slot < 21 else q.EXTRAS[slot - 21]
		var lineup_root = Node3D.new()
		stage_view.add_child(lineup_root)
		for j in 4:
			var yaw = [0., .68, -1.34, .38][j]
			if studies and not company and j < 3:
				yaw = STUDIES[i][j][0]
			var pos = Vector3((j - 1.5) * 2.438, 0., 0.)
			var mannequin = q.cast(
				lineup_root,
				"toon_" + q.TYPES[i] + (str(j) if studies and not company and j < 3 else ""),
				pos,
				.48 if i == 6 else 1.,
				yaw
			)
			var mesh = mannequin.get_child(0)
			if company:
				q.style_extra(mannequin, slot)
				mesh.set_instance_shader_parameter("response", [.138, .335, .695, .335][j])
				mesh.set_instance_shader_parameter("cadence", [.4, 1.1, 1.8, 1.1][j])
				var ink = mesh.get_active_material(0).duplicate()
				ink.next_pass = ink.next_pass.duplicate()
				for mat in [ink, ink.next_pass]:
					var code = mat.shader.code.replace("floor(TIME*12.)/12.", "1.25")
					mat.shader = Shader.new()
					mat.shader.code = code
				mesh.material_override = ink
			mesh.set_instance_shader_parameter("manner", float(i))
			if studies and not company and j < 3:
				study_pose(mesh, i, j)
			if j == 3:
				blackout(mesh)
			if i == 6:
				mannequin.position.y = .42
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		stage_view.get_texture().get_image().save_png(folder + "/study" + str(slot) + ".png")
		if studies or company:
			for j in 3:
				blackout(lineup_root.get_child(j).get_child(0))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			stage_view.get_texture().get_image().save_png(folder + "/shape" + str(slot) + ".png")
		lineup_root.free()
	if studies or company:
		await street_scale(q, stage_view, cam)
	stage_view.queue_free()


func blackout(mesh):
	var ink = mesh.get_active_material(0)
	var paint = ink.duplicate()
	paint.shader = Shader.new()
	paint.shader.code = ink.shader.code.replace("ALBEDO=vec3(value);", "ALBEDO=vec3(0.);")
	mesh.material_override = paint


func street_scale(q, stage_view, cam):
	stage_view.size = Vector2i(896, 768)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 67.
	var group = Node3D.new()
	stage_view.add_child(group)
	for slot in range(11, 45) if company else range(11):
		var i = slot if slot < 21 else q.EXTRAS[slot - 21]
		var model = q.cast(
			group, "toon_" + q.TYPES[i], Vector3.ZERO, q.resident_scale(i), .28 if i != 6 else 0.
		)
		q.style_extra(model, slot)
		model.get_child(0).set_instance_shader_parameter("manner", float(i))
		for metres in [2, 6]:
			cam.position = Vector3(0, 1.58, metres)
			if i == 6:
				cam.position += Vector3(2.85, 0, 1.81)
			cam.look_at(
				Vector3(2.85, 3.85, 0.) if i == 6 else Vector3.UP * .96 * q.resident_scale(i)
			)
			cam.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			stage_view.get_texture().get_image().save_png(folder + "/eye%d_%d.png" % [slot, metres])
		model.free()


# Only the review camera uses these gestures. No film imagery is sampled by the mesh.
const STUDIES = [
	[[-1.36, 0., .82, .0], [-1.20, -.05, .66, .0], [-.76, .08, .14, .14]],
	[[.52, .29, .17, .0], [.45, .24, .44, .0], [.4, .43, -.23, .0]],
	[[-1.32, .0, .08, .0], [-.86, -.23, .29, .26], [-.54, -.13, .0, .0]],
	[[1.22, .29, .69, .0], [-1.12, -.13, -.2, .31], [1.34, .21, .43, .28]],
	[[1.24, .35, .51, .0], [.87, .19, .42, .23], [1.4, .05, .49, .0]],
	[[.28, -.14, .57, .31], [-.18, .04, -.37, .21], [0., .02, -.25, .0]],
	[[2.25, .0, .18, .0], [-1.14, .0, .78, .0], [-1.62, .0, .0, .0]],
	[[1.23, .26, .52, .21], [1.02, .08, -.06, .24], [-1.15, -.06, -.13, .0]],
	[[-.62, .16, .0, .16], [1.04, .16, .51, .19], [-.98, -.06, .37, .0]],
	[[1.21, .22, .52, .19], [1.16, .16, .35, .0], [.19, -.07, .23, .0]],
	[[1.17, .04, .0, .0], [-.17, .0, -.05, .0], [-.15, .13, .29, .0]]
]


func study_pose(mesh, i, j):
	var param = STUDIES[i][j]
	var custom = mesh.mesh.surface_get_material(0).duplicate()
	custom.next_pass = custom.next_pass.duplicate()
	var patch = (
		"""
	vec3 params=vec3(%f,%f,%f);
	float up=smoothstep(.45,1.45,VERTEX.y);
	if(manner==6.){
		float neck=smoothstep(.91,2.34,VERTEX.y);
		VERTEX.y-=neck*params.y*1.3;
		VERTEX.x+=neck*params.y*.46;
	}else{
		float hand=(g>.18 && g<.57 || g>.9) ? smoothstep(.25,.43,VERTEX.y) : 0.;
		float foot=(g>.18 && g<.57) ? 1.-smoothstep(.15,.42,VERTEX.y) : 0.;
		VERTEX.z+=params.x*up*up;
				VERTEX.z+=foot*params.z*sign(VERTEX.x);
		VERTEX.y+=foot*params.z*step(.0,VERTEX.x)*.54;
	}
	"""
		% [param[1], param[2], param[3]]
	)
	for mat in [custom, custom.next_pass]:
		var code = mat.shader.code.replace("float step_time", patch + "float step_time")
		# Freeze the identical drawing when comparing positive and negative space.
		code = code.replace("floor(TIME*12.)/12.", "0.33")
		mat.shader = Shader.new()
		mat.shader.code = code
	mesh.material_override = custom


# Render each gesture twice, once from the front and once at an angle.
# Keep the shipping vertex program, advancing TIME one drawing per frame.
func motion(q):
	var view = SubViewport.new()
	view.size = Vector2i(1440, 810)
	view.world_3d = World3D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var cam = Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 1.08, 8)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color(.82, .79, .73)
	cam.current = true
	var frame = 0
	var groups = [[0, 1, 2], [3, 4, 5], [6], [8, 7], [9, 10]]
	if company:
		groups = [
			[11, 12],
			[13, 14],
			[15, 16, 17],
			[18, 19, 20],
			[21, 22, 23],
			[24, 25],
			[26, 27],
			[28, 29, 30],
			[31, 32],
			[33, 34],
			[35, 36, 37],
			[38, 39],
			[40, 41, 42],
			[43, 44]
		]
	for cast_list in groups:
		var group = Node3D.new()
		view.add_child(group)
		cam.size = 2.85 if cast_list.size() == 1 else 2.94
		var shots = []
		for j in cast_list.size():
			var slot = cast_list[j]
			var i = slot if slot < 21 else q.EXTRAS[slot - 21]
			var pos = Vector3((j - (cast_list.size() - 1) * .5) * 1.575, 0., 0.)
			var size = 1.
			if i == 6:
				pos = Vector3(.18, -.11, 0.)
				size = .938
			if i in [8, 7]:
				pos.x = -1. if i == 8 else 1.
				size = q.resident_scale(i) / .70
			if i == 10:
				size = q.resident_scale(i)
			var model = q.cast(group, "toon_" + q.TYPES[i], pos, size)
			q.style_extra(model, slot)
			var draw = model.get_child(0)
			draw.set_instance_shader_parameter("manner", float(i))
			var ink = draw.get_active_material(0).duplicate()
			ink.next_pass = ink.next_pass.duplicate()
			for mat in [ink, ink.next_pass]:
				var code = (
					mat
					. shader
					. code
					. replace("void vertex(){", "uniform float drawing; void vertex(){")
					. replace("floor(TIME*12.)", "drawing")
				)
				mat.shader = Shader.new()
				mat.shader.code = code
			draw.material_override = ink
			shots.append(draw)
		for f in 60:
			for j in shots.size():
				var draw = shots[j]
				var model = draw.get_parent()
				if cast_list[j] not in [7, 8]:
					model.rotation.y = .68 * smoothstep(23., 34., float(f))
					model.reset_physics_interpolation()
				var t = clampf((f % 30 - 5) / 17., 0., 1.)
				draw.set_instance_shader_parameter("response", 0. if t >= 1. else t)
				draw.set_instance_shader_parameter("cadence", f / 6.)
				for mat in [draw.material_override, draw.material_override.next_pass]:
					mat.set_shader_parameter("drawing", float(f))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png(folder + "/f%03d.png" % frame)
			frame += 1
		group.free()
	view.free()
