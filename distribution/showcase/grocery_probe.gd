extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

## Scripted V3 grocery regression. Use the isolated QA player with
## ORISON_SHOWCASE_QA pointing to a writable evidence directory.
## Stage approaches, accelerate sleep and the train, then use input events.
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

func mouse_button(btn):
	var event=InputEventMouseButton.new()
	event.button_index=btn
	event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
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

func trigger(value: float):
	var e=InputEventJoypadMotion.new()
	e.axis=JOY_AXIS_TRIGGER_RIGHT
	e.axis_value=value
	Input.parse_input_event(e)
	await process_frame
	await physics_frame

func run() -> void:
	if not current_scene:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
	demo = current_scene
	if demo.get_script()==null:quit(3);return
	if not await until(func()->bool: return demo.get("ready_for_input")==true,300): quit(3); return
	if "window" in folder:
		await key(KEY_F11)
		await create_timer(.8).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	if "wet" in folder:
		for idx in demo._stops.size():
			if demo._stops[idx].title=="Rain":
				demo._visit_stop(idx,true)
				break
		await create_timer(4.).timeout
	demo._finish_roof(false)
	await create_timer(5.8).timeout
	var street=demo.street_scene
	var player=demo.player
	var shop=demo.world.exterior_cell.instance_node("SHOP_BODEGA")
	var g=street.grocery
	print("PHYSICAL PADS ",Input.get_connected_joypads())
	await shot("landing")
	var lateral=player.global_basis.x.dot(street.bar.to_global(g.front)-player.global_position)
	verify(("Turn left" if lateral<0 else "Turn right") in street.hint.text,"correct bearing at landing")
	await trigger(.81)
	verify(street.zoom and street.pad_hints,"trigger zoom")
	await trigger(.31)
	verify(street.zoom,"trigger hysteresis")
	await trigger(.12)
	verify(not street.zoom,"trigger release")
	await trigger(.86)
	street._pad_changed(street.zoom_pad,false)
	verify(not street.zoom,"disconnect releases zoom")
	var blocked := 0
	for mesh in shop.find_children("*","MeshInstance3D",true,false):
		if mesh.visible and str(mesh.get_meta("authored_record_id","")).begins_with("counter_scale_"):
			blocked+=1
	verify(blocked==0,"old scale retired")
	verify(g.find_children("Provisions_*","MeshInstance3D",true,false).size()==6,"six provisions batches")
	await place(shop,Vector3(.32,.07,-2.25),g.till.position)
	await shot("before")
	await place(shop,Vector3(-.04,.06,-1.8),Vector3(1.9,1.15,-2.12))
	await shot("provisions")
	await place(shop,Vector3(.35,.06,-1.3),Vector3(1.38,1.39,-1.42))
	await shot("sentinel")
	await key(KEY_E)
	await create_timer(.36).timeout
	await shot("crank")
	verify(g.firing>0. and g.gum.visible,"Gus clue")
	await place(shop,Vector3(.32,.07,-2.25),g.till.position)
	verify(g.inside and g.action=="counter","counter targeted")
	await trigger(.9)
	await mouse_button(MOUSE_BUTTON_LEFT)
	await create_timer(.75).timeout
	await shot("dialogue")
	verify(g.mode==g.Mode.TALK and not paused,"talk in world")
	verify(not street.zoom,"counter cancels held zoom")
	await trigger(0.)
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	verify(g.menu_slot==1 and g.mode==g.Mode.TALK,"wheel selects drawer")
	await shot("drawer")
	await mouse_button(MOUSE_BUTTON_WHEEL_UP)
	verify(g.menu_slot==0,"wheel returns to slips")
	await mouse_button(MOUSE_BUTTON_LEFT)
	verify(g.mode==g.Mode.SORT,"sort started")
	if g.mode==g.Mode.SORT:
		var first=g.menu_slot
		await mouse_button(MOUSE_BUTTON_WHEEL_UP)
		verify(g.menu_slot==posmod(first-1,3),"wheel wraps stock")
		for i in 3:
			for j in 3:
				if g.menu_slot==g.order[i]:break
				await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
			await create_timer(.35).timeout
			await shot("slip"+str(i))
			await mouse_button(MOUSE_BUTTON_LEFT)
	await create_timer(.35).timeout
	verify(g.mode==g.Mode.PLAY,"ledger to board")
	await key(KEY_W)
	await key(KEY_E)
	await create_timer(.28).timeout
	await shot("game")
	verify(g.game.wyrm.size()>0 and g.game.heading==Vector2i.UP,"steered wyrm")
	await create_timer(1.7).timeout
	verify(g.mode==g.Mode.RESULT,"wyrm crash")
	await key(KEY_E)
	verify(g.mode==g.Mode.PLAY and g.game.over=="","wyrm restart")
	await key(KEY_Q)
	await create_timer(.32).timeout
	verify(g.mode==g.Mode.ROAM and player.is_physics_processing(),"left board")
	await place(shop,Vector3(.64,.04,-4.64),g.loose.position+Vector3.UP*.13)
	print("OFFER ",g.action)
	await key(KEY_E)
	await create_timer(.74).timeout
	await shot("carry")
	measure(g,"carry")
	verify(g.carrying,"milk pickup")
	await key(KEY_F)
	await create_timer(.18).timeout
	await shot("onehand")
	verify(g.awake>0. and demo.gloves.gesture=="self_wake","wake with quart")
	measure(g,"onehand")
	await create_timer(.45).timeout
	measure(g,"awake")
	# Isolate the drawer from the separate gossip startle tested below.
	g.refractory=5.
	await place(shop,Vector3(.48,.05,-2.35),g.till.position)
	g.refractory=0.
	g.sleep=.65
	await key(KEY_E)
	await create_timer(.7).timeout
	await shot("order")
	verify(g.mode==g.Mode.TALK,"ordered while holding milk")
	measure(g,"order")
	check_margin(g,"quart")
	await key(KEY_D)
	await key(KEY_E)
	await create_timer(1.53).timeout
	await shot("drawer")
	verify(g.mode==g.Mode.ROAM and g.carrying and not street.house.reel.visible,"drawer leaves held milk safe")
	await key(KEY_Q)
	verify(not g.carrying,"release milk")
	await create_timer(2.55).timeout
	verify(g.mode==g.Mode.ROAM and player.is_physics_processing() and player.camera.position.y>1.,"standing again")
	await place(shop,Vector3(.06,.05,-4.83),Vector3(1.55,1.61,-5.6))
	await place(shop,Vector3(.01,.06,-5.32),g.brush.position+Vector3.UP*.26)
	await key(KEY_E)
	await create_timer(.48).timeout
	await shot("duster")
	measure(g,"duster")
	verify(g.carrying and g.loose==g.brush,"feather duster pickup")
	await pad(JOY_BUTTON_Y)
	await create_timer(.19).timeout
	await shot("dustwake")
	verify(g.awake>0. and demo.gloves.gesture=="self_wake","pad wake with brush")
	measure(g,"dustwake")
	await create_timer(.42).timeout
	g.refractory=5.
	await place(shop,Vector3(.48,.05,-2.35),g.till.position)
	await key(KEY_E)
	await create_timer(.72).timeout
	await shot("brushorder")
	verify(g.mode==g.Mode.TALK,"ordered while holding brush")
	measure(g,"brushorder")
	check_margin(g,"brush")
	await key(KEY_Q)
	await create_timer(.37).timeout
	await place(shop,Vector3(-.06,.06,-3.81),Vector3(-1.155,.85,-4.33))
	await key(KEY_E)
	await create_timer(.34).timeout
	await shot("whiskers")
	measure(g,"whiskers")
	verify(g.sweeping>0.,"duet")
	for idx in 8:
		await create_timer(.09).timeout
		await RenderingServer.frame_post_draw
		measure(g,"sweep"+str(idx))
	aim(shop,g.clatter.position)
	await shot("pan")
	measure(g,"pan")
	verify(g.jaw.get_parent()==g.clatter and g.clatter.rotation.x<-.26,"pan tips toward player")
	await key(KEY_Q)
	await create_timer(.6).timeout
	verify(g.brush.visible and not g.carrying,"duster drop")
	await place(shop,Vector3(.04,.06,-3.11),Vector3(-.52,1.17,-3.12))
	await shot("milk")
	await place(shop,Vector3(.17,.04,-3.04),Vector3(-.52,1.28,-3.12))
	await shot("quartet")
	await place(shop,Vector3(-.06,.06,-3.81),Vector3(-1.155,.85,-4.33))
	for i in 3:
		await create_timer(.31).timeout
		await shot("salute"+str(i))
	g.elapsed_inside=42.6
	await place(shop,Vector3(.43,.06,-2.36),Vector3(-.52,.95,-2.8))
	await shot("train")
	verify(g.sounds.el.volume_db> -14.,"train peak")
	await place(shop,Vector3(.06,.05,-4.83),Vector3(1.55,1.61,-5.6))
	g.sleep=.94
	await create_timer(.76).timeout
	await shot("sleep")
	verify(g.cans[0].visible and g.overlay.visible,"groceries come alive")
	await key(KEY_F)
	await create_timer(.18).timeout
	await shot("wake")
	verify(not g.cans[0].visible and not g.overlay.visible and g.sleep<.2,"wake clears dream")
	await place(shop,Vector3(-.13,.06,-7.1),Vector3(-1.51,1.47,-7.45))
	await key(KEY_E)
	await create_timer(.24).timeout
	await shot("phone")
	verify(g.ring>0.,"phone answers")
	g.refractory=0.
	g.sleep=.65
	await place(shop,Vector3(.04,.06,-8.21),Vector3(-1.9,1.1,-8.1))
	await shot("steam")
	verify(g.steam>0. and street.house.reel.visible,"rear steam starts practice")
	if street.house.reel.visible:await key(KEY_ESCAPE)
	await create_timer(3.1).timeout
	await place(shop,Vector3(.2,.06,-6.25),Vector3(.23,1.5,-9.8))
	await shot("delivery")
	for task in ["radiator","ice"]:
		var mark=shop.to_local(g.rear.pipe_mark() if task=="radiator" else g.rear.slip_mark())
		await place(shop,Vector3(.02,.06,-8.02),mark)
		verify(g.action==task,task+" targeted")
		if task=="ice":await pad(JOY_BUTTON_A)
		else:await key(KEY_E)
		var samples=0
		var peak=0.
		var seam=0.
		while g.reach_time>.27:
			await RenderingServer.frame_post_draw
			if g.reach_time<.42 and g.reach_time>.275:
				var gloves=demo.gloves
				var arm=gloves.arms[0]
				var rig=arm.skeleton
				var tip=rig.global_transform*rig.get_bone_global_pose(arm._fingers[1])*Vector3(0,.041,0)
				var segment=rig.get_bone_global_pose(arm._arm_bones.back())
				var wrist=rig.get_bone_global_pose(arm._hand).origin
				var end=segment*Vector3(0,arm._rest_length/arm._arm_bones.size(),0)
				seam=maxf(seam,1000.*(rig.global_basis*(wrist-end)).length())
				var where=gloves.camera.unproject_position(tip)/Vector2(gloves.view.size)
				var spot=player.camera.unproject_position(g.reach_mark())/root.get_visible_rect().size
				peak=maxf(peak,where.distance_to(spot))
				samples+=1
				if samples==1:await shot(task)
		print("ERRAND ",task," ",samples," ",peak," seam mm ",seam)
		verify(samples>=2 and seam<.5,task+" cuff")
		verify(samples>=2 and peak<.01,task+" fingertip")
		verify(g.steam>.7 if task=="radiator" else g.rear.flutter>.6,task+" responds")
		await create_timer(.68).timeout
		await shot(task+"rest")
		verify(demo.gloves.gesture!="errand",task+" released")
	await place(shop,Vector3(.05,.06,-1.45),Vector3(0,1.4,3.))
	await move("move_forward",1.8)
	verify(not g.inside and not g.overlay.visible,"street regained")
	await place(shop,Vector3(.3,.06,-2.25),g.till.position)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(g.mode==g.Mode.TALK and g.menu_slot==1,"pad chooses drawer")
	await pad(JOY_BUTTON_B)
	verify(g.mode==g.Mode.ROAM and player.is_physics_processing(),"pad leaves")
	await key(KEY_E)
	await key(KEY_E)
	if g.mode==g.Mode.SORT:
		if g.order[0]==g.menu_slot:await key(KEY_D)
		await key(KEY_E)
		verify(g.sorted_count==0 and g.till.mood=="worried","wrong shelf rejected")
		await key(KEY_ESCAPE)
		verify(g.mode==g.Mode.ROAM and not paused,"escape restores play")
	g.refractory=0.
	g.sleep=.65
	await place(shop,Vector3(.16,.06,-3.05),Vector3(1.7,1.25,-3.05))
	await create_timer(2.).timeout
	aim(shop,Vector3(-.55,1.25,-3.09))
	await create_timer(.27).timeout
	verify(street.house.reel.visible,"caught the conspiracy")
	if street.house.reel.visible:await key(KEY_ESCAPE)
	await create_timer(3.2).timeout
	await place(shop,Vector3(.02,.06,-1.42),Vector3(0,1.4,3.))
	await move("move_forward",1.7)
	verify(not g.inside and not g.overlay.visible and not g.carrying,"second exit")
	var report := FileAccess.open(folder+"/grocery.json",FileAccess.WRITE)
	if report:
		report.store_string(JSON.stringify(checks,"  "))
		report.close()
	quit(failures)

