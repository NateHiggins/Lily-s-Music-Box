extends "v4_two_views.gd"
## Two actual sockets and the production mixer, with generated audio only.
var lead
var mate
var left
var right
var meter
var bus_index
var stills = {}


class Synthetic:
	var opened = false
	var opens = 0
	var closes = 0
	var samples = 0
	var stamp = 0
	var fail_open = false

	func open_mic():
		opens += 1
		opened = not fail_open
		stamp = Time.get_ticks_usec()
		return opened

	func is_open():
		return opened

	func close_mic():
		closes += 1
		opened = false

	func pull_pcm(limit):
		var data = PackedByteArray()
		var now = Time.get_ticks_usec()
		var count = mini(limit, floori((now - stamp) * .016))
		if opened and count:
			stamp = now
			data.resize(count * 2)
			for i in count:
				data.encode_s16(i * 2, roundi(12000 * sin(TAU * 440 * samples / 16000.)))
				samples += 1
		return data


func button(k, down, alt = false):
	var e = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	e.alt_pressed = alt
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func stick(k, down):
	var e = InputEventJoypadButton.new()
	e.device = 3
	e.button_index = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func dial():
	button(KEY_V, true, true)
	await process_frame
	button(KEY_V, false, true)
	await create_timer(.18).timeout


func ready_pair():
	return left.linked() and right.linked()


func clear_pair():
	return not left.target and not right.target and not left.waiting and not right.waiting


func duet():
	verify(not ProjectSettings.get_setting("audio/driver/enable_input", false), "input off at boot")
	var registered = ClassDB.class_exists(&"OrisonVoiceInput")
	verify(registered, "packaged Windows input class loaded")
	if registered:
		var idle = ClassDB.instantiate(&"OrisonVoiceInput")
		verify(not idle.is_open() and idle.pull_pcm(320).is_empty(), "closed input has no samples")
		idle.close_mic()
	lead = demo.stand.jam
	left = lead.phone
	verify(not left.microphone and not left.speaker, "no device or speaker at login")
	left.microphone = Synthetic.new()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sun_client = Guest.new()
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(sun_client)
	var code = FileAccess.get_file_as_string(folder + "/invite")
	verify(sun_client.start(demo.orchestra, code), "independent second client")
	mate = sun_client.j
	right = mate.phone
	right.microphone = Synthetic.new()
	bus_index = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus_index, "ReceiverTest")
	AudioServer.set_bus_volume_db(bus_index, -78.)
	meter = AudioEffectCapture.new()
	meter.buffer_length = 3.
	AudioServer.add_bus_effect(bus_index, meter)
	left.bus = "ReceiverTest"
	right.bus = "ReceiverTest"
	sun_client.zone = "roof"
	sun_client.h.hide()
	sun_client.player.global_position = demo.player.global_transform * Vector3(1.4, 0., -3.6)
	verify(
		await until(func(): return demo.stand.actors.has(2) and mate.roster.has(1), 7.),
		"visible in both directions"
	)
	await cards()
	if not failures:
		await round_trip()
	if not failures:
		await cutoffs()
	left.hang_up()
	mate.stop()
	AudioServer.remove_bus(bus_index)
	for label in stills:
		var path = folder + "/" + label + ".jpg"
		verify(stills[label].save_jpg(path, .9) == OK, "save handset image " + label)
	stills.clear()


func cards():
	await press(KEY_BRACKETLEFT)
	verify(demo.stand.selected == 2, "select second seat")
	await dial()
	verify(left.reviewing == 2 and not lead.direction and not left.target, "review before ringing")
	await shot("review")
	await press(KEY_ESCAPE)
	verify(not left.reviewing and not left.target and not paused, "cancel to roof")
	await dial()
	await press(KEY_ENTER)
	verify(left.token != 0 and not left.linked(), "only one end agreed")
	await press(KEY_BACKSLASH)
	verify(not left.microphone.opens and not right.speaker, "no early capture or playback")
	verify(not right.target and not right.reviewing, "no unsolicited invitation")
	await shot("waiting")
	verify(right.connect_to(mate, 1), "second end independently agrees")
	verify(await until(ready_pair, 3.), "mutual acknowledgment")
	await create_timer(.36).timeout
	verify(not left.microphone.opens and not right.microphone.opens, "both mics still closed")
	var prop = demo.gloves.jam_part.handset
	verify(prop.live and prop.is_visible_in_tree(), "physical handset rises")
	verify(demo.gloves.jam_part.uses(1) and not demo.gloves.jam_part.uses(0), "right hand only")
	verify(
		prop.grip.global_position.distance_to(demo.gloves.arms[1]._target) < .002,
		"grip within two millimetres"
	)
	await call_frame("connected")


# Keep JPEG encoding and disk writes outside the live consent heartbeat.
func call_frame(label):
	await RenderingServer.frame_post_draw
	stills[label] = root.get_texture().get_image()


func trace_line(label):
	var now = Time.get_ticks_msec()
	print(
		"LINE ", label, " at ", now, " linked ", left.linked(), "/", right.linked(),
		" reply age ms ", now - left.last_reply, "/", now - right.last_reply,
		" pending ", left.waiting, "/", right.waiting,
		" live send ", left.talking, "/", right.talking,
		" roster ", lead.roster.size(), "/", mate.roster.size()
	)


