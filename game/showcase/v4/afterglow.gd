extends Node3D
## Physical echoes of the six calls. Shared timers drive the performances;
## the local visitor alone controls their seat, camera and directions.
const Trail = preload("res://showcase/v4/trail.gd")
const Band = preload("res://showcase/ink_band.gd")
const INK = "211928"
const BRASS = "c68a4d"
const PAPER = "ffedc4"
const MINT = "8ff3cc"
const RED = "9e352e"
const WOOD = "703827"
var materials = {}
var roots = []
var guards = []
var fingers = []
var wing = []
var bird
var portraits = []
var steam = []
var wave = []
var songs = {}
var chime
var nearest = -1
var seated = -1
var side = 0
var old_place
var old_offset = 0.
var touring = false
var hint = ""
var count = 0
var ran = false


func pivot(parent, at):
	var n = Node3D.new()
	parent.add_child(n)
	n.position = at
	return n


func part(parent, at, sz, colour, round_shape = false):
	var m = MeshInstance3D.new()
	parent.add_child(m)
	if round_shape:
		var mesh = SphereMesh.new()
		mesh.radial_segments = 20
		mesh.rings = 10
		mesh.height = 1.
		mesh.radius = .5
		m.mesh = mesh
	else:
		m.mesh = BoxMesh.new()
	m.position = at
	m.scale = sz
	if not materials.has(colour):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(colour)
		mat.roughness = .32 if colour == BRASS else .68
		mat.metallic = .54 if colour == BRASS else .0
		mat.emission_enabled = true
		mat.emission = Color(colour)
		mat.emission_energy_multiplier = 1.35 if colour == MINT else .39
		materials[colour] = mat
	m.material_override = materials[colour]
	m.visibility_range_end = 42.
	return m


func plaque(n, at, words, size):
	var text = Label3D.new()
	n.add_child(text)
	text.position = at
	text.font = preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	text.font_size = 54
	text.outline_size = 4
	text.pixel_size = size / 54.
	text.text = words
	text.modulate = Color(PAPER)
	text.visibility_range_end = 16.
	return text


func mount(demo):
	var w = demo.world.get_node("StreetBoundaries")
	var hall = demo.world.passage_region
	# A returning host may stay upstairs while Sun visits the market.
	var market = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(-12., -.02, 44.))
	if (
		is_instance_valid(demo.street_scene)
		and demo.street_scene.house.exterior.service.market != null
	):
		market = demo.street_scene.house.exterior.service.market
	var booth = Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(.83, -.012, 44.14))
	var spots = [
		w.global_transform * market.translated_local(Vector3(-1.88, .024, 0)),
		w.global_transform * booth,
		hall.global_transform * Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(17.59, 0, 50.83)),
		w.global_transform * market.translated_local(Vector3(5.37, .024, 0)),
		w.global_transform * market.translated_local(Vector3(-5.37, .024, 0)),
		hall.global_transform * Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(17.59, 0, 40.3))
	]
	for i in 6:
		var n = pivot(self, Vector3.ZERO)
		n.name = "Keepsake" + str(i)
		n.global_transform = spots[i]
		roots.append(n)
		demo.table.trail.sites.append(n.global_position)
		n.hide()
	clock(roots[0])
	post(roots[1])
	radio(roots[2])
	bench(roots[3], false)
	bench(roots[4], true)
	photos(roots[5])
	return true


func solid(n, sz):
	var body = StaticBody3D.new()
	n.add_child(body)
	var block = CollisionShape3D.new()
	body.add_child(block)
	block.position.y = sz.y * .5
	block.shape = BoxShape3D.new()
	block.shape.size = sz
	block.disabled = true
	guards.append([n, block])


