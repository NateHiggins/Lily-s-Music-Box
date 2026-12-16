extends "v4_walk.gd"
## Pack-only inspection. No actor overrides. Seek *through* the production
## transport, then read post-modifier bones before Godot restores the pose.
const RATE = 24
const SIDES = ["Left", "Right"]
const TRIO = ["adela_voss", "lily", "stacy"]
var bar
var evidence = {}
var posed = {}
var drape = {}


func run():
	create_timer(450.).timeout.connect(_expired)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 330.), "bill opens")
	if not failures:
		await press(KEY_1)
		demo._finish_roof(false)
		await create_timer(8.).timeout
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var road = demo.street_scene
		road.house.next_practice = 99999.
		await place(road.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
		if not demo.bar_scene:
			road._enter()
		verify(await until(func(): return (demo.district() == "bar" and demo.bar_scene
			and demo.bar_scene.post.can_start_song()), 10.), "bar open")
	if not failures:
		bar = demo.bar_scene
		for id in bar.Calendar.ORDER:
			if not await _perform(id):
				break
			bar._back_to_bar()
			for i in 5:
				await RenderingServer.frame_post_draw
			verify(bar.act == bar.Act.BEFORE_SHOW, id + " resets")
			if bar.act != bar.Act.BEFORE_SHOW:
				break
	verify(evidence.size() == 12, "all twelve bookings measured")
	_save_checks()
	quit(1 if failures else 0)


func _expired():
	verify(false, "band fitting timeout")
	_save_checks()
	quit(4)


func _moments(c):
	# Widest piano spans, open and stopped bass plus a rebound and two beats.
	var marks = {}
	for side in ["left", "right"]:
		var keys = c.action.channels[side].duplicate()
		keys.sort_custom(func(a, b): return a.midi < b.midi)
		for hit in [keys.front(), keys.back()]:
			marks[roundi(hit.at * RATE)] = side + " key " + str(hit.midi)
	var bass = c.notes.duplicate()
	bass.sort_custom(func(a, b): return a.stop < b.stop)
	for hit in [bass.front(), bass.back()]:
		marks[roundi(hit.seconds * RATE)] = "bass " + str(hit.semitones)
	marks[roundi(bass.back().seconds * RATE) + 2] = "release"
	marks[roundi(c.feel.beats[5] * RATE)] = "brush"
	for i in range(8):
		var onset = lerpf(c.feel.beats[4], c.feel.beats[6], i / 8.)
		marks[roundi(onset * RATE)] = "sweep " + str(i)
	var frames = marks.keys()
	frames.sort()
	return [frames, marks]


func _perform(id):
	demo.select_performance(id)
	bar.shared_curtain = func(): return true
	bar.shared_time = func(): return .28
	var booked = bar.show_id == id and bar.join_live_set(.28)
	verify(booked, id + " booked")
	if not booked:
		return false
	var live = await until(func(): return bar.act == bar.Act.LIVE, 7.)
	verify(live, id + " live")
	if not live:
		return false
	var c = bar.session._contacts
	var music = bar.session._transport
	music._movie = true
	music._fps = RATE
	var hooks = {}
	for who in TRIO:
		var rig = bar.actors[who].skeleton
		hooks[rig] = _pose.bind(who, rig)
		rig.skeleton_updated.connect(hooks[rig])
	var rows = []
	var peaks = {}
	var first = {}
	var plan = _moments(c)
	var synced = true
	for frame in plan[0]:
		if frame + 1 >= music.score.duration * RATE:
			continue
		music._frame = maxi(0, frame - 2)
		for i in mini(2, frame):
			await RenderingServer.frame_post_draw
		posed.clear()
		await RenderingServer.frame_post_draw
		if posed.size() != 3 or roundi(c.seconds * RATE) != frame:
			print("BAND FIT missing pose ", id, " ", frame, " ", c.seconds, " ", posed.keys())
			synced = false
			continue
		var metrics = _measure(c, first)
		for key in metrics:
			peaks[key] = maxf(peaks.get(key, 0.), metrics[key])
		var hit = c._note_at(c.seconds)
		rows.append({"frame": frame, "cue": plan[1][frame], "seconds": c.seconds,
			"left_key": c.action.hands.left.midi, "right_key": c.action.hands.right.midi,
			"drape_in_bass": drape, "string": hit.string, "bass_age_s": hit.age, "mm": metrics})
	for rig in hooks:
		rig.skeleton_updated.disconnect(hooks[rig])
	evidence[id] = {"sampled": rows, "max_mm": peaks}
	print("BAND FIT ", id, " ", rows.size(), " samples ", JSON.stringify(peaks))
	verify(synced and rows.size() >= 4, id + " sampled in time")
	for metric in peaks:
		if metric.ends_with("_error") or metric.ends_with("_overreach"):
			verify(peaks[metric] < 1., id + " submillimetre " + metric)
	verify(peaks.get("key_down", 0.) > 1., id + " key travel")
	verify(peaks.get("string_swing", 0.) > .1, id + " string deflection")
	verify(peaks.get("fan_travel", 0.) > 2., id + " brushing")
	for who in TRIO:
		verify(peaks.get(who + "_travel", 0.) > 1., id + " " + who + " wrist motion")
	return true


func _pose(who, rig):
	var row = {}
	for side in SIDES:
		for joint in ["Arm", "ForeArm", "Hand", "HandIndex3"]:
			var bone = rig.find_bone(side + joint)
			if bone == -1:
				return
			row[side + joint] = rig.global_transform * rig.get_bone_global_pose(bone)
	posed[who] = row
	if who == "lily":
		drape = {}
		var ref = rig.get_node("p_top_DressSkirt").skin
		var into = bar.session._contacts.bass.global_transform.affine_inverse() * rig.global_transform
		for i in ref.get_bind_count():
			var joint = ref.get_bind_name(i)
			var idx = rig.find_bone(joint) if joint else ref.get_bind_bone(i)
			var tr = into * rig.get_bone_global_pose(idx) * ref.get_bind_pose(i)
			drape[str(rig.get_bone_name(idx))] = [
				[tr.basis.x.x, tr.basis.y.x, tr.basis.z.x, tr.origin.x],
				[tr.basis.x.y, tr.basis.y.y, tr.basis.z.y, tr.origin.y],
				[tr.basis.x.z, tr.basis.y.z, tr.basis.z.z, tr.origin.z],
				[0., 0., 0., 1.]
			]


func _move(first, key, point):
	if not first.has(key):
		first[key] = point
	return point.distance_to(first[key]) * 1000.


func _measure(c, first):
	var action = c.action
	var note = c._note_at(c.seconds)
	var wire = action.wires[int(note.string)]
	var metrics = {"string_swing": absf(wire.offset) * c.bass.global_basis.x.length() * 1000.,
		"key_down": 0., "fan_travel": 0.}
	# Account for string displacement and intentional follow-through. Target
	# error is not the distance to a stationary string during a release.
	# Read the rendered wire node at the new pluck joint, independent of
	# the pose solver's prediction for where the vibrating string should be.
	var n = roundi(c.pluck_position * action.SEGMENTS)
	var vertex = wire.mesh.get_instance_transform(n).origin
	var delta = vertex - wire.start.lerp(wire.end, c.pluck_position)
	note.right_target += c.bass.global_basis * delta * note.pull
	if note.semitones > 0:
		note.left_target -= c.bass.global_basis.z * .003
	for side in SIDES:
		var low = side.to_lower()
		var key = action.hands[low]
		var draw = action.keys[key.midi].draw
		metrics.key_down = maxf(metrics.key_down, -draw.position.y * 1000.)
		var brush = c.brushes[side]
		var marks = brush.get_meta("contacts")
		var fan = brush.to_global(c._v(marks.fan_contact.position))
		var grip = brush.to_global(c._v(marks.grip.position))
		var expected = c._brush_frame(side, c._brush_stroke(side))
		var goal = expected * c._v(marks.fan_contact.position)
		metrics[low + "_fan_error"] = fan.distance_to(goal) * 1000.
		metrics.fan_travel = maxf(metrics.fan_travel, _move(first, side, fan))
		for who in TRIO:
			var pose = posed[who]
			var hand = pose[side + "Hand"]
			var elbow = pose[side + "ForeArm"].origin
			var shoulder = pose[side + "Arm"].origin
			var length_m = shoulder.distance_to(elbow) + elbow.distance_to(hand.origin)
			var prefix = who + "_" + low
			var travel = who + "_travel"
			metrics[travel] = maxf(metrics.get(travel, 0.), _move(first, prefix, hand.origin))
			var contact
			var target
			if who == "stacy":
				contact = hand * c._brush_grip_local(bar.actors[who].skeleton, side)
				target = grip
			else:
				contact = pose[side + "HandIndex3"] * c.seated[who].fingertips[side].bone_local_point
				target = key.point if who == "adela_voss" else note[low + "_target"]
			metrics[prefix + "_error"] = contact.distance_to(target) * 1000.
			# Required wrist if the current grip orientation is preserved.
			var wrist = hand.origin + target - contact
			if who == "stacy":
				wrist += goal - fan
			metrics[prefix + "_overreach"] = maxf(0., shoulder.distance_to(wrist) - length_m) * 1000.
	return metrics


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var sources = {"probe": FileAccess.get_sha256(get_script().resource_path),
		"parent": FileAccess.get_sha256(folder + "/v4_walk.gd"),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")}
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_band_fit", "source": sources,
		"scope": "Live transport seeks at 24 fps. Checks motion, sampled targets and reach. " +
			"Drape matrices allow separate analysis against the upright.",
		"songs": evidence, "checks": checks, "status": "FAIL" if failures else "PASS"
	}, "  "))
	receipt.close()
