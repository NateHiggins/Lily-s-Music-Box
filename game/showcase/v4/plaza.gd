extends RefCounted
## Private jam. One host owns membership, the score and the transport clock.
## Seat numbers are never reused in a session, even after a removal.
const Closet = preload("res://showcase/v4/closet.gd")
const PORT = 29441
const CAP = 16
const VERSION = 5
const HostSky = preload("res://showcase/v4/skywatch.gd")
# Workrooms share a physical scene origin. Never transmit a generic
# "room" pose. Only the two public halls below have distinct club seats.
const HALLS = ["conservatory", "luggage"]
const PLACES = ["roof", "street", "shop", "arcade", "bar", "overlook", "car", "conservatory", "luggage"]
const STEP = .25
var net
var hosting = false
var code = ""
var seat = 0
var next = 2
var peers = {}
var roster = {}
var muted = {}
var clock = 0.
var minute = 0.
var sky_cue = 0
var age = 0.
var tick = 0.
var seq = 0
var latest = -1
var instrument = 0
var pattern = 0
var dancing = false
var message = ""
var here = []
var count = 0


func stop():
	if net:
		net.close()
	net = null
	peers.clear()
	roster.clear()
	muted.clear()
	seat = 0
	hosting = false
	next = 2
	code = ""
	age = 0.
	clock = 0.
	minute = 0.
	sky_cue = 0
	tick = 0.
	seq = 0
	latest = -1
	instrument = 0
	pattern = 0
	dancing = false
	message = ""
	here = []
	count = 0


func rotate():
	code = "%08d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 100000000)


func start(host, address = "", invite = "", port = PORT, bind_ip = "*"):
	stop()
	hosting = host
	net = ENetMultiplayerPeer.new()
	net.peer_connected.connect(arrive)
	net.peer_disconnected.connect(depart)
	var err
	if host:
		net.set_bind_ip(bind_ip)
		rotate()
		seat = 1
		err = net.create_server(port, CAP - 1)
	else:
		code = invite
		err = net.create_client(address, port)
	if err != OK:
		stop()
		message = "Could not open the jam"
	return err


func send(id, data, reliable = false):
	net.set_target_peer(id)
	net.transfer_mode = (
		MultiplayerPeer.TRANSFER_MODE_RELIABLE
		if reliable
		else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	)
	net.put_packet(data)


func arrive(id):
	if not hosting and id != 1:
		return
	var n = Crypto.new().generate_random_bytes(24) if hosting else PackedByteArray()
	peers[id] = {"seat": 0, "nonce": n, "last": age, "seq": -1}
	if hosting:
		send(id, n, true)


func depart(id):
	if peers.has(id):
		roster.erase(peers[id].seat)
		peers.erase(id)
	if not hosting and id == 1:
		seat = 0
		sky_cue = 0
		roster.clear()
		message = "Jam closed or invitation declined   •   F4"


func drop(id):
	net.disconnect_peer(id, true)
	depart(id)


func remove(number):
	if not hosting or number < 2:
		return
	for id in peers:
		if peers[id].seat == number:
			rotate()
			drop(id)
			return


func proof(n, role):
	return Crypto.new().hmac_digest(
		HashingContext.HASH_SHA256,
		code.to_utf8_buffer(),
		n + ("plaza%d" % VERSION + role).to_utf8_buffer()
	)


func admit(id, p, raw):
	if not hosting and p.nonce.is_empty() and raw.size() == 24:
		p.nonce = raw
		send(id, proof(raw, "visitor"), true)
		return
	if (
		raw.size() != 32
		or p.nonce.size() != 24
		or not Crypto.new().constant_time_compare(
			raw, proof(p.nonce, "visitor" if hosting else "band")
		)
	):
		drop(id)
		return
	if hosting:
		var taken = {1: true}
		for member in peers.values():
			if member.seat:
				taken[member.seat % CAP] = true
		if taken.size() >= CAP:
			drop(id)
			return
		while taken.has(next % CAP):
			next += 1
		p.seat = next
		next += 1
		send(id, proof(p.nonce, "band"), true)
	else:
		p.seat = 1
	p.nonce.clear()
	p.last = age


static func valid(row, private_flat = false):
	return (
		row is Array
		and row.size() == 9
		and row[0] is String
		and (row[0] in PLACES or row[0] == "" or (private_flat and row[0] == "flat"))
		and row[1] is Vector3
		and row[1].is_finite()
		and row[1].length() < 4096
		and row[2] is float
		and is_finite(row[2])
		and row[3] is bool
		and Closet.valid(row[4])
		and row[5] is int
		and row[5] >= 0
		and row[5] < 256
		and row[6] is bool
		and row[7] is bool
		and row[8] is int
		and row[8] >= 0
		and row[8] < 4
	)


