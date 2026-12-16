extends RefCounted
## One private-club handset. No device is created by joining a club,
## accepting a call, or hearing a neighbour. Only a fresh press can open it.
const RATE = 16000
const LIMIT = 4800
const HEADER = 11
const ACTION = 38
const KEYBOARD = -1
var mount
var microphone
var bus = "Master"
var speaker
var last_audio = 0
var last_sample = 0
var started = 0
var last_reply = 0
var held_by = -2
var check_hold = false
var talking = false
var hearing = false
var caution = ""
var reviewing = 0
var target = 0
var token = 0
var live = false
var waiting = false
var generation = 0
var sent_generation = -1
var response_size = 0


func linked():
	return target != 0 and live


func nearby(jam, other):
	if not other or other == jam.seat or not jam.roster.has(other) or not jam.here:
		return false
	var row = jam.roster[other]
	return (
		jam.net and jam.seat and not jam.muted.has(other)
		and jam.here[0] in jam.PLACES and row[0] == jam.here[0]
		and not jam.here[7] and not row[7] and row[1].distance_to(jam.here[1]) <= 12.
		and not jam.concert.reserved() and not jam.billiards.active
		and not jam.studio.active and not jam.post.booth and not jam.post.audience
		and not jam.relay.active and not jam.florist.active and not jam.baths.active
		and not jam.workshop and not jam.tuned and not jam.offer and not jam.playback
		and not jam.shelf and not jam.direction and not jam.desk.state
		and jam.command.is_empty()
	)


func connect_to(jam, other):
	if target or waiting or not nearby(jam, other):
		return false
	reviewing = 0
	target = other
	last_reply = Time.get_ticks_msec()
	return true


func release():
	if microphone and (talking or microphone.is_open()):
		microphone.close_mic()
	held_by = -2
	check_hold = false
	talking = false


func still_held():
	if held_by == KEYBOARD:
		return Input.is_key_pressed(KEY_BACKSLASH)
	return Input.is_joy_button_pressed(held_by, JOY_BUTTON_LEFT_SHOULDER)


func press(device, watch = false):
	if not linked() or talking or Time.get_ticks_msec() - last_reply >= 650:
		return
	var fixture = not OS.get_environment("ORISON_SHOWCASE_QA").is_empty()
	if not fixture and not DisplayServer.window_is_focused():
		return
	if not microphone:
		if fixture:
			return
		if ClassDB.class_exists(&"OrisonVoiceInput"):
			microphone = ClassDB.instantiate(&"OrisonVoiceInput")
	if not microphone or not microphone.open_mic():
		release()
		caution = "Mic unavailable"
		return
	started = Time.get_ticks_msec()
	last_sample = started
	caution = ""
	held_by = device
	# Real controls are also polled in case another overlay consumes the
	# release. Synthetic controller events have no physical state to query.
	check_hold = not fixture or (watch and device == KEYBOARD)
	talking = true


func silence():
	hearing = false
	if is_instance_valid(speaker):
		speaker.stop()
		speaker.queue_free()
	speaker = null


func hang_up():
	# Keep the outstanding response length until its bytes have been
	# drained. Revoking consent invalidates all of its audio immediately.
	release()
	silence()
	target = 0
	reviewing = 0
	token = 0
	caution = ""
	live = false
	generation += 1


func reset():
	hang_up()
	waiting = false
	response_size = 0


func update(jam, paused):
	if not target and not reviewing:
		return
	var now = Time.get_ticks_msec()
	if (
		paused or not nearby(jam, target if target else reviewing)
		or (target and now - last_reply >= 650)
	):
		hang_up()
		return
	if talking and check_hold and not still_held():
		release()
	if hearing and now - last_audio > 260:
		silence()
	if talking and (
		now - started >= 20000 or now - last_sample > 1000 or not microphone.is_open()
	):
		release()
		caution = "Press again"


func request(command):
	command[0] = ACTION
	command[1] = 2 if token else 1
	command.encode_u32(2, token)
	command.encode_u32(6, target)
	waiting = true
	sent_generation = generation
	var frame = PackedByteArray([0, 0])
	if linked() and talking:
		var chunk = microphone.pull_pcm(LIMIT / 2)
		if chunk.size() > LIMIT or chunk.size() % 2:
			release()
		elif not chunk.is_empty():
			last_sample = Time.get_ticks_msec()
			frame.encode_u16(0, chunk.size())
			frame.append_array(chunk)
	return frame


func measure(buffer, offset):
	response_size = 0
	if not waiting:
		return true
	if buffer.size() < offset + HEADER:
		response_size = HEADER
		return true
	var count = buffer.decode_u16(offset + 9)
	response_size = HEADER + count
	return count <= LIMIT and count % 2 == 0


func receive(data, jam):
	waiting = false
	if sent_generation != generation or not target:
		return true
	var state = data[0]
	var number = data.decode_u32(1)
	if state == 0 or not nearby(jam, target):
		hang_up()
		return true
	if (
		state > 2 or not number or (token and number != token)
		or data.decode_u32(5) != target or (state == 1 and (live or data.size() > HEADER))
	):
		return false
	last_reply = Time.get_ticks_msec()
	token = number
	live = state == 2
	if live and data.size() > HEADER:
		play(data)
	return true


func play(data):
	if not is_instance_valid(mount) or not mount.is_inside_tree():
		return
	var fresh = not is_instance_valid(speaker)
	if fresh:
		speaker = AudioStreamPlayer.new()
		var generator = AudioStreamGenerator.new()
		generator.mix_rate = RATE
		generator.buffer_length = .28
		speaker.stream = generator
		speaker.volume_db = -6.
		speaker.bus = bus
		mount.add_child(speaker)
		speaker.play()
	var playback = speaker.get_stream_playback()
	if not playback:
		silence()
		return
	var lead = 800 if fresh else 0
	var count = (data.size() - HEADER) >> 1
	if playback.get_frames_available() < count + lead:
		return
	var stereo = PackedVector2Array()
	stereo.resize(count + lead)
	for i in count:
		var sample = data.decode_s16(HEADER + i * 2) / 32768.
		stereo[lead + i] = Vector2(sample, sample)
	if playback.push_buffer(stereo):
		last_audio = Time.get_ticks_msec()
		hearing = true
