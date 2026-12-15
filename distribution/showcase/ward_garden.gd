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
	for x in range(-11, 11):
		for z in range(-11, 11):
			var tile = Vector2i(x, z)
			if w.drawn.has(tile) or Vector2(x + .5, z + .5).length() > 11.25:
				continue
			w.drawn[tile] = true
			for j in 16:
				w.sample_tile(tile, 15 - j)
			w.flush()
		await physics_frame
	print("PLANTS ",w.transplants," trimmed ",w.trimmed," sites ",c.sites.size())
	verify(c.sites.size()>=400,"all doors")
	var green=demo.world.find_child("CityGreenery",true,false)
	var shrubs=[]
	for draw in green.get_children():
		if draw.get_meta("v2_city_greenery","")!="shrub":continue
		for k in draw.multimesh.instance_count:
			var p=w.to_local(draw.to_global(draw.multimesh.get_instance_transform(k).origin))
			if absf(p.x)<253. and absf(p.z)<253.:shrubs.append(p)
	var count=0
	for site in c.sites:
		var inv=site.base.affine_inverse()
		for p in shrubs:
			if p.distance_squared_to(site.base.origin)>9.:continue
			var at=inv*p
			if absf(at.x)<1.09 and absf(at.y)<.64 and at.z>0. and at.z<2.3:
				print("BLOCKED ",site.address," ",p)
				count+=1
	verify(count==0,"clear approaches")
	verify(w.transplants.size()==6 and w.trimmed>=59,"six shrubs plus edge trims")
	for pair in w.transplants:
		var planted=false
		for p in shrubs:
			if p.distance_to(pair[1])<.01:planted=true
		verify(planted,"on ledge "+pair[0])
		if pair[0]=="DYE":
			await place(w,Vector3(23.62,.08,-218.),pair[1])
			await shot("dye")
			await walk_to(w,Vector2(19.,-218.))
			continue
		for site in c.sites:
			if site.address!=pair[0]:continue
			print("VISIT ",site.title," ",site.base.origin)
			await place(w,site.base*Vector3(0,.13,1.76),site.base*Vector3(0,1.32,0))
			await create_timer(.46).timeout
			await shot(site.address)
			verify(c.nearby==site,"reach "+pair[0])
			await key(KEY_E)
			await create_timer(.71).timeout
			verify(c.room!=null and c.current==site,"enter "+pair[0])
			if c.room:
				aim(c.room,Vector3(0,1.34,4.45))
				await create_timer(.42).timeout
				await key(KEY_E)
				verify(not c.room,"exit "+pair[0])
				if c.room:c.leave()
				await create_timer(.66).timeout


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_garden",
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
