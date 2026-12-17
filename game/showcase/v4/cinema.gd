extends Node3D
## Local picture only. The player eye remains the aim ray for every interaction.
## The concert's own camera has absolute priority on authored cuts.
enum Mode { EYES, FOLLOW, DIRECTOR }
const SETTINGS = "user://v4_camera.cfg"
const VIEWS = ["First person", "Third person", "Director"]
const Musician = preload("res://showcase/v4/musician.gd")
const DEVICE = preload("res://showcase/input_device.gd")
const FREE = [
	"idle",
	"point",
	"greet",
	"wave",
	"listen",
	"reply",
	"beat",
	"marvel",
	"catch",
	"shield",
	"dread",
	"wilt"
]
# Hold one neighbour for a phrase. Re-picking the nearest seat every frame
# causes the lens to swing across the aisle when two guests trade places.
var companion = 0
var gallery_mark = -1
var gallery_generation = 0
var demo
var lens = Camera3D.new()
var body
var mode = Mode.EYES
var notice = 0.
var caption = VIEWS[0]
var shot = ""
var previous_zone = ""
var quiet = 0.
var sight = Vector3.ZERO
var boom = 0.
var distance_limit = 0.
var query = PhysicsShapeQueryParameters3D.new()
var line = PhysicsRayQueryParameters3D.new()
var blocked = false
var last_pivot = Vector3.INF


func mount(world):
	demo = world
	process_priority = 80  # after glove selection, before the compositor
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	demo.add_child(self)
	lens.name = "HouseCamera"
	lens.near = .055
	var shell = SphereShape3D.new()
	shell.radius = .19
	query.shape = shell
	var file = ConfigFile.new()
	if file.load(SETTINGS) == OK:
		var saved = file.get_value("camera", "view", 0)
		if typeof(saved) == TYPE_INT and saved in [Mode.EYES, Mode.FOLLOW, Mode.DIRECTOR]:
			mode = saved
	caption = VIEWS[mode]


func _exit_tree():
	if not lens.is_inside_tree() and not lens.get_parent():
		lens.free()


func gameplay_binding(event):
	# Honour custom walking bindings, including keyboards where Z means forward.
	for action in [
		"move_forward",
		"move_back",
		"move_left",
		"move_right",
		"run",
		"jump",
		"crouch",
		"interact",
		"look_left",
		"look_right",
		"look_up",
		"look_down"
	]:
		if InputMap.has_action(action) and event.is_action(action):
			return true
	return false


func _input(event):
	if not event.is_pressed() or event.is_echo() or get_tree().paused or demo._closing:
		return
	if (
		not demo.bill.visible
		or demo.bill.menu
		or demo.bill.tucked()
		or not is_instance_valid(demo.player)
	):
		return
	var key = event is InputEventKey and (event.keycode == KEY_Z or event.physical_keycode == KEY_Z)
	var mouse = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE
	var pad = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK
	var bar = demo.bar_scene
	var in_show = (
		is_instance_valid(bar)
		and bar.act in [bar.Act.HOUSE, bar.Act.DOWNBEAT, bar.Act.APPROACH, bar.Act.LIVE]
	)
	if not (key or mouse or pad) or not (available() or in_show):
		return
	if gameplay_binding(event):
		return
	DEVICE.observe(event)
	get_viewport().set_input_as_handled()
	mode = (mode + 1) % VIEWS.size()
	caption = VIEWS[mode]
	notice = 1.75
	quiet = 0.
	var file = ConfigFile.new()
	file.set_value("camera", "view", mode)
	if file.save(SETTINGS) != OK:
		caption += "   ·   This visit only"


