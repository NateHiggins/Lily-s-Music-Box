extends Node3D
## The eleven trades share the public promenade. Positions are in passage metres.
const Device = preload("res://showcase/input_device.gd")
# Door suffix, title, frontage interval, action, ledger, effort, social bearing, noise.
const TRADES = [
	[
		"FUNERAL_PARLOUR",
		"Funeral Parlour",
		38.6,
		44.2,
		"Turn the register",
		"Service at 2:15. The space for a name is still warm.",
		"wring",
		-.8,
		"Book slam"
	],
	[
		"SHOE_REBUILDING",
		"Shoe Rebuilding",
		44.2,
		50.3,
		"Run the finisher",
		"Size 8½. Mud in the arcade matches the left sole. No right prints.",
		"punch",
		.6,
		"Belt slip"
	],
	[
		"KEYS_CUT",
		"Keys Cut",
		50.3,
		54.4,
		"Grind a blank",
		"Two copies after hours. One went to Otis. Who took the other?",
		"dab",
		.3,
		"Grinding sparks"
	],
	[
		"NEWS_CIGARS",
		"News & Cigars",
		54.4,
		57.4,
		"Try the punchboard",
		"Unpaid plays on tab 215. Prize claimed with a pawn ticket.",
		"flick",
		-.1,
		"Hatch slam"
	],
	[
		"PHOTO_SUPPLIES",
		"Photo Supplies",
		38.6,
		44.6,
		"Squeeze the bulb",
		"Negative 215. Eleven clerks sat for this portrait. Twelve came out.",
		"dab",
		.4,
		"Flashbulb"
	],
	[
		"OTIS___SON",
		"Otis & Son",
		44.6,
		50.1,
		"Draw a soda",
		"Poison cupboard key missing. Both copies still on the ring.",
		"press",
		.8,
		"Soda hiss"
	],
	[
		"RADIO_SERVICE",
		"Radio Service",
		50.1,
		53.8,
		"Tune the horn",
		"2:15 a.m. A voice between stations reads the funeral register backwards.",
		"slash",
		.5,
		"Static arc"
	],
	[
		"PAWNBROKER",
		"Pawnbroker",
		53.8,
		58.9,
		"Wind the clocks",
		"Nine stopped clocks. Nine unclaimed tags. Same signature as parcel 215.",
		"press",
		.7,
		"Midnight chimes"
	],
	[
		"MODEL_LAUNDRY",
		"Model Laundry",
		1.,
		9.65,
		"Feed the mangle",
		"Ticket 215. A clean collar came back with a muddy shoeprint.",
		"wring",
		0.,
		"Steam burst"
	],
	[
		"HARDWARE_PAINT",
		"Hardware & Paint",
		9.65,
		18.42,
		"Shake the paint",
		"Claw hammer lent to the night porter. Returned in yellow paint. Porter missing.",
		"slash",
		-.2,
		"Shaker clatter"
	],
	[
		"LUNCHEONETTE",
		"Luncheonette",
		18.42,
		27.,
		"Pump the syrup",
		"Coffee beyond the rope, 2:15. Eleven cups paid for. Twelve rings on the table.",
		"flick",
		-.1,
		"Griddle pop"
	]
]
const WINDOW_LINES = [
	"The mantel clock stopped at a quarter past two.",
	"A left shoe. Someone bought the other half.",
	"One bright key. One empty hook.",
	"A pawn ticket clipped to the morning edition.",
	"Hold still. The camera blinked first.",
	"Two keys on the ring. Neither looks worn.",
	"The dial hums between stations.",
	"Six watches agree to the minute.",
	"Fresh starch. Fresh mud.",
	"The night porter left a little yellow behind.",
	"Count the cups. Then count the rings."
]
var windows
var press
var studio
var hall
var hours
var doors := []
var marks := []
var castings := []
var notes := {}
var hint := ""
var pose := ""
var focus := -1
var reading := -1
var elapsed := 0.
var fallen := 0.
var ready_again := 0.
var clock_running := false
var was_closed := false
var sound := AudioStreamPlayer3D.new()
var clips := {}
var home_y := 0.
var home_roll := 0.
var kneel := false
var last_room := -1
var prints := []
var pending := false
var trail_age := -1.
var twelfth := false


