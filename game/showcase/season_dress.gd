extends Node3D
## The street signwriter cuts the month's shape twice, for the fascia and stage.
const Calendar = preload("res://showcase/programme.gd")
const NAMES = [
	"Frost stars",
	"Valentines",
	"Crocuses",
	"Parasols",
	"Canopy",
	"Sun wheels",
	"Lightning",
	"River silk",
	"Spools",
	"Bats",
	"Votives",
	"Evergreens"
]
const INK = Color("261932")
const GOLD = Color("ffc267")
const PAPER = Color("fff1cf")
var month := -1
var pins := []
var lamps := []
var age := 0.
var ink := SurfaceTool.new()
var z := 0.
var tint: Color
var bar
var street_side := Node3D.new()
var stage_side := Node3D.new()
var garland: MultiMeshInstance3D
var paper_stock := ShaderMaterial.new()


# Keep the lacquered colours readable even on the unlit side of the street.
func _prepare_stock():
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void fragment() {
	ALBEDO = COLOR.rgb * 0.65;
	EMISSION = COLOR.rgb * 0.84;
	ROUGHNESS = 0.76;
}
"""
	paper_stock.shader = shader


# Christmas lights follow the outer rail on the river side of the railway.
func _bridge_lights():
	var span = bar.director.bridge
	if not is_instance_valid(span):
		return
	garland = MultiMeshInstance3D.new()
	add_child(garland)
	garland.global_transform = span.global_transform
	garland.name = "DecemberRail"
	garland.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := SphereMesh.new()
	bulb.radial_segments = 8
	bulb.rings = 4
	bulb.radius = .34
	bulb.height = .68
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb.material = glow
	var strand := MultiMesh.new()
	strand.transform_format = MultiMesh.TRANSFORM_3D
	strand.use_colors = true
	strand.mesh = bulb
	strand.instance_count = 201
	for i in strand.instance_count:
		var at := Vector3(180. + i * 4., 38.2 - .41 * sin(PI * (i % 5) / 5.), 12.65)
		strand.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		strand.set_instance_color(i, Color(1., .59, .22) if i % 5 else Color(.39, .84, 1.))
	garland.multimesh = strand


func install(venue):
	bar = venue
	name = "SeasonalTrim"
	add_child(street_side)
	add_child(stage_side)
	street_side.name = "Fascia"
	stage_side.name = "Footlights"
	_prepare_stock()
	_bridge_lights()
	hang(bar.show_id)


func hang(id: String):
	var index := Calendar.ORDER.find(id)
	if index == month:
		return
	month = index
	if is_instance_valid(garland):
		garland.visible = month == 11
	age = 0.
	tint = Color(Calendar.arrangement(id).tint)
	# Replace the shared die, never accumulate nodes when spinning the wheel.
	var relief := _cutout()
	if not pins.is_empty():
		for pin in pins:
			pin[1].mesh = relief
		for lamp in lamps:
			lamp.light_color = tint
		return
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color("be8645")
	wire.metallic = .69
	wire.roughness = .31
	for i in 11:
		var outside := i < 5
		var root := street_side if outside else stage_side
		var index_side := i if outside else (i - 5) % 3
		var pin := Node3D.new()
		root.add_child(pin)
		var length := .19 + .075 * (index_side % 2)
		var radius := .162 if outside else .145
		if outside:
			pin.position = Vector3(.17 + .63 * i, 2.98, 28.12)
		else:
			var side: float = -1. if i < 8 else 1.
			pin.position = Vector3(-1.52 + side * (1.29 + .395 * index_side), -.16, 37.19)
			length = .26 + .12 * index_side
		var cord := MeshInstance3D.new()
		pin.add_child(cord)
		cord.mesh = BoxMesh.new()
		cord.mesh.size = Vector3(.009, length, .009)
		cord.position.y = -length * .5
		cord.material_override = wire
		var draw := MeshInstance3D.new()
		pin.add_child(draw)
		draw.mesh = relief
		draw.position.y = -length
		draw.rotation.y = PI
		draw.scale = Vector3.ONE * radius
		pins.append([pin, draw, length, radius])
		if i in [2, 6, 9]:
			var lamp := OmniLight3D.new()
			root.add_child(lamp)
			lamp.position = pin.position + Vector3(0, -.23, -.14)
			lamp.light_color = tint
			lamp.omni_range = 1.42
			lamp.light_specular = .18
			lamps.append(lamp)


# Layered paper, ink edge and gilt highlights share a single vertex-coloured mesh.
func _paper(points: Array, color: Color, angle := 0.):
	var shape := PackedVector2Array()
	for j in range(0, points.size(), 2):
		shape.append(Vector2(points[j], points[j + 1]).rotated(angle))
	var triangles := Geometry2D.triangulate_polygon(shape)
	assert(not triangles.is_empty())
	z += .006
	for v in triangles:
		ink.set_color(color.srgb_to_linear())
		ink.set_normal(Vector3.BACK)
		ink.add_vertex(Vector3(shape[v].x, shape[v].y, z))


func _oval(x: float, y: float, w: float, h: float, color: Color, angle := 0.):
	var ring := []
	for i in 20:
		ring.append(x + w * cos(i * TAU / 20.))
		ring.append(y + h * sin(i * TAU / 20.))
	_paper(ring, color, angle)


func _cutout() -> ArrayMesh:
	ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	z = 0.
	match month:
		0:
			for j in 6:
				_paper(
					[
						-.07,
						0,
						-.07,
						.49,
						-.31,
						.65,
						-.31,
						.79,
						-.07,
						.65,
						0,
						1.09,
						.07,
						.65,
						.31,
						.79,
						.31,
						.65,
						.07,
						.49,
						.07,
						0
					],
					PAPER if j % 2 else tint,
					j * PI / 3.
				)
			_oval(0, 0, .22, .22, GOLD)
		1:
			_paper(
				[
					0,
					-.93,
					-.92,
					.05,
					-.89,
					.53,
					-.63,
					.78,
					-.28,
					.78,
					0,
					.48,
					.28,
					.78,
					.63,
					.78,
					.89,
					.53,
					.92,
					.05
				],
				Color("df2752")
			)
			_oval(-.52, .47, .15, .09, PAPER)
			_paper([-.58, -.08, .65, .18, .32, -.06, .73, -.12, -.46, -.29], GOLD)
		2:
			_paper(
				[-.07, -1., -.08, -.25, -.7, -.37, -.09, -.76, .71, -.22, .07, -.32, .07, -1.],
				Color("59b783")
			)
			for i in [-1, 1, 0]:
				_oval(0, .37, .30, .64, tint if i else PAPER, i * .65)
			_oval(0, .05, .18, .21, GOLD)
		3:
			_paper(
				[
					-.055,
					.55,
					.055,
					.55,
					.055,
					-.63,
					.2,
					-.72,
					.41,
					-.52,
					.47,
					-.64,
					.21,
					-.89,
					-.055,
					-.75
				],
				GOLD
			)
			_paper(
				[
					-1,
					0,
					-.77,
					.45,
					-.38,
					.68,
					0,
					.75,
					.38,
					.68,
					.77,
					.45,
					1,
					0,
					.62,
					.1,
					.34,
					-.05,
					0,
					.08,
					-.34,
					-.05,
					-.62,
					.1
				],
				tint
			)
			_paper([-.34, -.05, -.26, .47, 0, .75, .26, .47, .34, -.05, 0, .08], PAPER)
		4:
			for i in [-1, 1, 0]:
				_paper(
					[0, -.46, -.27, .04, -.2, .62, 0, 1., .24, .6, .31, .07],
					tint if i else Color("22aa72"),
					i * 1.17
				)
				_paper([-.035, -.45, 0, .71, .035, -.45], GOLD, i * 1.17)
		5:
			for j in 12:
				_paper([-.094, .48, 0, 1.04, .094, .48], GOLD if j % 2 else PAPER, j * PI / 6.)
			_oval(0, 0, .46, .46, Color("ff922f"))
		6:
			_oval(0, .4, .86, .28, tint)
			_oval(.17, .61, .41, .36, PAPER)
			_paper(
				[-.12, .47, -.54, -.27, -.12, -.2, -.37, -1.08, .55, .08, .18, .02, .42, .47], GOLD
			)
		7:
			for i in 3:
				var y := .45 - i * .42
				_paper(
					[
						-1,
						y - .2,
						-.7,
						y + .08,
						-.35,
						y + .17,
						.45,
						y - .03,
						.86,
						y + .15,
						.58,
						y - .18,
						.27,
						y - .26,
						-.5,
						y - .06
					],
					[PAPER, GOLD, tint][i]
				)
		8:
			_paper(
				[
					-.72,
					-.84,
					.72,
					-.84,
					.72,
					-.56,
					.45,
					-.56,
					.45,
					.56,
					.72,
					.56,
					.72,
					.84,
					-.72,
					.84,
					-.72,
					.56,
					-.45,
					.56,
					-.45,
					-.56,
					-.72,
					-.56
				],
				GOLD
			)
			for j in 6:
				_paper(
					[
						-.54,
						-.65 + j * .19,
						.54,
						-.52 + j * .19,
						.54,
						-.35 + j * .19,
						-.54,
						-.48 + j * .19
					],
					tint if j % 2 else PAPER
				)
		9:
			_paper(
				[
					-1,
					.54,
					-.58,
					.49,
					-.21,
					.16,
					-.18,
					.53,
					0,
					.3,
					.18,
					.53,
					.21,
					.16,
					.58,
					.49,
					1,
					.54,
					.82,
					.27,
					.82,
					-.12,
					.47,
					-.08,
					.35,
					-.39,
					.14,
					-.32,
					0,
					-.74,
					-.14,
					-.32,
					-.35,
					-.39,
					-.47,
					-.08,
					-.82,
					-.12,
					-.82,
					.27
				],
				Color("5d3199")
			)
			for side in [-1, 1]:
				_oval(.11 * side, .08, .058, .079, GOLD)
		10:
			_paper([-.36, -.8, .36, -.8, .36, .07, -.36, .07], PAPER)
			_oval(0, -.8, .75, .1, GOLD)
			_paper([0, .08, -.25, .35, .12, 1.06, .25, .38], Color("ff8326"))
			_oval(0, .36, .09, .19, PAPER)
		11:
			_paper([-.09, -.94, .09, -.94, .09, 0, -.09, 0], GOLD)
			for j in 3:
				var y := j * .44 - .66
				var w := .86 - .18 * j
				_paper([-w, y, w, y, 0, y + .7], Color("248558") if j != 1 else Color("4fc78a"))
			for side in [-1, 1]:
				_oval(.33 * side, -.48, .1, .1, Color("ff3359"))
			_oval(0, .88, .17, .17, GOLD)
	ink.set_material(paper_stock)
	return ink.commit()


func _process(delta):
	age += delta
	var eye := get_viewport().get_camera_3d()
	if not is_instance_valid(eye):
		return
	var close := (
		1.
		- smoothstep(2., 6., eye.global_position.distance_to(to_global(Vector3(1.3, 1.55, 28.1))))
	)
	var live: bool = bar.ink_band.live and bar.ink_band.last >= 0.
	var beat: float = bar.session._feel.position(bar.ink_band.last) if live else age * .4
	var pulse := pow(maxf(0., cos(beat * TAU)), 4.) if live else 0.
	for i in pins.size():
		var p = pins[i]
		var outside := i < 5
		var wave: float = age * 1.45 if outside or not live else beat * PI
		var x := wave - i * .75
		var force := .24 + close * .76 if outside else (.9 if live else .22)
		var swing := .13 * sin(x)
		var turn := 0.
		var stretch := 1.
		var lift := 0.
		match month:
			0:
				turn = .7 * sin(x * .46)
			1:
				stretch += .19 * (pulse if live else pow(maxf(0., cos(3. * x)), 6.))
			2:
				turn = .8 * cos(x * .37)
				stretch += .14 * sin(x * .5)
			3:
				swing = .38 * sin(x)
				lift = .041 * absf(sin(x * 2.))
			4:
				swing = .24 * sin(x) + .12 * sin(2.4 * x)
			5:
				swing = x * .36
			6:
				turn = .59 * sin(x) * pow(maxf(0., cos(x * .5)), 6.)
			7:
				lift = .057 * sin(x)
				stretch += .15 * sin(x + .7)
			8:
				swing = .48 * sin(x * .7)
			9:
				turn = .9 * sin(x * 2.5)
				lift = .048 * cos(x)
			10:
				stretch += .11 * sin(x * 4.)
				swing = .085 * sin(x * .6)
			11:
				turn = .4 * sin(x)
				lift = .025 * sin(x)
		p[0].rotation.z = force * .105 * sin(x)
		p[1].rotation.y = PI + turn * force
		p[1].rotation.z = swing if month == 5 else swing * force
		p[1].position.y = -p[2] + force * lift
		p[1].scale = Vector3.ONE * p[3] * lerpf(1., stretch, force)
	for i in lamps.size():
		lamps[i].light_energy = .29 + (.53 * close if i == 0 else pulse * .36)
