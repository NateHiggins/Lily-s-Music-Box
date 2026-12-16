extends "res://showcase/ink_stage.gd"
## The two existing performers supply the Moon and Sun player silhouettes.
var troupe = preload("res://showcase/ward_lindy.gd").new()
var actor
var parcel
var trim_pivots = []
var stride = 0.
var seat = -1

var appearance = []
var bench_yaw = 0.
var glance = 0.


func fit(city, role, look = []):
	appearance = look.duplicate()
	seat = role
	conductor = city
	add_child(troupe)
	troupe.band = self
	troupe.add_child(troupe.music)
	var dress = seat == 1 if look.is_empty() else look[3] == 1
	actor = troupe.make_partner(1 if dress else -1, not look.is_empty())
	actor.side = -1 if seat == 0 else 1
	troupe.scale = Vector3.ONE * 1.31
	if not look.is_empty():
		var costume = preload("res://showcase/v4/costume.gd").new()
		costume.fit(self, actor, look)
		trim_pivots = costume.trim_pivots
	parcel = Node3D.new()
	actor.hands[0].add_child(parcel)
	parcel.scale = Vector3.ONE * 2.6
	ball(parcel, 0, .07, .034, .105, .242, .105)
	bar(parcel, Vector3(0, .134, .034), Vector3(0, .231, .034), .056, "Pearl")
	ball(parcel, 0, .232, .034, .079, .027, .079, "Gold")
	hide()


func follow(delta, p, holding, music_time, sitting = false, local_speed = -1., lead_step = null):
	var dest = p[1]
	var distance = global_position.distance_to(dest)
	var walk = clampf(distance * 4., 0., 1.)
	var snap_now = not visible or distance > 4.
	# The local body follows the controller exactly. Remote bodies interpolate.
	if local_speed >= 0.:
		walk = clampf(local_speed / 2.7, 0., 1.)
		snap_now = true
	show()
	global_position = dest if snap_now else global_position.lerp(dest, 1. - exp(-14. * delta))
	# The seat supports the hips. Turn the shoulders and head toward a companion.
	var facing = p[2] + PI
	var turn = wrapf(facing - bench_yaw, -PI, PI) if sitting else 0.
	var weight = 1. if snap_now else 1. - exp(-16. * delta)
	glance = lerpf(glance, clampf(turn, -1.57, 1.57), weight)
	rotation.y = bench_yaw if sitting else lerp_angle(rotation.y, facing, weight)
	stride += walk * delta * 3.1
	if music_time >= 0.:
		troupe.clock = music_time
		if lead_step:
			troupe.count = lead_step.troupe.count
		else:
			for j in range(1, troupe.CUES.size()):
				var l = troupe.CUES[j - 1]
				var r = troupe.CUES[j]
				troupe.count = lerpf(
					l[1], r[1], clampf((music_time - l[0]) / (r[0] - l[0]), 0., 1.)
				)
				if music_time < r[0]:
					break
		troupe.pose(actor, lead_step.actor if lead_step else null)
	else:
		# The walk below supplies both hands and the entire stride. Only
		# the opening sway survives from the dance. Reset spins on exit.
		troupe.count = fposmod(stride, 8.)
		var lean = .07 * sin(age * 2. + actor.side)
		actor.root.rotation.z = 0.
		actor.torso.rotation = Vector3(0., 0., lean)
		actor.head.rotation.z = -.47 * lean
	actor.head.rotation.y = .67 * glance
	if sitting:
		actor.torso.rotation = Vector3(0., .33 * glance, 0.)
	actor.root.position.x = 0.
	actor.root.position.z = 0.
	if music_time < 0.:
		actor.root.position.y = .647 + .022 * absf(sin(stride * PI)) * walk
		for i in 2:
			var dir = 2 * i - 1
			var swing = dir * sin(stride * PI) * walk
			var foot = Vector3(
				dir * .117, .043 - actor.root.position.y + .082 * maxf(0., swing), swing * .143
			)
			if sitting:
				actor.root.position.y = .465 / troupe.scale.y + .192
				foot = Vector3(.092 * dir, .035 - actor.root.position.y, .242)
			actor.shoes[i].position = foot
			actor.shoes[i].rotation.z = 0.
			var hip = Vector3(dir * .061, -.192, 0)
			var knee = (hip + foot) * .5 + Vector3(dir * .036, 0, .048 + .068 * maxf(swing, 0.))
			if sitting:
				knee = Vector3(.106 * dir, -.206, .234)
			connect_ends(actor.legs[i][0], hip, knee, .052)
			connect_ends(actor.legs[i][1], knee, foot, .052)
			actor.legs[i][2].position = knee
			actor.hands[i].position = Vector3(
				dir * .233, .024 + .02 * sin(age * 3.), .052 - swing * .156
			)
			if sitting:
				actor.hands[i].position = Vector3(dir * .124, -.078 + .008 * sin(age * 3.), .20)
	if p[3]:
		actor.hands[1].position = Vector3(.31 + .086 * sin(age * 17.), .51, .154)
	parcel.visible = holding
	if holding:
		actor.hands[0].position = Vector3(-.195, .149, .224)
	tick(delta)