func available():
	if demo.bill.tucked() or demo.bill.shared_card() or not is_instance_valid(demo.gloves):
		return false
	if demo.roof_active:
		if (
			not demo.ready_for_input
			or demo._scoping
			or demo._touring
			or demo._travel_waiting
			or demo._travel_age >= 0.
		):
			return false
	elif is_instance_valid(demo.bar_scene):
		var bar = demo.bar_scene
		if not bar.post or bar.post._open_exhibit():
			return false
		if bar.act == bar.Act.LIVE:
			if not bar.director.walking:
				return false
		elif bar.act not in [bar.Act.BEFORE_SHOW, bar.Act.EXPLORE]:
			return false
		if bar.post.encore:
			var hall = bar.post.encore
			if hall.counter.mode >= 0 or hall.shops.kneel or hall.shops.reading >= 0:
				return false
		elif not bar.post.active:
			return false
	elif is_instance_valid(demo.street_scene):
		var road = demo.street_scene
		if road.phase != road.Phase.WALK or road.zoom or road.house.travel >= 0.:
			return false
		if road.grocery.mode != road.grocery.Mode.ROAM or road.grocery.carrying:
			return false
	else:
		return false
	return demo.gloves.gesture in FREE and demo.gloves.prop_action.is_empty()


func release_view(keep_waiting = false):
	if is_instance_valid(body):
		body.hide()
	if lens.is_inside_tree() and lens.current and is_instance_valid(demo.player):
		demo.player.camera.make_current()
	shot = ""
	if not keep_waiting:
		quiet = 0.
	boom = 0.
	last_pivot = Vector3.INF


func dress(delta, zone, speed):
	var player = demo.player
	var table = demo.table
	var jam = demo.stand.jam
	var live = jam.net and jam.seat and jam.here.size() >= 9 and jam.here[0] != ""
	var role = (jam.seat - 1) % 2 if live else table.seat
	if not body or body.seat != role or body.appearance != demo.book.outfit:
		if body:
			body.hide()
			body.queue_free()
		body = Musician.new()
		add_child(body)
		body.fit(demo.orchestra, role, demo.book.outfit)
	var row = [
		zone,
		player.global_position,
		player.global_rotation.y,
		demo.bill.signal_time > 0.,
		[],
		0,
		false,
		false,
		0
	]
	if live:
		# Jam coordinates can be cab-relative. Keep the controller's world pose.
		for i in [5, 6, 7, 8]:
			row[i] = jam.here[i]
	body.play(row, jam.clock)
	var dance = fmod(jam.clock, 16.) if row[6] else -1.
	if table.connected and table.state.chapter == 7 and zone == "bar":
		dance = table.dance_time()
		if table.mode == table.SOLO and is_instance_valid(demo.neighbour):
			var toward = demo.neighbour.global_position - player.global_position
			row[2] = atan2(-toward.x, -toward.z)
	if demo.memorial.seated >= 0:
		body.bench_yaw = demo.memorial.roots[demo.memorial.seated].global_rotation.y
	body.follow(delta, row, false, dance, demo.memorial.seated >= 0, speed)
	body.scale.y = .72 if player.crouched else 1.


# Query the same solid geometry as the player. A swept sphere protects the
# near corners. The centre ray also catches thin panels and starting overlaps.
func clearance(pivot, destination):
	var space = get_world_3d().direct_space_state
	query.transform = Transform3D(Basis.IDENTITY, pivot)
	query.motion = destination - pivot
	var length = query.motion.length()
	var safe = space.cast_motion(query)[0] * length
	line.from = pivot
	line.to = destination
	var hit = space.intersect_ray(line)
	if hit:
		safe = minf(safe, pivot.distance_to(hit.position) - .2)
	return maxf(0., safe - .04)


# Traffic is instanced, with no full-height physics body. Use its published
# footprint for the follow arm so a crossing cab never becomes our viewpoint.
func crosses(from, to, spec):
	var x = spec.extent
	var box = AABB(
		Vector3(x[0], 0., -spec.width * .5),
		Vector3(x[1] - x[0], 3.35 if spec.get("rail", false) else 2.46, spec.width)
	)
	return box.grow(.23).intersects_segment(from, to) != null