func install(passage):
	for n in 11:clips[n]=preload("res://showcase/shop_foley.gd").sound(n)
	hall = get_parent()
	hours = passage.finish.hours_director
	windows = preload("res://showcase/shop_windows.gd").new()
	windows.name = "NightWindows"
	add_child(windows)
	windows.install(passage)
	var walls = preload("res://showcase/shop_backdrops.gd").new()
	add_child(walls)
	walls.install(passage)
	_shelter_shop_views(passage)
	# Remove the whole cart, including its axle trim, hull, locks and interaction.
	# Hours and passage residency both retain this array, so clear it in place.
	for cart in passage.finish.pushcarts:
		cart.set_passage_active(false)
		cart.queue_free()
	passage.finish.pushcarts.clear()
	add_child(sound)
	sound.unit_size = 1.6
	sound.max_distance = 6.
	sound.volume_db = -10.
	if AudioServer.get_bus_index("SFX") >= 0:
		sound.bus = "SFX"
	for i in TRADES.size():
		var door = passage.doors["SITE_SHOP_DOOR_" + TRADES[i][0]]
		doors.append(door)
		var id = "shop_" + TRADES[i][0].to_lower().replace("___", "_")
		var cell = passage.cell_nodes[id]
		marks.append(_counter(cell, i))
	hall._light(self, marks[0].origin + Vector3(.45, .91, 0), Color("ffe4bf"), .74, 1.7)
	# Make the return to the bar an identifiable path, leaving two clear bypasses.
	var mat = MeshInstance3D.new()
	add_child(mat)
	mat.mesh = BoxMesh.new()
	mat.mesh.size = Vector3(.92, .009, 1.8)
	mat.position = Vector3(hall.START.x, .017, 56.8)
	var wool = StandardMaterial3D.new()
	wool.albedo_color = Color("702533")
	wool.roughness = .94
	mat.material_override = wool
	for side in [-1., 1.]:
		var trim = mat.duplicate()
		add_child(trim)
		trim.scale.x = .028
		trim.position.x += side * .404
		var gold = wool.duplicate()
		gold.albedo_color = Color("f8ce79")
		trim.material_override = gold
	var arrow = hall._label(self, "HARUKIYA", .024, 56.65, Color("ffdc93"), .0022)
	arrow.position.x = hall.START.x
	arrow.rotation = Vector3(-PI * .5, PI, 0)
	arrow.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")


# Reuse the opaque building triangles. A bounding box over the partitions
# would close real doorways. Leave the glass, window frames and canopy out.
func _shelter_shop_views(passage: Node3D) -> void:
	var count := 0
	for shape in passage.find_children("*", "CollisionShape3D", true, false):
		var key := str(shape.get_parent().name)
		if not key.begins_with("ArcadePlaza_shop_"):
			continue
		if not (key.ends_with("_wall_col") or key.ends_with("_roof_ceiling_col")):
			continue
		if not shape.shape is ConcavePolygonShape3D:
			continue
		var vertices: PackedVector3Array = shape.shape.get_faces()
		if vertices.is_empty():
			continue
		var indices := PackedInt32Array(range(vertices.size()))
		var shell := ArrayOccluder3D.new()
		shell.set_arrays(vertices, indices)
		var screen := OccluderInstance3D.new()
		screen.occluder = shell
		add_child(screen)
		screen.global_transform = shape.global_transform
		count += 1
	print("SHOP OCCLUSION ", count)


func _footsteps():
	# Only the left shoe walks from the finisher to the chapel. After
	# eleven entries the missing shoe starts back the other way.
	var texture = preload("res://showcase/ink_tread.gd").sole_texture()
	var path = [
		Vector3(9.18, 0, 48.21),
		Vector3(10.8, 0, 49.1),
		Vector3(13.34, 0, 49.1),
		Vector3(13.32, 0, 42.76),
		Vector3(10.83, 0, 42.76)
	]
	var points = []
	for j in path.size() - 1:
		var run = path[j].distance_to(path[j + 1])
		var count = ceili(run / .82)
		for n in count:
			points.append(path[j].lerp(path[j + 1], float(n) / count))
	for i in points.size() - 1:
		var foot = Decal.new()
		foot.texture_albedo = texture
		foot.size = Vector3(.161, .14, .315)
		foot.normal_fade = .85
		foot.visible = false
		add_child(foot)
		foot.position = points[i]
		foot.look_at(to_global(points[i + 1]))
		foot.rotate_y(.095)
		foot.translate_object_local(Vector3(-.107, .018, 0))
		prints.append(foot)


func _stamp(i: int):
	notes[i] = true
	if i == 1:
		_footsteps()
		trail_age = 0.
	if notes.size() == TRADES.size():
		pending = true
		twelfth = true
		trail_age = -1.
		for foot in prints:
			foot.rotate_y(PI)
			foot.size.x = .19
			foot.visible = false


func _track(delta: float):
	if trail_age < 0.:
		return
	trail_age += delta
	for j in prints.size():
		var foot = prints[j]
		var t = trail_age - (prints.size() - 1 - j if twelfth else j) * .309
		foot.visible = t >= 0.
		if foot.visible:
			foot.modulate = Color(1., .79, .56, lerpf(.97, .65, smoothstep(.21, 2., t)))
			foot.size.z = .315 + .085 * (1. - smoothstep(0., .31, t))
	if trail_age > prints.size() * .309 + 2.:
		trail_age = -1.


