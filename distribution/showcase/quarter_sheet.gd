extends SceneTree
var studies = "--study" in OS.get_cmdline_user_args()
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
	for i in 11 if studies else q.TYPES.size():
		var lineup_root = Node3D.new()
		stage_view.add_child(lineup_root)
		for j in 4:
			var yaw = [0., .68, -1.34, .38][j]
			if studies and j < 3:
				yaw = STUDIES[i][j][0]
			var pos = Vector3((j - 1.5) * 2.438, 0., 0.)
			var mannequin = q.cast(
				lineup_root,
				"toon_" + q.TYPES[i] + (str(j) if studies and j < 3 else ""),
				pos,
				.48 if i == 6 else 1.,
				yaw
			)
			var mesh = mannequin.get_child(0)
			mesh.set_instance_shader_parameter("manner", float(i))
			if studies and j < 3:
				study_pose(mesh, i, j)
			if j == 3:
				var paint = StandardMaterial3D.new()
				paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				paint.albedo_color = Color.BLACK
				mesh.material_override = paint
			if i == 6:
				mannequin.position.y = .42
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		stage_view.get_texture().get_image().save_png(folder + "/study" + str(i) + ".png")
		lineup_root.free()
	stage_view.queue_free()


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
		mat.shader = Shader.new()
		mat.shader.code = code
	mesh.material_override = custom