func in_traffic(pivot, at):
	var road = demo.world.period_traffic
	if not is_instance_valid(road):
		return false
	var a = road.to_local(pivot)
	var b = road.to_local(at)
	for group in [road._live, road._parked, road._cross]:
		for car in group:
			var spec = car
			var pos
			if car.has("px"):
				pos = [car.px, car.pz, car.yaw]
			else:
				spec = road._kinds[car.kind]
				if car.has("lane_z"):
					pos = road._world_pose(car)
				else:
					pos = [car.x, car.z, -signf(car.heading) * PI * .5]
			if absf(pos[0] - a.x) > 19. or absf(pos[1] - a.z) > 19.:
				continue
			var origin = Vector3(pos[0], road.road_height(pos[0], pos[1]), pos[1])
			if crosses(
				(a - origin).rotated(Vector3.UP, -pos[2]),
				(b - origin).rotated(Vector3.UP, -pos[2]),
				spec
			):
				return true
	for motor in demo.street_scene.house.exterior.blocks.motors:
		var car = motor.car
		if car.visible and car.global_position.distance_squared_to(pivot) < 180.:
			if crosses(car.to_local(pivot), car.to_local(at), motor.spec):
				return true
	return false


# A solo stand-in needs the open part of the arrival aisle, not the bench.
# Never move a network player or change the controller heading.
func solo_partner(feet):
	var bar = demo.bar_scene
	var across = -demo.player.global_basis.z
	if mode == Mode.DIRECTOR and bar.post.entry.distance_to(feet) < .85:
		across = bar.room.global_basis.x
	var offset = across * (1.38 if mode == Mode.DIRECTOR else 1.85)
	# The red door opens beside a projecting wall. Ease the outstretched
	# glove into the aisle only when the player faces in from the sill.
	var frame = bar.room.global_basis
	var gap = bar.room.to_local(feet).distance_to(bar.post.threshold)
	var into_room = smoothstep(.75, .98, across.dot(-frame.x))
	offset -= frame.z * (.42 * into_room * (1. - smoothstep(.9, 2.1, gap)))
	return ["bar", feet + offset, atan2(offset.x, offset.z), false, false, 0]


func carriage(pivot, rail, framing):
	# Both saloons are 2.76 m across. Stay inside the clerestory, away
	# from the hand straps and seats. Track the train through its curves.
	var t = rail.elapsed
	if t < 1.35 or t > rail.RUN + 1.1:
		return []
	var u = smoothstep(1.35, rail.RUN + 1.1, t)
	var point = rail.cab.to_local(pivot)
	var side = -1. if point.x > .1 else 1.
	var from = point + Vector3(side * minf(4., 3.3 * framing), 0, 0)
	from.y = 1.73 - .34 * u
	from.z = lerpf(-.89, .89, u)
	return picture(rail.cab.to_global(from), pivot, 51. + 6. * u, "local")


# Seated guests and the ink chorus have no camera collision shell.
# Reject obscured angles without hiding anyone or changing their schedule.
func clear_pair(at, feet, centre):
	var bar = demo.bar_scene
	if not is_instance_valid(bar) or not bar.post.active:
		return true
	for row in bar.audience_motion.rows.values():
		if covers_pair(row.actor, at, feet, centre):
			return false
	for resident in demo.orchestra.neighbours.actors.values():
		if resident.zone == 4 and covers_pair(resident.node, at, feet, centre):
			return false
	return true


func covers_pair(actor, at, feet, centre):
	if not is_instance_valid(actor) or not actor.is_visible_in_tree():
		return false
	var place = actor.global_position
	# The gallery overlaps the benches in plan. A patron standing on
	# the upper deck cannot screen a shot composed below that deck.
	if place.y > maxf(at.y, feet.y + .8) + .08 or place.y + 2.1 < minf(at.y, feet.y):
		return false
	var guest = Vector2(place.x, place.z)
	var camera = Vector2(at.x, at.z)
	if guest.distance_squared_to(camera) < .76 * .76:
		return true
	# Protect the front of the frame while keeping the audience behind
	# the two dance marks. The second mark is reflected about their midpoint.
	for lead in [feet, 2. * centre - feet]:
		var target = Vector2(lead.x, lead.z)
		var point = Geometry2D.get_closest_point_to_segment(guest, camera, camera.lerp(target, .72))
		if point.distance_squared_to(guest) < .36 * .36:
			return true
	return false


