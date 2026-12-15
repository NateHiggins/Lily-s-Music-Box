extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0


## Source QA via the Godot lane with fresh APPDATA and ORISON_SHOWCASE_QA.
## Stage each approach, then walk in, play and walk out with normal inputs.
func _initialize() -> void:
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(folder.trim_suffix("/")+"/"):
		quit(9)
		return
	ProjectSettings.load_resource_pack(folder+"/media.zip")
	run.call_deferred()


func verify(ok: bool, label: String) -> void:
	checks.append({"claim": label, "passed": ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok:
		failures += 1


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	print(
		"PROFILE ",
		label,
		" fps ",
		Engine.get_frames_per_second(),
		" draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
	frame.save_jpg(folder + "/" + label + ".jpg", .9)


func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame


func run() -> void:
	create_timer(2200.).timeout.connect(
		func():
			verify(false, "timeout")
			_save_checks()
			quit(3)
	)
	if not current_scene:
		change_scene_to_file("res://showcase/main.tscn")
		await scene_changed
	demo = current_scene
	if demo.get_script() == null:
		quit(3)
		return
	if not await until(func() -> bool: return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	print("PLAYBILL READY ms ", Time.get_ticks_msec())
	await create_timer(.65).timeout
	verify(demo.player.flashlight.visible and demo.player.flashlight.light_energy > .1, "roof beam")
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	var road = demo.street_scene
	var p = demo.player
	var h = road.house
	var w = h.exterior
	var c = w.calls
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	h.next_practice = 99999.
	await route(road,w,c)
	_save_checks()
	quit(failures)


var frames = []
var label = ""
var prev = 0

func measure_frame():
	var now = Time.get_ticks_usec()
	if label!="" and prev:
		frames.append([label,now-prev,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	prev=now


func observe(tag,seconds):
	await create_timer(.45).timeout
	label = tag
	var finish = Time.get_ticks_usec()+seconds*1000000
	while Time.get_ticks_usec()<finish:await process_frame
	label=""


func compare(batches):
	var triangles = 0
	var max_error = 0.
	var uv_error = 0.
	var sources = 0
	var problems = 0
	for batch in batches:
		var merged=batch.mesh.surface_get_arrays(0)
		var index=0
		var offset=0
		for path in batch.get_meta("paving_sources"):
			var draw=batch.get_parent().get_node(path)
			sources+=1
			if draw.visible or draw.material_override!=batch.material_override or draw.get_node_or_null("GroundCollision")==null:problems+=1
			var src=draw.mesh.surface_get_arrays(0)
			for k in src[Mesh.ARRAY_VERTEX].size():
				var p=draw.transform*src[Mesh.ARRAY_VERTEX][k]
				var q=batch.transform*merged[Mesh.ARRAY_VERTEX][offset+k]
				max_error=maxf(max_error,p.distance_to(q))
				if src[Mesh.ARRAY_TEX_UV]!=null:
					uv_error=maxf(uv_error,src[Mesh.ARRAY_TEX_UV][k].distance_to(merged[Mesh.ARRAY_TEX_UV][offset+k]))
			for k in src[Mesh.ARRAY_INDEX]:
				if k+offset!=merged[Mesh.ARRAY_INDEX][index]:problems+=1
				index+=1
			offset+=src[Mesh.ARRAY_VERTEX].size()
		if index!=merged[Mesh.ARRAY_INDEX].size():problems+=1
		triangles+=index/3
	print("GEO ",batches.size()," batches ",sources," sources ",triangles," triangles ",max_error," error UV ",uv_error," defects ",problems)
	verify(sources>1500 and problems==0,"material, collision and triangles")
	verify(max_error<.0001 and uv_error<.0001,"positions and UVs")


func flip(batches,packed):
	for batch in batches:
		batch.visible=packed
		for path in batch.get_meta("paving_sources"):
			batch.get_parent().get_node(path).visible=not packed


func route(street,w,c):
	var batches=[]
	for draw in demo.world.find_children("PavingBatch*","MeshInstance3D",true,false):
		if draw.has_meta("paving_sources"):batches.append(draw)
	compare(batches)
	if not batches:return
	stage(w,Vector3(86,.08,-7.65),Vector3(80,1.65,-8))
	for j in 140:await process_frame
	var at=w.to_local(demo.player.global_position)
	aim(w,Vector3(80,at.y+1.65,-8))
	print("HOST ",Engine.get_version_info()," ",RenderingServer.get_video_adapter_name()," ",root.size," cap ",Engine.max_fps," sync ",DisplayServer.window_get_vsync_mode()," weather ",w.row.conductor.weather," date ",demo.preview_clock.local_datetime()," mem ",OS.get_static_memory_usage())
	process_frame.connect(measure_frame)
	for key in ["packed","original","again"]:
		flip(batches,key!="original")
		await observe(key,6.)
		await shot(key)
	demo.player.camera.rotation.x=0.
	for j in 2:
		flip(batches,j==1)
		await create_timer(1.).timeout
		label = "cross"+str(j)
		await walk_to(w,Vector2(80,-8))
		label = "north"+str(j)
		await walk_to(w,Vector2(80,-22))
		label = ""
		await walk_to(w,Vector2(80,-8))
		await walk_to(w,Vector2(86,-7.65))
		aim(w,at+Vector3(-6,1.65,-.35))
	await observe("revisit",4.)
	process_frame.disconnect(measure_frame)
	var file = FileAccess.open(folder+"/frames.tsv",FileAccess.WRITE)
	for frame in frames:file.store_line("%s\t%d\t%d\t%d"%frame)
	file.close()


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_paving",
				"scope": "Isolated V3 source player",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()


func place(shop, at, target):
	stage(shop, at, target)
	await create_timer(.25).timeout
	aim(shop, target)
	await create_timer(.21).timeout


func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())


func stage(parent, at, target):
	demo.player.global_position = parent.to_global(at)
	demo.player.velocity = Vector3.ZERO
	demo.player.reset_physics_interpolation()
	aim(parent, target)


func aim(parent, target):
	var body = demo.player
	var dir = parent.to_global(target) - body.camera.global_position
	body.global_rotation.y = atan2(-dir.x, -dir.z)
	body.camera.rotation = Vector3(atan2(dir.y, Vector2(dir.x, dir.z).length()), 0, 0)


func walk_to(h, mark):
	var deadline = Time.get_ticks_msec() + 6000
	var p = demo.player
	while Time.get_ticks_msec() < deadline:
		var at = h.to_local(p.global_position)
		var diff = mark - Vector2(at.x, at.z)
		if diff.length() < .17:
			break
		p.global_rotation.y = atan2(-diff.x, -diff.y)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await create_timer(.25).timeout
	var pos = h.to_local(p.global_position)
	verify(mark.distance_to(Vector2(pos.x, pos.z)) < .5, "walked to " + str(mark))
