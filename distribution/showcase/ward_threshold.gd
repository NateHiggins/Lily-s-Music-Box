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
	var lamps = demo.world.bar_region.get_node("FinaleNeon").get_children()
	verify(lamps.size()==6,"all stage spots")
	stage(street.bar,Vector3(5.14,.16,21.),Vector3(5.14,2.,28.))
	await create_timer(1.4).timeout
	await pair(lamps,"entrance")
	var room=street.bar
	var body=demo.player
	var leaf=street.door.get_node("HingedLeaf")
	var mark=leaf.to_global(Vector3(street.door.lock_x()-.10,1.19,street.door._hinge_offset))
	print("LEAF ",room.to_local(leaf.global_position)," mark ",room.to_local(mark)," normal ",leaf.global_basis.z," state ",street.door.open)
	stage(room,Vector3(5.14,.15,27.55),Vector3(5.14,.8,32.))
	await create_timer(.52).timeout
	for step in [Vector2(5.14,28.08),Vector2(5.14,30.7),Vector2(5.14,33.8)]:
		if not await walk_mark(street,step):
			verify(false,"walk down steps")
			quit(1)
			return
	aim(room,room.to_local(mark))
	await create_timer(.55).timeout
	await shot("approach")
	print("AT DOOR ",room.to_local(body.global_position)," ",demo.gloves.gesture," ",demo.gloves.contact)
	verify(street._near_leaf(),"outside at red leaf")
	await pass_door(street,false)
	verify(demo.bar_scene!=null,"entered room")
	if not demo.bar_scene:return
	await create_timer(1.).timeout
	var bar=demo.bar_scene
	await pair(lamps,"entry")
	var here=body.global_rotation
	var angle=body.camera.rotation
	var actor=bar.actors.get("stacy")
	if is_instance_valid(actor):
		aim(room,room.to_local(actor.global_position)+Vector3.UP*1.1)
		await pair(lamps,"band")
	body.global_rotation=here
	body.camera.rotation=angle
	var threshold=bar.post.threshold
	print("INSIDE ",room.to_local(body.global_position)," threshold ",threshold)
	stage(room,threshold+Vector3(-1.38,.05,0.),threshold+Vector3(.12,1.25,0.))
	await create_timer(.41).timeout
	await shot("inside-approach")
	await pass_door(street,true)
	await shot("outside")
	verify(street.phase==3 and demo.bar_scene==null,"outside again")

func pair(lamps,tag):
	var near_count=0
	for lamp in lamps:
		if lamp.distance_fade_enabled and lamp.global_position.distance_to(demo.player.camera.global_position)<lamp.distance_fade_shadow:near_count+=1
	verify(near_count==6,"full stage shadow range "+tag)
	for j in 2:
		for lamp in lamps:lamp.distance_fade_enabled=j==1
		await create_timer(.42).timeout
		await shot(tag+str(j))


func pass_door(street,leaving):
	var tag="out" if leaving else "in"
	var body=street.player
	var leaf=street.door.get_node("HingedLeaf")
	var direction=street.bar.global_basis.x*(1. if leaving else -1.)
	body.global_rotation.y=atan2(-direction.x,-direction.z)
	body.camera.rotation=Vector3(-.23,0,0)
	await create_timer(.32).timeout
	var initial=leaf.rotation.y
	var already_open=street.door.is_ready_for_passage()
	var span=0.
	var gaze=body.camera.global_basis
	var worst=0.
	var clearance=1.
	var hand=-1
	var contact=0
	var limit=Time.get_ticks_msec()+5100
	Input.action_press("move_forward")
	while (street.phase==4 if leaving else street.phase==3) and Time.get_ticks_msec()<limit:
		await RenderingServer.frame_post_draw
		var angle=absf(angle_difference(initial,leaf.rotation.y))
		if demo.gloves.gesture=="door":
			contact+=1
			var g=demo.gloves
			if g.age>.21:
				var palm=g.camera.unproject_position(g.arms[g.push_hand].palm_position())/Vector2(g.view.size)
				var other=g.camera.unproject_position(g.arms[1-g.push_hand].palm_position())/Vector2(g.view.size)
				clearance=minf(clearance,palm.distance_to(other))
				if hand<0:hand=g.push_hand
				if hand!=g.push_hand:clearance=0.
				worst=maxf(worst,palm.distance_to(g.contact+Vector2(0,.032)))
			if contact in [1,6,10] or angle>span+.16:await shot(tag+str(contact))
			span=maxf(span,angle)
	Input.action_release("move_forward")
	await create_timer(.46).timeout
	print("PASS ",tag," frames ",contact," span ",span," angle ",leaf.rotation.y," pos ",street.bar.to_local(body.global_position))
	if not leaving:
		if already_open:
			verify(contact==0,"open doorway needs no push")
		else:
			print("Door contact deviation ",worst)
			verify(span>.12 and contact>=2,"push follows the moving panel")
			print("PUSH HAND ",hand," separation ",clearance)
			verify(hand>=0 and clearance>.12,"one pushing hand without crowding")
			verify(worst<.04,"push stays registered")
		verify(gaze.z.dot(body.camera.global_basis.z)>.988,"walk keeps gaze")
		var at=street.bar.to_local(body.global_position)
		verify(at.x>2.55 and at.x<3.7 and absf(at.z-34.5)<.42,"inside jamb")
	verify(street.phase==(3 if leaving else 4),tag+" crossed")
	verify(demo.gloves.gesture!="door",tag+" releases")

func walk_mark(street, mark: Vector2, tolerance := .32) -> bool:
	var stop_at := Time.get_ticks_msec() + 12000
	var body = street.player
	var where := Vector3.ZERO
	while Time.get_ticks_msec() < stop_at and is_instance_valid(street):
		where = street.bar.to_local(body.global_position)
		var flat := Vector2(where.x, where.z)
		if mark.distance_to(flat) < tolerance:
			Input.action_release("move_forward")
			print("SHOWCASE WALK reached ",mark," actual ",where)
			return true
		var direction: Vector3 = street.bar.global_basis * Vector3(mark.x-flat.x, 0, mark.y-flat.y)
		body.global_rotation.y = atan2(-direction.x, -direction.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	var hits := []
	for i in body.get_slide_collision_count():
		var contact: KinematicCollision3D = body.get_slide_collision(i)
		hits.append(str(contact.get_collider().get_path()))
	print("SHOWCASE WALK end local ",where," toward ",mark," enabled=",body.is_physics_processing(),
		" paused=",paused," velocity=",body.velocity," hits=",hits," hint=",street.hint.text)
	return not is_instance_valid(street)

func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v3",
				"production_runtime": false,
				"suite": "ward_threshold",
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
