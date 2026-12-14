extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run against the full five-guest showcase bill in a fresh profile without display flags.
# Stage each hold for visual review, then sample the live show's beat map.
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
	demo.pause_card.present()
	demo.pause_card.open_controls(false)
	await create_timer(.4).timeout
	await shot("settings")
	demo.pause_card.display_button.pressed.emit()
	await create_timer(.55).timeout
	verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed from settings")
	var saved=ConfigFile.new()
	verify(saved.load("user://showcase_controls.cfg")==OK and not saved.get_value("display","fullscreen",true),"window preference saved")
	await key(KEY_F11)
	await create_timer(.5).timeout
	verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN,"F11 returns to full screen")
	demo.pause_card._back()
	demo.pause_card.dismiss()
	var home=demo.player.global_transform
	var home_eye=demo.player.camera.transform
	var instrument=demo.orchestra.deck.lead
	stage(instrument,Vector3(0,.04,2.2),Vector3(0,1.25,0))
	await create_timer(.44).timeout
	await move("move_forward",1.15)
	print("CLEARANCE ",instrument.to_local(demo.player.global_position))
	verify(instrument.to_local(demo.player.global_position).z>.91,"keyboard clearance")
	await shot("at-keys")
	demo.player.global_transform=home
	demo.player.camera.transform=home_eye
	demo.player.velocity=Vector3.ZERO
	demo.player.reset_physics_interpolation()
	for stop in demo._stops.size():
		if demo._stops[stop].title=="Rain":
			demo._visit_stop(stop,true)
			break
	await create_timer(3.).timeout
	await shot("umbrella")
	check_grip("umbrella")
	stage(instrument,Vector3(1.705,.04,2.1),Vector3(1.705,.54,0))
	await create_timer(.45).timeout
	await move("move_forward",.36)
	aim(instrument,Vector3(1.705,.54,0))
	await create_timer(1.).timeout
	await shot("cups")
	verify(demo.orchestra.deck.cover>.9,"cup rack within reach")
	demo.player.global_transform=home
	demo.player.camera.transform=home_eye
	demo.player.velocity=Vector3.ZERO
	demo.player.reset_physics_interpolation()
	demo._set_scope(true)
	await create_timer(.72).timeout
	await shot("lens")
	demo._set_scope(false)
	demo._travel_waiting=true
	await create_timer(.75).timeout
	await shot("watch")
	check_grip("wind")
	demo._travel_waiting=false
	demo._finish_roof(false)
	await create_timer(5.4).timeout
	demo.street_scene.zoom=true
	await create_timer(.79).timeout
	await shot("inspect")
	check_grip("inspect")
	demo.street_scene.zoom=false
	var street=demo.street_scene
	stage(street.bar,street.gateway+Vector3(0,.19,-2.),street.gateway+Vector3(0,1.72,3.))
	await create_timer(.62).timeout
	await shot("threshold")
	demo.player.global_position=demo.street_scene.bar.to_global(demo.street_scene.gateway+Vector3(0,.19,-.41))
	demo.street_scene._enter()
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	var counter=bar.post.encore.counter
	for slot in [0,1,2,3,4,5,6,7,8]:
		counter.open(slot)
		await create_timer(.55).timeout
		await shot("controls"+str(slot))
		counter.close()
		await process_frame
	var hall=demo.orchestra.hall
	var player=demo.player
	player.global_position=hall.to_global(Vector3(13.41,.04,45.67))
	var dir_chair=hall.to_global(Vector3(11.86,.64,46.34))-player.camera.global_position
	player.global_rotation.y=atan2(-dir_chair.x,-dir_chair.z)
	player.camera.rotation=Vector3(atan2(dir_chair.y,Vector2(dir_chair.x,dir_chair.z).length()),0,0)
	await create_timer(2.35).timeout
	await key(KEY_E)
	await create_timer(.35).timeout
	await shot("chair")
	await key(KEY_R)
	await create_timer(.5).timeout
	for thing in [bar.post.pool,bar.post.darts]:
		thing._open()
		await create_timer(.72).timeout
		await shot("cue" if thing==bar.post.pool else "dart")
		thing.put_down()
		await process_frame
	var papers=bar.post.readables
	var eye=demo.player.camera
	var back=eye.global_transform
	demo.player.set_physics_process(false)
	for page in papers.anchors:
		eye.global_transform=page.global_transform*Transform3D(Basis.IDENTITY,Vector3.BACK*.52)
		papers.interact()
		await create_timer(.67).timeout
		await shot("page"+str(papers.current))
		if papers.is_open():papers._close()
	eye.global_transform=back
	demo.player.set_physics_process(true)
	await create_timer(.5).timeout
	for id in ["pull_up_a_chair"]:
		for step in 12:
			if bar.show_id==id: break
			await key(KEY_T)
		verify(bar.show_id==id and bar.post.can_start_song(),id+" selected")
		if bar.show_id!=id: break
		var t=bar.session._transport
		await key(KEY_F)
		if not await until(func():return bar.act==bar.Act.LIVE,65):
			verify(false,id+" live")
			await shot("fault-"+id)
			break
		var camera = Camera3D.new()
		root.add_child(camera)
		camera.cull_mask = bar.director.cull_mask
		camera.near=.015
		camera.fov=60.
		for who in ["cam_ortiz","peter_wren"]:
			if not bar.audience_motion.rows.has(who):
				verify(false,who+" missing from test bill")
				continue
			var row=bar.audience_motion.rows[who]
			var count=11 if who=="cam_ortiz" else 27
			var mark=bar.session._feel.beats[count]
			t._player.seek(mark)
			await create_timer(1.47).timeout
			for i in 5:
				var actor=row.actor
				var aim=actor.global_position+Vector3.UP*1.01
				var dir=row.home.basis.z if row.has("home") else actor.global_basis.z
				camera.global_position=aim+dir.rotated(Vector3.UP,-.23)*1.93+Vector3.UP*.29
				camera.look_at(aim)
				camera.make_current()
				await process_frame
				await shot(who+str(i))
				print("DANCE ",who," rise ",row.layer.rise," beat ",row.layer.count," at ",bar.room.to_local(actor.global_position)," seat ",actor.bar_seat_blend_amount())
				await create_timer(.14).timeout
			verify(row.layer.rise>.9,who+" takes floor")
		t._player.seek(bar.session._feel.beats[43])
		await create_timer(1.85).timeout
		for who in bar.audience_motion.rows:
			var row=bar.audience_motion.rows[who]
			verify(row.layer.rise==0. and not row.has("home") and row.actor._loop_seated(),who+" seated")
		for who in bar.audience_motion.rows:
			var skin=bar.audience_motion.rows[who].actor.cast_body.skeleton
			var aim=skin.to_global(skin.get_bone_global_pose(skin.find_bone("Neck")).origin)-Vector3.UP*.23
			camera.global_position=aim+skin.global_basis.z.normalized().rotated(Vector3.UP,-.24)*1.34+Vector3.UP*.22
			camera.look_at(aim)
			camera.make_current()
			await process_frame
			await shot(who+"-return")
		quit(failures)
		return
func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())

func check_grip(expected: String) -> void:
	var gloves=demo.gloves
	var error=absf(angle_difference(gloves.roll[1],1.4-PI))
	verify(gloves.gesture==expected and error<.13,expected+" turns palm toward upright handle")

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

func move(action,seconds):
	Input.action_press(action)
	await create_timer(seconds).timeout
	Input.action_release(action)
	await physics_frame
