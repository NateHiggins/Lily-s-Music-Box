extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Stage practice games. Use "window" in the QA folder name to test F11,
# stick aim and simulated gamepad triggers. Otherwise exercise mouse controls.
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
		await create_timer(.5).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	demo._finish_roof(true)
	await create_timer(1.35).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore: quit(4);return
	await key(KEY_R)
	await create_timer(.65).timeout
	for item in [bar.post.pool,bar.post.darts]:
		var cue=item==bar.post.pool
		var name="pool" if cue else "dart"
		item._open()
		await create_timer(.53).timeout
		await shot(name)
		measure(item,name,cue)
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		if "window" in folder:
			click=InputEventJoypadButton.new()
			click.button_index=JOY_BUTTON_A
			Input.action_press("look_right")
			await create_timer(.28).timeout
			Input.action_release("look_right")
			await shot(name+"-side")
			measure(item,name+"-side",cue)
		click.pressed=true
		if cue:
			item.handle_overlay_input(click)
			await create_timer(1.35 if "window" in folder else .53).timeout
			if "window" in folder:verify(item.power>.99,"full draw")
			await shot("draw")
			measure(item,"draw",true)
			click.pressed=false
			item.handle_overlay_input(click)
			await process_frame
			verify(item.stroke>0.,"stroke started")
		await interrupt(name)
		await shot(name+"-resume")
		if not cue or item.stroke>0.:measure(item,name+"-resume",cue)
		if not cue:
			item.handle_overlay_input(click)
			await create_timer(.65).timeout
			await shot("windup")
			measure(item,"windup",false)
			click.pressed=false
			item.handle_overlay_input(click)
			await shot("throw")
			verify(item.phase!=item.Phase.AIM,"dart released")
			await until(func():return item.phase==item.Phase.REVEAL,6.)
			click.pressed=true
			item.handle_overlay_input(click)
			await create_timer(.35).timeout
			await shot("reload")
			verify(item.phase==item.Phase.AIM,"reload")
			measure(item,"reload",false)
		var leave=InputEventJoypadButton.new() if "window" in folder else InputEventKey.new()
		if leave is InputEventKey:leave.physical_keycode=KEY_E
		else:leave.button_index=JOY_BUTTON_B
		leave.pressed=true
		item.handle_overlay_input(leave)
		await create_timer(.35).timeout
		verify(demo.gloves.arms[1].position==demo.gloves.Hose.SHOULDER,name+" reset")
		for arm in demo.gloves.arms:
			verify(arm.get_parent().get_parent()==demo.gloves.camera,name+" viewmodel restored")
	var file=FileAccess.open(folder+"/grip.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(checks,"  "))
	file.close()
	quit(failures)

func interrupt(tag):
	var glove=demo.gloves.arms[1]
	var mount=glove.get_parent().get_parent()
	var pos=glove.position
	await key(KEY_P)
	await create_timer(.23).timeout
	verify(paused and glove.position==pos,tag+" pause")
	if paused: demo.pause_card.dismiss()
	await process_frame
	verify(not paused and glove.get_parent().get_parent()==mount,tag+" mount restored")

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())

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

func measure(item,label,cue):
	var part=item.cue if cue else item.darts[0]
	# Use actual lathed rings from the loaded props. Cue extends down -Z,
	# dart up +Z. Exclude the flights beyond the barrel and shaft.
	var rings={}
	for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var depth=roundi((-v.z if cue else v.z)*100000.)
		if depth<0 or (not cue and depth>9800):continue
		rings[depth]=maxf(rings.get(depth,0.),Vector2(v.x,v.y).length()*1000.)
	var depths=rings.keys()
	depths.sort()
	verify(depths.size()>10 and part.is_visible_in_tree(),label+" prop visible")
	for i in 2:
		if not cue and i==0:continue
		var arm=demo.gloves.arms[i]
		var rig=arm.skeleton
		var data=patch(arm)
		if data.is_empty():
			verify(false,"missing glove mesh")
			continue
		var a=data[0]
		var bones=data[2]
		var matrices=[]
		var local=part.global_transform.affine_inverse()*rig.global_transform
		for b in bones.size():
			matrices.append(local*rig.get_bone_global_pose(bones[b])*data[1].get_bind_pose(b))
		var closest=999.
		var index=999.
		var thumb=999.
		var palm=999.
		var fingers=999.
		var point=Vector3.ZERO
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
			var z=-v.z if cue else v.z
			if z<0. or z>(.65 if cue else .095):continue
			var depth=z*100000.
			var j=clampi(depths.bsearch(depth),1,depths.size()-1)
			var lo=depths[j-1]
			var hi=depths[j]
			var radius=lerpf(rings[lo],rings[hi],inverse_lerp(lo,hi,depth))
			var gap=Vector2(v.x,v.y).length()*1000.-radius
			if gap<closest:point=v*1000.
			closest=minf(closest,gap)
			if id in [arm._fingers[0],arm._fingers[1]]:index=minf(index,gap)
			if id in arm._thumbs:thumb=minf(thumb,gap)
			if id in arm._fingers:fingers=minf(fingers,gap)
			if id==arm._hand:palm=minf(palm,gap)
		print("FIT ",label," ",i," gap ",closest," thumb ",thumb," index ",index," palm ",palm," fingers ",fingers," point ",point)
		verify(closest>-.5 and absf(thumb)<1. and (palm<1. if cue else index<1.) and (i==0 or index<1.),label+" fits "+str(i))
