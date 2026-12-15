extends RefCounted
## A barrel-vaulted winter garden below the El. The room supplies the
## working counters, keeper, door focus and camera. Keep the centre clear.
const IRON = 0
const CEDAR = 1
const GOLD = 2
const IVORY = 3
const JADE = 4
const LAMP = 5
const OAK = 6
const LEAVES = ["8adace", "72cbfc", "d3f996", "a3eaa9", "7fd8c1"]
const ORCHIDS = ["ff697e", "ffb333", "f178b8", "ffd677", "fff4ce"]
var room
var leaves = SurfaceTool.new()
var petals = SurfaceTool.new()
var shades = []


static func dress(host):
	var garden = new()
	garden.room = host
	garden.build()


func build():
	# Frosted exterior lights rather than a view into another loaded room.
	for tint in ["18405b", "286678", "439294", "74bfb1", "c47a66"]:
		var pane = MatLib.get_mat("glass_frosted").duplicate()
		pane.albedo_color = Color(tint)
		pane.emission_enabled = true
		pane.emission = pane.albedo_color
		pane.emission_energy_multiplier = .78
		shades.append(room.mats.size())
		room.mats.append(pane)
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	petals.begin(Mesh.PRIMITIVE_TRIANGLES)
	tiles()
	for side in [-1, 1]:
		end_wall(side)
		side_wall(side)
	vault()
	entrance()
	benches()
	finish(leaves, "plant")
	finish(petals, "porcelain")
	room.light(Vector3(.48, 3.24, -1.85), "ffcc8e", 2.62)
	room.light(Vector3(-.74, 3., 1.94), "ffe4bd", 2.21)
	room.light(Vector3(2.37, 2.22, -2.47), "82f7ed", 1.4)
	room.light(Vector3(-2.7, 2., -2.52), "ec8ba2", .82)


func finish(surface, material):
	var paint = MatLib.get_mat(material).duplicate()
	paint.uv1_triplanar = false
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.emission_enabled = true
	paint.emission = Color.WHITE
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission_energy_multiplier = 1.76 if material == "plant" else .69
	surface.generate_tangents()
	var draw = MeshInstance3D.new()
	draw.mesh = surface.commit()
	draw.material_override = paint
	room.add_child(draw)


# Mount a bar or pane along an arbitrary chord of the vault's cross section.
func bar(a, b, width, depth, mat):
	var across = a.direction_to(b)
	var along = Vector3.BACK
	var basis = Basis(across, along.cross(across), along)
	var size = Vector3(a.distance_to(b) + .006, width, depth)
	if not room.lots.has(mat):
		room.lots[mat] = []
	room.lots[mat].append(Transform3D(basis.scaled_local(size), a.lerp(b, .5)))


func tiles():
	room.block(0, -.13, 0, 7.6, .24, 9.4, IRON)
	room.guard(Vector3(0, -.25, 0), Vector3(7.6, .25, 9.4))
	for i in range(-7, 8):
		for j in range(-9, 10):
			var c = JADE if absi(i) == 4 or absi(j) == 6 else IVORY
			var x = i * .49
			var z = j * .48
			room.block(x, -.01, z, .484, .02, .474, c)
			if absi(i) <= 4 and absi(j) <= 6:
				room.block(x + .245, .002, z + .24, .109, .006, .109, IRON, PI * .25)
	for s in [-1, 1]:
		for off in [-.16, .16]:
			room.block(s * (1.96 + off), .002, 0, .018, .006, 9.12, GOLD)
			room.block(0, .002, s * (2.88 + off), 7.35, .006, .018, GOLD)


