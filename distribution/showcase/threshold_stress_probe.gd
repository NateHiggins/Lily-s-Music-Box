extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Staged wet street start. No screenshots or file output during timed windows.
var last_us:=0
var intervals:=PackedInt64Array()
var active:=false
func sample():
	var now=Time.get_ticks_usec()
	if active:intervals.append(now-last_us)
	last_us=now

func report(tag):
	active=false
	if intervals.is_empty():return
	intervals.sort()
	var n=intervals.size()
	var slow=0
	for x in intervals:
		if x>50000:slow+=1
	print("TIMING ",tag," n ",n," median ",intervals[n>>1]/1000.," p95 ",intervals[int(n*.95)]/1000.," max ",intervals[-1]/1000.," over50 ",slow," nodes ",get_node_count()," resources ",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)," orphans ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	intervals.clear()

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
	await shot("roof")
	verify(demo.player.camera.current and demo.player.is_physics_processing() and demo.roof_active,"roof control")
	for idx in demo._stops.size():
		if demo._stops[idx].title=="Rain":
			demo._visit_stop(idx,true)
			break
	await create_timer(4.).timeout
	demo._finish_roof(false)
	await create_timer(5.8).timeout
	var street=demo.street_scene
	var bar=street.bar
	var p=demo.player
	var arch=street.gateway
	stage(bar,arch+Vector3(0,.09,-1.8),arch+Vector3(0,1.48,6.))
	await create_timer(.65).timeout
	var mask=p.camera.cull_mask
	print("CONFIG ",DisplayServer.window_get_size()," ",DisplayServer.window_get_mode()," ",demo.orchestra.raining," ",arch)
	verify(street.phase==3 and demo.orchestra.raining,"wet start")
	process_frame.connect(sample)
	await process_frame
	active=true
	await create_timer(1.5).timeout
	report("street")
	var venue=demo.parked_bar
	var resident=venue.post.resident_hall
	verify(is_instance_valid(resident),"ready before first entrance")
	for lap in 7:
		for enter in [true,false]:
			var tag=("in" if enter else "out")+str(lap)
			p.global_rotation.y=bar.global_rotation.y+(PI if enter else 0.)
			p.camera.rotation=Vector3.ZERO
			await process_frame
			await process_frame
			var previous=p.global_position
			var peak=0.
			var limit=Time.get_ticks_msec()+4200
			active=true
			Input.action_press("move_forward")
			while Time.get_ticks_msec()<limit and street.phase!=(4 if enter else 3):
				await process_frame
				peak=maxf(peak,previous.distance_to(p.global_position))
				previous=p.global_position
			Input.action_release("move_forward")
			if lap==5:
				await pad(JOY_BUTTON_START)
				await create_timer(.18).timeout
				verify(paused,"pause "+tag)
				if paused:await key(KEY_ESCAPE)
				verify(not paused,"resume "+tag)
			await create_timer(.38).timeout
			report(tag)
			print("CROSS ",tag," step ",peak," local ",bar.to_local(p.global_position)," mask ",p.camera.cull_mask," fov ",p.camera.fov)
			var valid=street.phase==(4 if enter else 3) and (demo.bar_scene!=null)==enter
			verify(valid,"cross "+tag)
			if not valid:await shot("lost-"+tag);quit(4);return
			verify(peak<.5 and p.is_physics_processing() and absf(p.camera.fov-76.)<.1 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"motion "+tag)
			if enter:
				verify(is_instance_valid(resident) and resident==venue.post.encore,"same cabinets "+tag)
				verify(venue==demo.bar_scene and venue.post.encore!=null and not p.camera.get_cull_mask_value(19),"same hall "+tag)
			else:
				verify(mask==p.camera.cull_mask,"street mask "+tag)
			if lap==6:await shot(tag)
	quit(failures)

func pad(button):
	var event=InputEventJoypadButton.new()
	event.button_index=button
	event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
	await process_frame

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
