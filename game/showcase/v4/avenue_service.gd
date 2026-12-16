extends RefCounted
## The club reports distance along each trip. Keep the native dictionaries
## alive across packets so wheel roll, gait, steering, voices and tram axles
## see the same continuous vehicle. A corner is a quarter arc, never a chord.
const WAIT = 4
const PERSON = 8
const BRAKE = 16
const HALF_PI = PI * .5
const MAX_SPEED = 11.
const MAX_AGE = .55
var _at = -1.
var _clock = -1.
var _trips = {}


func reset():
	_at = -1.
	_clock = -1.
	_trips.clear()


func _new(road, id, index, flags, paint, coat, cross):
	var kind = road._kinds[index]
	var swatch = kind.paint[paint]
	var hide = road.data.horse_coats[coat]
	var west = bool(flags & 1)
	var heading = -1. if west else 1.
	var side = -1. if flags & 2 else 1.
	var junction = road.data.junctions
	var shift = junction.cross_lane_offset
	var v = {
		"id": id, "kind": index, "route": flags & 3, "cross": cross,
		"paint": road._palette(Color(swatch[0], swatch[1], swatch[2])),
		"coat": road._palette(Color(hide[0], hide[1], hide[2])),
		"travel": -1., "speed": 0., "brake": false, "hand": "",
		"dir": heading, "side": side, "warned": false, "alarm": 0., "notes": 0,
		"blocked": 0., "react": 0., "wait": 0., "cruise": float(kind.speed[1])
	}
	if cross:
		v.x = (junction.east_x if side < 0. else junction.west_x) - heading * shift
		v.heading = heading
		v.finish = 2. * road.data.lod.cross_reach_m
		return v
	v.lane_west = west
	v.lane_z = road.data.site.lane_west_z if west else road.data.site.lane_east_z
	var behind = road._junction_p(v, false)
	var ahead = road._junction_p(v, true)
	var set_back = junction.cross_half_width + junction.stop_gap_m
	v.pe = behind + set_back - kind.extent[0]
	v.ps = ahead - set_back - kind.extent[1]
	v.in_radius = maxf(2.5, v.pe - behind - side * shift)
	v.out_radius = maxf(2.5, ahead + side * shift - v.ps)
	v.entry = junction.exit_run_m + v.in_radius * HALF_PI
	v.halt = v.entry + v.ps - v.pe
	v.depart = v.halt + v.out_radius * HALF_PI
	v.finish = v.depart + junction.exit_run_m
	return v


func _receive(road, packet: PackedByteArray):
	if packet.size() != 292 or packet[0] != 1 or packet[1] > 12 or packet[2] > 12 or packet[3]:
		return false
	var main: Array[Dictionary] = []
	var branches: Array[Dictionary] = []
	var next = {}
	for i in 24:
		var start = 4 + 12 * i
		var cross = i >= 12
		if i % 12 >= packet[2 if cross else 1]:
			continue
		var id = packet.decode_u32(start)
		var index = packet[start + 4]
		var flags = int(packet[start + 5])
		var paint = packet[start + 6]
		var coat = packet[start + 7]
		var distance = packet.decode_u16(start + 8) * .01
		var speed = packet.decode_u16(start + 10) * .01
		if (
			not id or next.has(id) or index >= road._kinds.size() or flags >= 32
			or speed > MAX_SPEED or coat >= road.data.horse_coats.size()
		):
			return false
		var kind = road._kinds[index]
		if paint >= kind.paint.size() or (cross and (kind.get("rail", false) or flags & WAIT)):
			return false
		var v = _trips.get(id)
		if v == null:
			v = _new(road, id, index, flags, paint, coat, cross)
		elif v.kind != index or v.route != (flags & 3) or v.cross != cross:
			return false
		if distance > v.finish + .006:
			return false
		v.sample = v.halt if flags & WAIT else distance
		v.velocity = speed
		v.flags = flags
		next[id] = v
		if cross:
			branches.append(v)
		else:
			main.append(v)
	_trips = next
	road._live = main
	road._cross = branches
	return true


