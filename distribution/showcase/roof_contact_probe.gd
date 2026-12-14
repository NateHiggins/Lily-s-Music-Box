extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run with a fresh profile. Stage weather and camera positions, then exercise live input.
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
	var deck=demo.orchestra.deck
	var rack=deck.lead
	var gloves=demo.gloves
	var player=demo.player
	var mark=Vector3(1.705,.54,0)
	var pose=player.global_transform
	var eye=player.camera.transform
	var rain=-1
	for i in demo._stops.size():
		if demo._stops[i].title=="Rain":rain=i
	if rain<0:quit(6);return
	player.camera.look_at(demo._bot.global_position)
	await key(KEY_E)
	await create_timer(.28).timeout
	await shot("menu")
	verify(demo._roof_panel.visible,"Vantry opens panel")
	demo._sky_picker.grab_focus()
	demo._sky_picker.select(rain)
	await key(KEY_ENTER)
	await create_timer(.33).timeout
	await shot("press")
	verify(not demo._roof_panel.visible and gloves.gesture=="wind","selection starts winding")
	verify(await until(func():return demo._travel_age>=0.,4.),"Vantry releases Enter")
	for n in 6:
		await create_timer(.12).timeout
		await shot("wind"+str(n))
		if n==2:check_grip("wind")
	verify(await until(func():return demo._sky_index==rain and demo._travel_age<0.,5.),"rain arrives")
	await create_timer(2.).timeout
	await shot("rain")
	check_grip("umbrella")
	stage(rack,Vector3(1.705,.04,2.1),mark)
	await create_timer(.4).timeout
	await shot("stand")
	verify(deck.cover<.05,"no shelter at distance")
	var pool=rack.find_child("BlinkPool",true,false)
	var lids=pool.get_node("Lids")
	var drip=pool.get_node("Drip")
	aim(rack,rack.to_local(pool.global_position))
	verify(await until(func():return pool.visible and lids.scale.z<.5,3.),"drop makes puddle blink")
	await shot("blink")
	verify(await until(func():return not drip.visible and lids.scale.z>1.,3.),"eyes reopen after impact")
	await shot("awake")
	aim(rack,mark)
	Input.action_press("move_forward")
	await until(func():return deck.cover>.16,1.3)
	Input.action_release("move_forward")
	await shot("reach")
	aim(rack,mark)
	await create_timer(.63).timeout
	await shot("shelter")
	verify(deck.cover>.96,"cups sheltered")
	var covered=true
	var start=deck.age
	while deck.age-start<1.8:
		await process_frame
		covered=covered and pool.visible and lids.scale.z>.99 and not drip.visible
	verify(covered,"umbrella stops the blink")
	var runs=[0,0]
	var error_px=0.
	var airborne=0
	var duration=deck.age
	while deck.age-duration<1.22:
		await RenderingServer.frame_post_draw
		for j in deck.runoff_beads.size():
			var bead=deck.runoff_beads[j]
			if not bead.visible:continue
			if deck.births[j]==deck.age:
				var edge=gloves.prop_transform*Vector2(-81. if j%2 else 81.,-94.)
				error_px=maxf(error_px,edge.distance_to(player.camera.unproject_position(bead.global_position)))
				runs[j%2]+=1
			elif bead.position.y<deck.launches[j].y-.06:airborne+=1
	print("RIBS ",runs," drift pixels ",error_px," falling ",airborne)
	verify(runs.min()>=2 and error_px<2. and airborne>3,"both ribs shed world droplets")
	for patch in deck.wet_marks:
		print("MARK ",patch.position," alpha ",patch.modulate.a)
		verify(patch.visible and patch.modulate.a>.8,"water reaches deck")
	await shot("drain")
	var worst=0.
	for step in 18:
		aim(rack,mark+Vector3(.19*sin(step*.45),.035*cos(step*.45),0))
		await RenderingServer.frame_post_draw
		var p=gloves.prop_anchor/Vector2(root.get_visible_rect().size)
		var target=player.camera.unproject_position(rack.to_global(mark))/root.get_visible_rect().size
		var error=(p-target-Vector2(0,.036)).length()
		worst=maxf(worst,error)
		if step%5==2:
			print("REGISTER ",p," ",target," cover ",deck.cover," err ",error)
			await shot("pan"+str(step))
	print("PEAK ",worst)
	verify(worst<.009,"pan stays on shaft target")
	var before=deck.release_at
	aim(rack,mark+Vector3(.86,0,0))
	await create_timer(.28).timeout
	await shot("release")
	verify(deck.cover<.1 and deck.release_at>before,"runoff on exit")
	aim(rack,Vector3(1.705,-.1,.34))
	await create_timer(.36).timeout
	await shot("patches")
	verify(deck.glints.all(func(item):return item.visible),"both reflections")
	verify(deck.airborne==0 and deck.wet_marks.all(func(item):return item.visible),"marks outlast rain off ribs")
	await create_timer(1.95).timeout
	await shot("drying")
	verify(deck.glints.all(func(item):return not item.visible),"reflections clear")
	verify(deck.wet_marks.all(func(item):return not item.visible),"marks evaporate")
	aim(rack,mark)
	await create_timer(.55).timeout
	verify(deck.cover>.93,"immediate reuse")
	for idx in demo._stops.size():
		if demo._stops[idx].title=="Snow":
			demo._visit_stop(idx,true)
			break
	await create_timer(.78).timeout
	await shot("snow")
	verify(not pool.visible,"dry roof clears eyes and drip")
	verify(deck.airborne==0 and deck.wet_marks.all(func(item):return not item.visible),"no runoff in snow")
	verify(deck.cover==0. and gloves.gesture=="catch" and gloves.prop_action=="","catch clears umbrella")
	player.global_transform=pose
	player.camera.transform=eye
	player.velocity=Vector3.ZERO
	player.reset_physics_interpolation()
	for id in ["tornado","Hail","Thunderstorm","Coastal cyclone"]:
		for idx in demo._stops.size():
			var stop=demo._stops[idx]
			if stop.title==id or stop.get("id","")==id:
				demo._visit_stop(idx,true)
				await create_timer(.51).timeout
				print("WEATHER ",id," ",gloves.gesture," rain ",deck.rain)
				await shot(id.replace(" ","-"))
				verify(gloves.gesture==("shield" if id=="tornado" else "umbrella"),id+" reaction")
				break
	var weather_mask=player.camera.cull_mask
	demo._set_scope(true)
	verify(not player.camera.get_cull_mask_value(19),"no camera rain in optics")
	await create_timer(.67).timeout
	await shot("lens")
	for i in 7:await key(KEY_RIGHT)
	await create_timer(.33).timeout
	await shot("near")
	verify(player.camera.fov==3. and gloves.gesture=="lens","maximum magnification")
	for i in 11:await pad(JOY_BUTTON_LEFT_SHOULDER)
	await create_timer(.32).timeout
	await shot("far")
	verify(player.camera.fov==28. and gloves.gesture=="lens","minimum magnification")
	await pad(JOY_BUTTON_B)
	await create_timer(.54).timeout
	await shot("returned")
	verify(player.camera.cull_mask==weather_mask,"scope restores precipitation")
	verify(not demo._scoping and gloves.gesture=="umbrella","cannot strand lens")
	var file=FileAccess.open(folder+"/roof.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(checks,"  "))
	file.close()
	quit(failures)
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