func clear_angle(pivot, take):
	# Preserve the two-shot in narrow aisles. Try the other side of the
	# pair and then a higher, wider composition if the preferred dolly hits.
	var name_of_shot = take[3]
	var focus = take[1]
	var offset = take[0] - focus
	var angles = [0.]
	if name_of_shot == "duet" or name_of_shot == "solo":
		angles = [0., -.42, .42, -.73, .73, PI, PI - .64, PI + .64]
	elif name_of_shot == "stage":
		angles = [0., .49, -.49]
	for yaw in angles:
		var at = focus + offset.rotated(Vector3.UP, yaw)
		if name_of_shot == "duet" and not clear_pair(at, pivot, focus):
			continue
		if clearance(pivot, at) >= pivot.distance_to(at) * .91:
			take[0] = at
			return take
	if name_of_shot == "duet":
		for yaw in [0., PI, .8, -.8]:
			var at = focus + offset.rotated(Vector3.UP, yaw) * .58 + Vector3.UP * 1.25
			if clear_pair(at, pivot, focus) and clearance(pivot, at) >= pivot.distance_to(at) * .92:
				return picture(at, focus, 68., name_of_shot)
	return []


func picture(at, target, angle, name_of_shot):
	return [at, target, angle, name_of_shot]


func shoulder(eye, pivot, scale_factor):
	var forward = -eye.global_basis.z
	var angle = asin(clampf(forward.y, -.99, .99))
	var backward = demo.player.global_basis.z.rotated(
		eye.global_basis.x, clampf(angle - .16, -.92, .72)
	)
	var side = eye.global_basis.x * 1.04
	var pos = pivot + (backward * 2.96 + side) * scale_factor
	var room = demo.bar_scene
	if is_instance_valid(room) and room.post.active and not room.post.encore:
		# The benches and lounge back are below the centre ray but fill
		# the lower frame. Shorten the arm and lift above their crest.
		pos = pivot + (backward * 2.14 + side * .69) * scale_factor
		pos.y = maxf(pos.y, pivot.y + .88 * scale_factor)
	# Keep the sight line through a nearby use target, not the player's skull.
	var gaze = eye.global_position + forward * 3.45 - Vector3.UP * .34
	return picture(pos, gaze, 63., "shoulder")


func audience(pivot, centre, scale_factor, mark, travel):
	var stand = demo.stand
	if not stand.dedicated or not stand.jam.concert.screening():
		return []
	var show = stand.jam.concert
	var seat = stand.jam.seat
	var away = (pivot - centre).slide(Vector3.UP).normalized()
	if not companion or mark != gallery_mark or gallery_generation != show.generation:
		gallery_mark = mark
		gallery_generation = show.generation
		companion = 0
		var best = 3.1
		for number in stand.actors:
			var other = stand.actors[number]
			if (
				number == seat
				or not other.visible
				or stand.jam.muted.has(number)
				or absf(other.global_position.y - demo.player.global_position.y) > .85
			):
				continue
			var span = (other.global_position - pivot).slide(Vector3.UP)
			var gap = span.length()
			if gap >= best or gap < .86 or absf(span.normalized().dot(away)) > .82:
				continue
			best = gap
			companion = number
	if not stand.actors.has(companion):
		return []
	var actor = stand.actors[companion]
	var delta = (actor.global_position - pivot).slide(Vector3.UP)
	if not actor.visible or delta.length() > 3.45 or delta.length() < .65:
		return []
	var midpoint = pivot + delta * .5
	var back = (midpoint - centre).slide(Vector3.UP).normalized()
	var rail = back.cross(Vector3.UP)
	var size = clampf(scale_factor, .95, 1.38)
	var reach = (2.32 + .30 * delta.length()) * size
	var look = midpoint.lerp(centre, .66) + Vector3.UP * .24
	# Keep the two listeners in the foreground as a frame for the trio.
	# A shorter high angle fits beneath the balcony when a wall stops the dolly.
	for lift in [0., .89]:
		var at = midpoint + back * (reach - lift) + rail * (travel - .5) * .52
		at.y += 1.04 * size + lift
		if not clear_pair(at, pivot, midpoint):
			continue
		if clearance(pivot, at) < pivot.distance_to(at) * .94:
			continue
		return picture(at, look, 55. + 8. * lift - travel * 2., "gallery")
	return []


