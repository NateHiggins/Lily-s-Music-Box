extends SceneTree
var demo
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failures := 0

# Optional short performance samples. Each image carries the master time
# so the review edit can use the same recordings without guessing a frame rate.
const SAMPLES := {
	"glass_orchard":10.9, "stripes_of_velvet":20.5, "bloom_in_the_quiet":22.5,
	"under_the_canopy":20.5, "golden_hour_blinds":18.8, "a_threat_in_the_blue":25.8,
	"amber_rivers":24.1, "the_third_thread":13.3, "the_discipline_of_shadows":18.3,
	"kindness_for_the_unseen":23.85
}

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks.append({"claim":label,"passed":ok})
	print("SHOWCASE CHECK ", label, " ", ok)
	if not ok: failures += 1

func shot(label: String) -> void:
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
	demo._finish_roof(true)
	await create_timer(.8).timeout
	var bar=demo.bar_scene
	if not bar or not bar.post or not bar.post.encore:
		quit(4)
		return
	await key(KEY_R)
	await create_timer(.5).timeout
	await measure_costumes(bar)
	var calendar=load("res://showcase/programme.gd")
	var report := {}
	var steps := 0
	verify(bar.ink_band.enabled and bar.ink_band.seat_ready.size()==5 and not bar.ink_band.seat_ready.has(false), "ink band and retained seats")
	verify(not bar.ink_band.live and not bar.ink_band.groups.Eyes.visible,"dormant before show")
	for id in calendar.ORDER:
		var row: Dictionary = calendar.arrangement(id)
		if not row.has("cuts"): continue
		for step in 12:
			if bar.show_id==id: break
			await key(KEY_T)
		verify(bar.show_id==id and bar.post.can_start_song(),id+" selected")
		if bar.show_id!=id: break
		var t=bar.session._transport
		var last: bool = id=="kindness_for_the_unseen"
		# Keep the same room and visitors through all ten complete recordings.
		# Intercept only the first nine credit rolls, after the final sample.
		if not last: t.ended.disconnect(bar._song_ended)
		await key(KEY_F)
		if not await until(func():return bar.act==bar.Act.LIVE,65):
			verify(false,id+" live")
			shot("fault-"+id)
			break
		var stepped := false
		var seen := []
		var history := []
		var lead := 0
		var harmony := 0
		var rests := 0
		var slips := 0
		var hits := 0
		var moved := false
		var restored := true
		var saved = bar.player.global_transform
		var look = bar.player.camera.transform
		var walk_at := -1.
		var stop := Time.get_ticks_msec()+75000
		var d = bar.director
		var walks := []
		var backing_slips := 0
		var voiced := {"adela_voss":0,"lily":0}
		var missed := {"adela_voss":0,"lily":0}
		var peak := 0.
		var buffered := {}
		var counter_frames := {}
		var next_counter := 0.
		var next_sample: float = SAMPLES[id] if OS.get_environment("ORISON_SAMPLE_VOCALS")=="1" else INF
		while t._running and Time.get_ticks_msec()<stop:
			await RenderingServer.frame_post_draw
			if not t._running or d.mark<0: break
			var at: float = t._seconds
			peak = maxf(peak,at)
			if not stepped:
				for stool in bar.ink_band.stools:
					if stool[1][0].visible and absf(stool[0].rotation.z)>.005:
						stepped=true
						break
			var pose = bar.session._poses.adela_voss
			var singing: bool = not bar.actors.adela_voss.face._mouth.is_empty()
			var backing: bool = not bar.actors.lily.face._mouth.is_empty()
			# The existing face driver blends three taps centred 40 ms ahead.
			# Check both singers throughout sustained sounds and consonants.
			for who in voiced:
				# Sample the time actually applied by the skeleton modifier,
				# after rendering, rather than the pending transport seek.
				var sample: float = bar.session._poses[who]._face_sample + .04
				for cue in row.voices[who]:
					if cue.start>sample: break
					if cue.end<=sample: continue
					voiced[who]+=1
					if bar.actors[who].face._mouth.is_empty():
						missed[who]+=1
						print("MISSED ",id," ",who," ",sample," ",cue)
					break
			if singing: lead+=1
			if backing: harmony+=1
			if backing:
				var reply: float = bar.session._poses.lily._face_sample
				var active := false
				for cue in row.voices.lily:
					if cue.start <= reply+.13 and cue.end >= reply-.06:
						active=true
						break
				if not active: backing_slips+=1
			var in_gap := true
			for cue in row.voices.adela_voss:
				if cue.start <= pose._face_sample+.13 and cue.end >= pose._face_sample-.06:
					in_gap=false
					break
			if in_gap:
				rests+=1
				if singing: slips+=1
			for hand in bar.instruments.hands.values():
				if hand.depth > .05: hits+=1
			if d.walking:
				if walk_at<0.:
					var drift: float = bar.player.global_position.distance_to(saved.origin)
					var gaze: float = bar.player.camera.transform.basis.z.dot(look.basis.z)
					restored = restored and drift<.1 and gaze>.999
					walks.append({"drift":drift,"gaze":gaze,"distance":0.})
					# Alternate across songs as well as cuts. The visitor stays in
					# the same physical room and can otherwise run into a table.
					walk_at=at
					Input.action_press("move_right" if steps%2==0 else "move_left")
				if at-walk_at>.24:
					Input.action_release("move_right")
					Input.action_release("move_left")
					walks[-1].distance = maxf(walks[-1].distance,bar.player.global_position.distance_to(saved.origin))
					moved = moved or walks[-1].distance>.025
			elif walk_at>=0.:
				saved=bar.player.global_transform
				look=bar.player.camera.transform
				walk_at=-1.
				steps+=1
			var index: int=d.mark
			var insert: bool = row.cuts[index][1] in ["till","toast","smoke","fizz","permit","dance","fan"]
			if insert and at>=next_counter and OS.get_environment("ORISON_SAMPLE_VOCALS")=="1":
				counter_frames[roundi(at*1000.)]=root.get_texture().get_image()
				next_counter=at+.038
			if index not in seen and at-row.cuts[index][0]>.54:
				seen.append(index)
				var shot_id: String=row.cuts[index][1]
				if insert:
					verify(bar.ink_band.live and bar.ink_band.groups.Eyes.visible and absf(bar.ink_band.last-at)<.025,id+" counter on clock")
				history.append([shot_id,at,pose._face_sample,singing,backing])
				var outside=shot_id in ["iron","river","truss","carillon","marquee"]
				verify(root.get_camera_3d().get_cull_mask_value(19)==(outside and d.outdoor_precipitation),id+" weather "+str(index))
				verify(root.get_camera_3d()==(bar.player.camera if d.walking else d),id+" "+str(index)+" "+shot_id)
				shot("%s-%02d-%s"%[id,index,shot_id])
			elif at>=next_sample and at<SAMPLES[id]+3.24:
				buffered[roundi(at*1000.)] = root.get_texture().get_image()
				next_sample=maxf(at+.026,next_sample+.05)
		Input.action_release("move_left")
		Input.action_release("move_right")
		for stamp in buffered:
			buffered[stamp].save_jpg(folder+"/sample-%s-%05d.jpg"%[id,stamp],.92)
		buffered.clear()
		for stamp in counter_frames:
			counter_frames[stamp].save_jpg(folder+"/counter-%s-%05d.jpg"%[id,stamp],.92)
		counter_frames.clear()
		verify(peak>row.duration-.65 and not t._running,id+" full playback")
		verify(lead>0 and rests>0 and slips==0,id+" lead and rests")
		verify((harmony>0)==(not row.voices.lily.is_empty()),id+" backing assignment")
		verify(seen.size()==row.cuts.size(),id+" entire edit")
		verify(restored,id+" position and gaze")
		verify(moved and walks.all(func(w):return w.distance>.025),id+" walking input")
		for who in voiced:
			if not row.voices[who].is_empty():
				verify(voiced[who]>0 and missed[who]==0,id+" "+str(who)+" active cues")
		verify(backing_slips==0,id+" backing rests")
		verify(hits>0,id+" keys")
		verify(stepped,id+" stool dance")
		report[id]={"voiced":voiced,"missed":missed,"walks":walks,"backing_slips":backing_slips,"history":history,"lead":lead,"backing":harmony,"rests":rests,"slips":slips,"peak":peak}
		print("REHEARSAL ",id," ",report[id])
		if last:
			verify(bar.whole_song_heard and bar.act==bar.Act.CREDITS,"credits")
			await create_timer(.8).timeout
			shot("credits")
		else:
			bar._back_to_bar()
			await create_timer(.6).timeout
		verify(not bar.ink_band.live and not bar.ink_band.groups.Eyes.visible,id+" counter settles")
	var receipt=FileAccess.open(folder+"/runtime_contract.json",FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"schema_version":2,"kind":"runtime_contract","selector":"v2","production_runtime":true,"suite":"SeasonLive","scope":"Ten full performances, direct venue placement, first nine credit rolls intercepted","report":report,"source":{"bill":demo.programme,"pack":FileAccess.get_sha256(OS.get_executable_path().get_base_dir()+"/Orison.pck")},"checks":checks,"status":"PASS" if not failures else "FAIL"},"  "))
	receipt.close()
	quit(0 if not failures else 8)
func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return bool(test.call())


func measure_costumes(bar: Node) -> void:
	var profiles = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters/harukiya_staff_standing_columns.json"))
	for row in profiles.profiles:
		if not "p_top" in row.parts: continue
		var actor = bar.actors[row.person]
		var draw = actor.skeleton.find_child("p_top_DressTop",true,false)
		var radius := 0.
		var bottom := 99.
		var top := -99.
		for i in 32:
			await create_timer(.25).timeout
			var baked = draw.bake_mesh_from_current_skeleton_pose()
			var local = actor.global_transform.affine_inverse()*draw.global_transform
			for v in baked.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var pos: Vector3 = local*v
				radius = maxf(radius,Vector2(pos.x,pos.z).length())
				bottom = minf(bottom,pos.y)
				top = maxf(top,pos.y)
		print("FIT MEASURE ",row.person," ",radius," ",bottom," ",top)
		verify(radius<row.radius and bottom>row.base_local[1] and top<row.base_local[1]+row.height,row.person+" standing bodice")
