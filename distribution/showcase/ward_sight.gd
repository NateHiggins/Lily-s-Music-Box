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
	var escort=road.escort
	var cam=p.camera
	var lamp=p.flashlight
	var carrier=demo.world.service_set_carrier
	verify(escort.present and not escort.rescuing,"escort active")
	var size=cam.get_viewport().get_visible_rect().size
	await place(w,Vector3(35.,.14,-183.52),Vector3(28.,1.6,-183.52))
	for j in 111:await process_frame
	for j in [5,4,3,4,5]:
		var at=w.row.displays[j][0].position
		await walk_to(w,Vector2(at.x,-183.52))
		aim(w,at)
		var samples=0
		var blocked=0
		var behind=0
		var since=Time.get_ticks_msec()
		var hist=[]
		var captured=false
		while Time.get_ticks_msec()-since<1750:
			await process_frame
			var age=Time.get_ticks_msec()-since
			var pos=escort.bot.global_position
			var mark=cam.unproject_position(pos)/size
			if age>240:
				samples+=1
				if cam.is_position_behind(pos):
					behind+=1
				elif absf(mark.x-.5)<.19 and absf(mark.y-.5)<.2:
					blocked+=1
			if hist.size()*190<=age:hist.append(mark)
			if not captured and age>=470:
				captured=true
				await shot("turn"+str(j)+("_L" if escort._shoulder<0 else "_R"))
		print("FOCUS ",j," frames ",samples," blocked ",blocked," behind ",behind," trace ",hist)
		verify(samples>5 and blocked==0,"keep shop clear "+str(j))
		var lens=carrier.device.teletype.torch_lens
		var aperture=lens.to_global(lens.mesh.get_aabb().get_center())
		var target=carrier.motion.light_target
		var alignment=-lamp.global_basis.z.dot(lamp.global_position.direction_to(target))
		print("BEAM ",j," lamp ",lamp.global_position.distance_to(aperture)," dot ",alignment," target ",target.distance_to(w.to_global(at)))
		verify(lamp.visible and lamp.light_energy>.1 and alignment>.995 and target.distance_to(w.to_global(at))<.7,"aim "+str(j))
		verify(aperture.distance_to(lamp.global_position)<.14,"lens "+str(j))
		await shot("held"+str(j)+("_L" if escort._shoulder<0 else "_R"))
	# Inspect the letter and clock displays in the opposite direction.
	for point in [Vector3(18.,1.7,-187.),Vector3(12.,1.7,-187.)]:
		aim(w,point)
		await create_timer(.72).timeout
		var mark=cam.unproject_position(escort.bot.global_position)/size
		verify(cam.is_position_behind(escort.bot.global_position) or absf(mark.x-.5)>.19 or absf(mark.y-.5)>.2,"pan clear")
		await shot("pan"+str(int(point.x)))
	_save_checks()
	quit(failures)


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_sight",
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