func round_trip():
	var prop = demo.gloves.jam_part.handset
	var rest = prop.bar.position.x
	meter.clear_buffer()
	button(KEY_BACKSLASH, true)
	verify(await until(func(): return right.hearing, 2.), "outbound tone reaches guest")
	await create_timer(.45).timeout
	verify(left.talking and left.microphone.opened and left.microphone.opens == 1, "held to send")
	verify(prop.talking and prop.bar.position.x > rest + .003, "moving bar and live lamp")
	verify(not left.hearing and not right.microphone.opens, "no echo or automatic reply")
	await call_frame("talk")
	trace_line("outbound")
	button(KEY_BACKSLASH, false)
	verify(not left.talking and not left.microphone.opened, "immediate stop on release")
	verify(await until(func(): return not right.speaker, 1.), "tail emptied")
	verify(not prop.talking and prop.pressure == 0., "bar released")
	mix("guest")
	trace_line("tail")
	meter.clear_buffer()
	right.press(right.KEYBOARD)
	trace_line("return press")
	verify(await until(func(): return left.hearing, 2.), "return tone reaches city")
	trace_line("return audio")
	await create_timer(.5).timeout
	verify(prop.hearing and not prop.talking and not left.microphone.opened, "receive lamp only")
	await call_frame("listen")
	right.release()
	verify(await until(func(): return not left.speaker, 1.), "city goes quiet")
	mix("city")
	trace_line("end")
	button(KEY_BACKSLASH, true)
	verify(await until(func(): return right.hearing, 2.), "second fresh press")
	demo.bill.set_process_input(false)
	button(KEY_BACKSLASH, false)
	verify(await until(func(): return not left.talking, .5), "missed release caught by polling")
	demo.bill.set_process_input(true)
	verify(not left.microphone.opened, "device closed when overlay eats release")
	left.microphone.fail_open = true
	await press(KEY_BACKSLASH)
	verify(not left.talking and left.caution and left.linked(), "device refusal stays listen only")
	left.microphone.fail_open = false
	await dial()
	verify(await until(clear_pair, 2.), "either end can hang up")
	verify(not prop.visible and not prop.pressure and not prop.live, "stowed without stale lights")
	await shot("stowed")


func mix(listener):
	var count = meter.get_frames_available()
	var samples = meter.get_buffer(count)
	var energy = 0.
	var crossings = 0
	var active = 0
	var previous = 0.
	for stereo in samples:
		energy += stereo.x * stereo.x
		if absf(stereo.x) > .002:
			active += 1
			if previous <= 0. and stereo.x > 0.:
				crossings += 1
			previous = stereo.x
	var hz = float(crossings) * AudioServer.get_mix_rate() / maxi(1, active)
	var rms = sqrt(energy / maxi(1, active))
	print("OUTPUT ", listener, " frames ", count, " active ", active, " Hz ", hz, " RMS ", rms)
	verify(active > 4000 and rms > .055 and rms < .26, listener + " • audible mixer output")
	verify(hz > 420. and hz < 470., listener + " • 440 Hz tone in range")


func cutoffs():
	stick(JOY_BUTTON_LEFT_STICK, true)
	stick(JOY_BUTTON_LEFT_STICK, false)
	verify(left.reviewing == 2, "pad review")
	stick(JOY_BUTTON_A, true)
	stick(JOY_BUTTON_A, false)
	verify(right.connect_to(mate, 1) and await until(ready_pair, 3.), "pad approval")
	stick(JOY_BUTTON_LEFT_SHOULDER, true)
	verify(await until(func(): return right.hearing, 2.), "bumper transmits")
	demo.bill._pad_changed(3, false)
	stick(JOY_BUTTON_LEFT_SHOULDER, false)
	verify(not left.microphone.opened and await until(clear_pair, 2.), "pad loss disconnects")
	for reason in ["distance", "pause", "focus", "menu", "room", "timeout", "mute"]:
		await dial()
		verify(left.reviewing == 2, "visible peer on dial card " + reason)
		await press(KEY_ENTER)
		verify(
			left.target == 2 and demo.stand.selected == 2 and right.connect_to(mate, 1),
			"fresh consent and correct selection " + reason
		)
		verify(await until(ready_pair, 3.), "new session " + reason)
		if failures:
			return
		button(KEY_BACKSLASH, true)
		verify(await until(func(): return right.hearing, 2.), "audible before " + reason)
		match reason:
			"distance":
				sun_client.player.global_position += Vector3.RIGHT * 18.
			"pause":
				sun_client.hold = true
			"room":
				sun_client.sit(Vector3(2., 10.29, -3.15), Vector3(.18, 11.51, -3.15))
			"timeout":
				sun_client.set_process(false)
				verify(await until(func(): return not left.target, 2.), "silent lost peer")
				sun_client.set_process(true)
			"focus":
				demo.bill._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"menu":
				await press(KEY_F4)
			"mute":
				await press(KEY_BRACKETRIGHT)
		verify(await until(clear_pair, 2.), "both ends dropped on " + reason)
		verify(
			not left.microphone.opened and not right.speaker and not left.talking,
			"silence after " + reason
		)
		button(KEY_BACKSLASH, false)
		if reason == "distance":
			sun_client.player.global_position -= Vector3.RIGHT * 18.
		if reason == "room":
			verify(
				await until(func(): return not lead.roster.has(2) and not demo.stand.selected, 2.),
				"private room removes old selection"
			)
			sun_client.zone = "roof"
			sun_client.h.hide()
			sun_client.player.global_position = demo.player.global_transform * Vector3(1.4, 0., -3.6)
		if reason == "menu":
			await press(KEY_F4)
		sun_client.hold = false
		await create_timer(.4).timeout
	verify(lead.muted.has(2) and not left.connect_to(lead, 2), "no call with muted seat")
	verify(not lead.direction and not lead.ticket and lead.coins == 4, "wallet and offers intact")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_phone",
		"scope": "One city, two sockets, generated PCM. Native device closed throughout.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