func _counter(cell, i):
	# Resolve the physical top instead of assuming all trades have the same joinery.
	var suffix = ["_bier__bier_deck_col", "_counter__countertop_col", "_counter__timber_col"][
		0 if i == 0 else (2 if i == 4 else 1)
	]
	var top = AABB()
	for shape in cell.find_children("*", "CollisionShape3D", true, false):
		if not str(shape.get_parent().name).ends_with(suffix):
			continue
		var faces = shape.shape.get_faces()
		var frame = global_transform.affine_inverse() * shape.global_transform
		top = AABB(frame * faces[0], Vector3.ZERO)
		for point in faces:
			top = top.expand(frame * point)
		break
	var at = top.get_center()
	at.y = top.end.y + .004
	var edge = doors[i].to_global(Vector3.RIGHT)
	var toward = to_local(edge) - at
	var along_x = top.size.x > top.size.z
	var run = top.size.x if along_x else top.size.z
	var axis = Vector3.RIGHT if along_x else Vector3.BACK
	at += axis * clampf(toward.dot(axis), minf(0., .48 - run * .5), maxf(0., run * .5 - .48))
	# Keep the number on the slip on the public side of the wicket.
	if i == 5:
		at = Vector3(21.35, at.y, 47.84)
	if i == 9:
		at.z = 63.16
	if i == 10:
		at = Vector3(22.96, 1.364, 63.1)  # on the pie case, beyond the open leaf
	if i == 8:
		at.z = 63.1
	toward = to_local(edge) - at
	var yaw = -1.86 if i == 10 else atan2(toward.x, toward.z)
	return Transform3D(Basis(Vector3.UP, yaw), at)


func admit():
	# Showcase trading session. Even a time jump must never drop a grille on a visitor.
	clock_running = hours.is_processing()
	was_closed = hours.is_after_hours()
	hours.set_process(false)
	hours.apply_for_minute(720.)
	focus = -1
	last_room = -1
	hint = ""
	pose = ""
	for door in doors:
		door.hold_passage(self)
		door.request_passage(hall.player)


func depart():
	if studio:
		studio.walk(0., false)
	if press:
		press.walk(0., false)
	_restore()
	reading = -1
	sound.stop()
	for door in doors:
		door.release_passage(self)
	if was_closed:
		hours.apply_for_minute(180.)
	hours.set_process(clock_running)


func contains(at: Vector3, linked: bool) -> bool:
	if at.z < 38.5:
		return linked and at.z >= 27.3 and absf(at.x - 14.) < 3.5
	return at.x >= .85 and at.x <= 27.15 and at.z <= 68.3


func room(at: Vector3) -> int:
	var rear = at.z > 60.9
	if not rear and at.x >= 10.83 and at.x <= 17.17:
		return -1
	var edge = at.x if rear else at.z
	for i in range(8 if rear else (0 if at.x < 14. else 4), 11 if rear else (4 if at.x < 14. else 8)):
		if edge >= TRADES[i][2] and edge < TRADES[i][3]:
			return i
	return -1


func inside(at: Vector3) -> bool:
	return room(at) >= 0


func _restore():
	if kneel:
		hall.player.camera.position.y = home_y
		hall.player.camera.rotation.z = home_roll
		kneel = false
	fallen = 0.


func _focus(i: int) -> bool:
	if i < 0:
		return false
	var cam = hall.player.camera
	var ray = cam.to_local(to_global(marks[i].origin + Vector3.UP * .26))
	return ray.length() < 3.15 and ray.z < 0. and Vector2(ray.x, ray.y).length() < .54 + .14 * absf(ray.z)


func button() -> Vector3:
	if studio and studio.moving():
		return studio.touch()
	if press and press.moving():
		return press.touch()
	if reading < 0 or reading >= castings.size():
		return Vector3.INF
	return castings[reading].plunger.global_position + Vector3.UP * .028


func use() -> bool:
	var i = room(to_local(hall.player.global_position))
	if i < 0:
		return false
	if i == 6 and studio and not kneel and studio.use():
		reading = -1
		return true
	if i == 9 and press and not kneel and press.use():
		reading = -1
		return true
	if not _focus(i) or kneel or (reading == i and elapsed < 1.35):
		return true
	reading = i
	elapsed = 0.
	if notes.has(i):
		elapsed = 1.35
		if twelfth and i == 0:
			pending = true
		return true
	if ready_again <= 0.:
		ready_again = 14.
		kneel = true
		home_y = hall.player.camera.position.y
		home_roll = hall.player.camera.rotation.z
	return true


