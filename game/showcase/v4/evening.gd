extends RefCounted
## Shared playbill for one private table. Only the host advances the story.
const VERSION = 14
const SAVE_WARNING = "Could not save the evening"
const HOME_KEYS = ["chapter", "purse", "cases", "tour", "stock", "visits"]
const HostSky = preload("res://showcase/v4/skywatch.gd")
const Doubles = preload("res://showcase/v4/doubles.gd")
var doubles = Doubles.new()
const Trail = preload("res://showcase/v4/trail.gd")
var trail = Trail.new()
const Closet = preload("res://showcase/v4/closet.gd")
var appearance = []
var partner_look = []
const Duplex = preload("res://showcase/v4/duplex.gd")
var line = Duplex.new()
var held = false
var resting = false
var away = false
var invite = ""
var nonce = PackedByteArray()
const Local = preload("res://showcase/v4/local.gd")
var trains = Local.new()
var frame_id = 0
var newest = -1
var acted = -1
var room = ""
var partner_room = ""
const PORT = 29440
const SOLO = 1
const HOST = 2
const GUEST = 3
const SAVE = "user://v4_evening.cfg"
const DREAM = [0, 1, 1, 0, 1, 0, 0, 1]
var net
var mode = 0
var seat = 0
var connected = false
var message = ""
var remote = 0
var tick = 0.

var minute = 0.
var sky_cue = 0
var players = [[], []]
var anchors = {}
var save_path = SAVE
var pending_homes = {}
var unreadable_home := ""
var retry_home_in = 0.
var state = fresh_state()
var street_age = 0.
var age = 0.
var last_action = [-1., -1.]
var last_frame = 0.
var action = false
var replay = false

var packet_count = 0


static func fresh_state():
	return {
		"chapter": 0,
		"purse": 0,
		"owner": -1,
		"beat": 0,
		"time": 0.,
		"cases": 0,
		"turn": 0,
		"duo": false,
		"tour": 0,
		"stock": 0,
		"visits": 0,
		"echo": [-1., -1., -1., -1., -1., -1.],
		"sky_cue": 0,
		"street": 0.,
		"minute": 0.
	}


func start(role, address = "127.0.0.1", port = PORT, bind_ip = "*", code = ""):
	stop()
	if role == GUEST and (code.length() != 8 or not code.is_valid_int()):
		message = "Enter the eight digits on Moon’s invitation."
		return ERR_INVALID_PARAMETER
	invite = code
	if role == HOST:
		new_invite()
	mode = role
	seat = 1 if role == GUEST else 0
	if role != GUEST:
		_load_home()
		state.chapter = clampi(state.chapter, 0, 8)
		if state.chapter in [1, 2]:
			state.chapter = 0
		if state.chapter == 7:
			state.chapter = 6
		state.cases = clampi(state.cases, 0, 6)
		state.stock = clampi(state.stock, 0, 6)
		state.visits &= (1 << state.cases) - 1
		state.duo = mode == HOST
	if role == SOLO:
		connected = true
		return OK
	net = ENetMultiplayerPeer.new()
	if role == HOST:
		net.set_bind_ip(bind_ip)
	net.peer_connected.connect(peer_in)
	net.peer_disconnected.connect(peer_out)
	var err = net.create_server(port, 1) if role == HOST else net.create_client(address, port)
	if err != OK:
		stop()
		message = "Cannot open the table. Check the address or port."
	return err


func stop():
	_flush_home()
	doubles.detach()
	trail.reset()
	line.clear()
	held = false
	resting = false
	away = false
	invite = ""
	nonce.clear()
	trains.available = false
	trains = Local.new()
	frame_id = 0
	newest = -1
	acted = -1
	room = ""
	partner_room = ""
	partner_look = []
	if net:
		net.close()
	net = null
	mode = 0
	packet_count = 0
	connected = false
	remote = 0
	players = [[], []]
	state = fresh_state()
	sky_cue = 0
	street_age = 0.
	age = 0.

	tick = 0.
	last_action = [-1., -1.]
	last_frame = 0.
	action = false
	replay = false

	message = ""


