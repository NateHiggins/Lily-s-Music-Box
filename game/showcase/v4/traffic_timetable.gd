extends RefCounted
## The 21 outer drivers have a continuous timetable, even off camera.
## A pedestrian can hold a car, then the rest of its circuit queues behind it.
## Drivers catch up after a stop without teleporting or crossing the centre line.
const CRUISE = 5.
const BEND = 2.
const RAMP = 1.5
const RUN = (BEND + CRUISE) * RAMP * .5
const RELEASE = 2.8
const DECEL = 7.
const CLEARANCE = 1.1
const WIDTH = 1.62

# The club clock already includes half the latest measured round trip.
# Use the gap to the raw server stamp once. Never predict a lost burst
# of packets more than a quarter second through a brake or queue.
const PREDICT = .25
const EXPIRE = .55
const COUNT = 21
const BRAKE = 128
const QUEUED = 64
const SPEED_MASK = 63

var authoritative := false
var sample_age := 0.
var _received := false
var _last = -1.


func _init(blocks):
	for car in blocks.motors:
		var line = car.line
		var span = line[2] - line[1]
		var turn = PI * blocks.lane_radius(line)
		var straight = 2. * RAMP + (span - 2. * RUN) / CRUISE
		car.straight = straight
		car.half_time = straight + turn / BEND
		car.half_road = span + turn
		# Original service order, using fixed indices rather than local mileage.
		var slot = 0
		for other in car.peers:
			if other < car.index:
				slot += 1
		car.departure = RAMP + (.36 * span - RUN) / CRUISE
		car.departure += 2. * car.half_time * slot / (1 + car.peers.size())


# Each straight starts at 2 m/s, gains 2 m/s each second until cruising,
# then mirrors the ramp exactly at the far bend. Never accumulate frame time.
func scheduled(car, now):
	var t = now + car.departure
	var distance = floorf(t / car.half_time) * car.half_road
	t = fposmod(t, car.half_time)
	var span = car.line[2] - car.line[1]
	if t >= car.straight:
		return distance + span + (t - car.straight) * BEND
	if t < RAMP:
		return distance + t * (BEND + t)
	var back = car.straight - t
	if back < RAMP:
		return distance + span - back * (BEND + back)
	return distance + RUN + (t - RAMP) * CRUISE


func _stop_room(blocks, car, before, person, remaining):
	if absf(person.y) > 2.2 or before.origin.distance_squared_to(person) > 81.:
		return INF
	var front = car.spec.extent[1]
	if remaining > 5.:
		var gap = before.inverse() * person
		if gap.x > 0. and absf(gap.z) < WIDTH:
			return maxf(0., gap.x - front - CLEARANCE)
		return INF
	# Sample the swept nose where the lane turns back on itself.
	for i in 13:
		var pose = blocks.road_pose(car.line, car.travel + i * .42)
		var ahead = pose.inverse() * person
		if ahead.x > 0. and ahead.x < front + CLEARANCE and absf(ahead.z) < WIDTH:
			return maxf(0., (i - 1) * .42)
	return INF


func _occupied(car, pose, person):
	if absf(person.y) > 2.2 or pose.origin.distance_squared_to(person) > 25.:
		return false
	var at = pose.inverse() * person
	return (
		absf(at.z) < WIDTH and at.x > car.spec.extent[0] - .45
		and at.x < car.spec.extent[1] + CLEARANCE
	)


func _seed(blocks, car, now, player, visitors):
	car.travel = scheduled(car, now)
	car.speed = (car.travel - scheduled(car, now - .05)) * 20.
	_clear_spawn(blocks, car, player, visitors)


func _clear_spawn(blocks, car, player, visitors, reported = false):
	car.warned = false
	# A late guest can first see a crossing that is already occupied.
	# Pull back the unseen car before the first draw, never while driving.
	for i in 24:
		var pose = blocks.road_pose(car.line, car.travel)
		var occupied = _occupied(car, pose, player)
		for other in visitors:
			if _occupied(car, pose, other):
				occupied = true
				break
		if not occupied:
			break
		# A stationary nose may lie just inside the buffer after rounding to cm.
		car.travel -= .012 if reported and i == 0 else .42
		car.speed = 0.


func _drive(blocks, car, now, dt, player, visitors):
	var pose = blocks.road_pose(car.line, car.travel)
	var along = fposmod(car.travel, car.half_road)
	var remaining = car.line[2] - car.line[1] - along
	var stop = _stop_room(blocks, car, pose, player, remaining)
	for person in visitors:
		stop = minf(stop, _stop_room(blocks, car, pose, person, remaining))
	car.brake = stop < 4.
	# Keep opposite traffic out of the queue. Only the next car ahead matters.
	var room = INF
	for i in car.peers:
		var lead = blocks.motors[i]
		var pitch = fposmod(lead.travel - car.travel, car.half_road * 2.)
		room = minf(room, pitch - car.spec.extent[1] + lead.spec.extent[0] - 1.65)
	car.queued = room < 3.6
	if authoritative:
		# Keep the club's signals for out-of-sight walkers. A last-moment
		# crossing on this screen may stop a car sooner, never later.
		car.brake = car.brake or bool(car.report_flags & BRAKE)
		car.queued = car.queued or bool(car.report_flags & QUEUED)
	if dt <= 0.:
		return
	var allowance = maxf(0., minf(room, stop))
	var step = _follow(car, dt) if authoritative else _departure(car, now, along, remaining, dt)
	if allowance < 6.:
		# Integral of the safe speed down to the stop point. A frame longer
		# than the remaining braking time can never run past a crossing.
		var halt = sqrt(2. * allowance / DECEL)
		var t = minf(dt, halt)
		step = minf(step, DECEL * t * (halt - .5 * t))
	car.travel += step
	car.speed = step / dt