func _pose(road, v):
	if v.cross:
		var centre = road.data.junctions.center_z
		v.z = centre + v.heading * (v.travel - road.data.lod.cross_reach_m)
		return
	var turn = "left" if v.side < 0. else "right"
	v.p = v.pe + clampf(v.travel - v.entry, 0., v.ps - v.pe)
	if v.travel < v.entry:
		v.phase = "enter"
		v.radius = v.in_radius
		v.run = maxf(0., road.data.junctions.exit_run_m - v.travel)
		v.arc = maxf(0., HALF_PI - (v.entry - v.travel) / v.radius)
		v.hand = turn
	elif v.travel <= v.halt:
		v.phase = "stop" if v.flags & WAIT else "street"
		v.hand = turn if v.halt - v.travel < 30. else ""
		if v.flags & PERSON:
			v.hand = "stop"
	else:
		v.phase = "exit"
		v.radius = v.out_radius
		v.run = maxf(0., v.travel - v.depart)
		v.arc = minf(HALF_PI, (v.travel - v.halt) / v.radius)
		v.hand = turn if v.run <= 0. else ""


func _pedestrian(road, v, dt, step):
	# A nearby player can step into the path before a round trip completes.
	# Keep the stock ground check, courtesy notes and class-specific sounds.
	var kind = road._kinds[v.kind]
	var gap = road._person_ahead(v, kind, v.p + kind.extent[1])
	var held = bool(v.flags & PERSON)
	v.alarm = maxf(0., v.alarm - dt)
	if not held and gap == INF:
		v.warned = false
		v.notes = 0
		v.blocked = 0.
		return step
	var klass = road._classes[kind["class"]]
	if gap < INF:
		if not v.warned and v.speed > 1. and (held or gap < v.speed * 3.):
			road._alarm(v, kind, klass)
		v.blocked += dt
		var patience = road.data.timing.patience_seconds * (1 if v.notes == 0 else 3)
		if v.notes < 2 and v.alarm <= 0. and v.blocked > patience:
			road._warn(v, kind, klass, .6)
			v.notes += 1
			v.blocked = 0.
		# Prediction may run ahead of a braking packet. Leave the same
		# gap as the club so we never overshoot and have to reverse.
		step = minf(step, maxf(0., gap - road.data.timing.yield_stop_m))
	return step


func _drive(road, v, dt, age):
	var target = v.sample + v.velocity * (minf(age, .1) if v.flags & BRAKE else age)
	if not v.cross and v.sample <= v.halt:
		target = minf(target, v.halt)
	target = minf(target, v.finish)
	v.brake = bool(v.flags & BRAKE)
	if v.travel < 0.:
		v.travel = target
		v.speed = v.velocity
		_pose(road, v)
		return
	if dt <= 0.:
		return
	var lead = v.velocity * dt
	var miss = target - v.travel - lead
	var correction = miss * (1. - exp(-10. * dt))
	var room = (.45 + 3. * absf(miss)) * dt
	var step = clampf(lead + clampf(correction, -room, room), 0., MAX_SPEED * dt)
	if v.velocity == 0. or v.brake:
		step = minf(step, maxf(0., target - v.travel))
	if not v.cross and v.phase == "street":
		step = _pedestrian(road, v, dt, step)
	v.travel = minf(v.travel + step, v.finish)
	v.speed = step / dt
	_pose(road, v)


func update(road, jam, now, delta):
	var age = jam.traffic_now - jam.traffic_at
	if jam.traffic_at < 0. or not is_finite(age) or age < -.35 or age >= MAX_AGE:
		return false
	if _clock >= 0. and (now < _clock - .35 or now - _clock > .8):
		reset()
	if jam.traffic_at != _at:
		if not _receive(road, jam.avenue_data):
			return false
		_at = jam.traffic_at
	var dt = maxf(0., now - _clock) if _clock >= 0. else 0.
	_clock = maxf(now, _clock)
	road._shove_cooldown = maxf(0., road._shove_cooldown - delta)
	for v in _trips.values():
		_drive(road, v, dt, maxf(0., age))
	return true