func stage_shot(pivot, scale_factor):
	var bar = demo.bar_scene
	var edit = bar.director
	var mark = edit.mark
	var seconds = edit.score_time - float(edit.cuts[mark][0])
	var end = float(edit.cuts[mark + 1][0]) if mark + 1 < edit.cuts.size() else edit.duration
	var travel = smoothstep(0., maxf(.1, end - float(edit.cuts[mark][0])), seconds)
	var centre = Vector3.ZERO
	for who in ["adela_voss", "lily", "stacy"]:
		centre += bar.actors[who].global_position / 3.
	centre += Vector3.UP * 1.28
	var away = (pivot - centre).slide(Vector3.UP)
	if away.length() < 1. or away.normalized().dot(demo.player.global_basis.z) < .25:
		return []
	var shared = audience(pivot, centre, scale_factor, mark, travel)
	if shared:
		return shared
	var side = away.normalized().cross(Vector3.UP) * (1. if mark % 2 else -1.)
	var high = .62 + .28 * (travel if mark % 2 else 1. - travel)
	var position_from_guest = (
		away.normalized() * (2.06 - travel * .48) + side * (1.52 + travel * .36) + Vector3.UP * high
	)
	return picture(
		pivot + position_from_guest * clampf(scale_factor, .96, 1.1),
		pivot.lerp(centre, .84) + Vector3.UP * .16,
		50. - 3. * travel,
		"stage"
	)


func ensemble(pivot, other, seconds, scale_factor):
	# Cut on bar lines. A partner defines the axis. Both positions stay
	# on one side of that line, preserving screen direction between cuts.
	var across = demo.player.global_basis.x
	var centre = pivot
	var span = 0.
	if is_instance_valid(other) and other.visible:
		var gap = (other.global_position - demo.player.global_position).slide(Vector3.UP)
		if gap.length() > .48 and gap.length() < 4.2:
			across = gap.normalized()
			centre += gap * .5
			span = gap.length()
	var phrase = floori(seconds / 4.) % 3
	var u = smoothstep(0., 4., fposmod(seconds, 4.))
	var swing = [-.34 + .45 * u, .64 - .24 * u, -.48 + .24 * u][phrase]
	var direction = Vector3.UP.cross(across).rotated(Vector3.UP, swing)
	# In the bar, film from the counter side of the dancers. The stage
	# stays in the background and the chorus line stays behind the pair.
	if span and is_instance_valid(demo.bar_scene) and demo.bar_scene.post.active:
		var bar = demo.bar_scene
		var depth = bar.room.global_basis.z
		var side = Vector3.UP.cross(across)
		if side.dot(depth) > 0.:
			side = -side
		if phrase == 1:
			swing = -.08 - .37 * u
		direction = side.rotated(Vector3.UP, swing * .70)
		var height = [.44 - .17 * u, .63 + .21 * u, .56 - .22 * u][phrase]
		var distance = clampf(
			(2.42 if phrase == 1 else 2.05) * scale_factor + span * .22 - .21 * u, 2.11, 3.8
		)
		return picture(
			centre + direction * distance + Vector3.UP * height,
			centre,
			[59., 49., 62.][phrase],
			"duet"
		)
	var distance = (3.38 + span * .44 - .42 * u) * scale_factor
	var height = [.44 + .44 * u, .14, 1.48 - .68 * u][phrase]
	var at = centre + direction * distance + Vector3.UP * height
	return picture(at, centre, [51., 46., 56.][phrase], "duet" if span else "solo")


func direct(pivot, scale_factor):
	var table = demo.table
	if demo.bar_scene and demo.bar_scene.act == demo.bar_scene.Act.LIVE:
		return stage_shot(pivot, scale_factor)
	if table.connected and table.state.chapter == 7 and demo.district() == "bar":
		return ensemble(pivot, demo.neighbour, table.dance_time(), scale_factor)
	if demo.memorial.seated >= 0:
		return ensemble(
			pivot, demo.neighbour, 1.5 + .85 * sin(demo.bill.elapsed * .24), scale_factor
		)
	var stand = demo.stand
	var jam = stand.jam
	# Leave the dance running, but keep the work surface under player control.
	if stand.dedicated and (jam.kind == jam.DISPATCH or jam.workshop):
		return []
	if jam.net and jam.seat and (body.playing or jam.dancing):
		var partner = stand.actors.get(stand.selected)
		return ensemble(pivot, partner, jam.clock, scale_factor)
	return []


