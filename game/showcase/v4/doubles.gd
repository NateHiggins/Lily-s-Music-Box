extends RefCounted
## Scotch doubles. Each player opts in from an idle practice rack. A shot
## request is repeated until acknowledged by the host's next stroke number.
var pool
var gloves
var guest_hands
var grips = []
var seat = 0
var serial = 0
var invitation = 0
var partner = 0
var active = false
var shots = 0
var turn = 0
var pending = false
var frozen = false
var saved = {}
var target = []
var incoming = PackedFloat32Array()
var last_offer = false


func bind(item, side, rig = null):
	if item == pool and is_instance_valid(pool) and seat == side:
		return
	detach()
	seat = side
	gloves = rig
	pool = item
	if pool:
		pool.pair = self
		if pool.held:
			pool.refresh_input_hint(pool.pad)


func detach():
	cancel()
	if is_instance_valid(pool):
		pool.pair = null
		if pool.held:
			pool.refresh_input_hint(pool.pad)
	if is_instance_valid(guest_hands):
		guest_hands.queue_free()
	gloves = null
	guest_hands = null
	grips.clear()
	pool = null
	incoming.clear()


func cancel():
	if not invitation:
		return
	if is_instance_valid(guest_hands):
		guest_hands.hide()
	invitation = 0
	partner = 0
	active = false
	pending = false
	target.clear()
	if is_instance_valid(pool):
		pool.centres = saved.centres
		pool.drops = saved.drops
		pool.spin = saved.spin
		pool.count = saved.count
		pool.bearing = saved.bearing
		pool.shot_origin = pool.centres[0]
		pool.rolling = false
		pool.drawing = false
		pool.power = 0.
		pool.stroke = 0.
		for i in 5:
			pool.speeds[i] = Vector2.ZERO
			pool.balls[i].show()
			pool._draw_ball(i)
		pool.refresh_input_hint(pool.pad)
	saved.clear()


func toggle():
	if invitation:
		cancel()
	elif pool.held and not pool.versus and not pool.rolling and not pool.drawing:
		saved = {
			"centres": pool.centres.duplicate(),
			"drops": pool.drops.duplicate(),
			"spin": pool.spin.duplicate(),
			"count": pool.count,
			"bearing": pool.bearing
		}
		serial += 1
		invitation = serial
		shots = 0
		turn = 0
		pool.refresh_input_hint(pool.pad)


func watching():
	return active and turn != seat


func locked():
	return (
		invitation
		and (not active or frozen or watching() or pending or pool.rolling or pool.count == 4)
	)


func caption():
	var key = "X" if pool.pad else "F9"
	var leave = (
		"X   Play alone   /   B   Drop cue" if pool.pad else "F9   Play alone   /   Esc   Drop cue"
	)
	if not invitation:
		return (
			key + ("   Join game" if not incoming.is_empty() else "   Ask a friend to play")
		)
	if not active:
		return "Your friend picks up a cue, then presses F9 or X.\n" + leave
	var tip = "Your turn   •   " + ("Aim   Hold A" if pool.pad else "Aim   Hold left click")
	if frozen:
		tip = "Partner paused"
	elif pool.rolling:
		tip = "Wait for the balls to stop"
	elif pool.count == 4:
		tip = "You got all 4!   •   F5   Lucky Eight"
	elif pending:
		tip = "Sending shot…"
	elif watching():
		tip = ("Moon" if turn == 0 else "Sun") + "’s turn"
	elif pool.drawing:
		tip = "Let go to hit   •   %d%%" % roundi(pool.power * 100.)
	return (
		"Doubles   •   %d / 4 in   •   %d shots\n%s   /   %s"
		% [pool.count, shots, tip, leave]
	)


func packet():
	if not invitation or not is_instance_valid(pool):
		return PackedFloat32Array()
	var data = PackedFloat32Array(
		[
			invitation,
			partner,
			shots,
			wrapf(pool.bearing, -PI, PI),
			pool.power,
			int(pool.drawing),
			int(pending)
		]
	)
	if seat == 0 and active:
		data[6] = int(pool.rolling)
		data.append(turn)
		for i in 5:
			data.append(pool.centres[i].x)
			data.append(pool.centres[i].y)
			data.append(pool.drops[i])
	return data


static func valid(data, from_guest):
	if not data is PackedFloat32Array:
		return false
	if data.is_empty():
		return true
	if data.size() != 7 and (from_guest or data.size() != 23):
		return false
	for n in data:
		if not is_finite(n):
			return false
	for i in 3:
		if data[i] != floorf(data[i]) or data[i] < 0 or data[i] > 16777215:
			return false
	if (
		data[0] == 0
		or absf(data[3]) > 3.15
		or data[4] < 0
		or data[4] > 1
		or data[5] not in [0., 1.]
		or data[6] not in [0., 1.]
	):
		return false
	if data.size() == 23:
		if data[7] not in [0., 1.]:
			return false
		for j in range(8, 23, 3):
			if absf(data[j]) > .9 or absf(data[j + 1]) > .56 or data[j + 2] < 0 or data[j + 2] > 1:
				return false
	return true