func place(shop,at,target):
	stage(shop,at,target)
	await create_timer(.25).timeout
	aim(shop,target)
	await create_timer(.21).timeout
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

var patches={}
func patch(arm):
	var rig=arm.skeleton
	if patches.has(rig): return patches[rig]
	for part in arm.find_children("*","MeshInstance3D",true,false):
		if not "HoseGlove" in str(part.name):continue
		var a=part.mesh.surface_get_arrays(0)
		var skin=part.skin
		var bones=[]
		for i in skin.get_bind_count():
			var id=skin.get_bind_bone(i)
			if id<0:id=rig.find_bone(skin.get_bind_name(i))
			bones.append(id)
		patches[rig]=[a,skin,bones]
		return patches[rig]
	return []

# Check the rendered skin in prop coordinates, including the raised label.
func measure(g,label):
	if not g.carrying or not g.carried.visible:
		verify(false,label+" visible")
		return
	var arm=demo.gloves.arms[1]
	var rig=arm.skeleton
	var data=patch(arm)
	if data.is_empty():
		verify(false,"missing glove mesh")
		return
	var a=data[0]
	var bones=data[2]
	var matrices=[]
	var local=g.carried.global_transform.affine_inverse()*rig.global_transform
	for b in bones.size():
		matrices.append(local*rig.get_bone_global_pose(bones[b])*data[1].get_bind_pose(b))
	var gaps=[INF,INF,INF,INF,INF]
	for n in a[Mesh.ARRAY_VERTEX].size():
		var pos=a[Mesh.ARRAY_VERTEX][n]
		var v=Vector3.ZERO
		var id=-1
		var top=0.
		for j in 4:
			var k=4*n+j
			var w=a[Mesh.ARRAY_WEIGHTS][k]
			if w<=0.:continue
			var b=a[Mesh.ARRAY_BONES][k]
			v+=w*(matrices[b]*pos)
			if w>top:
				top=w
				id=bones[b]
		var digit=0
		if id in arm._thumbs:digit=1
		elif id in arm._fingers:digit=2+(arm._fingers.find(id)>>1)
		elif id!=arm._hand:continue
		v*=1000.
		var r=Vector2(v.x,v.z).length()
		var gap=maxf(r-68.5,absf(v.y-109.)-109.)
		gap=minf(gap,maxf(r-70.,absf(v.y-113.)-31.5))
		if g.loose==g.brush:
			gap=maxf(r-18.5,absf(v.y-134.)-134.)
			gap=minf(gap,maxf(r-27.5,absf(v.y-241.)-26.))
			gap=minf(gap,Vector3(v.x,(v.y-24.)*28.5/24.,v.z*28.5/28.).length()-28.5)
		gaps[digit]=minf(gaps[digit],gap)
	print("GRIP mm ",label," palm, thumb, fingers ",gaps)
	verify(gaps.min()>=0. and gaps.max()<1.,label+" contact")

# Compare both cameras in normalized screen space. Include the raised cap
# and flared tips. Count only vertices within the receipt's vertical band.
func check_margin(g,label):
	var camera=demo.player.camera
	var size=root.get_visible_rect().size
	var top=camera.unproject_position(g.ledger.to_global(Vector3(.345,.066,.0075)))/size
	var bottom=camera.unproject_position(g.ledger.to_global(Vector3(.345,-.066,.0075)))/size
	var gloves=demo.gloves
	var left=1.
	for mesh in g.carried.find_children("*","MeshInstance3D",true,false):
		for v in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var uv=gloves.camera.unproject_position(mesh.to_global(v))/Vector2(gloves.view.size)
			if uv.y>=top.y-.01 and uv.y<=bottom.y+.01:left=minf(left,uv.x)
	print("MARGIN ",label," ",left-top.x," right ",top.x)
	verify(g.ledger.is_visible_in_tree() and left-top.x>.01,label+" clears receipt")
