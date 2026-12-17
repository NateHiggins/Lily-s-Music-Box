extends RefCounted
## Rail-local walking line. Adjacent stair flights overlap in plan, so keep
## elevation in the projection. Never drive movement or change collisions.
const PATH = [
	Vector3(29., 0., -4.2),
	Vector3(37.84, 3.1, -4.2),
	Vector3(37.84, 3.1, -5.75),
	Vector3(30.75, 6.2, -5.75),
	Vector3(30.75, 6.2, 4.775),
	Vector3(36.96, 8.79, 4.775),
	Vector3(36.96, 8.79, 3.225),
	Vector3(30.83, 11.38, 3.225),
	Vector3(30.83, 11.38, 6.),
	Vector3(59., 11.38, 6.),
	Vector3(60.9, 11.38, 4.775),
	Vector3(67.25, 14.03, 4.775),
	Vector3(67.25, 14.03, 3.225),
	Vector3(60.9, 16.68, 3.225),
	Vector3(60.9, 16.68, 5.9),
	Vector3(79., 16.68, 5.9),
	Vector3(79., 16.68, 7.6),
]


# The player turns around the vertical axis. Ignore the height of the shelf
# when standing at it, but still identify a companion a floor above or below.
static func bearing(local: Vector3) -> String:
	var flat = Vector2(local.x, local.z).length()
	if flat < .5 and absf(local.y) < 2.:
		return ""
	var side = "left" if local.x < 0. else "right"
	var direction = "Ahead" if local.z < 0. else "Behind you"
	if flat < .5:
		direction = "Above you" if local.y > 0. else "Below you"
	elif absf(local.z) < absf(local.x)*.4142:
		direction = side.capitalize()
	elif absf(local.x) > absf(local.z)*.4142:
		direction = ("Ahead " if local.z < 0. else "Back ") + side
	return "   •   %s   •   %d m" % [direction, roundi(local.length())]


static func lead(at: Vector3, home: bool) -> Array:
	if at.y < .3:
		if home:
			return []
		if at.z > 11. and at.z < 32. and at.x > 9. and at.x < 26.:
			return [Vector3(26.5, 0., 15.), "Overlook train   •   Go past the corner shop"]
		if at.distance_to(PATH[0]) > .65:
			return [PATH[0], "Overlook train   •   Take the Eastern Plaza stairs"]
	if at.x < 25. or at.x > 103. or at.z < -9. or at.z > 12.:
		return []
	var best = 16.
	var leg = -1
	for i in PATH.size() - 1:
		var foot = Geometry3D.get_closest_point_to_segment(at, PATH[i], PATH[i + 1])
		var gap = at.distance_squared_to(foot)
		if gap < best:
			best = gap
			leg = i
	if leg < 0:
		return []
	var target = leg if home else leg + 1
	if at.distance_to(PATH[target]) < .65:
		target = clampi(target + (-1 if home else 1), 0, PATH.size() - 1)
	var goal = PATH[target]
	var label = "Cross the landing"
	if goal.y > at.y + .35:
		label = "Go up the stairs"
	elif goal.y < at.y - .35:
		label = "Go down the stairs"
	elif not home and target == PATH.size() - 1:
		label = "Walk onto the free train"
	elif absf(goal.x - at.x) > 8.:
		label = "Walk along the platform"
	return [goal, label]
