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
	var b=w.blocks
	verify(b.motors.size()==21,"fleet")
	var types={}
	for m in b.motors:
		types[m.spec.id]=true
		verify(m.peers.size()>=1 and m.peers.size()<=3,"company "+str(m.index))
		var span=m.line[2]-m.line[1]
		var blocked = 0
		var gaps = 0
		var radius=b.lane_radius(m.line)
		var length=span+PI*radius
		for j in ceili(length*4.):
			var pose=b.road_pose(m.line,j*.5)
			var floor_hit=b.ground(pose.origin)
			if not floor_hit:
				gaps+=1
				if gaps<4:print("GAP ",m.index," ",pose.origin)
				continue
			pose.origin=floor_hit.position
			var beside=1.14 if m.spec.id=="motorcycle" else m.spec.width*.5
			for side in [beside,0.,-m.spec.width*.5]:
				var start=pose*Vector3(m.spec.extent[0],.57,side)
				var end=pose*Vector3(m.spec.extent[1],.57,side)
				var wall=w.trace(start,end)
				if wall:
					if blocked<4:print("CLIP ",m.index," ",pose.origin," ",wall.position," ",wall.collider.name)
					blocked+=1
		print("SURFACE ",m.index," ",gaps," ",blocked)
		verify(gaps==0 and blocked==0,"outer lane "+str(m.index))
		var valid=true
		for i in 2:
			var start=span+(span+PI*radius)*i
			var previous=b.road_pose(m.line,start-.01)
			for tick in 54:
				var pose=b.road_pose(m.line,start+.1*tick)
				var step=pose.origin-previous.origin
				if step.length()>.101 or step.normalized().dot(pose.basis.x)<.994:valid=false
				previous=pose
		verify(valid,"lane tangent "+str(m.index))
	verify(types.size()==5,"open touring car and sidecar")
	var car=b.motors[7]
	var line=car.line
	await place(w,Vector3(-4,.15,-170),Vector3(-1.65,1.15,-182))
	for j in 125:await process_frame
	print("CLOCK ",car.traffic._now)
	for z in [-146,-166,-186,-206,-225]:
		var hit=b.ground(Vector3(-4,0,z))
		if not hit:continue
		await place(w,hit.position+Vector3.UP*.08,Vector3(1,1.56,z-8))
		for j in 65:await process_frame
		await shot("north"+str(-z))
		aim(w,Vector3(5,1.55,z+6))
		await create_timer(.3).timeout
		await shot("back"+str(-z))
	await place(w,Vector3(-4,.12,-170),Vector3(-1.65,1.15,-180))
	car.travel=-186.-line[1]
	car.speed=5.
	await walk_to(w,Vector2(-1.23,-170))
	aim(w,Vector3(-1.65,1.31,-175))
	verify(await until(func():return car.speed<.02,6.),"yield at crossing")
	var pos=w.to_local(demo.player.global_position)
	var stop=car.car.position
	print("HALT ",pos," ",stop," ",car.signal," ",car.voice.playing," ",car.beam.light_energy)
	verify(car.arm.visible and car.signal=="stop" and car.warned,"driver signals")
	verify(car.voice.playing and car.voice.pitch_scale<.6,"idle")
	verify(stop.distance_to(pos)>car.spec.extent[1]+.7,"bumper room")
	var actual=car.traffic._now
	car.traffic._now={"minute_of_day":720.}
	b.drive(car,0.,pos)
	verify(not car.beam.visible,"day beam off")
	car.traffic._now={"minute_of_day":0.}
	b.drive(car,0.,pos)
	verify(car.beam.visible and car.beam.light_energy>.1 and (-car.beam.basis.z).dot(Vector3.RIGHT)>.94,"dusk beam forward")
	car.traffic._now=actual
	b.drive(car,0.,pos)
	await shot("halt")
	await create_timer(1.2).timeout
	verify(stop.distance_to(car.car.position)<.04,"wait for player")
	var tail=b.motors[car.peers[0]]
	c.pressing.press("Northbound",2,[0,1,2],[0,4,7,9,7])
	verify(await until(func():return c.pressing.stream!=null,8.),"test pressing")
	tail.travel=car.travel-12.
	tail.speed=5.
	verify(await until(func():return tail.speed<.05,5.),"queue behind stopped car")
	var gap=car.travel-tail.travel+car.spec.extent[0]-tail.spec.extent[1]
	verify(tail.queued and gap>1.5 and gap<2.,"queue gap")
	verify(tail.radio and tail.radio.stream==c.pressing.stream and tail.radio.playing,"on air")
	print("HOLD ",gap," ",tail.car.position," ",tail.signal)
	await shot("queue")
	await walk_to(w,Vector2(-4,-170))
	aim(w,Vector3(-1.65,1.25,-172))
	await create_timer(1.).timeout
	verify(car.speed>1. and not car.arm.visible and car.voice.pitch_scale>.6,"resume")
	verify(tail.speed>.25,"second driver resumes")
	await shot("go")
	await create_timer(1.42).timeout
	aim(w,tail.car.position+Vector3.UP*1.3)
	await shot("press")
	tail.travel=125.
	await place(w,Vector3(-4,.1,-147),Vector3(-1.23,1.28,-143))
	car.travel=line[2]-line[1]-4.
	car.speed=3.
	await create_timer(.25).timeout
	verify(car.arm.visible and car.signal=="left","signal turn")
	await shot("signal")
	await create_timer(1.94).timeout
	verify(car.car.position.z>line[2] and car.speed<2.25,"slow round the bend")
	await shot("turn")
	await create_timer(2.6).timeout
	verify(car.car.position.x>1.19 and car.speed>3.,"drive back")
	await shot("returning")
	await place(w,Vector3(0,.1,172),Vector3(0,1.2,182))
	verify(not car.voice.playing and not car.car.visible,"out of range")
	verify(not tail.radio.playing,"no distant radio")
	var sidecar=b.motors[6]
	sidecar.travel=45.
	await create_timer(.42).timeout
	aim(w,Vector3(-1.65,1.17,165.))
	await shot("sidecar")
	verify(sidecar.car.visible and sidecar.voice.playing,"southern motor")

func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_drivers",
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