func _departure(car, now, along, remaining, dt):
	var want = scheduled(car, now) - car.travel
	# Recover a delayed departure on the straights, at most 2 m/s above
	# regular speed. After a long wait shed whole laps without changing pose.
	if want > car.half_road * 2.:
		want = fposmod(want, car.half_road * 2.)
		car.travel = scheduled(car, now) - want
	var clear = maxf(0., minf(along, remaining))
	var limit = minf(7., sqrt(BEND * BEND + 8. * clear) + .3)
	return minf(maxf(0., want), minf(limit, car.speed + RELEASE * dt) * dt)


func advance(blocks, now, player, visitors):
	authoritative = false
	sample_age = 0.
	# Seed *every* car before reading the adjacent bumpers, even on a late join.
	var reset = _last < 0. or now - _last > .8 or now < _last - .35
	if reset:
		for car in blocks.motors:
			_seed(blocks, car, now, player, visitors)
	elif now <= _last:
		return
	var dt = 0. if reset else now - _last
	for car in blocks.motors:
		_drive(blocks, car, now, dt, player, visitors)
	_last = now


func _valid(blocks, packet: PackedByteArray) -> bool:
	if blocks.motors.size() != COUNT or packet.size() != 1 + COUNT * 3 or packet[0] != 1:
		return false
	for car in blocks.motors:
		var offset = 1 + car.index * 3
		if packet.decode_u16(offset) >= car.half_road * 200.:
			return false
		if (packet[offset + 2] & SPEED_MASK) > 56:
			return false
	return true


# The wire carries one lap, but the wheel odometer never wraps to zero.
# Project correction onto the shortest path through the bend. A late
# brake report can make us wait for the leader, never reverse our wheels.
func _follow(car, dt):
	var error = wrapf(car.report_at - car.travel, -car.half_road, car.half_road)
	var lead = car.report_speed * dt
	if car.report_speed == 0. and error < .004:
		return 0.
	# Keep cruising through a late packet. Bleed off small clock errors
	# gradually instead of alternating full throttle and a hard stop.
	var correction = (error - lead) * (1. - exp(-8. * dt))
	if not car.report_flags and car.report_speed > 0.:
		var limit = (.4 + maxf(0., absf(error - lead) - .4) * 2.) * dt
		correction = clampf(correction, -limit, limit)
	return clampf(lead + correction, 0., 7. * dt)


func _read(car, packet: PackedByteArray):
	var offset = 1 + car.index * 3
	var state = int(packet[offset + 2])
	var flags = state & (BRAKE | QUEUED)
	var speed = float(state & SPEED_MASK) * .125
	var age = minf(sample_age, PREDICT) if flags else sample_age
	var ahead = speed * age
	if flags & BRAKE:
		age = minf(age, speed / DECEL)
		ahead = age * (speed - .5 * DECEL * age)
		speed -= DECEL * age
	car.report_at = packet.decode_u16(offset) * .01 + ahead
	car.report_speed = speed
	car.report_flags = flags


func advance_club(blocks, now, player, visitors, jam):
	var packet: PackedByteArray = jam.traffic
	var lag: float = jam.traffic_now - jam.traffic_at
	if (
		jam.traffic_at < 0. or not is_finite(lag) or lag >= EXPIRE or lag < -.35
		or not _valid(blocks, packet)
	):
		# Old servers and missing snapshots still have the local timetable.
		# Leave the current odometer and safe stopping distances intact.
		advance(blocks, now, player, visitors)
		return
	sample_age = maxf(0., lag)
	# Joining can show a provisional clock before the first street reply.
	# A late guest must inherit the entire queue, not just hidden vehicles.
	var reset = not _received or now - _last > .8 or now < _last - .35
	# The shared clock ticks once per rendered frame. The street may get
	# two physics ticks for the same instant, or skip ticks under load.
	# Count the clock gap once so a slow view does not lose ground.
	if not reset and now <= _last:
		return
	_received = true
	for car in blocks.motors:
		_read(car, packet)
		# Before first draw, or on a hidden lane joining a running queue,
		# start at the club's bumper, not the original departure slot.
		if reset or (not authoritative and not car.car.visible):
			var due = scheduled(car, now)
			car.travel = due + wrapf(car.report_at - due, -car.half_road, car.half_road)
			car.speed = car.report_speed
			_clear_spawn(blocks, car, player, visitors, true)
	authoritative = true
	var dt = 0. if reset else now - _last
	for car in blocks.motors:
		_drive(blocks, car, now, dt, player, visitors)
	_last = now
