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


func route(street,w,c):
	await place(w,Vector3(10.7,.08,199.7),Vector3(12.4,1.33,199.7))
	for i in 128:await process_frame
	verify(c.nearby and c.nearby.address=="H84","rent party")
	verify("High Heels" in c.shop.hint.text,"advertised at entrance")
	await shot("outside")
	await key(KEY_E)
	await create_timer(.7).timeout
	var r=c.room
	if not r or not r.lindy:
		verify(false,"missing stage")
		return
	var a=r.lindy
	var target=a.position+Vector3.UP*.79
	aim(r,target)
	await shot("lobby")
	await walk_to(r,Vector2(-1.02,.1))
	await walk_to(r,Vector2(-2.56,-1.25))
	aim(r,target)
	await create_timer(.32).timeout
	verify(c.focus==3,"choose dance")
	await shot("stage")
	await key(KEY_E)
	await create_timer(.36).timeout
	verify(a.music.playing and not r.conductor.record_active,"solo record")
	if not a.music.playing:return
	for cue in [1.66,4.1,10.7,14.8,24.35,37.3,39.66,40.5,46.78,47.7,54.2,65.,68.53,71.]:
		var limit=Time.get_ticks_msec()+19000
		while a.clock<cue and Time.get_ticks_msec()<limit:await process_frame
		verify(abs(a.clock-cue)<.26,"cue "+str(cue))
		print("CUE ",a.clock," ",a.count," ",a.pair[0].root.position," ",a.pair[1].root.position)
		if cue>68.:
			for partner in a.pair:
				for foot in partner.shoes:
					verify(absf(a.to_local(foot.global_position).x)<1.1,"shoe inside stage")
		await shot("clock"+str(int(cue*100)))
		if cue==14.8:
			await walk_to(r,Vector2(-1.24,-.86))
			aim(r,target)
		if cue==24.35:
			await walk_to(r,Vector2(-2.73,-.95))
			aim(r,target)
	verify(await until(func():return a.done and r.conductor.record_active,6.),"room music returns")
	await key(KEY_E)
	await create_timer(.43).timeout
	verify(a.music.playing and a.clock<2.,"replay")
	await key(KEY_E)
	await create_timer(.44).timeout
	verify(not a.music.playing and r.conductor.record_active,"stop record")
	await key(KEY_E)
	await create_timer(.38).timeout
	verify(a.music.playing,"live before switch")
	await walk_to(r,Vector2(-.38,-.94))
	aim(r,Vector3(0,1.5,-2.9))
	await create_timer(.43).timeout
	verify(c.focus==1,"upright")
	await key(KEY_E)
	await create_timer(.63).timeout
	verify(not a.music.playing and r.address.voices==2 and r.conductor.record_active,"improv takes over")
	await walk_to(r,Vector2(-2.42,-.93))
	aim(r,target)
	await create_timer(.31).timeout
	await key(KEY_E)
	await create_timer(.44).timeout
	verify(a.music.playing and not r.bells[1].playing,"quiet under dance")
	await walk_to(r,Vector2(-1.,-.11))
	await walk_to(r,Vector2(0.,3.25))
	aim(r,Vector3(0,1.45,4.55))
	await create_timer(.29).timeout
	await key(KEY_E)
	await create_timer(.65).timeout
	verify(not c.room and not demo.orchestra.lindy_live and demo.orchestra.record_active,"outside music restored")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_lindy",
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
