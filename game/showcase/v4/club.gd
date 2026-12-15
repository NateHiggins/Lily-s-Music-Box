extends "res://showcase/v4/plaza.gd"
## Independent private server. One outstanding request bounds queued snapshots.
const HEADER = 36
var stage = 0
var challenge
var pending = false
var sent = 0.
var buffer = PackedByteArray()
var offer = false
var playback = false
var record = 0
var tracks = PackedByteArray()
var where = ""


func connect_club(address, invite):
	code = invite
	net = StreamPeerTCP.new()
	var err = net.connect_to_host(address, 29442)
	if err != OK:
		fail()
	return err


func stop():
	if net:
		net.disconnect_from_host()
		net = null
	super()


func fail():
	net.disconnect_from_host()
	message = "Club offline, full or invitation declined   •   F4"
	roster.clear()
	seat = 0
	playback = false
	offer = false


func take(n):
	var data = buffer.slice(0, n)
	buffer = buffer.slice(n)
	return data


func snapshot(data):
	var zone = data[6]
	var rows = expand_rows(data.slice(HEADER))
	var seconds = data.decode_double(12)
	var calendar = data.decode_double(20)
	if (
		rows == null
		or data[4] > CAP
		or data[4] < 1
		or data[5] > data[4]
		or (zone != 255 and zone >= PLACES.size())
		or not is_finite(seconds)
		or seconds < 0
		or not is_finite(calendar)
		or calendar < 0
		or calendar > 530000
	):
		return false
	for id in rows:
		if not valid(rows[id]):
			return false
	var number = data.decode_u32(0)
	if not number or (seat and number != seat):
		return false
	seat = number
	count = data[4]
	roster = rows
	minute = calendar
	var target = seconds + minf(.15, (age - sent) * .5)
	clock = target if latest < 0 or absf(clock - target) > .35 else lerpf(clock, target, .2)
	latest += 1
	if where != "" and zone == PLACES.find(where):
		record = data.decode_u32(8)
		tracks = data.slice(28, 36)
		if data[7]:
			offer = false
	return true


func step(delta, pose, look, _time, paused = false):
	if message != "":
		return
	age += delta
	clock += delta
	var public_place = pose[0] in PLACES
	here = [
		pose[0] if public_place else "",
		pose[1] if public_place else Vector3.ZERO,
		pose[2] if public_place else 0.,
		pose[3] and not paused,
		look,
		pattern,
		dancing and not paused,
		paused
	]
	if where != here[0]:
		where = here[0]
		playback = false
		offer = false
		record = 0
		tracks.clear()
	if paused or not pattern:
		offer = false
	net.poll()
	if (
		age - sent > 8.
		or net.get_status() in [StreamPeerTCP.STATUS_NONE, StreamPeerTCP.STATUS_ERROR]
	):
		fail()
		return
	if net.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var n = net.get_available_bytes()
	if n > 0:
		if buffer.size() + n > HEADER + 28 * CAP:
			fail()
			return
		var read = net.get_data(n)
		if read[0] != OK:
			fail()
			return
		buffer.append_array(read[1])
	if stage == 0 and buffer.size() >= 24:
		net.set_no_delay(true)
		challenge = take(24)
		if net.put_data(proof(challenge, "visitor")) != OK:
			fail()
			return
		stage = 1
	if stage == 1 and buffer.size() >= 32:
		if not Crypto.new().constant_time_compare(take(32), proof(challenge, "band")):
			fail()
			return
		stage = 2
	if stage != 2:
		return
	if pending and buffer.size() >= HEADER:
		var size = HEADER + 28 * int(buffer[5])
		if size > HEADER + 28 * CAP:
			fail()
			return
		if buffer.size() >= size:
			if not snapshot(take(size)):
				fail()
				return
			pending = false
	if not pending and (latest < 0 or age - sent >= .075):
		var packet = pack_rows({1: here})
		if offer:
			packet[21] |= 8
		if net.put_data(packet) != OK:
			fail()
			return
		pending = true
		sent = age
