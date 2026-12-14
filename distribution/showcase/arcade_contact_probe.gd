extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Run in an isolated profile with ORISON_SHOWCASE_QA pointing to a QA folder.
# Use "window" in the folder name for the F11 pass. Stage cabinet entry and
# sample skinned vertices at rest, during travel and after interruptions.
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
	measure(label)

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
		await create_timer(.55).timeout
		verify(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"windowed")
	demo._finish_roof(true)
	await create_timer(1.35).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore: quit(4);return
	var c=bar.post.encore.counter
	c.postcard_folder=folder
	for slot in 9:
		c.open(slot)
		await create_timer(.42).timeout
		await shot("ready"+str(slot))
		verify(demo.gloves.gesture=="cabinet","hands at slot "+str(slot))
		if slot==3:
			verify(c.guide.get_rect().end.y<root.get_visible_rect().size.y*.16,"organ guide clears hands")
			if c.hush.shell.state=="notice":
				verify("Continue" in c.guide.text,"notice instruction")
				verify(c.notice.visible and root.get_visible_rect().encloses(c.notice.get_rect()),"warning fits")
				verify(c.notice.get_theme_font_size("font_size")>=root.get_visible_rect().size.y*.038,"warning size")
				await key(KEY_ENTER)
				await create_timer(.44).timeout
			await shot("title")
			verify(not c.notice.visible and c.hush.shell.state=="title" and "Select" in c.guide.text,"title instruction")
			await key(KEY_ENTER)
			await create_timer(.67).timeout
			print("ORGAN STATE ",c.hush.shell.state)
			await shot("playing")
			verify(c.hush.shell.state not in ["notice","title"],"play selected")
			for pair in [[KEY_A,1],[KEY_S,2],[KEY_W,3],[KEY_D,4],[KEY_H,7],[KEY_J,8],[KEY_K,9],[KEY_L,10],[KEY_ENTER,11]]:
				button(c,pair[0],true)
				await shot("pipe"+str(pair[1]))
				verify(c.organ_key==pair[1],"valve "+str(pair[1]))
				button(c,pair[0],false)
			await create_timer(.6).timeout
			verify(c.organ_strike==0.,"organ releases after keyboard")
			for pair in [[JOY_BUTTON_DPAD_LEFT,1],[JOY_BUTTON_X,8],[JOY_BUTTON_Y,9],[JOY_BUTTON_A,10],[JOY_BUTTON_B,7]]:
				var pad=InputEventJoypadButton.new()
				pad.button_index=pair[0]
				pad.pressed=true
				Input.parse_input_event(pad)
				await process_frame
				await process_frame
				verify("Back" in c.guide.text and "WASD" not in c.guide.text,"pad guide "+str(pair[1]))
				await shot("pad"+str(pair[1]))
				verify(c.organ_key==pair[1],"pad valve "+str(pair[1]))
				pad=pad.duplicate()
				pad.pressed=false
				Input.parse_input_event(pad)
				await process_frame
			await create_timer(.62).timeout
			await shot("valvesUp")
			verify(c.organ_strike==0.,"organ releases after pad")
		elif slot==4:
			var m=c.machines[0]
			for variant in 3:
				if variant: button(c,KEY_E,true)
				verify(m.choice==variant,"select variant "+str(variant))
				button(c,KEY_SPACE,true)
				await create_timer(.23).timeout
				if variant<2:
					var start=m.target_point(m.FRAME.get_center())
					var drag=InputEventMouseButton.new()
					drag.button_index=MOUSE_BUTTON_LEFT
					drag.position=demo.player.camera.unproject_position(start)
					drag.pressed=true
					c.handle(drag)
					var move=InputEventMouseMotion.new()
					move.position=demo.player.camera.unproject_position(m.target_point(m.FRAME.get_center()+Vector2(146.,29.)))
					c.handle(move)
					await create_timer(.31).timeout
					verify(m.drag and m.tilt.x>10. and c.controls.pressure.x>.4,"drag and cap "+str(variant))
					await shot("drag"+str(variant))
					drag.pressed=false
					c.handle(drag)
					Input.action_press("move_left",.85)
					await create_timer(.47).timeout
					verify(m.tilt.x < -9. and c.controls.pressure.x>.4,"analog action and cap "+str(variant))
					await shot("left"+str(variant))
					Input.action_release("move_left")
				else:
					button(c,KEY_RIGHT,true)
					button(c,KEY_SPACE,true)
					await process_frame
					await shot("flip")
		elif slot==8:
			var m=c.machines[4]
			button(c,KEY_SPACE,true)
			await create_timer(.36).timeout
			verify(m.pulling and c.controls.grip>.9,"plunger gripped")
			await shot("half")
			verify(await until(func():return m.charge>.99,2.),"full draw")
			await shot("pull")
			await interrupt("plunger")
			verify(not m.pulling and m.waiting,"cancel pull safely")
			button(c,KEY_SPACE,false)
			button(c,KEY_SPACE,true)
			await create_timer(.4).timeout
			button(c,KEY_SPACE,false)
			await create_timer(.22).timeout
			button(c,KEY_LEFT,true)
			button(c,KEY_RIGHT,true)
			await create_timer(.13).timeout
			await shot("flippers")
			verify(c.controls.pressure.x>.6 and c.controls.pressure.y>.6,"both flippers")
			button(c,KEY_LEFT,false)
			button(c,KEY_RIGHT,false)
			await create_timer(.24).timeout
			await shot("settle")
			verify(c.controls.pressure.length()<.12,"spring return")
		else:
			button(c,KEY_SPACE,true)
			button(c,KEY_SPACE,false)
			if slot==2:
				await shot("shutter")
				verify(c.controls.pressure.y>.3 and not c.printing and demo.gloves.arms[1].visible,"visible shutter downstroke")
				verify(await until(func():return c.result.begins_with("Saved"),4.),"saved postcard")
			await create_timer(.26).timeout
			button(c,KEY_UP if slot in [1,5] else KEY_RIGHT,true)
			await process_frame
			if slot in [5,6,7]:button(c,KEY_SPACE,true)
			await shot("action"+str(slot))
			if slot==2:
				await create_timer(2.).timeout
				await shot("print-return")
				verify(demo.gloves.arms[1].visible and c.controls.caps[1].visible,"print restores hands and keys")
		c.close()
		await create_timer(.34).timeout
		verify(not c.controls.visible and demo.player.is_physics_processing(),"closed "+str(slot))
	await key(KEY_R)
	await create_timer(.65).timeout
	for item in [bar.post.pool,bar.post.darts]:
		var cue=item==bar.post.pool
		var name="pool" if cue else "dart"
		item._open()
		await create_timer(.53).timeout
		await shot(name)
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=true
		if cue:
			item.handle_overlay_input(click)
			await create_timer(.53).timeout
			await shot("draw")
			click.pressed=false
			item.handle_overlay_input(click)
			await process_frame
			verify(item.stroke>0.,"stroke started")
		await interrupt(name)
		await shot(name+"-resume")
		if not cue:
			item.handle_overlay_input(click)
			await create_timer(.22).timeout
			click.pressed=false
			item.handle_overlay_input(click)
			await shot("throw")
		item.put_down()
		await create_timer(.35).timeout
		verify(demo.gloves.arms[1].position==demo.gloves.Hose.SHOULDER,name+" reset")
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
	var report=FileAccess.open(folder+"/contact.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(checks,"  "))
	report.close()
	quit(failures)

func button(c,k,down):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	c.handle(e)

func interrupt(tag):
	var glove=demo.gloves.arms[1]
	var mount=glove.get_parent().get_parent()
	var pos=glove.position
	demo.pause_card.present()
	await create_timer(.23).timeout
	verify(paused and glove.position==pos,tag+" pause")
	demo.pause_card.dismiss()
	await process_frame
	verify(not paused and glove.get_parent().get_parent()==mount,tag+" mount restored")

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())