func clock(n):
	solid(n, Vector3(.7, 2.8, .48))
	for i in 4:
		part(
			n,
			Vector3(0, .053 + i * .107, 0),
			Vector3(.72 - .092 * i, .106, .46 - .055 * i),
			INK if i % 2 == 0 else BRASS
		)
	part(n, Vector3(0, 1.15, 0), Vector3(.31, 1.55, .22), INK)
	for s in [-1, 1]:
		part(n, Vector3(s * .13, 1.1, .12), Vector3(.027, 1.4, .025), BRASS)
	part(n, Vector3(0, 1.49, 0), Vector3(1.02, .235, .31), BRASS)
	part(n, Vector3(0, 1.49, .16), Vector3(.98, .203, .02), INK)
	plaque(n, Vector3(0, 1.49, .18), "COURT HOUSE", .088)
	var face = pivot(n, Vector3(0, 2.24, 0))
	for j in 4:
		var r = 1.42 - j * .064
		# A planar enamel dial keeps the graduations flush even from the pavement.
		var disk = CylinderMesh.new()
		disk.radial_segments = 64
		disk.rings = 0
		disk.height = .26 if j == 0 else .045
		disk.top_radius = r * .5
		disk.bottom_radius = r * .5
		var z = 0. if j == 0 else .15 + (j - 1) * .044
		var layer = part(face, Vector3(0, 0, z), Vector3.ONE, [INK, BRASS, INK, PAPER][j])
		layer.mesh = disk
		layer.rotation.x = PI * .5
	for j in 60:
		var arm = pivot(face, Vector3.ZERO)
		arm.rotation.z = -j * TAU / 60.
		part(
			arm,
			Vector3(0, .534, .265),
			Vector3(.029 if j % 5 == 0 else .011, .101 if j % 5 == 0 else .04, .011),
			INK
		)
	for j in 3:
		var hand = pivot(face, Vector3(0, 0, .28 + .016 * j))
		fingers.append(hand)
		var length = [.34, .48, .53][j]
		part(
			hand,
			Vector3(0, length * .5 - .046, 0),
			Vector3(.044 - j * .015, length + .092, .012),
			RED if j == 2 else INK
		)
	part(face, Vector3(0, 0, .335), Vector3(.093, .093, .038), BRASS, true)
	part(n, Vector3(0, 3.01, 0), Vector3(.146, .2, .146), BRASS, true)
	chime = Band.make_bell(face, 523.25)
	chime.volume_db = -9.


func fold(parent, a, b, c, colour):
	var mesh = ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in [a, b, c, c, b, a]:
		mesh.surface_add_vertex(point)
	mesh.surface_end()
	var panel = MeshInstance3D.new()
	parent.add_child(panel)
	panel.mesh = mesh
	panel.material_override = materials[colour]
	panel.visibility_range_end = 42.


func post(n):
	bird = pivot(n, Vector3(0, 1.53, .09))
	part(bird, Vector3.ZERO, Vector3(.061, .104, .39), PAPER).rotation.z = .76
	for side in [-1, 1]:
		var flap = pivot(bird, Vector3(0, .018, 0))
		wing.append(flap)
		var tip = Vector3(.31 * side, .065, -.158)
		var seam = Vector3(.12 * side, -.023, -.091)
		var root = Vector3(0, 0, .108)
		fold(flap, root, tip, seam, PAPER)
		fold(flap, root, seam, Vector3(0, 0, -.14), BRASS)
		fold(bird, Vector3.ZERO, Vector3(side * .091, .115, -.301), Vector3(0, 0, -.19), PAPER)
		part(bird, Vector3(.039 * side, .034, .124), Vector3(.025, .025, .025), INK, true)
	part(bird, Vector3(0, .013, .195), Vector3(.054, .048, .095), RED).rotation.x = .41


func speaker(n, path, at):
	var source = AudioStreamPlayer3D.new()
	n.add_child(source)
	source.position = at
	source.stream = load(path)
	source.max_distance = 5.
	source.unit_size = 1.4
	source.volume_db = -10.
	source.bus = "Music"
	return source


func radio(n):
	songs[2] = speaker(n, "res://assets/audio/music/library/glass_orchard.ogg", Vector3(0, 1.36, 0))
	part(n, Vector3(0, 1.61, 0), Vector3(.93, .316, .054), BRASS)
	part(n, Vector3(0, 1.61, .032), Vector3(.903, .287, .021), INK)
	for j in 19:
		wave.append(part(n, Vector3(.042 * (j - 9), 1.655, .052), Vector3(.019, .03, .016), MINT))
	plaque(n, Vector3(0, 1.535, .051), "GLASS ORCHARD", .055)


