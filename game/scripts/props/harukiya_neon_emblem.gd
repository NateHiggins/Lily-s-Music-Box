extends RefCounted
## The Harukiya's emblem in bent glass tube, as a 1929 sign shop would bend
## it: Hokusai's great wave breaking toward a small Fuji, a half sun rising
## behind the mountain and a fan of rays behind that. It is the period's
## own vocabulary twice over. The print was already the most reproduced
## Japanese image in the West, and the rising-sun fan was the trade mark of
## every brewer, sake house and steamship line, and the deco sunburst on
## every new cinema. The rays stop short of the wave, so the composition
## reads as a sunrise over the sea, not as a flag.
##
## Only colours a 1929 shop could fill: neon red, mercury blue, a pale blue
## for the foam and gold tube for the lettering. Layout units are the fan
## radius: x across, y up from the sea horizon, all within the half disc.
## Every tube is one swept mesh per colour with metre UVs, so a whole face
## costs a handful of draws; the rays stay separate because a motor flasher
## chases them.

const RED := Color(1.0, 0.16, 0.10)
const BLUE := Color(0.26, 0.50, 1.0)
const FOAM := Color(0.80, 0.93, 1.0)
const GOLD := Color(1.0, 0.70, 0.30)
const CABINET := Color(0.045, 0.047, 0.055)
const RIM := Color(0.42, 0.33, 0.17)

## Rays leave the sun between these angles (degrees from the horizon, east
## side first). The wave holds the western sky.
const RAY_ANGLES := [8.0, 22.0, 36.0, 50.0, 64.0, 78.0]

static func strokes() -> Dictionary:
	var sun: Array = [_arc(0.40, 0.0, 180.0, 22), _arc(0.28, 0.0, 180.0, 16)]
	var fuji: Array = [
		_line([[-0.30, 0.0], [-0.09, 0.25], [0.09, 0.25], [0.30, 0.0]]),
		_line([[-0.16, 0.16], [-0.08, 0.11], [0.0, 0.17], [0.08, 0.11], [0.16, 0.16]]),
	]
	var wave: Array = [
		# The face of the wave, rising from the west and overhanging east.
		_smooth([[-0.98, 0.02], [-0.95, 0.22], [-0.87, 0.42], [-0.76, 0.60],
			[-0.62, 0.74], [-0.46, 0.82], [-0.30, 0.82], [-0.18, 0.75],
			[-0.11, 0.65], [-0.13, 0.55], [-0.21, 0.51], [-0.28, 0.56], [-0.27, 0.63]]),
		# Its hollow back, and the sea line it breaks over.
		_smooth([[-0.78, 0.02], [-0.70, 0.22], [-0.60, 0.40], [-0.48, 0.52],
			[-0.37, 0.57], [-0.30, 0.55]]),
		_line([[-0.98, 0.0], [0.98, 0.0]]),
		# Two swells in the foreground east of the mountain.
		_smooth([[0.34, 0.0], [0.44, 0.09], [0.56, 0.11], [0.66, 0.05], [0.70, 0.0]]),
		_smooth([[0.66, 0.0], [0.76, 0.07], [0.87, 0.08], [0.95, 0.0]]),
	]
	var foam: Array = [
		_line([[-0.12, 0.66], [-0.04, 0.63], [-0.03, 0.57]]),
		_line([[-0.20, 0.77], [-0.11, 0.76], [-0.08, 0.70]]),
		_line([[-0.33, 0.83], [-0.24, 0.85], [-0.20, 0.80]]),
		_line([[-0.48, 0.83], [-0.40, 0.88], [-0.35, 0.85]]),
		_line([[-0.64, 0.75], [-0.57, 0.82], [-0.52, 0.80]]),
	]
	var rays: Array = []
	for angle: float in RAY_ANGLES:
		var direction := Vector2(cos(deg_to_rad(angle)), sin(deg_to_rad(angle)))
		rays.append(PackedVector2Array([direction * 0.50, direction * 0.90]))
	return {"sun": sun, "fuji": fuji, "wave": wave, "foam": foam, "rays": rays}

