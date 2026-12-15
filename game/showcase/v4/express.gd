extends "res://showcase/v4/local.gd"
## A 72-second round trip shared by the club and street bands. The host's
## musical clock runs even with nobody on either platform.
const LEG = 36.
const STOP = LEG - JOURNEY
var time = 0.
var queued = -1
var side = 0
var riding_run = -1


static func spot(number):
	var slot = (number - 1) % 16
	# Two files in the gaps between the wooden benches at 2.42 and 4.86.
	var x = [.59, 1.57, 3.23, 4.08][slot >> 2]
	return Vector3(-x if slot % 2 == 0 else x, .025, -.64 if slot % 4 in [0, 3] else .64)


func prompt():
	var wait = fposmod(side * LEG + STOP - time, LEG * 2.)
	if is_zero_approx(wait):
		wait = LEG * 2.
	if ticket == side:
		return "Boarding in %d s   •   Step back to cancel" % ceili(wait)
	return "Walk aboard   •   Free local in %d s" % ceili(wait)


func advance(rail, delta):
	if not available:
		return super.advance(rail, delta)
	side = int(rail.at_far)
	var run = floori(time / LEG)
	var t = fmod(time, LEG) - STOP
	if rail.riding:
		# Rejoin a running timetable after the local pause menu closes.
		if riding_run >= 0:
			rail.elapsed = maxf(rail.elapsed, t if run == riding_run else JOURNEY)
		rail.ride(delta)
	else:
		riding_run = -1
		var landing = run % 2
		var inside = stops[side].affine_inverse() * rail.player.global_position
		if absf(inside.x) > 1.18 or absf(inside.y) > .50 or inside.z < -2.6 or inside.z >= -1.:
			ticket = -1
		if ticket < 0:
			queued = -1
		elif side == landing and t < 0.:
			queued = run
		service = [landing, maxf(0., DWELL + t), (1 << local_seat) if queued == run else 0, run + 1]
		if not super.advance(rail, delta):
			# A walk-up after departure waits for the next train.
			return false
		rail.seat_x = -.57 if local_seat % 2 == 0 else .57
		riding_run = run
		queued = -1
	if rail.riding and riding_run >= 0:
		# Enter and exit through the centre doors, then fan out along the aisle.
		var berth = spot(local_seat + 1)
		var spread = smoothstep(.84, 2.6, rail.elapsed) * (1. - smoothstep(23., 25., rail.elapsed))
		var at = rail.cab.to_local(rail.player.global_position)
		at.x = lerpf(at.x, berth.x, spread)
		at.z = lerpf(at.z, berth.z, smoothstep(.94, 1., spread))
		rail.player.global_position = rail.cab.to_global(at)
	return true
