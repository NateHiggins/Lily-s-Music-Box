extends RefCounted
## Host-owned timetable. A ticket is a request at the current landing, never
## a client-supplied destination or movement command for another player.
const DWELL = 3.4
const JOURNEY = 26.41
var ticket = -1
var waiting = [-1, -1]
# A partner may board before the host has stepped off the roof. The
# live scene replaces these surveyed transforms on installation.
var stops = [
	Transform3D(Basis.IDENTITY, Vector3(79., 16.68, -.595)),
	Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(145.668, 16.68, 129.))
]
var local_seat = 0
var service = [0, -1., 0, 0]  # departure end, time since bell, passenger mask, run
var delay = 0.
var handled = 0
var available = false
var hold = false


func valid(data):
	return (
		data is Array
		and data.size() == 4
		and data[0] is int
		and data[0] in [0, 1]
		and data[1] is float
		and is_finite(data[1])
		and data[1] >= -1.
		and data[1] <= DWELL + JOURNEY
		and data[2] is int
		and data[2] >= 0
		and data[2] <= 3
		and data[3] is int
		and data[3] >= 0
	)


func install(rail, seat):
	local_seat = seat
	stops = [rail.track(rail.HOME), rail.deck.global_transform]
	rail.link = self


func at_gate(side, p):
	if side < 0 or stops.size() != 2 or p.is_empty():
		return false
	if p[0] != ("street" if side == 0 else "overlook"):
		return false
	var at = stops[side].affine_inverse() * p[1]
	return absf(at.y) < .56 and absf(at.x) < 1.24 and at.z >= -2.72 and at.z < -1.


func drive(delta, players):
	# A call from the other platform brings the empty car back. A missed
	# passenger who stays in the doorway will automatically catch the next one.
	var side = service[0]
	var mask = 0
	var summon = false
	for i in 2:
		if not at_gate(waiting[i], players[i]):
			continue
		if waiting[i] == side:
			mask |= 1 << i
		else:
			summon = true
	if service[1] < DWELL:
		if mask == 0 and not summon:
			service[1] = -1.
			service[2] = 0
			return
		if service[1] < 0.:
			service[1] = 0.
		service[2] = mask
		if service[1] + delta >= DWELL:
			service[3] += 1
	service[1] += delta
	if service[1] >= DWELL + JOURNEY:
		service = [1 - side, -1., 0, service[3]]


func accept(data):
	service = data
	delay = 0.


func clock():
	return minf(DWELL + JOURNEY, service[1] + delay) if service[1] >= DWELL else service[1]


func prompt():
	if ticket < 0:
		return "Walk aboard   •   Free local   /   Step back to cancel"
	if ticket != service[0] or service[1] >= DWELL:
		return "Local called   •   Wait here for the next car"
	if service[1] < 0.:
		return "Calling the local…"
	return "Leaving in %d   •   Step back to cancel" % ceili(DWELL - service[1])


func advance(rail, delta):
	if rail.riding:
		if available and hold:
			rail.wheels.volume_db = -65.
			return true
		# Finish safely even if the partner leaves while in motion.
		if available and handled == service[3] and service[1] >= DWELL:
			var correction = clampf(clock() - DWELL - rail.elapsed, -.33, .33)
			rail.elapsed = maxf(0., rail.elapsed + correction * minf(1., delta * 4.))
		rail.ride(delta)
		return true
	var side = int(rail.at_far)
	var inside = stops[side].affine_inverse() * rail.player.global_position
	if absf(inside.x) > 1.18 or absf(inside.y) > .50 or inside.z < -2.6:
		ticket = -1
	if not available:
		ticket = -1
		return false
	var t = clock() - DWELL
	if t >= 0 and handled != service[3]:
		handled = service[3]
		if ticket == service[0] and service[2] & (1 << local_seat):
			ticket = -1
			rail.depart()
			rail.seat_x = (-.66 if local_seat == 0 else .66)
			rail.elapsed = t
			rail.ride(delta)
			return true
	var progress = rail.progress_at(maxf(0., t))
	rail.update_train(
		delta, lerpf(rail.HOME, rail.far_end, progress if service[0] == 0 else 1. - progress)
	)
	var shut = smoothstep(.89, 1.36, t) * (1. - smoothstep(24.5, 25.04, t))
	rail.set_gate(shut)
	rail.signboard.text = "OVERLOOK" if service[0] == 0 else "EASTERN PLAZA"
	return false
