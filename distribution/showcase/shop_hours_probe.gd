extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Walk from the staged street approach. Use "wet" in the QA folder name
# for rain and the after-hours circuit. Otherwise exercise open shops.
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
	if "wet" in folder:
		for idx in demo._stops.size():
			if demo._stops[idx].title=="Rain":
				demo._visit_stop(idx,true)
				break
		await create_timer(4.).timeout
	demo._finish_roof(false)
	await create_timer(5.8).timeout
	var street=demo.street_scene
	var bar=street.bar
	var player=demo.player
	stage(bar,Vector3(13.8,.09,21.),Vector3(14,2.4,28.))
	await create_timer(.75).timeout
	await shot("entrance")
	stage(bar,Vector3(14,.09,25.7),Vector3(14,1.65,36))
	await create_timer(.5).timeout
	for x in [12.7,15.3,14.]:
		stage(bar,Vector3(x,.09,25.7),street.gateway+Vector3(0,1.61,3.))
		await create_timer(.34).timeout
		await shot("initial"+str(int(x)))
	verify(demo.orchestra.raining==("wet" in folder),"weather matches")

	await walk(bar,player,1)
	var passage=root.find_child("StreetGallery",true,false).get_parent()
	var hall=demo.bar_scene.post.encore
	var gallery=hall.frontage
	var hours=passage.finish.hours_director
	hours.set_process(false)
	var night="wet" in folder
	hours.apply_for_minute(181. if night else 750.)
	await physics_frame
	var list=[]
	for item in gallery.signs:
		var label=item[0]
		var at=passage.to_local(label.global_position)
		if label.text!=item[1].sign_text or absf(at.x-14.)>4.:continue
		list.append([at,item])
	list.sort_custom(func(a,b):return a[0].z<b[0].z)
	verify(list.size()==11,"eleven signs")
	var seen=[]
	for pair in list:
		var at=pair[0]
		var label=pair[1][0]
		var shop=pair[1][1]
		var title=shop.sign_text
		var goal=clampf(at.z,40.6,56.25)
		player.global_rotation.y=passage.global_rotation.y+PI
		player.camera.rotation.x=0.
		Input.action_press("move_forward")
		var deadline=Time.get_ticks_msec()+4000
		while passage.to_local(player.global_position).z<goal-.12 and Time.get_ticks_msec()<deadline:await physics_frame
		Input.action_release("move_forward")
		await create_timer(.19).timeout
		aim(passage,at)
		await create_timer(.29).timeout
		var offered=hall.post.hint.text
		await key(KEY_E)
		await create_timer(.16).timeout
		var actual=hall.post.hint.text
		print("SHOP ",title," at ",at," from ",passage.to_local(player.global_position)," offer ",offered," result ",actual)
		var state="NIGHT SERVICE" if title=="HARDWARE PAINT" else "CLOSED"
		if not night:state="OPEN"
		verify(title in offered and "Read " in offered and title in actual and state in actual and gallery.inspected==label and hall.counter.mode<0,title)
		seen.append(title)
		await shot(title.to_lower().replace(" ","_"))
	verify(seen.size()==11 and "LUNCHEONETTE" in seen and "MODEL LAUNDRY" in seen,"directory included")
	await create_timer(3.).timeout
	verify("Read " in hall.post.hint.text,"release")
	quit(failures)
func walk(bar,p,dir):
	p.global_rotation.y=bar.global_rotation.y+(PI if dir==1 else 0.)
	p.camera.rotation=Vector3(-.07,0,0)
	var last=p.global_position
	var maximum=0.
	var seen=[]
	Input.action_press("move_forward")
	var limit=Time.get_ticks_msec()+11000
	while Time.get_ticks_msec()<limit:
		await physics_frame
		maximum=maxf(maximum,p.global_position.distance_to(last))
		last=p.global_position
		var loc=bar.to_local(last)
		if int(loc.z) not in seen:
			seen.append(int(loc.z))
			print("WALK ",dir," ",loc," ",p.velocity)
			if int(loc.z) in [27,28,29,30,32,34,36,38,40]:await shot(("in" if dir>0 else "out")+str(int(loc.z)))
			if int(loc.z)==32:
				Input.action_release("move_forward")
				await create_timer(.3).timeout
				aim(bar,Vector3(14.-dir*3.,1.68,33.))
				await create_timer(.4).timeout
				await shot("exhibit"+str(dir))
				p.global_rotation.y=bar.global_rotation.y+(PI if dir==1 else 0.)
				p.camera.rotation=Vector3(-.07,0,0)
				Input.action_press("move_forward")
			last=p.global_position
		if dir>0 and loc.z>40.6 or dir<0 and loc.z<26.:break
	Input.action_release("move_forward")
	print("ENDWALK ",dir," ",bar.to_local(p.global_position)," max ",maximum)
	await shot("end"+str(dir))
	verify(maximum<.4,"no jump "+str(dir))
	verify((bar.to_local(p.global_position).z>40. if dir>0 else bar.to_local(p.global_position).z<26.1),"cross "+str(dir))
	await create_timer(.6).timeout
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