func bench(n, cup):
	solid(n, Vector3(1.94, .55, .54))
	for j in 6:
		part(n, Vector3(0, .469, j * .091 - .226), Vector3(1.93, .065, .081), WOOD)
	for j in 4:
		part(n, Vector3(0, .653 + j * .111, -.25 - .012 * j), Vector3(1.94, .094, .053), WOOD)
	for s in [-1, 1]:
		for z in [-.2, .2]:
			part(n, Vector3(s * .778, .225, z), Vector3(.084, .45, .067), INK)
			part(n, Vector3(s * .778, .035, z), Vector3(.135, .064, .141), BRASS)
		part(n, Vector3(s * .78, .68, -.27), Vector3(.068, .81, .079), INK)
		part(n, Vector3(s * .853, .64, 0), Vector3(.048, .306, .054), INK)
		part(n, Vector3(s * .853, .786, 0), Vector3(.073, .062, .542), BRASS)
		for j in 4:
			part(
				n,
				Vector3(s * .78, .653 + j * .111, -.22 - .012 * j),
				Vector3(.026, .026, .025),
				BRASS,
				true
			)
	part(n, Vector3(0, .863, -.211), Vector3(.55, .149, .036), BRASS)
	part(n, Vector3(0, .863, -.189), Vector3(.521, .128, .019), INK)
	plaque(n, Vector3(0, .863, -.174), "MENDED" if cup else "SUNDAY", .062)
	if not cup:
		songs[3] = speaker(
			n,
			"res://assets/audio/freesound/processed/events/distant_rain_people_train.ogg",
			Vector3(0, .72, 0)
		)
		return
	var tea = pivot(n, Vector3(0, .516, .104))
	part(tea, Vector3.ZERO, Vector3(.302, .028, .302), PAPER, true)
	for j in 6:
		var r = .12 + j * .015
		part(tea, Vector3(0, .031 + .021 * j, 0), Vector3(r, .04, r), PAPER, true)
	part(tea, Vector3(0, .149, 0), Vector3(.171, .009, .171), WOOD, true)
	for i in 11:
		var a = PI * i / 10.
		part(
			tea,
			Vector3(.073 + .056 * sin(a), .092 + .044 * cos(a), 0),
			Vector3.ONE * .023,
			PAPER,
			true
		)
	for j in 5:
		part(tea, Vector3(.015 * (j % 2), .044 + j * .022, .067 + j * .007), Vector3(.009, .035, .009), BRASS).rotation.z = (
			.57 if j % 2 else -.57
		)
	for i in 7:
		steam.append(part(tea, Vector3.ZERO, Vector3.ONE * .014, PAPER, true))


func photos(n):
	for j in 2:
		var frame = pivot(n, Vector3((j - .5) * .445, 1.71, 0))
		portraits.append(frame)
		for s in [-1, 1]:
			part(n, Vector3((j - .5) * .445 + s * .155, 2.098, 0), Vector3(.006, .39, .006), INK)
		part(frame, Vector3.ZERO, Vector3(.415, .518, .055), BRASS)
		part(frame, Vector3(0, 0, .032), Vector3(.383, .486, .014), INK)
		part(frame, Vector3(0, .023, .046), Vector3(.34, .391, .012), PAPER)
		part(frame, Vector3(0, .023, .055), Vector3(.009, .392, .01), WOOD)
		part(frame, Vector3(0, .085, .055), Vector3(.346, .009, .01), WOOD)
		for k in j + 1:
			var x = (k - .5) * .157
			part(frame, Vector3(x, -.106, .069), Vector3(.131, .137, .026), INK, true)
			part(frame, Vector3(x, .0, .07), Vector3(.097, .117, .024), INK, true)
			part(frame, Vector3(x + .02, .0, .081), Vector3(.077, .088, .018), PAPER, true)
			part(frame, Vector3(x + .038, .008, .096), Vector3(.012, .019, .006), INK, true)
		part(
			frame, Vector3(-.08 if j else .092, .153, .064), Vector3(.066, .066, .009), BRASS, true
		)


func stand(demo):
	if seated < 0:
		return
	var player = demo.player
	player.camera.v_offset = old_offset
	if demo.district() == "street":
		player.global_position = old_place
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	seated = -1
	if demo.stand.dedicated:
		demo.stand.jam.walk.request_seat = 0


func use(demo):
	if seated >= 0:
		stand(demo)
		return
	if not demo.table.connected or not demo.table.state.cases:
		return
	if nearest not in [3, 4]:
		touring = not touring
		return
	var player = demo.player
	if not player.is_physics_processing() or demo.errands.bag.visible:
		return
	if roots[nearest].to_local(player.global_position).z < .21:
		return
	sit(demo, demo.table.seat)


func sit(demo, slot):
	var player = demo.player
	side = slot
	old_place = player.global_position
	old_offset = player.camera.v_offset
	seated = nearest
	player.velocity = Vector3.ZERO
	player.global_rotation.y = roots[nearest].global_rotation.y + PI
	player.camera.rotation.x = -.14
	player.camera.v_offset = old_offset - .42
	player.global_position = sitting_at(seated, side)
	player.reset_physics_interpolation()


func sitting_at(i, seat):
	return roots[i].to_global(Vector3(.416 if seat else -.416, .038, .124))


func move(demo):
	if seated < 0:
		return
	var player = demo.player
	var keep = demo.table.connected and demo.table.state.cases > seated
	if demo.stand.dedicated:
		var jam = demo.stand.jam
		keep = jam.net and jam.walk.request_seat == seated
	if (
		not keep
		or demo.district() != "street"
		or Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > .15
		or demo.errands.bag.visible
	):
		stand(demo)
		return
	player.velocity = Vector3.ZERO
	player.global_position = sitting_at(seated, side)


