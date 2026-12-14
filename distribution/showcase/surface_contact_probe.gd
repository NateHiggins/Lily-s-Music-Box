extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run with a fresh profile. Stage approaches, then turn through each hold and release.
func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok: failures += 1

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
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
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script()==null:quit(3);return
	if not await until(func()->bool: return demo.get("ready_for_input")==true,300): quit(3); return
	verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN,"full screen by default")
	if "window" in folder:
		await key(KEY_F11)
		await create_timer(.5).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	var deck=demo.world.adapter.root
	await check(deck,Vector3(4.,19.27,-7.),Vector3.RIGHT,1.,"floor",false)
	await check(deck,Vector3(4.,19.27,-11.50),Vector3.FORWARD,1.,"south")
	await check(deck,Vector3(4.,19.27,10.80),Vector3.BACK,1.,"north")
	for x in [14.8,-14.8]:
		var feet=Vector3(x,19.27,-5.)
		await check(deck,feet,Vector3(signf(x),0,0),1.0,"rail"+str(int(x)))
	demo._finish_roof(true)
	await create_timer(1.6).timeout
	var room=demo.bar_scene.post.encore
	for z in [40.,44.,47.]:
		for side in [-1]:
			var start=room.to_global(Vector3(14.,1.46,z))
			var ray=PhysicsRayQueryParameters3D.create(start,start+room.global_basis.x*side*4.1,1,[demo.player.get_rid()])
			var hit=room.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty():verify(false,"no glass");continue
			var spot=room.to_local(hit.position)
			print("SHOP ",spot," ",hit.collider.get_path())
			if hit.collider:
				await check(room,Vector3(spot.x+.56,.04,z),Vector3.LEFT,.09,"shop"+str(int(z)),z!=44.)
	await key(KEY_R)
	await create_timer(.55).timeout
	room=demo.world.bar_region
	for spot in [Vector3(-11.14,-2.75,33.56),Vector3(3.33,-2.75,35.92),Vector3(-11.16,-2.75,30.5)]:
		await check(room,spot,Vector3(signf(spot.x),0,0),.08,"wood"+str(int(spot.z)))
	var output=FileAccess.open(folder+"/surfaces.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(checks,"  "))
	output.close()
	quit(failures)

func check(room,at,dir,pitch,tag,expect=true):
	var body=demo.player
	var eye=body.camera
	var g=demo.gloves
	stage(room,at,at+dir+Vector3.UP*1.57)
	eye.rotation.x=-pitch
	await create_timer(.65).timeout
	var origin=eye.global_position
	var ray=eye.project_ray_normal(eye.get_viewport().get_visible_rect().size*Vector2(.64,.61))
	var query=PhysicsRayQueryParameters3D.create(origin,origin+ray*2.,1,[body.get_rid()])
	var hit=room.get_world_3d().direct_space_state.intersect_ray(query)
	print("TEST ",tag," ",room.to_local(body.global_position)," ",g.gesture," ",hit.collider.get_path() if hit else "none"," d ",origin.distance_to(hit.position) if hit else -1)
	await shot(tag)
	if not expect:
		verify(g.gesture!="brace" and not g.pin.is_finite(),tag+" ignored")
		return
	verify(g.gesture=="brace" and g.pin.is_finite(),tag+" reachable")
	if tag.begins_with("shop"):
		verify(not hit.is_empty() and "glazing" in str(hit.collider.get_path()),tag+" glass collider")
	if room==demo.world.adapter.root:
		verify(g.coping_contact and absf(room.to_local(g.pin).y-19.46)<.01,tag+" actual coping")
	if g.gesture=="brace":
		var held=g.pin
		body.global_rotation.y+=.11
		await create_timer(.28).timeout
		var palm=g.camera.unproject_position(g.arms[1].palm_position())/Vector2(g.view.size)
		print("HOLD ",tag," pin ",held.distance_to(g.pin)," offset ",palm.distance_to(g.contact))
		verify(held.distance_to(g.pin)<.001 and palm.distance_to(g.contact)<.025,tag+" registered")
		await shot(tag+"turn")
	body.global_rotation.y+=PI
	await create_timer(.3).timeout
	verify(g.gesture!="brace" and not g.pin.is_finite(),tag+" release")

func stage(parent,at,target):
	demo.player.global_position=parent.to_global(at)
	demo.player.velocity=Vector3.ZERO
	demo.player.reset_physics_interpolation()
	aim(parent,target)

func aim(parent,target):
	var body=demo.player
	var dir=parent.to_global(target)-body.camera.global_position
	body.global_rotation.y=atan2(-dir.x,-dir.z)
	body.camera.rotation=Vector3(atan2(dir.y,Vector2(dir.x,dir.z).length()),0,0)

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())
