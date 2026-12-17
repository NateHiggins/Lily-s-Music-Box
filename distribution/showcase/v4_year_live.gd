extends "v4_walk.gd"
## Solo, no time seeks. Use the restored evening household. Stage at the poster
## after each visit, walk the stairs, and return to the street after the credits.
var finished = []

func story_scope():
	return ["v4_year_live","Scripted solo, one full recording per month. Completed shows: "+str(finished)]

# Observe actual mesh targets after rendering, including the seconds between
# stills and the curtain call. Only the two scored singers have vocal cues.
var singers = {}
var next_voice_sample = 0.
var voice_log = {}


# Intervals between presented frames. Keep capture work in the raw record,
# but mark the following interval so it cannot look like an engine hitch.
var _cadence = []
var _capture_costs = []
var _recording = false

func shot(label: String) -> void:
	if not _recording:
		await super(label)
		return
	# Connect after the cadence observer, so this frame has already been counted.
	await RenderingServer.frame_post_draw
	var start = Time.get_ticks_usec()
	print("PROFILE ", label, " fps ", Engine.get_frames_per_second(), " draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1920:
		frame.resize(1920, roundi(1920.0 * frame.get_height() / frame.get_width()))
	frame.save_jpg(folder + "/" + label + ".jpg", .9)
	_capture_costs.append([start, Time.get_ticks_usec(), label])


func _presented():
	var bar = demo.bar_scene
	if is_instance_valid(bar) and bar.act == bar.Act.LIVE:
		var d = bar.director
		_cadence.append([Time.get_ticks_usec(), d.mark, d.score_time])


func _write_cadence(song):
	_recording = false
	RenderingServer.frame_post_draw.disconnect(_presented)
	var labels = []
	for cut in demo.bar_scene.director.cuts:
		labels.append(str(cut[1]))
	var f = FileAccess.open(folder + "/timing-%02d.json" % (finished.size()+1), FileAccess.WRITE)
	if not f:
		verify(false, "write cadence report")
		return
	f.store_string(JSON.stringify({"song": song, "labels": labels, "frames": _cadence,
		"captures": _capture_costs, "engine": Engine.get_version_info().string,
		"adapter": RenderingServer.get_video_adapter_name(), "window": str(root.size),
		"vsync": DisplayServer.window_get_vsync_mode(), "fps_limit": Engine.max_fps}))
	f.close()


func _start_voice_check(bar):
	_cadence.clear()
	_capture_costs.clear()
	_recording = true
	RenderingServer.frame_post_draw.connect(_presented)
	singers = {}
	for id in ["adela_voss", "lily"]:
		var pose = bar.session._poses[id]
		var voiced = 0
		for cue in pose._cues:
			if cue.value != "X" and cue.strength > .0:
				voiced += 1
		singers[id] = {"voiced_cues": voiced, "samples": 0, "active": 0, "mesh": 0,
			"max_lag": 0., "out_of_sync": 0, "peak": 0., "mismatch": 0, "moving": 0, "last": 0.}
	next_voice_sample = 0.
	RenderingServer.frame_post_draw.connect(_sample_voices)


func _sample_voices():
	var bar = demo.bar_scene
	if not is_instance_valid(bar) or bar.act != bar.Act.LIVE:
		return
	var sec = bar.director.score_time
	if sec < next_voice_sample:
		return
	next_voice_sample = sec + .125
	for id in singers:
		var stats = singers[id]
		var pose = bar.session._poses.get(id)
		if not is_instance_valid(pose):
			continue
		var face = pose.actor.face
		stats.samples += 1
		var lag = absf(sec - pose._face_sample)
		stats.max_lag = maxf(stats.max_lag, lag)
		if lag > .10:
			stats.out_of_sync += 1
		var peak = 0.
		var driven = false
		for key in face._mouth:
			if face._mouth[key] < .01:
				continue
			driven = true
			for target in face.targets.get(key, []):
				var amount = target[0].get_blend_shape_value(target[1])
				if absf(amount - face._values.get(key, 0.)) > .00002:
					stats.mismatch += 1
				peak = maxf(peak, amount)
		if driven:
			stats.active += 1
		if peak > .01:
			stats.mesh += 1
		if absf(peak - stats.last) > .01:
			stats.moving += 1
		stats.peak = maxf(peak, stats.peak)
		stats.last = peak


func _end_voice_check(song):
	_write_cadence(song)
	RenderingServer.frame_post_draw.disconnect(_sample_voices)
	voice_log[song] = singers
	var log_file = FileAccess.open(folder + "/singers.json", FileAccess.WRITE)
	log_file.store_string(JSON.stringify(voice_log, "  "))
	log_file.close()
	for id in singers:
		var stats = singers[id]
		var label = song + " " + id
		verify(stats.samples > 0 and stats.out_of_sync == 0, label + " face follows song clock")
		verify(stats.mismatch == 0 and (stats.voiced_cues == 0 or (
			stats.moving > 1 and stats.mesh > 0 and stats.mesh >= stats.active * .95
		)), label + " scored mouth reaches mesh")


func _eyes(bar):
	var heights = {}
	for id in ["adela_voss", "lily", "stacy"]:
		heights[id] = bar.session._poses[id].eye_world().y
	return heights


func _curtain(bar, prefix):
	var d = bar.director
	var samples = []
	for left in [1.62, .90, .15]:
		if not await until(func(): return d.duration - d.score_time <= left or bar.act != bar.Act.LIVE, 9.):
			return false
		if bar.act != bar.Act.LIVE or not d.current:
			return false
		samples.append(_eyes(bar))
		if samples.size() == 2:
			await shot(prefix + "curtain")
	var ok = true
	for id in samples[0]:
		var down = samples[0][id] - samples[1][id]
		var up = samples[2][id] - samples[1][id]
		print("CURTAIN ", prefix, id, " dip ", down, " return ", up)
		ok = ok and down > .012 and up > .012
	return ok


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo=current_scene
	if not await until(func():return demo.ready_for_input,280.):
		quit(3)
		return
	await create_timer(.5).timeout
	await press(KEY_ENTER)
	verify(demo.table.mode==demo.table.SOLO,"solo")
	demo._finish_roof(false)
	if not await until(func():return demo.street_scene and demo.street_scene.phase==demo.street_scene.Phase.WALK,36.):
		quit(4)
		return
	await create_timer(.7).timeout
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var street = demo.street_scene
	var p = demo.player
	var poster = street.poster
	var bar = demo.parked_bar
	var cal = load("res://showcase/programme.gd")
	var slots = OS.get_environment("ASTRA_SLOTS").split(",", false)
	if slots.is_empty():
		for i in 12:
			slots.append(str(i))
	for number in slots:
		var slot = int(number)
		var id = cal.ORDER[slot]
		var prefix = "%02d-" % (slot + 1)
		print("SHOW BEGIN ", id)
		await place(
			street.bar, Vector3(1.32, .06, 25.55), street.bar.to_local(poster.global_position)
		)
		verify(street._reading_bill(), id + " poster reached")
		await press(KEY_E)
		for step in 12:
			if bar.show_id == id:
				break
			await press(KEY_RIGHT)
		await create_timer(1.85).timeout
		verify(
			(
				bar.show_id == id
				and demo.booked_show == id
				and bar.trim.month == slot
				and poster.get_meta("performance") == id
				and demo.preview_clock.position_minutes == demo.concert_minute(id)
			),
			id + " booked"
		)
		verify(
			bar.act == bar.Act.BEFORE_SHOW and not bar.post.stacy_bar.at_counter,
			id + " stage ready"
		)
		await shot(prefix + "poster")
		p.camera.rotation = Vector3.ZERO
		for waypoint in [
			Vector2(5.14, 25.45), Vector2(5.14, 28.08), Vector2(5.14, 30.7), Vector2(5.14, 33.8)
		]:
			verify(await walk_mark(street, waypoint), "stairs " + str(waypoint))
		p.global_rotation.y = street.bar.global_rotation.y + PI * .5
		Input.action_press("move_forward")
		var entered = await until(func(): return demo.bar_scene != null, 5.)
		Input.action_release("move_forward")
		verify(entered and demo.bar_scene == bar and bar.show_id == id, id + " entered")
		if not entered or not await until(func(): return bar.post.can_start_song(), 18.):
			verify(false, id + " no cue")
			break
		await press(KEY_F)
		await create_timer(1.5).timeout
		await shot(prefix + "walk")
		if not await until(func(): return bar.act == bar.Act.LIVE, 85.):
			verify(false, id + " no live")
			break
		_start_voice_check(bar)
		var d = bar.director
		var seen = []
		var limit = Time.get_ticks_msec() + int((d.duration + 65) * 1000)
		while bar.act == bar.Act.LIVE and Time.get_ticks_msec() < limit:
			await process_frame
			if bar.act != bar.Act.LIVE or d.mark < 0 or d.mark in seen:
				continue
			var k = d.mark
			var label = d.cuts[k][1]
			seen.append(k)
			var length = (d.cuts[k + 1][0] if k + 1 < d.cuts.size() else d.duration) - d.cuts[k][0]
			var closing = k == d.cuts.size() - 1
			if label in ["permit","Tug","Chorus"]:
				await shot(prefix + str(label) + "-start")
			if not closing:
				await create_timer(clampf(length * .42, .08, 1.65)).timeout
			verify(
				(
					d.mark == k
					and (p.camera.current if label == "floor" else d.current)
					and d.get_cull_mask_value(19) == (d.is_outside(k) and d.outdoor_precipitation)
				),
				id + " %02d " % k + str(label)
			)
			if closing:
				verify(label == "bow" and await _curtain(bar, prefix), id + " trio dips and rises on camera")
			else:
				await shot(prefix + "%02d-" % k + str(label))
				if label in ["permit","Tug","Chorus"]:
					await until(func(): return d.score_time >= d.cuts[k][0] + length * .89, length)
					verify(d.mark == k, id + " " + str(label) + " exit frame")
					await shot(prefix + str(label) + "-end")
		_end_voice_check(id)
		verify(
			seen.size() == d.cuts.size() and bar.whole_song_heard and bar.act == bar.Act.CREDITS,
			id + " heard full recording and reached credits"
		)
		verify(
			(
				demo.borrowed_sky.is_empty()
				and demo.preview_clock.position_minutes == demo.concert_minute(id)
			),
			id + " sky restored"
		)
		await create_timer(.72).timeout
		verify(
			bar.credit_song.text.contains(bar.selection()) and bar.card.is_visible_in_tree(),
			id + " credits"
		)
		await shot(prefix + "credits")
		if bar.act != bar.Act.CREDITS:
			break
		bar.explore_button.pressed.emit()
		await create_timer(1.1).timeout
		verify(bar.act == bar.Act.EXPLORE and bar.post.stacy_bar.at_counter, id + " aftershow")
		# Leave via the normal street transition, then stage at the next poster.
		if not bar.whole_song_heard or bar.act != bar.Act.EXPLORE:
			break
		finished.append(id)
		var progress=FileAccess.open(folder+"/completed.json",FileAccess.WRITE)
		progress.store_string(JSON.stringify(finished))
		progress.close()
		demo.return_to_street(true)
		await create_timer(.65).timeout
	verify(finished.size()==slots.size(),"all requested shows returned to floor")
	_save_checks()
	quit(failures)

func walk_mark(street, mark: Vector2, tolerance := .32) -> bool:
	var stop_at := Time.get_ticks_msec() + 12000
	var body = street.player
	var where := Vector3.ZERO
	while Time.get_ticks_msec() < stop_at and is_instance_valid(street):
		where = street.bar.to_local(body.global_position)
		var flat := Vector2(where.x, where.z)
		if mark.distance_to(flat) < tolerance:
			Input.action_release("move_forward")
			print("SHOWCASE WALK reached ", mark, " actual ", where)
			return true
		var direction: Vector3 = (
			street.bar.global_basis * Vector3(mark.x - flat.x, 0, mark.y - flat.y)
		)
		body.global_rotation.y = atan2(-direction.x, -direction.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	var hits := []
	for i in body.get_slide_collision_count():
		var contact: KinematicCollision3D = body.get_slide_collision(i)
		hits.append(str(contact.get_collider().get_path()))
	print(
		"SHOWCASE WALK end local ",
		where,
		" toward ",
		mark,
		" enabled=",
		body.is_physics_processing(),
		" paused=",
		paused,
		" velocity=",
		body.velocity,
		" hits=",
		hits,
		" hint=",
		street.hint.text
	)
	return not is_instance_valid(street)