func new_invite():
	invite = "%08d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 100000000)


func proof(who):
	return Crypto.new().hmac_digest(
		HashingContext.HASH_SHA256,
		invite.to_utf8_buffer(),
		nonce + ("pair%d" % VERSION + who).to_utf8_buffer()
	)


func handshake(raw):
	if mode == GUEST and nonce.is_empty() and raw.size() == 24:
		nonce = raw
		net.put_packet(proof("sun"))
		return
	if raw.size() != 32 or nonce.size() != 24:
		return
	if not Crypto.new().constant_time_compare(raw, proof("sun" if mode == HOST else "moon")):
		net.disconnect_peer(remote, true)
		peer_out(remote)
		return
	if mode == HOST:
		net.put_packet(proof("moon"))
	connected = true
	message = ""
	last_frame = age
	nonce.clear()


func peer_in(id):
	newest = -1
	acted = -1
	remote = id
	connected = false
	last_frame = age
	message = "Checking invitation…"
	net.set_target_peer(id)
	net.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	nonce.clear()
	if mode == HOST:
		nonce = Crypto.new().generate_random_bytes(24)
		net.put_packet(nonce)


func peer_out(_id):
	if _id != remote:
		return
	doubles.detach()
	line.clear()
	held = false
	action = false
	replay = false
	packet_count = 0
	newest = -1
	acted = -1
	last_action[1 - seat] = -1.
	nonce.clear()
	away = false
	trains.available = false
	trains.waiting[1] = -1
	partner_room = ""
	partner_look = []
	if mode == GUEST:
		# The household was borrowed. Retire the snapshot and its timetable
		# without loading, saving or replacing Sun's own household on disk.
		state = fresh_state()
		street_age = 0.
		invite = ""
		trains = Local.new()
		trail.reset()
	elif mode == HOST and connected:
		new_invite()
		if state.chapter in [6, 7]:
			change(6)
	connected = false
	remote = 0
	players[1 - seat] = []
	message = ("" if mode == HOST else "Check invite or reopen with F4")


# Older evenings only stored chapter and purse. An empty ConfigFile can load
# successfully, so require both before promoting any generation.
func _read_home(path):
	var file = ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK:
		return null
	var full = file.has_section_key("party", "full_checkpoint")
	for key in HOME_KEYS:
		if not file.has_section_key("party", key):
			if full or key in ["chapter", "purse"]:
				return null
		elif typeof(file.get_value("party", key)) != TYPE_INT:
			return null
	return file


# Wardrobe previews run before the player chooses a table. Read committed
# history without writing to either generation or opening a session.
func preview_home():
	if save_path == "":
		return null
	var primary = _read_home(save_path)
	return primary if primary != null else _read_home(save_path + ".bak")


# Keep a failed checkpoint separate from the session. A guest borrows the
# host's state, and that state must never enter a local retry or a local save.
func _load_home():
	unreadable_home = ""
	if save_path == "":
		return
	var file = ConfigFile.new()
	if pending_homes.has(save_path):
		file = pending_homes[save_path]
		message = SAVE_WARNING
		retry_home_in = 0.
	elif FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak"):
		file = _read_home(save_path)
		if file == null:
			# Ignore an abandoned .tmp. Only a committed backup can repair a save.
			file = _read_home(save_path + ".bak")
			if file == null:
				unreadable_home = save_path
				message = SAVE_WARNING
				return
			for key in HOME_KEYS:
				file.set_value("party", key, file.get_value("party", key, 0))
			pending_homes[save_path] = file
			_flush_home()
	for key in HOME_KEYS:
		state[key] = int(file.get_value("party", key, 0))


func remember():
	if save_path == "" or mode not in [SOLO, HOST]:
		return
	if unreadable_home == save_path:
		message = SAVE_WARNING
		return
	var file = ConfigFile.new()
	# A short write ending after the balance must not pass as a legacy save.
	file.set_value("party", "full_checkpoint", true)
	for key in HOME_KEYS:
		file.set_value("party", key, state[key])
	pending_homes[save_path] = file
	_flush_home()