func side_wall(s):
	room.guard(Vector3(3.8 * s, 0, 0), Vector3(.18, 4., 9.4))
	room.block(s * 3.8, 1.79, 0, .18, 3.6, 9.4, IRON)
	for i in 12:
		var z = .75 * (i - 5.5)
		room.block(s * 3.68, .56, z, .085, .84, .689, CEDAR)
		for j in 4:
			var c = shades[(j + i % 2) % 3] if j < 3 else (GOLD if i % 3 else shades[4])
			room.block(s * 3.68, 1.35 + .608 * j, z, .073, .575, .709, c)
		room.block(s * 3.619, 2.32, z, .051, 2.41, .023, IRON)
	for y in [.13, 1., 3.49]:
		room.block(s * 3.6, y, 0, .221, .11, 9.18, GOLD)
	for z in [-4.43, -2.25, 0., 2.25, 4.43]:
		room.block(s * 3.52, 1.77, z, .159, 3.52, .151, JADE)
		room.block(s * 3.43, 1.83, z, .022, 2.91, .047, GOLD)
		for y in [.24, 3.29, 3.45]:
			room.block(s * 3.52, y, z, .28, .1, .278, GOLD)
		bar(Vector3(s * 3.5, 2.74, z), Vector3(s * 2.72, 3.63, z), .074, .12, JADE)


func end_wall(s):
	room.guard(Vector3(0, 0, s * 4.65), Vector3(7.6, 4., .18))
	room.block(0, 2.87, s * 4.69, 7.6, 5.77, .255, IRON)
	for i in range(-5, 6):
		var x = i * .656
		room.block(x, .531, s * 4.544, .592, .816, .12, JADE)
		for j in 4:
			room.block(x, 1.35 + .608 * j, s * 4.535, .621, .578, .072, shades[(i + 6 + j) % 3])
		room.block(x, 2.292, s * 4.493, .026, 2.453, .028, IRON)
	for y in [.106, 1., 3.492]:
		room.block(0, y, s * 4.456, 7.46, .083, .117, GOLD)
	# Radiating fanlight in the lunette. Each rib lands on the barrel.
	var centre = Vector3(0, 3.49, s * 4.475)
	for i in range(-9, 10):
		var a = i * PI / 18.
		var spoke = Vector3(3.609 * sin(a), 2.067 * cos(a), 0)
		bar(centre, centre + spoke, .038, .075, GOLD)
		if i < 9:
			var b = (i + 1) * PI / 18.
			var next = Vector3(3.609 * sin(b), 2.067 * cos(b), 0)
			for f in [.34, .72, .94]:
				bar(centre + spoke * f, centre + next * f, .041, .072, JADE if f == .72 else GOLD)
			var middle = centre + (spoke + next) * .5
			bar(
				centre.lerp(middle, .456),
				centre.lerp(middle, .614),
				.141,
				.063,
				shades[4] if i % 2 else LAMP
			)


func roof_point(i, z):
	var angle = i * PI / 16.
	return Vector3(3.714 * sin(angle), 3.51 + 2.18 * cos(angle), z)


func vault():
	for i in range(-8, 8):
		var a = roof_point(i, 0.)
		var b = roof_point(i + 1, 0.)
		room.block(a.x, a.y, 0, .075, .097, 9.19, IRON)
		for j in range(-4, 4):
			var at = Vector3.BACK * (j + .5) * 1.14
			bar(
				a + at,
				b + at,
				.057,
				1.15,
				shades[1 + (i + j + 16) % 2] if absi(i) < 7 else shades[0]
			)
	for i in range(-4, 5):
		var z = i * 1.138
		for j in range(-8, 8):
			var a = roof_point(j, z)
			var b = roof_point(j + 1, z)
			bar(a, b, .226 if i % 2 == 0 else .107, .116 if i % 2 == 0 else .057, IRON)
			if i % 2 == 0:
				bar(a - Vector3.UP * .126, b - Vector3.UP * .126, .038, .061, GOLD)
		if i % 2 == 0:
			room.block(0, 3.641, z, 7.15, .074, .081, JADE)
			for x in [-1.9, 0., 1.9]:
				var h = 1.63 if x else 2.01
				room.block(x, 3.64 + .5 * h, z, .03, h, .03, GOLD)
	for z in [-2.275, 0., 2.275]:
		for side in [-1, 1]:
			var x = 1.915 * side
			room.block(x, 3.43, z, .043, .471, .043, GOLD)
			for j in 4:
				room.block(x, 3.081, z, .313, .32 + j * .0008, .313, LAMP, j * PI / 8.)
				for y in [2.902, 3.257]:
					room.block(x, y, z, .383, .066 + j * .0008, .383, GOLD, j * PI / 8.)
			room.block(x, 2.827, z, .078, .126, .078, IRON)