func stock(band):
	# Prepare beneath the same startup curtain as the arcade cabinets.
	if not castings.is_empty():
		return
	for i in TRADES.size():
		var part = preload("res://showcase/shop_act.gd").new()
		add_child(part)
		part.transform = marks[i]
		part.make(band, i, TRADES[i])
		castings.append(part)


func walk(at: Vector3, delta: float):
	_track(delta)
	var here = room(at)
	hint = ""
	pose = ""
	ready_again = maxf(0., ready_again - delta)
	for i in doors.size():
		var door = doors[i]
		var offset = door.to_local(hall.player.global_position) - Vector3.RIGHT
		if here < 0 and offset.z > 0. and offset.z < 3.65:
			var gaze = door.global_basis.inverse() * -hall.player.camera.global_basis.z
			if gaze.z < -.72 and absf(offset.x - offset.z * gaze.x / gaze.z) < .97:
				hint = TRADES[i][1] + ("   ·   Ledger read" if notes.has(i) else "   ·   Open")
		if offset.length() < 3.2:
			door.hold_passage(self)
			if not door.open:
				door.request_passage(hall.player)
		if i < castings.size():
			var part = castings[i]
			part.visible = at.distance_to(marks[i].origin) < 10. or here == i
			if part.visible:
				part.play(delta, elapsed if reading == i else -1.)
	if here != last_room:
		_restore()
		reading = -1
		last_room = here
	focus = here if _focus(here) else -1
	if studio and studio.walk(delta, here == 6 and not kneel):
		hint = studio.hint
		pose = "shop_tap" if studio.moving() else "point"
		reading = -1
		return
	if press and press.walk(delta, here == 9 and not kneel):
		hint = press.hint
		pose = "shop_tap" if press.moving() else "point"
		reading = -1
		return
	if here < 0:
		if hall._aim() >= 0:
			hint = ""
			return
		# A glance into the glass recalls a collected slip without replaying the scare.
		var camera = hall.player.camera
		for i in windows.displays.size():
			var view = camera.to_local(to_global(windows.displays[i]))
			if view.z < 0. and view.z > -2.25 and Vector2(view.x, view.y).length() < .48:
				hint = TRADES[i][1] + "   ·   " + (TRADES[i][5] if notes.has(i) else WINDOW_LINES[i])
				return
		if pending:
			var sight = hall.player.camera.to_local(to_global(Vector3(11.12, .04, 42.76)))
			if sight.length() < 5. and sight.z < -1. and absf(sight.x) < -sight.z * .74 and absf(sight.y) < -sight.z * .48:
				pending = false
				trail_age = 0.
			elif hint == "":
				hint = "Eleven ledgers   ·   Look down outside the Funeral Parlour"
		if hint == "" and twelfth and trail_age >= 0. and not pending and at.z < 51.:
			hint = "The other shoe walks back to the cobbler."
		if hint != "":
			return
		if at.z > 57.7:
			hint = "Model Laundry     ·     Hardware & Paint     ·     Luncheonette"
		elif at.z > 53.7 and absf(at.x - 14.) < 1.55 and hall.player.global_basis.z.dot(global_basis.z) < -.6:
			hint = "Straight to Hardware   ·   Red runner to Harukiya"
		return
	hint = TRADES[here][1] + "   ·   Night ledgers   %d / 11" % notes.size()
	if focus >= 0:
		pose = "point"
		var action = TRADES[here][4] + "   /   Read ledger"
		if notes.has(here):
			action = "Read again" + ("   /   Replay footsteps" if twelfth and here == 0 else "")
		hint = Device.pick("E or click", "A") + "   ·   " + action
	if reading < 0:
		return
	var before = elapsed
	elapsed += delta
	if before < .34 and elapsed >= .34:
		if not clips.has(here):
			clips[here] = preload("res://showcase/shop_foley.gd").sound(here)
		sound.stream = clips[here]
		sound.position = marks[here].origin + Vector3.UP * .3
		sound.play()
	if elapsed < .4:
		pose = "shop_tap"
	elif elapsed < .7:
		pose = "shield"
	if kneel:
		fallen = smoothstep(.44, .86, elapsed) * (1. - smoothstep(1.19, 1.96, elapsed))
		if fallen > 0.:
			pose = "buckled"
			hall.player.camera.position.y = lerpf(home_y, .48, fallen)
			hall.player.camera.rotation.z = home_roll + deg_to_rad(17.) * fallen
		if elapsed >= 1.96:
			_restore()
	if elapsed < 1.35:
		hint = TRADES[here][8]
	elif elapsed < 9.:
		if not notes.has(here):
			_stamp(here)
		hint = "Ledger %02d   ·   %s" % [here + 1, TRADES[here][5]]
		if notes.size() == 11 and elapsed > 6.:
			hint = "Eleven ledgers   ·   Look down outside the Funeral Parlour"
	else:
		reading = -1