func _flush_home():
	if mode not in [SOLO, HOST] or not pending_homes.has(save_path):
		return
	if _replace_home(pending_homes[save_path]):
		pending_homes.erase(save_path)
		if message == SAVE_WARNING:
			message = ""
	else:
		retry_home_in = 3.
		if message == "":
			message = SAVE_WARNING


func _replace_home(file):
	var temp = save_path + ".tmp"
	if DirAccess.dir_exists_absolute(temp) or file.save(temp) != OK:
		return false
	var check = ConfigFile.new()
	if check.load(temp) != OK:
		return false
	for key in HOME_KEYS:
		if (
			not check.has_section_key("party", key)
			or check.get_value("party", key) != file.get_value("party", key)
		):
			return false
	# Windows can remove the destination during rename. Keep verified prior
	# bytes until another generation commits, even if the process dies.
	var backup = save_path + ".bak"
	if FileAccess.file_exists(save_path):
		var digest = FileAccess.get_sha256(save_path)
		if digest == "":
			return false
		var keep = backup
		if _read_home(save_path) == null:
			# Never rotate a damaged primary over the last readable checkpoint.
			if _read_home(backup) == null:
				return false
			keep = save_path + ".damaged-" + digest
		if DirAccess.dir_exists_absolute(keep):
			return false
		if keep == backup or not FileAccess.file_exists(keep):
			if DirAccess.copy_absolute(save_path, keep) != OK:
				return false
		if FileAccess.get_sha256(keep) != digest:
			return false
	if DirAccess.rename_absolute(temp, save_path) == OK:
		return true
	if not FileAccess.file_exists(save_path) and FileAccess.file_exists(backup):
		DirAccess.rename_absolute(backup, save_path)
	return false


func change(chapter):
	state.chapter = chapter
	state.time = 0.
	state.beat = 0
	state.turn = 0
	remember()


func beside(id, zone):
	var p = players[id]
	return p.size() > 0 and p[0] == zone


func near(id, tag, radius):
	return (
		anchors.has(tag)
		and players[id].size() > 0
		and players[id][1].distance_to(anchors[tag]) <= radius
	)


func paired(zone, limit = 6.):
	return (
		beside(0, zone)
		and (mode == SOLO or (beside(1, zone) and players[0][1].distance_to(players[1][1]) < limit))
	)


# The saved purse may reflect an earlier partner. Route by the two live
# personal counts without ever rolling the table's earned credit back.
func next_call():
	if not connected or mode not in [HOST, GUEST] or state.chapter != 8:
		return -1
	if players[0].size() != 6 or players[1].size() != 6:
		return -1
	return mini(players[0][5], players[1][5])


func joint_call():
	var next = next_call()
	if next < 0 or next >= 6 or not paired("orison", 5.5):
		return -1
	if room == "line" + str(next) and room == partner_room:
		return next
	return -1


# Do not let the last held button play a whole dream during a network stall.
func waiting_for_update():
	return connected and mode != SOLO and age - last_frame > .6


func can_replay():
	if state.chapter != 8 or state.cases != 6 or not connected or line.id >= 0:
		return false
	if room != "" or partner_room != "":
		return false
	for id in 1 if mode == SOLO else 2:
		if players[id].is_empty() or players[id][5] != 6:
			return false
	return true


# The guide and the shared simulation must agree on reach.
func can_lift(id):
	return beside(id, "shop") and near(id, "bottle", 2.6)


func can_deliver(id):
	return id == state.owner and beside(id, "shop") and near(id, "till", 3.)