func update(demo, p, club_walk = null):
	hint = ""
	nearest = -1
	var table = demo.table
	var s = club_walk.state if club_walk else table.state
	if roots.is_empty():
		return
	var display = (club_walk != null or table.mode != 0) and not p.is_empty()
	var active = display and table.connected and not table.away and not table.resting
	if club_walk:
		active = display and club_walk.available(demo.stand.jam)
	for i in 6:
		var n = roots[i]
		var revealed = display and i < s.cases and p[0] == Trail.ZONE[i]
		n.visible = revealed and p[1].distance_squared_to(n.global_position) < 45. * 45.
		if revealed and table.trail.close_to(p, i):
			if (
				nearest < 0
				or (
					n.global_position.distance_to(p[1])
					< roots[nearest].global_position.distance_to(p[1])
				)
			):
				nearest = i
	for pair in guards:
		var off = not pair[0].visible
		if pair[1].disabled != off:
			pair[1].set_deferred("disabled", off)
	for i in songs:
		var audio = songs[i]
		if (
			not active
			or not roots[i].visible
			or s.echo[i] < 0.
			or p[1].distance_squared_to(roots[i].global_position) > 15.
		):
			if audio.playing:
				audio.stop()
		elif audio.stream:
			var duration = audio.stream.get_length()
			var seek = fmod(s.echo[i], maxf(.1, duration))
			if not audio.playing or absf(audio.get_playback_position() - seek) > .6:
				audio.play(seek)
	if not active:
		if seated >= 0 and not table.connected:
			stand(demo)
		return
	if roots.any(func(n): return n.visible):
		animate(s)
	if p[0] not in ["street", "arcade"] or s.cases <= 0:
		return
	count = 0
	var next = -1
	for i in [0, 1, 3, 4, 5, 2]:
		if i >= s.cases:
			continue
		if s.visits & (1 << i):
			count += 1
		elif next < 0 or (Trail.ZONE[next] != p[0] and Trail.ZONE[i] == p[0]):
			next = i
	if nearest >= 0:
		hint = Trail.PLACE[nearest]
		if nearest == 0 and not (s.visits & 1):
			hint += "   •   Stand still for 4 seconds"
		elif nearest in [3, 4]:
			hint += (
				"   •   F8   Stand"
				if seated >= 0
				else (
					"   •   F8   Sit down"
					if roots[nearest].to_local(p[1]).z >= .21
					else "   •   Walk to the front of the seat"
				)
			)
		elif s.visits & (1 << nearest):
			hint += "   •   %d / 6 found" % count
	if touring and (nearest < 0 or (s.visits & (1 << nearest) and nearest not in [3, 4])):
		if next < 0:
			hint = "%d / 6 found   •   F8   End walk" % count
		elif Trail.ZONE[next] == p[0]:
			hint = (
				Trail.PLACE[next]
				+ demo.distance_label(roots[next].global_position)
				+ "   •   F8   End walk"
			)
		elif p[0] == "street":
			var entrance = (
				demo.street_scene.bar.to_global(demo.street_scene.gateway)
				if club_walk else table.anchors.arcade
			)
			hint = "Vantry Arcade" + demo.distance_label(entrance) + "   •   F8   End walk"
		else:
			hint = "Back to the street   •   F8   End walk"


func animate(s):
	var clock_runs = bool(s.visits & 1)
	if clock_runs and not ran and s.echo[0] >= 4. and s.echo[0] < 4.6:
		chime.play()
	ran = clock_runs
	var minutes = s.minute if ran else 135.
	var times = [minutes / 720., minutes / 60., fmod(minutes, 1.)]
	for j in 3:
		fingers[j].rotation.z = -TAU * times[j]
	var t = maxf(0., s.echo[1])
	var phase = fmod(t, 6.)
	var rise = smoothstep(.0, .8, phase) * (1. - smoothstep(4., 5.4, phase))
	bird.position = Vector3(
		rise * (.39 + .23 * sin(t * 3.)),
		1.595 + rise * (.10 + .145 * sin(t * 4.)),
		.215 + rise * (.36 - .17 * cos(t * 2.))
	)
	bird.rotation.y = sin(t * 2.) * rise + .38
	for j in 2:
		wing[j].rotation.z = (1 - 2 * j) * (.24 + .9 * rise * sin(t * 14.))
		portraits[j].rotation.z = (2 * j - 1) * (.06 + .17 * (1. - smoothstep(0., 1.43, s.echo[5])))
	for j in wave.size():
		wave[j].scale.y = (
			.017
			if s.echo[2] < 0.
			else .026 + .125 * absf(sin(j * .77 + s.echo[2] * 7.) * cos(j * .28 - s.echo[2] * 3.))
		)
	for j in steam.size():
		var h = fposmod(j * .143 + maxf(0., s.echo[4]) * .55, 1.)
		steam[j].position = Vector3(.038 * sin(h * 8. + s.echo[4] * 2.), .16 + h * .25, 0)
		steam[j].scale = Vector3.ONE * (.006 + .022 * (1. - h))