func sync(nearby, paused):
	frozen = paused
	if not is_instance_valid(pool) or not pool.held or pool.versus:
		return
	if not invitation:
		if last_offer != (not incoming.is_empty()):
			last_offer = not incoming.is_empty()
			pool.refresh_input_hint(pool.pad)
		return
	var d = incoming
	if not nearby or d.is_empty() or (active and partner != int(d[0])):
		if active:
			cancel()
		return
	if frozen:
		if pool.drawing:
			pool.drawing = false
			pool.power = 0.
		return
	if not active:
		if seat and (d.size() != 23 or d[1] != invitation):
			return
		partner = int(d[0])
		active = true
		pool._rack()
	if d[1] != invitation:
		return
	if seat == 0:
		if turn == 1 and not pool.rolling and pool.count < 4 and d[2] == shots:
			pool.bearing = d[3]
			pool.power = d[4]
			pool.drawing = bool(d[5])
			if d[6] and d[4] >= .059:
				strike()
	elif d.size() == 23:
		mirror(d)


func strike():
	pool.drawing = false
	if seat == 1:
		pending = true
		return
	shots += 1
	pool.speeds[0] = Vector2.from_angle(pool.bearing) * lerpf(.22, 2.25, pool.power)
	pool.rolling = true
	pool.stroke = .22
	pool._impact(pool.centres[0], pool.power, 1.08)


func settled():
	turn = 1 - turn
	pool.power = 0.
	pool.drawing = false


func mirror(d):
	if d[2] > shots:
		shots = int(d[2])
		pending = false
		pool.drawing = false
		pool.stroke = .22
		pool._impact(pool.centres[0], d[4], 1.08)
	var was_turn = turn
	turn = int(d[7])
	pool.rolling = bool(d[6])
	if watching() or was_turn != turn or pool.rolling:
		pool.bearing = d[3]
		pool.power = d[4]
		pool.drawing = bool(d[5])
	pool.count = 0
	target.clear()
	for i in 5:
		var j = 8 + i * 3
		var drop = d[j + 2]
		if drop and not pool.drops[i]:
			pool._impact(pool.centres[i], .7, .46)
		pool.drops[i] = drop
		if i and drop:
			pool.count += 1
		target.append(Vector2(d[j], d[j + 1]))
	if not pool.rolling:
		pool.shot_origin = target[0]


func tick(delta):
	if not watching() and is_instance_valid(guest_hands):
		guest_hands.hide()
	if active and seat == 1 and target.size() == 5:
		for i in 5:
			var gap = target[i] - pool.centres[i]
			var travel = gap * (1. - exp(-delta * 32.)) if pool.rolling else gap
			pool.centres[i] += travel
			if travel.length() > .000001:
				var axis = Vector3(travel.y, 0, -travel.x).normalized()
				pool.spin[i] = Basis(axis, travel.length() / pool.RAD) * pool.spin[i]
			pool.balls[i].show()
			pool._draw_ball(i)
	pool.help.text = caption()


func spectate():
	var camera = pool.player.camera
	var centre = pool._point(Vector2.ZERO)
	camera.global_position = centre + Vector3.UP * 1.04 + pool.table.global_basis.z * 1.18
	camera.look_at(centre, Vector3.UP)
	camera.fov = 59.

	if not is_instance_valid(gloves):
		return
	if not is_instance_valid(guest_hands):
		make_hands()
	guest_hands.visible = pool.cue.visible
	if guest_hands.visible:
		guest_hands.global_position = pool.back_grip - pool.shaft_direction * .38 + Vector3.UP * .22
		for i in grips.size():
			gloves._grip_pose(grips[i], pool, i, pool.get_physics_process_delta_time(), false)


func make_hands():
	# Glove-only silhouettes let a partner lean across the table without a
	# first-person shoulder terminating in the middle of the spectator view.
	guest_hands = Node3D.new()
	pool.add_child(guest_hands)
	for i in gloves.arms.size():
		var mount = Node3D.new()
		guest_hands.add_child(mount)
		mount.scale.x = 1. if i == 0 else -1.
		var source = gloves.arms[i]
		var hand = source.get_script().new()
		mount.add_child(hand)
		var skin = source.get_node("HoseArmModel").duplicate(0)
		if not hand.bind(pool.player, skin):
			mount.queue_free()
			return
		hand.set_process(false)
		hand.reach = 1.
		hand.show()
		gloves._paint(skin)
		for part in skin.find_children("*", "MeshInstance3D", true, false):
			part.layers = 1
			part.visible = part.name.begins_with("HoseGlove")
		grips.append(hand)