# Reconstruct the skinned glove surface independently of the wrist targets.
# All numbers below are in metres from the meshes in arcade_works.glb.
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

func measure(label):
	var c=demo.bar_scene.post.encore.counter
	if c.mode<0 or c.printing or demo.gloves.gesture!="cabinet":return
	var controls=c.controls
	for i in 2:
		var arm=demo.gloves.arms[i]
		var rig=arm.skeleton
		var valve=c.mode==c.HUSH
		var pull=i==1 and controls.grip>.99
		if i==1 and controls.grip>.01 and not pull:continue
		var part=controls.works.pieces["pipe%d"%(6+roundi(controls.key_x[i]/.048)) if valve else "keycap%d"%i]
		if pull:part=c.machines[4].deck.get_node("plunger")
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
		var closest=9.
		var index=9.
		var thumb=9.
		var shaft=9.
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
			var gap=maxf(v.z-.0155,Vector2(v.x,v.y).length()-.037)
			if valve:gap=v.distance_to(Vector3(0,.03,0))-.0068
			if pull:
				var radius=Vector2(v.x,v.z).length()
				gap=maxf(radius-.022,1.88*(absf(v.y+.125)-.012))
				shaft=minf(shaft,maxf(radius-.005,1.88*(-.113-v.y)))
			closest=minf(closest,gap)
			if id in [arm._fingers[0],arm._fingers[1]]:index=minf(index,gap)
			if id in arm._thumbs:thumb=minf(thumb,gap)
		print("CONTACT ",label," ",i," mm ",snappedf(closest*1000.,.1)," index ",snappedf(index*1000.,.1)," thumb ",snappedf(thumb*1000.,.1))
		verify(closest>-.002 and index<.002 and (not pull or (shaft>0. and thumb<.002)),label+" glove "+str(i))
