extends Node3D
## STAIR FOOT: the rolled rug on end (layout retail_bar_acc_rug_roll, a bare
## r 0.13 pipe in rug_warm) read as a glowing pink capsule under the stair
## neon. Sleeve it as what gen_layout.py says it is: a carpet rolled face-in,
## so the outside is its dun jute backing, tied with twine, the oxblood pile
## showing only as a spiral at the top. The source draw is hidden; its
## collision stays where it is, 1.2 cm inside the sleeve.

# Bar-local ends of the source pipe: plan (x, y, z) -> local (x, z, -y).
const FOOT := Vector3(5.70, -2.80, 34.34)
const HEAD := Vector3(5.66, -1.48, 34.34)
const RADIUS := 0.142
const BACKING := Color(0.50, 0.40, 0.29)	# x monks_cloth oatmeal -> dun jute
const PILE := Color(0.30, 0.085, 0.07)		# oxblood wool face

const SOURCE_DRAW := "Harukiya/RetainedBarGeometry/F01_OWN_SHOP_BAR_furnish_rug_warm"

func install(world: Node, bar: Node3D) -> void:
	name = "StairFootRugRoll"
	bar.add_child(self)
	# The source draw holds only this pipe; hide its pink skin, keep its hull.
	var source := world.get_node_or_null(SOURCE_DRAW) as GeometryInstance3D
	if source:
		source.visible = false
	print("OVERLAY rug source draw ", "hidden" if source else "missing")
	var axis := HEAD - FOOT
	var length := axis.length()
	var up := axis / length
	var side := up.cross(Vector3.FORWARD).normalized()
	transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), (FOOT + HEAD) * .5)

	var jute := MatLib.get_mat("monks_cloth").duplicate() as StandardMaterial3D
	jute.uv1_triplanar = false
	jute.uv1_scale = Vector3(TAU * RADIUS / .3, length / .3, 1.)
	jute.albedo_color = BACKING
	jute.roughness = 1.
	var sleeve := CylinderMesh.new()
	sleeve.top_radius = RADIUS
	sleeve.bottom_radius = RADIUS
	sleeve.height = length
	sleeve.radial_segments = 24
	sleeve.rings = 1
	sleeve.cap_top = false
	sleeve.cap_bottom = false
	_add(sleeve, jute, Vector3.ZERO)

	# The roll's top end: the rug's own spiral, pile and backing alternating.
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * RADIUS * 2.
	var face := StandardMaterial3D.new()
	face.albedo_texture = _spiral()
	face.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	face.alpha_scissor_threshold = .5
	face.roughness = .95
	_add(disc, face, Vector3(0, length * .5 + .002, 0))

	# Two twine ties.
	var twine := MatLib.get_mat("linen").duplicate() as StandardMaterial3D
	twine.uv1_triplanar = false
	twine.albedo_color = Color(.55, .47, .36)
	for at: float in [-.30, .34]:
		var tie := TorusMesh.new()
		tie.inner_radius = RADIUS - .002
		tie.outer_radius = RADIUS + .009
		tie.rings = 24
		tie.ring_segments = 6
		_add(tie, twine, Vector3(0, length * at, 0))
	print("OVERLAY rug roll sleeved ", snappedf(length, .001), " m")

func _add(mesh: Mesh, finish: Material, at: Vector3) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = finish
	piece.position = at
	add_child(piece)

func _spiral() -> ImageTexture:
	var n := 128
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var back := BACKING * Color(.70, .62, .50)
	for y in n:
		for x in n:
			var p := Vector2(x + .5, y + .5) / n * 2. - Vector2.ONE
			var r := p.length()
			var c := Color(0, 0, 0, 0)
			if r > 1.:
				pass
			elif r < .16:
				c = Color(.05, .04, .035)	# the hollow core
			else:
				# Archimedean spiral, about seven turns from core to rim.
				var turn := fposmod(r * 7. - p.angle() / TAU, 1.)
				c = PILE if turn < .78 else back
			image.set_pixel(x, y, c)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