func entrance():
	room.block(0, 1.39, 4.41, 1.899, 2.786, .192, IRON)
	for s in [-1, 1]:
		var x = .44 * s
		room.block(x, 1.339, 4.29, .847, 2.664, .099, CEDAR)
		room.block(x, 1.698, 4.207, .649, 1.473, .072, shades[2])
		for i in 4:
			room.block(x, 1.252 + .334 * i, 4.162, .667, .022, .044, IRON)
		room.block(x, 1.716, 4.162, .027, 1.497, .044, IRON)
		room.block(s * .164, 1.069, 4.121, .047, .39, .112, GOLD)
	room.block(0, 2.87, 4.309, 2.34, .409, .232, IRON)
	room.signboard("STREET", Vector3(0, 2.871, 4.174), 1.523, PI)
	room.block(0, 2.954, -4.348, 3.905, .628, .239, IRON)
	for s in [-1, 1]:
		room.block(0, 2.954 + s * .29, -4.218, 3.92, .041, .045, GOLD)
	room.signboard(room.card[0], Vector3(0, 2.959, -4.207), 3.66)


# Folded blades use metre-scale charts. All leaves share one surface and
# the orchid petals another, independent of the number of flower boxes.
func blade(surface, root, midpoint, tip, across, paint, crease):
	var shoulder = midpoint - crease
	var w = across.length()
	var h = root.distance_to(midpoint)
	var length = h + tip.distance_to(midpoint)
	var q = Vector2(w, h)
	for s in [-1, 1]:
		var edge = shoulder + across * s
		var uv = Vector2(w + s * w, h)
		surface.set_normal((midpoint - root).cross(edge - root).normalized())
		surface.set_color(paint.darkened(.21))
		surface.set_uv(Vector2(w, 0))
		surface.add_vertex(root)
		surface.set_color(paint)
		surface.set_uv(uv)
		surface.add_vertex(edge)
		surface.set_uv(q)
		surface.add_vertex(midpoint)
		surface.set_normal((midpoint - edge).cross(tip - edge).normalized())
		surface.set_uv(uv)
		surface.add_vertex(edge)
		surface.set_color(paint.lightened(.08))
		surface.set_uv(Vector2(w, length))
		surface.add_vertex(tip)
		surface.set_uv(q)
		surface.add_vertex(midpoint)


func spray(start, size, index):
	for j in 16:
		var v = Vector3.RIGHT.rotated(Vector3.UP, index * .691 + j * 2.4)
		var across = v.cross(Vector3.UP)
		var f = float(j) / 16.
		var lift = Vector3.UP * (.36 + .65 * f)
		var reach = v * (.86 - .56 * f)
		var head = start + size * (lift + reach * .61)
		var tip = start + size * (lift + reach + Vector3.UP * (f * .83 - .395))
		var paint = Color(LEAVES[(index + j) % 5])
		blade(
			leaves,
			start,
			head,
			tip,
			across * size * (.19 - .07 * f),
			paint,
			Vector3.UP * .083 * size
		)


func fern(start, size, index):
	# Each divided frond bends down at the tip. Pair opposing pinnae
	# along its spine and reduce the span as they reach the end.
	for j in 7:
		var d = Vector3.RIGHT.rotated(Vector3.UP, index + j * 2.4)
		var across = d.cross(Vector3.UP)
		var peak = start + size * (d * .48 + Vector3.UP * (.79 + .047 * j))
		var end = start + size * (d + .054 * j * Vector3.UP)
		var paint = Color(LEAVES[(index + j) % 5])
		blade(leaves, start, peak, end, across * .028, paint, Vector3.UP * .007)
		for n in 7:
			var t = .29 + .098 * n
			var p = start.lerp(peak, 2. * t) if t < .5 else peak.lerp(end, 2. * t - 1.)
			for s in [-1, 1]:
				var reach = size * (s * across * (.233 - .019 * n) + d * .171)
				var bend = p + reach * .55 + Vector3.UP * .068
				blade(leaves, p, bend, p + reach, d * .058 * size, paint, Vector3.UP * .017)