func play(id):
	if not connected or resting or away or waiting_for_update() or age - last_action[id] < .16:
		return
	last_action[id] = age
	var duo = mode == HOST
	match state.chapter:
		0:
			if can_lift(id):
				state.owner = id
				change(1 if duo else 2)
		1:
			if id == state.owner and paired("shop", 2.75):
				state.owner = 1 - id
				change(2)
		2:
			if can_deliver(id):
				state.owner = -1
				state.purse += 5
				change(3)
		3:
			if not paired("arcade") or (duo and id != state.turn):
				return
			if state.beat == 0:
				if state.purse < 1:
					return
				state.purse -= 1
			state.beat += 1
			state.turn = 1 - id if duo else 0
			if state.beat >= 6:
				change(4)
		4:
			if paired("overlook", 14.):
				change(5)
		5:
			if paired("overlook", 14.) and players[id][4]:
				state.purse += 1
				change(6)
		6:
			if paired("bar", 3.):
				state.beat |= 1 << id
				if state.beat == (3 if duo else 1):
					change(7)
		7:
			if state.time < 16. or not paired("bar"):
				return
			if duo and id != DREAM[state.beat]:
				return
			state.beat += 1
			if state.beat == DREAM.size():
				state.purse += 2
				change(8)
		8:
			if id == 0 and replay:
				if can_replay():
					state.tour += 1
					change(0)
				return
			var phone = joint_call()
			if phone >= 0:
				if line.ready == 3:
					line.strike(id)
				else:
					line.invite(phone, id, [players[0][5], players[1][5]])
			elif beside(id, "orison") and near(id, "box", 2.45):
				if id == 0 and state.stock < 6 and state.purse >= 2:
					state.purse -= 2
					state.stock += 1
					remember()


func valid_pose(p):
	return (
		p is Array
		and p.size() == 6
		and p[0] is String
		and (
			p[0]
			in [
				"roof",
				"street",
				"shop",
				"bar",
				"performance",
				"arcade",
				"overlook",
				"car",
				"orison",
				"room",
				"dream"
			]
		)
		and p[1] is Vector3
		and p[1].is_finite()
		and p[1].length() < 4096
		and p[2] is float
		and is_finite(p[2])
		and p[3] is bool
		and p[4] is bool
		and p[5] is int
		and p[5] >= 0
		and p[5] <= 6
	)


func send_packet(payload, reliable):
	net.set_target_peer(remote)
	net.transfer_mode = (
		MultiplayerPeer.TRANSFER_MODE_RELIABLE
		if reliable
		else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	)
	net.put_packet(var_to_bytes(payload))


func receive():
	if net.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		if remote:
			peer_out(remote)
		return
	net.poll()
	for j in mini(net.get_available_packet_count(), 64):
		var sender = net.get_packet_peer()
		var raw = net.get_packet()
		if not remote or sender != remote or raw.size() > 1600:
			continue
		if not connected:
			handshake(raw)
			continue
		var data = bytes_to_var(raw)
		if (
			not data is Array
			or data.size() != 10
			or not Doubles.valid(data[9], mode == HOST)
			or not Closet.valid(data[8])
			or not data[6] is bool
			or data[0] != VERSION
			or not valid_pose(data[1])
			or not data[3] is int
			or data[3] < 0
			or not data[5] is String
			or data[5].length() > 32
		):
			continue
		if mode == HOST:
			if (
				not data[7] is bool
				or not data[2] is int
				or not data[4] is int
				or data[4] not in [-1, 0, 1]
			):
				continue
			if data[3] > newest:
				away = data[6]
				partner_room = data[5]
				line.holds[1] = data[7]
				players[1] = data[1]
				trains.waiting[1] = data[4]
			# A reliable press can arrive after an unreliable movement.
			# Consume it once, only against the cue the player actually saw.
			if data[2] >= 0 and data[3] > acted:
				acted = data[3]
				if data[2] == cue() and not doubles.invitation:
					play(1)
		else:
			if data[3] <= newest or not trains.valid(data[4]):
				continue
			var snapshot = data[2]
			if not snapshot is Dictionary or snapshot.size() != state.size():
				continue
			var ok = true
			for key in state:
				if typeof(snapshot.get(key)) != typeof(state[key]):
					ok = false
			if (
				not ok
				or not HostSky.valid_cue(snapshot.sky_cue)
				or not is_finite(snapshot.street)
				or snapshot.street < state.street
				or snapshot.street > 315576000.
				or not is_finite(snapshot.minute)
				or snapshot.minute < 0.
				or snapshot.minute > 530000.
				or not is_finite(snapshot.time)
				or snapshot.turn not in [0, 1]
				or snapshot.chapter < 0
				or snapshot.chapter > 8
				or snapshot.beat < 0
				or snapshot.beat > 7
				or snapshot.stock < 0
				or snapshot.stock > 6
				or snapshot.cases < 0
				or snapshot.cases > 6
				or not Trail.valid(snapshot)
			):
				continue
			if not line.accept(data[7]):
				continue
			# Snap on joining, pausing or resuming after a stalled connection.
			if newest < 0 or resting or data[6] or absf(snapshot.street - street_age) > .24:
				street_age = snapshot.street
			else:
				street_age = lerpf(street_age, snapshot.street, .24)
			state = snapshot
			trains.accept(data[4])
			players[0] = data[1]
		if data[3] > newest:
			doubles.incoming = data[9]
			newest = data[3]
			partner_look = data[8]
			partner_room = data[5]
			away = data[6]
			last_frame = age
		packet_count += 1