static func _line(points: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p: Array in points: result.append(Vector2(p[0], p[1]))
	return result

static func _arc(radius: float, from_deg: float, to_deg: float, steps: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in steps + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / steps))
		result.append(Vector2(cos(a), sin(a)) * radius)
	return result

## Catmull-Rom through the control points: a bent tube has no corners.
static func _smooth(points: Array) -> PackedVector2Array:
	var p := _line(points)
	var result := PackedVector2Array()
	for i in p.size() - 1:
		var p0 := p[maxi(i - 1, 0)]; var p1 := p[i]; var p2 := p[i + 1]; var p3 := p[mini(i + 2, p.size() - 1)]
		for s in 4:
			var t := float(s) / 4.0
			result.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	result.append(p[p.size() - 1])
	return result

## One swept tube mesh for many polylines (metres, in the face's XY plane at
## depth z). UVs run around the tube and along its length in metres.
static func tube_mesh(paths: Array, scale: float, radius: float, z: float, sides := 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for path: PackedVector2Array in paths:
		var along := 0.0
		for i in path.size() - 1:
			var a := Vector3(path[i].x * scale, path[i].y * scale, z)
			var b := Vector3(path[i + 1].x * scale, path[i + 1].y * scale, z)
			var length := a.distance_to(b)
			if length < 0.0005: continue
			var w := (b - a) / length
			# Overlap each joint by one radius so bends stay closed.
			a -= w * radius * 0.5; b += w * radius * 0.5
			var u := Vector3(0, 0, 1).cross(w).normalized()
			var v := w.cross(u)
			for k in sides:
				var t0 := TAU * k / sides; var t1 := TAU * (k + 1) / sides
				var n0 := u * cos(t0) + v * sin(t0); var n1 := u * cos(t1) + v * sin(t1)
				var quad := [[a + n0 * radius, n0, Vector2(float(k) / sides, along)],
					[b + n0 * radius, n0, Vector2(float(k) / sides, along + length)],
					[b + n1 * radius, n1, Vector2(float(k + 1) / sides, along + length)],
					[a + n1 * radius, n1, Vector2(float(k + 1) / sides, along)]]
				for index: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(quad[index][1]); st.set_uv(quad[index][2]); st.add_vertex(quad[index][0])
			along += length
	st.generate_tangents()
	return st.commit()

## A flat half-disc cabinet face with metre UVs, centred on the horizon.
static func fan_mesh(radius: float, depth: float, steps := 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = []
	for i in steps + 1:
		var a := PI * float(i) / steps
		rim.append(Vector3(cos(a) * radius, sin(a) * radius, 0))
	for face: float in [0.0, -depth]:
		var normal := Vector3(0, 0, 1) if face == 0.0 else Vector3(0, 0, -1)
		for i in steps:
			var tri := [Vector3(0, 0, face), rim[i] + Vector3(0, 0, face), rim[i + 1] + Vector3(0, 0, face)]
			if face != 0.0: tri = [tri[0], tri[2], tri[1]]
			for p: Vector3 in tri:
				st.set_normal(normal); st.set_uv(Vector2(p.x, p.y)); st.add_vertex(p)
	# The curved return and the flat base close the cabinet.
	var edges: Array = []
	for i in steps: edges.append([rim[i], rim[i + 1]])
	edges.append([rim[steps], rim[0]])
	var along := 0.0
	for edge: Array in edges:
		var a: Vector3 = edge[0]; var b: Vector3 = edge[1]
		var length := a.distance_to(b)
		var normal := ((a + b) * 0.5).normalized() if edge != edges[-1] else Vector3(0, -1, 0)
		var quad := [[a, Vector2(along, 0)], [b, Vector2(along + length, 0)],
			[b + Vector3(0, 0, -depth), Vector2(along + length, depth)], [a + Vector3(0, 0, -depth), Vector2(along, depth)]]
		for index: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(normal); st.set_uv(quad[index][1]); st.add_vertex(quad[index][0])
		along += length
	st.generate_tangents()
	return st.commit()

static func tube_material(colour: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	m.emission_enabled = true
	m.emission = colour
	m.emission_energy_multiplier = energy
	return m

static func finish(colour: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.metallic = metallic
	m.roughness = roughness
	return m

## Builds one face on `face` (its +X reads to the viewer's right, +Z faces
## them). Returns {"tubes": {group: material}, "rays": [MeshInstance3D]}.
static func build_face(face: Node3D, radius: float, tube_radius: float, standoff: float, energy: float) -> Dictionary:
	var colours := {"sun": RED, "rays": RED, "fuji": FOAM, "wave": BLUE, "foam": FOAM}
	var materials := {}
	var rays: Array[MeshInstance3D] = []
	var cabinet := MeshInstance3D.new()
	cabinet.name = "EmblemCabinet"
	cabinet.mesh = fan_mesh(radius * 1.06, 0.07)
	cabinet.material_override = finish(CABINET, 0.45, 0.5)
	face.add_child(cabinet)
	var rim := MeshInstance3D.new()
	rim.name = "EmblemRim"
	rim.mesh = tube_mesh([_arc(1.06, 0.0, 180.0, 28)], radius, 0.012, 0.0, 6)
	rim.material_override = finish(RIM, 0.75, 0.42)
	face.add_child(rim)
	var layout := strokes()
	for group: String in layout:
		var material: StandardMaterial3D = materials.get(colours[group])
		if material == null:
			material = tube_material(colours[group], energy)
			materials[colours[group]] = material
		if group == "rays":
			for path: PackedVector2Array in layout[group]:
				var ray := MeshInstance3D.new()
				ray.name = "EmblemRay%d" % rays.size()
				ray.mesh = tube_mesh([path], radius, tube_radius, standoff)
				# Each ray has its own glass so the flasher can chase them.
				ray.material_override = tube_material(RED, energy)
				ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				face.add_child(ray)
				rays.append(ray)
			continue
		var draw := MeshInstance3D.new()
		draw.name = "Emblem" + group.capitalize()
		draw.mesh = tube_mesh(layout[group], radius, tube_radius, standoff)
		draw.material_override = material
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.add_child(draw)
	return {"materials": materials.values(), "rays": rays}

## A row of tube letters (NeonSignProp's glyph strokes) centred on x = 0.
static func lettering(face: Node3D, text: String, cell: float, tube_radius: float, z: float, y: float, colour: Color, energy: float) -> StandardMaterial3D:
	var paths: Array = []
	var pitch := (3.0 + 1.1) * cell
	var run := text.length() * pitch
	for i in text.length():
		var x0 := -run * 0.5 + (i + 0.5) * pitch - 1.5 * cell
		for s: Array in NeonSignProp.GLYPHS.get(text[i], []):
			paths.append(PackedVector2Array([Vector2(x0 + float(s[0]) * cell, y + float(s[1]) * cell),
				Vector2(x0 + float(s[2]) * cell, y + float(s[3]) * cell)]))
	var material := tube_material(colour, energy)
	var draw := MeshInstance3D.new()
	draw.name = "Lettering"
	draw.mesh = tube_mesh(paths, 1.0, tube_radius, z)
	draw.material_override = material
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(draw)
	return material

## The motor flasher: rays light outward one by one, hold, then drop out
## together. `lit` is the circuit; returns nothing.
static func chase(rays: Array, now: float, lit: bool, energy: float) -> void:
	var cycle := fmod(now, 4.2)
	for i in rays.size():
		var on := lit and (cycle >= 0.22 * i and cycle < 3.6)
		var material := (rays[i] as MeshInstance3D).material_override as StandardMaterial3D
		material.emission_energy_multiplier = energy if on else 0.02