# 448 bytes for sixteen players before the transport header.
static func pack_rows(rows):
	var buf = PackedByteArray()
	buf.resize(rows.size() * 28)
	var offset = 0
	for id in rows:
		var r = rows[id]
		buf.encode_u32(offset, id)
		for j in 3:
			buf.encode_float(offset + 4 + 4 * j, r[1][j])
		buf.encode_float(offset + 16, r[2])
		buf[offset + 20] = 254 if r[0] == "flat" else (PLACES.find(r[0]) if r[0] != "" else 255)
		buf[offset + 21] = int(r[3]) + 2 * int(r[6]) + 4 * int(r[7]) + (r[8] << 4)
		buf[offset + 22] = r[5]
		if r[4].is_empty():
			buf[offset + 23] = 255
		else:
			for j in 5:
				buf[offset + 23 + j] = r[4][j]
		offset += 28
	return buf


static func expand_rows(buf, private_flat = false):
	var rows = {}
	for offset in range(0, buf.size(), 28):
		var id = buf.decode_u32(offset)
		var place = buf[offset + 20]
		if (place >= PLACES.size() and not (private_flat and place == 254)) or rows.has(id):
			return null
		var pos = Vector3.ZERO
		for j in 3:
			pos[j] = buf.decode_float(offset + 4 + 4 * j)
		var flags = buf[offset + 21]
		var look = []
		if buf[offset + 23] != 255:
			for j in 5:
				look.append(int(buf[offset + 23 + j]))
		rows[id] = [
			"flat" if place == 254 else PLACES[place],
			pos,
			buf.decode_float(offset + 16),
			bool(flags & 1),
			look,
			int(buf[offset + 22]),
			bool(flags & 2),
			bool(flags & 4),
			flags >> 4
		]
	return rows


func receive():
	if net.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		if not hosting:
			depart(1)
		return
	net.poll()
	for j in mini(128, net.get_available_packet_count()):
		var id = net.get_packet_peer()
		var raw = net.get_packet()
		if not peers.has(id) or raw.size() > (512 if hosting else 768):
			continue
		var p = peers[id]
		if not p.seat:
			admit(id, p, raw)
			continue
		var data = bytes_to_var(raw)
		if (
			not data is Array
			or data.size() != (2 if hosting else 7)
			or not data[0] is int
			or data[0] <= p.seq
		):
			continue
		if hosting:
			if not valid(data[1]):
				continue
			roster[p.seat] = data[1]
		else:
			if (
				not data[1] is PackedByteArray
				or data[1].size() > CAP * 28
				or data[1].size() % 28
				or not data[2] is int
				or data[2] < 2
				or not data[3] is float
				or not is_finite(data[3])
				or data[3] < 0.
				or not data[4] is float
				or not is_finite(data[4])
				or data[4] < 0.
				or data[4] > 530000
				or not data[5] is int
				or data[5] < 1
				or data[5] > CAP
				or not HostSky.valid_cue(data[6])
			):
				continue
			data[1] = expand_rows(data[1])
			if data[1] == null:
				continue
			var ok = true
			for number in data[1]:
				if not number is int or number < 1 or not valid(data[1][number]):
					ok = false
					break
			if not ok:
				continue
			seat = data[2]
			roster = data[1]
			clock = (
				data[3] if latest < 0 or absf(clock - data[3]) > .3 else lerpf(clock, data[3], .25)
			)
			minute = data[4]
			count = data[5]
			sky_cue = data[6]
			latest = data[0]
		p.seq = data[0]
		p.last = age


func nearby(row):
	var visible = {}
	if row.is_empty() or row[0] == "":
		return visible
	for number in roster:
		var other = roster[number]
		if row[0] == other[0] and row[1].distance_squared_to(other[1]) < 58. * 58.:
			visible[number] = other
	return visible


func step(delta, pose, look, time, paused = false):
	if not net:
		return
	age += delta
	clock += delta
	receive()
	for id in peers.keys():
		if age - peers[id].last > (12. if peers[id].seat else 5.):
			drop(id)
	if not hosting and not seat and age > 7. and message == "":
		message = "No reply   •   F4 to retry"
	if message != "":
		return
	var public_place = pose[0] in PLACES
	here = [
		pose[0] if public_place else "",
		pose[1] if public_place else Vector3.ZERO,
		pose[2] if public_place else 0.,
		pose[3] and not paused,
		look,
		pattern,
		dancing and not paused,
		paused,
		instrument
	]
	if hosting:
		minute = time
		roster[1] = here
		count = roster.size()
	tick -= delta
	if tick > 0:
		return
	tick = .08
	seq += 1
	if hosting:
		for id in peers:
			var number = peers[id].seat
			if number and roster.has(number):
				send(
					id,
					var_to_bytes(
						[seq, pack_rows(nearby(roster[number])), number, clock, minute, count, sky_cue]
					)
				)
	elif peers.has(1) and peers[1].seat:
		send(1, var_to_bytes([seq, here]))