# Interpolate between host packets for presentation only. The campaign still
# checks actions and opens the dial against the last confirmed time.
func dance_time() -> float:
	var lead := 0.
	if mode == GUEST and connected and newest >= 0 and not trains.hold:
		lead = clampf(age - last_frame, 0., .12)
	return state.time + lead


func cue():
	if joint_call() >= 0:
		return 1000 + 16 * line.serial + 2 * joint_call() + int(line.ready == 3)
	return state.chapter * 16 + (0 if state.chapter == 6 else state.beat)


func step(delta, p):
	if not mode:
		return
	age += delta
	if mode in [SOLO, HOST] and pending_homes.has(save_path):
		if not message:
			message = SAVE_WARNING
		retry_home_in -= delta
		if retry_home_in <= 0.:
			_flush_home()
	players[seat] = p
	line.holds[seat] = held
	if net:
		receive()
	if mode == GUEST and not connected and age > 6. and message.is_empty():
		message = "No reply • F4 to retry"
	if remote and net and age - last_frame > (9. if connected else 4.):
		net.disconnect_peer(remote, true)
		peer_out(remote)
	trains.hold = connected and (resting or away or waiting_for_update())
	if connected and mode != SOLO:
		doubles.sync(paired("bar", 6.) and near(0, "pool", 4.) and near(1, "pool", 4.), trains.hold)
	trains.available = mode != SOLO and connected and newest >= 0
	if not trains.hold and (mode == HOST or (mode == GUEST and connected and newest >= 0)):
		street_age += delta
	if mode == HOST:
		trains.waiting[0] = trains.ticket
		if not trains.hold:
			trains.drive(delta, players)
	elif mode == GUEST and not trains.hold:
		trains.delay = minf(.2, trains.delay + delta)
	if mode != GUEST and connected and not trains.hold:
		state.minute = minute
		state.sky_cue = sky_cue
		if trail.advance(delta, self):
			remember()
		if mode == HOST and line.id >= 0:
			if line.done:
				if room != "line" + str(line.id) and partner_room != "line" + str(line.id):
					line.clear()
			elif line.id != joint_call():
				line.clear()
			else:
				line.advance(delta)
		if action and not doubles.invitation:
			play(0)
		if state.chapter == 6 and not paired("bar", 3.):
			state.beat = 0
		if state.chapter == 7:
			state.time += delta
			if not paired("bar", 6.):
				change(6)
		if state.chapter == 8:
			var solved = players[0][5] if mode == SOLO else next_call()
			if solved > state.cases:
				state.purse += 3 * (solved - state.cases)
				state.cases = solved
				remember()
	tick -= delta
	if net and connected and (tick <= 0 or action):
		tick = .067
		frame_id += 1
		if mode == HOST:
			state.street = street_age
		var command = cue() if action and not trains.hold else -1
		send_packet(
			[
				VERSION,
				p,
				state if mode == HOST else command,
				frame_id,
				trains.service if mode == HOST else trains.ticket,
				room,
				resting,
				line.packet() if mode == HOST else held,
				appearance,
				doubles.packet()
			],
			action
		)
	action = false
	replay = false