func flower(at, size, index):
	var petal = Color(ORCHIDS[index % 5])
	var normal = (Vector3.UP * .458 + Vector3(-at.x, 0, -at.z).normalized()).normalized()
	var axis = Vector3.UP.cross(normal).normalized()
	for i in 6:
		var d = axis.rotated(normal, index + .53 + i * PI / 3.)
		var tip = at + size * (d + normal * .258)
		var centre = at + size * (d * .72 + normal * .295)
		blade(petals, at, centre, tip, d.cross(normal) * size * .387, petal, normal * size * .158)
	var eye = at + normal * size * .242
	room.block(eye.x, eye.y, eye.z, size * .418, size * .443, size * .418, LAMP, index * .45)


func pot(base, size, index):
	var rim = .588 * size
	for i in 3:
		var turn = i * PI / 6.
		room.block(
			base.x,
			base.y + size * .204,
			base.z,
			rim,
			(.408 + .002 * i) * size,
			rim,
			JADE if index % 2 else CEDAR,
			turn
		)
		room.block(
			base.x,
			base.y + size * .396,
			base.z,
			rim * 1.18,
			(.081 + .002 * i) * size,
			rim * 1.18,
			GOLD,
			turn
		)
		room.block(
			base.x, base.y + size * .443, base.z, rim, (.014 + .002 * i) * size, rim, IRON, turn
		)
	var root = base + Vector3.UP * size * .449
	if index % 3 == 0:
		fern(root, size * .891, index)
		return
	spray(root, size * .646, index)
	for i in 3:
		var h = (.79 + .212 * sin(index * 3. + i * 1.83)) * size
		var pos = root + Vector3.RIGHT.rotated(Vector3.UP, index + 2.094 * i) * size * .178
		room.block(pos.x, pos.y + h * .5, pos.z, .013, h, .013, JADE)
		flower(pos + Vector3.UP * h, size * .18, index + i % 2)


func bench(x, z, width, depth, height):
	room.guard(Vector3(x, 0, z), Vector3(width, height, depth))
	for s in [-1, 1]:
		for t in [-1, 1]:
			room.block(
				x + s * (width * .5 - .073),
				height * .5,
				z + t * (depth * .5 - .073),
				.082,
				height,
				.082,
				IRON
			)
	for y in [.164, height - .096]:
		room.block(x, y, z, width, .092, depth, OAK)
		room.block(x, y + .054, z, width + .015, .019, depth + .018, GOLD)
	room.block(x, height - .019, z, width, .038, depth, CEDAR)


func benches():
	for s in [-1, 1]:
		bench(s * 2.56, -4.032, 1.937, .871, .751)
		for i in 3:
			pot(Vector3(s * (1.884 + i * .676), .752, -4.013), .733 + .161 * i, 4 + i + s)
		bench(s * 2.584, 3.977, 1.87, .845, .69)
		for i in 3:
			pot(Vector3(s * (1.917 + i * .646), .691, 3.978), .673 + .114 * i, 8 + i + s)
		# The glass behind the player is backlit. Let the hanging
		# fern silhouettes frame the view back toward the street.
		for j in [-1, 1]:
			var z = j * 2.273
			var at = Vector3(s * 2.853, 2.402, z)
			for off in [-.115, .115]:
				room.block(at.x + off, 3.095, z, .018, 1.083, .018, GOLD)
			pot(at, .488, 3)
		bench(s * 3.463, 0, .348, 6.805, 1.082)
		for j in 12:
			var t = float(j) / 11.
			pot(
				Vector3(s * 3.457, 1.084, t * 6.188 - 3.094), .332 + .068 * sin(18. * t), 21 + j + s
			)
	# A low nursery table opposite the first cutting bench.
	bench(2.82, 1.281, .819, 1.464, .837)
	pot(Vector3(2.784, .838, .977), .731, 2)
	pot(Vector3(2.871, .838, 1.632), .677, 9)
