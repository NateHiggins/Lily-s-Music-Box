extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

## Arcade-first route, then the lounge and both bar inspections. Stage
## approach positions only. Use the regular input and attention handlers.
## Put "window" in the QA directory name for the simulated pad route.
var pad_mode := false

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

func pad(btn):
	var event=InputEventJoypadButton.new()
	event.button_index=btn
	event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
	await process_frame

func use() -> void:
	if pad_mode: await pad(JOY_BUTTON_A)
	else: await key(KEY_E)

func close_view() -> void:
	if pad_mode: await pad(JOY_BUTTON_B)
	else: await key(KEY_ESCAPE)

func run() -> void:
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script()==null:quit(3);return
	if not await until(func()->bool: return demo.get("ready_for_input")==true,300): quit(3); return
	pad_mode="window" in folder
	if pad_mode:
		await key(KEY_F11)
		await create_timer(.5).timeout
	verify((DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED)==pad_mode,"screen mode")
	demo._finish_roof(true)
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	var hall=bar.post.encore
	var crit=bar.post.creatures
	var point=hall.to_local(crit.target_position(crit.TARDI))
	verify(point.distance_to(Vector3(11.84,0,45.47))<.72,"Tardi in arcade")
	print("TARDI POSITION ",point," home ",demo.world.bar_region.to_local(crit.specimen_floor))
	stage(hall,Vector3(13.65,.05,45.18),point)
	await create_timer(.36).timeout
	aim(hall,hall.to_local(crit.target_position(crit.TARDI)))
	await create_timer(.18).timeout
	await shot("hall-aim")
	if crit.aim_target()==crit.TARDI:
		await use()
		await create_timer(.46).timeout
		await shot("hall-macro")
		for step in 3:
			await create_timer(1.65).timeout
			await shot("macro"+str(step))
		verify(crit.is_open(),"arcade macro")
		if crit.is_open():await close_view()
		verify(not crit.is_open() and demo.player.is_physics_processing(),"left arcade macro")
	else:verify(false,"arcade aim")
	if pad_mode:await pad(JOY_BUTTON_B)
	else:await key(KEY_R)
	await create_timer(.5).timeout
	var region=demo.world.bar_region
	var player=demo.player
	await create_timer(3.).timeout
	verify(region.to_local(crit.target_position(crit.TARDI)).distance_to(crit.TARDI_FLOOR)<.72,"Tardi returned to bar")
	var voice=bar.post.banter
	var who="juno_kells"
	var actor=voice._body(who)
	if not actor: quit(6);return
	var head=region.to_local(voice._head(actor))
	stage(region,Vector3(2.17,-2.56,31.62),head)
	var heard=await until(func()->bool:return voice.speaking==who,8.)
	verify(heard,"Juno answered")
	print("JUNO ",head," speaking ",voice.speaking," gesture ",demo.gloves.gesture)
	await create_timer(.57).timeout
	await shot("greeting")
	aim(region,Vector3(3.23,-1.96,31.55))
	await create_timer(.42).timeout
	await shot("tray")
	var tray=bar.ink_band.get_node_or_null("RunawayCoaster")
	await create_timer(1.35).timeout
	await shot("stray")
	aim(region,Vector3(3.32,-1.828,31.658))
	verify(tray!=null and tray.mat.position.z>.04,"coaster follows")
	await until(func()->bool:return voice.quiet(),13.)
	await create_timer(.21).timeout
	await shot("reply")
	print("HAND REPLY ",demo.gloves.gesture," ",demo.gloves.speaker)
	await create_timer(.34).timeout
	await shot("slide")
	await create_timer(1.42).timeout
	await shot("rest")
	verify(tray!=null and not tray.mitt.visible and tray.mat.position.z==0.,"tray squared")
	verify(voice.quiet() and not voice._prior.has(who),"attention released")
	stage(region,Vector3(2.25,-2.56,32.65),Vector3(3.29,-1.96,31.55))
	await create_timer(.61).timeout
	await shot("reverse")
	var c=bar.post.creatures
	for kind in [c.TARDI,c.CELL]:
		var at=region.to_local(c.target_position(kind))
		print("TARGET ",kind," ",at)
		if not at.is_finite():verify(false,"missing "+kind);continue
		stage(region,Vector3(at.x,-2.74,at.z-1.54),at)
		await create_timer(.58).timeout
		aim(region,region.to_local(c.target_position(kind)))
		await create_timer(.15).timeout
		var title="tardi" if kind==c.TARDI else "cell"
		await shot(title+"-aim")
		verify(c.aim_target()==kind,title+" aim")
		var lamp=player.lamp_is_enabled()
		var fov=player.camera.fov
		await use()
		await create_timer(.7).timeout
		await shot(title)
		verify(c.focused==kind and demo.gloves.gesture=="inspect",title+" inspect")
		if c.is_open():await close_view()
		await create_timer(.48).timeout
		verify(not c.is_open() and player.is_physics_processing() and player.lamp_is_enabled()==lamp and absf(fov-player.camera.fov)<.1,title+" released")
		await shot(title+"-out")
		aim(region,region.to_local(c.target_position(kind)))
		await create_timer(.13).timeout
		await use()
		await create_timer(.2).timeout
		verify(c.focused==kind,title+" reopened")
		if c.is_open():await close_view()
		await create_timer(.32).timeout
		verify(player.is_physics_processing() and demo.gloves.gesture!="inspect",title+" hands free")
	var receipt := FileAccess.open(folder+"/lounge.json",FileAccess.WRITE)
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

func move(action,seconds):
	Input.action_press(action)
	await create_timer(seconds).timeout
	Input.action_release(action)
	await physics_frame
