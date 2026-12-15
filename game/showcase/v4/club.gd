extends "res://showcase/v4/plaza.gd"
## Independent private server. One outstanding request bounds queued snapshots.
const HEADER = 55
const ITEMS = preload("res://showcase/v4/souvenir.gd").STOCK
const ERRORS = [
	"",
	"",
	"Collection changed • Try again",
	"Finish your gift first",
	"Stand within four metres",
	"Already owned",
	"Record at a new venue for 2¢"
]
var secret
var revision = 0
var coins = 0
var owned = 0
var placed = 0
var stamps = 0
var direction = 0
var gift_item = 0
var partner = 0
var ticket = 0
var command = PackedByteArray()
var processing_order = false
var shelf = false
var item = 0
var home = false
var notice = ""
var until_time = 0.


func identity():
	var path = "user://v4_house.key"
	var local
	if FileAccess.file_exists(path):
		local = FileAccess.get_file_as_bytes(path)
		if local.size() != 32:
			return false
	else:
		local = Crypto.new().generate_random_bytes(32)
		var f = FileAccess.open(path, FileAccess.WRITE)
		if not f:
			return false
		f.store_buffer(local)
		f.close()
		if FileAccess.get_file_as_bytes(path) != local:
			return false
	secret = Crypto.new().hmac_digest(HashingContext.HASH_SHA256, local, challenge.slice(0, 16))
	var hash = HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(secret)
	return net.put_data(hash.finish()) == OK


func ask(op, target = 0):
	if command.size() or processing_order or not seat:
		return
	command.resize(10)
	command[0] = op
	command[1] = gift_item if op >= 5 else item
	command.encode_u32(2, revision)
	command.encode_u32(6, target)
	notice = ""


func control(k, selected):
	if k == KEY_F8:
		shelf = not shelf
		notice = ""
	elif k == KEY_Y and direction == 2:
		ask(5, ticket)
	elif k == KEY_N and direction:
		ask(6, ticket)
	elif shelf:
		match k:
			KEY_COMMA, KEY_PERIOD:
				item = posmod(item + (1 if k == KEY_PERIOD else -1), 6)
				notice = ""
			KEY_ENTER, KEY_KP_ENTER:
				if not (owned & (1 << item)):
					ask(1)
				elif home:
					ask(3 if placed & (1 << item) else 2)
			KEY_F3:
				if selected and owned & (1 << item) and not (placed & (1 << item)):
					ask(4, selected)
			KEY_ESCAPE:
				shelf = false
			_:
				return false
	else:
		return false
	return true


func caption(selected):
	if processing_order or command.size():
		return "Waiting for the club…"
	if notice != "" and age < until_time:
		return notice
	if direction == 2:
		return "Seat %d offers %s   •   Y Accept   N Decline" % [partner, ITEMS[gift_item]]
	if direction == 1:
		return "Offering %s to seat %d   •   N Cancel" % [ITEMS[gift_item], partner]
	if not shelf:
		return ""
	var bit = 1 << item
	if not owned & bit:
		return "Enter   Buy for 2¢   •   F8 Close"
	if placed & bit:
		return "Enter   Pack away" if home else "Installed at 4B"
	if home:
		return "Enter   Install in your room"
	if selected:
		return "F3   Offer to seat %d   •   [ Next seat" % selected
	return "Visit 4B to install   •   [ Select a neighbour for a gift"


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
	revision = data.decode_u32(36)
	coins = data[40]
	owned = data[41]
	placed = data[42]
	stamps = data[43]
	var status = data[44]
	if processing_order:
		processing_order = false
	if status > 1 and status < ERRORS.size():
		notice = ERRORS[status]
		until_time = age + 2.
	direction = data[45]
	gift_item = data[46]
	partner = data.decode_u32(47)
	ticket = data.decode_u32(51)
	if gift_item >= 6 or direction > 2:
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
	if stage == 0 and buffer.size() >= 40:
		net.set_no_delay(true)
		challenge = take(40)
		if net.put_data(proof(challenge, "visitor")) != OK:
			fail()
			return
		stage = 1
	if stage == 1 and buffer.size() >= 32:
		if not Crypto.new().constant_time_compare(take(32), proof(challenge, "band")):
			fail()
			return
		if not identity():
			fail()
			message = "Check your local 4B key and retry"
			return
		stage = 2
	if stage == 2 and buffer.size() >= 1:
		var fresh = take(1)[0]
		var reply = (
			secret
			if fresh
			else Crypto.new().hmac_digest(HashingContext.HASH_SHA256, secret, challenge)
		)
		if fresh > 1 or net.put_data(reply) != OK:
			fail()
			return
		stage = 3
	if stage != 3:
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
		processing_order = not command.is_empty()
		if not processing_order:
			command.resize(10)
			command.fill(0)
		packet.append_array(command)
		command.clear()
		if net.put_data(packet) != OK:
			fail()
			return
		pending = true
		sent = age
