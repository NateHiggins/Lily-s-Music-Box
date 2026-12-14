extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

## Run against the isolated showcase with ORISON_SHOWCASE_QA set.
## Visit all five patrons three times. Stage the second round at seated eye level.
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
	if "window" in folder:
		await key(KEY_F11)
		await create_timer(.36).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	demo._finish_roof(true)
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	await key(KEY_R)
	await create_timer(.5).timeout
	var region=demo.world.bar_region
	var player=demo.player
	for visit in [1,2,3]:
		for who in demo.world.visiting_patrons:
			var a=demo.world.resident_routes[who].actor
			print("SEAT ",who," ",region.to_local(a.global_position))
			var route=demo.world.resident_routes[who]
			var place=route.graph.get_point_position(route._bar_route._approach_id)
			var dir=(place-a.global_position).normalized()
			var at=region.to_local(place+dir*.6)+Vector3.UP*.045
			if who=="lena_ortiz":
				# A turning head is not an aisle marker. Keep all three
				# encounters on the same solid part of the gallery landing.
				at=Vector3(-4.21,.047,33.716)
			var head=bar.post.banter._head(a)
			stage(region,at,region.to_local(head)-Vector3.UP*.38)
			var voice=bar.post.banter
			var original_eye=player.camera.position
			if visit==2:
				# The roaming controller restores standing height every physics tick.
				# Keep the feet at aisle height and lower only the visitor camera.
				await create_timer(.18).timeout
				bar.post.set_physics_process(false)
				physics_frame.connect(bar.post._refresh_prompt)
				player.set_physics_process(false)
				original_eye=player.camera.position
				player.camera.global_position.y=head.y
				player.reset_physics_interpolation()
			aim(region,region.to_local(voice._head(a)))
			await create_timer(.24).timeout
			if visit==1:await shot("idle-"+who)
			if visit==2:verify(absf(head.y-player.camera.global_position.y)<.04,who+" seated height")
			var eye=player.camera.global_position
			print("GAZE ",who," from ",region.to_local(eye)," head ",region.to_local(voice._head(a))," ahead ",voice._torso_facing(a)," target ",voice._looked_at()," front ",voice._from_front(eye,a)," clear ",voice._in_sight(eye,a)," hand ",demo.gloves.gesture)
			var answered=await until(func():return voice.speaking==who,6.)
			if not answered:
				print("MISSED ",who," ",region.to_local(player.camera.global_position)," ",voice._looked_at()," ",voice._dwell," ",voice.speaking)
				await shot("miss-"+who+str(visit))
			verify(answered,who+" answers gaze")
			if answered:
				await create_timer(.52).timeout
				await shot("line"+str(visit)+"-"+who)
				verify(voice._said[who]==visit and voice._strips[who].visible and not bar.post.song_hint.visible,who+" caption "+str(visit))
				print("VOICE ",who," ",visit," ",voice._voice.playing)
				verify(demo.gloves.gesture=="listen" and demo.gloves.speaker==who,who+" listening")
				aim(region,region.to_local(head)-Vector3.UP*.36)
				verify(await until(func():return voice.quiet(),15.),who+" finishes")
				if bar.post.escort and bar.post.escort.speaking():
					verify(demo.gloves.gesture=="listen",who+" listens to Vantry follow-up")
					verify(await until(func():return not bar.post.escort.speaking(),14.),who+" Vantry finishes")
				await create_timer(.19).timeout
				if visit==1:await shot("reply-"+who)
				print("REPLY ",who," ",demo.gloves.gesture," ",demo.gloves.speaker)
				verify(demo.gloves.gesture=="reply" and demo.gloves.speaker==who,who+" reply")
			aim(region,region.to_local(a.global_position)+Vector3.UP*.24)
			await create_timer(.4).timeout
			if visit==1:await shot("feet-"+who)
			if visit==3:
				aim(region,region.to_local(voice._head(a)))
				await create_timer(.25).timeout
				verify(voice._looked_at()!=who and voice.aimed_name()!=voice.PEOPLE[who].name,who+" exhausted")
			if visit==2:
				player.camera.position=original_eye
				physics_frame.disconnect(bar.post._refresh_prompt)
				bar.post.set_physics_process(true)
			player.set_physics_process(true)
	var spare=region.destination.get_node("Navigation/main_aisle_c")
	stage(region,region.to_local(spare.global_position)+Vector3.UP*.045,Vector3(-1.7,-1.32,37.5))
	var receipt := FileAccess.open(folder+"/replies.json",FileAccess.WRITE)
	if receipt:
		receipt.store_string(JSON.stringify(checks,"  "))
		receipt.close()
	quit(failures)
func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())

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