func _process(dt):
	if demo._closing or not is_instance_valid(demo.player) or not demo.bill.visible:
		return
	# A pause keeps its background composition. The bag and casting book
	# have their own close camera and must release the body even while paused.
	if get_tree().paused:
		if demo.bill.tucked():
			release_view()
		return
	notice = maxf(0., notice - dt)
	var player = demo.player
	var eye = player.camera
	var current = get_viewport().get_camera_3d()
	if mode == Mode.EYES and not body:
		return
	if mode == Mode.EYES or (current != eye and current != lens) or not available():
		release_view()
		return
	var zone = demo.district()
	var speed = player.velocity.slide(Vector3.UP).length()
	var direction = eye.global_basis.z
	var train = demo.street_scene.house.exterior.railway if zone == "car" else null
	if train:
		direction = train.cab.global_basis.inverse() * direction
	var moving = (
		speed > .24
		or Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > .18
	)
	if direction.distance_to(sight) > .0018 or moving or previous_zone != zone:
		quiet = 0.
	else:
		quiet += dt
	sight = direction
	dress(dt, zone, speed)
	var size_factor = body.troupe.scale.y / 1.31
	var height = 1.04 * size_factor * body.scale.y
	if demo.memorial.seated >= 0:
		height -= .33
	var pivot = player.global_position + Vector3.UP * height
	var cut = previous_zone != zone or last_pivot.distance_to(pivot) > 1.8
	previous_zone = zone
	last_pivot = pivot
	var ratio = minf(1., get_viewport().get_visible_rect().size.aspect() / 1.4)
	var framing = clampf(size_factor, .8, 1.36) / maxf(.66, ratio)
	if query.exclude.is_empty():
		query.exclude = [player.get_rid()]
		line.exclude = query.exclude
	query.collision_mask = player.collision_mask
	line.collision_mask = player.collision_mask
	var take = []
	if train:
		if mode == Mode.DIRECTOR and quiet >= 1.2:
			take = carriage(pivot, train, framing)
		if take.is_empty():
			# Unobstructed free look through the passenger windows.
			release_view(true)
			return
	elif mode == Mode.DIRECTOR and quiet >= 1.2:
		take = direct(pivot, framing)
		if take and take[3] != "gallery":
			take = clear_angle(pivot, take)
	if take.is_empty():
		take = shoulder(eye, pivot, framing)
	if zone == "street" and in_traffic(pivot, take[0]):
		# Rise above the lane without moving or stopping the traffic.
		var high = pivot + player.global_basis * Vector3(.4, 2.85, 1.38)
		if in_traffic(pivot, high) or clearance(pivot, high) < 3.:
			release_view(true)
			return
		take = picture(high, pivot - player.global_basis.z * .86, 64., "crossing")
	var arm = take[0] - pivot
	distance_limit = clearance(pivot, take[0])
	# Pull in instantly on contact, float back out, and use different
	# thresholds for entering / leaving tight spaces to prevent flutter.
	blocked = distance_limit < (1.91 if blocked else 1.63) * size_factor
	if blocked:
		release_view(true)
		return
	if cut or shot != take[3]:
		boom = distance_limit
	else:
		boom = minf(distance_limit, lerpf(boom, distance_limit, 1. - exp(-5.5 * dt)))
	shot = take[3]
	var vantage = pivot + arm.normalized() * boom
	if not lens.is_inside_tree():
		add_child(lens)
	lens.set_meta(&"aim_eye", eye.get_instance_id())
	lens.environment = eye.environment
	lens.attributes = eye.attributes
	lens.far = eye.far
	lens.cull_mask = eye.cull_mask
	lens.fov = take[2]
	lens.global_transform = Transform3D(Basis.looking_at(take[1] - vantage, Vector3.UP), vantage)
	if not lens.current:
		lens.make_current()
	demo.gloves.hide()
