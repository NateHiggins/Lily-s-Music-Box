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


var seen = 0
func route(street,w,c):
	var b = w.blocks
	print("BLOCKS ", b.paving.size()," routes ",b.routes.size()," motors ",b.motors.size()," lamps ",b.posts.size())
	verify(b.motors.size()==21,"period vehicles")
	var initial = b.posts.size()
	for row in [[68,-170,72,-145],[-184,-80,-184,-60],[144,62,144,84],[200,-90,200,-60],[0,172,0,195],[84,160,100,160],[80,-22,80,-4],[108,10,126,10],[-144,-68,-143,-40],[-86,100,-62,100],[24,-56,26,-36],[172,84,172,116]]:
		var start = Vector3(row[0],0,row[1])
		var hit = b.ground(start)
		if hit.is_empty():
			print("BAD START ",start)
			continue
		var target = Vector3(row[2],hit.position.y+1.25,row[3])
		stage(w,hit.position+Vector3.UP*.05,target)
		for j in 110:await process_frame
		aim(w,target)
		await shot("spot_"+str(row[0])+"_"+str(row[1]))
		var active = 0
		for a in b.walkers.values():
			if a.node.visible:active+=1
		var cars = 0
		for m in b.motors:
			if m.car.visible:cars+=1
		print("VIEW ",row," at ",w.to_local(demo.player.global_position)," walkers ",active," cars ",cars," beds ",b.beds," lamps ",b.posts.size()-initial)
		if active>0:seen+=1
		if row[0] in [68,-184,144,200,-144,0]:
			verify(cars>0,"traffic "+str(row))
		if row[0]==68:
			var moved = b.motors[3].car.position
			await walk_to(w,Vector2(68,-164))
			verify(moved.distance_to(b.motors[3].car.position)>1.,"traffic moves")
			await shot("walking")
	print("HARDWARE ",b.hardware.keys()," boxes ",b.boxes," utility ",b.poles.size()," spans ",b.wires)
	verify(b.boxes>30 and b.wires>6,"period curb hardware and overhead lines")
	verify(seen>=9,"passing company")
	verify(b.posts.size()>initial+20 and b.beds>20,"furnished blocks")
func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_streets",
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
