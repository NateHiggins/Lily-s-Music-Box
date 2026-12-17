extends Node3D
## BODEGA PROVISIONS: still-life stock for the right wall of the shop.
## A coffee mill on a bracketed wall shelf, burlap sacks and bottle crates
## under it, braided garlic above it and a slant-front penny candy case.
##
## All coordinates are the shop's own local metres; add this node at the
## shop origin with an identity transform. The right wall is taken as
## x = 2.08. Everything stays inside x >= 1.55 and z -3.04..-1.18.
## The pieces are modelled as small parts and then baked into one mesh per
## finish (six draw calls), coloured by vertex.
## Static dressing. The release carries prebuilt surfaces. A changed recipe
## or missing library falls back to building them here.

const WALL := 2.08

const WALNUT := Color(.25, .15, .08)
const OAK := Color(.50, .35, .19)
const PINE := Color(.66, .53, .34)
const BRASS := Color(.78, .57, .22)
const IRON := Color(.09, .09, .10)
const BURLAP := Color(.60, .50, .34)
const BURLAP_DARK := Color(.44, .36, .23)
const CREAM := Color(.93, .90, .80)
const OXBLOOD := Color(.42, .10, .10)
const MUSTARD := Color(.72, .56, .20)
const SAGE := Color(.40, .48, .38)
const SLATE := Color(.29, .35, .43)
const LICORICE := Color(.05, .05, .06)
const BEAN := Color(.20, .11, .06)
const KRAFT := Color(.63, .49, .32)
const BOTTLE_GREEN := Color(.10, .22, .15)
const BOTTLE_BROWN := Color(.26, .14, .06)

var _built := false
var _weave: Texture2D
var _grain: Texture2D


const STOCK := "res://showcase/bodega_stock.res"


func setup(use_stock := true) -> void:
	if _built:
		return
	_built = true
	_weave = _relief(.09, 1.6)
	_grain = _relief(.03, .9)
	if use_stock and ResourceLoader.exists(STOCK) and _mount_stock():
		return
	_shelf()
	_mill()
	_garlic()
	_sacks()
	_crates()
	_candy_case()
	_bake()


# ---------------------------------------------------------------- finishes

func _relief(frequency: float, strength: float) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 1929
	noise.frequency = frequency
	var relief := NoiseTexture2D.new()
	relief.width = 256
	relief.height = 256
	relief.seamless = true
	relief.as_normal_map = true
	relief.bump_strength = strength
	relief.noise = noise
	return relief


# The makers below only label a part with a colour and a finish kind. The
# real materials are the six made in _bake().
func _flat(color: Color, rough := .7) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.set_meta("kind", "gloss" if rough < .45 else "matte")
	return finish


func _metal(color: Color, rough := .36) -> StandardMaterial3D:
	var finish := _flat(color, rough)
	finish.set_meta("kind", "metal")
	return finish


func _wood(color: Color) -> StandardMaterial3D:
	var finish := _flat(color)
	finish.set_meta("kind", "wood")
	return finish


func _cloth(color: Color) -> StandardMaterial3D:
	var finish := _flat(color)
	finish.set_meta("kind", "cloth")
	return finish


func _glass() -> StandardMaterial3D:
	var finish := _flat(Color(.82, .90, .88, .055))
	finish.set_meta("kind", "glass")
	return finish


func _shared(kind: String) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	match kind:
		"gloss":
			finish.roughness = .3
		"metal":
			finish.roughness = .4
			finish.metallic = .6
		"wood":
			finish.roughness = .58
			finish.normal_enabled = true
			finish.normal_texture = _grain
			finish.normal_scale = .5
			finish.uv1_scale = Vector3(1., 7., 1.)
		"cloth":
			finish.roughness = .95
			finish.normal_enabled = true
			finish.normal_texture = _weave
			finish.normal_scale = .9
			finish.uv1_scale = Vector3(7., 5., 1.)
		"glass":
			finish.roughness = .04
			finish.metallic_specular = .26
			finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		_:
			finish.roughness = .82
	return finish


# ------------------------------------------------------------------- baking

class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()


func _gather(node: Node, found: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			found.append(child)
		_gather(child, found)


# Fold every part into one mesh per finish kind, in this node's own space,
# and free the parts.
func _bake() -> void:
	var parts: Array[MeshInstance3D] = []
	_gather(self, parts)
	var batches := {}
	for part in parts:
		var finish := part.material_override as StandardMaterial3D
		if finish == null or part.mesh == null:
			continue
		var kind: String = finish.get_meta("kind", "matte")
		if not batches.has(kind):
			batches[kind] = Batch.new()
		var batch: Batch = batches[kind]
		var place := part.transform
		var up := part.get_parent()
		while up != self and up is Node3D:
			place = (up as Node3D).transform * place
			up = up.get_parent()
		var surface := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		var tangents := PackedFloat32Array()
		if surface[Mesh.ARRAY_TANGENT] != null:
			tangents = surface[Mesh.ARRAY_TANGENT]
		var base := batch.points.size()
		var turn := place.basis
		var slope := turn.inverse().transposed()
		# Transform each primitive as a block. Reuse the decoded buffers so a
		# corner never needs a temporary four-float array of its own.
		var count := points.size()
		batch.points.append_array(place * points)
		var colors := PackedColorArray()
		colors.resize(count)
		colors.fill(finish.albedo_color)
		batch.colors.append_array(colors)
		uvs.resize(count)
		batch.uvs.append_array(uvs)
		var available := tangents.size()
		tangents.resize(count * 4)
		for i in count:
			normals[i] = (slope * normals[i]).normalized()
			var k := i * 4
			if k + 4 <= available:
				var along := (turn * Vector3(tangents[k], tangents[k+1], tangents[k+2])).normalized()
				tangents[k] = along.x
				tangents[k+1] = along.y
				tangents[k+2] = along.z
			else:
				tangents[k] = 1.
				tangents[k+1] = 0.
				tangents[k+2] = 0.
				tangents[k+3] = 1.
		batch.normals.append_array(normals)
		batch.tangents.append_array(tangents)
		if indices.is_empty():
			indices.resize(count)
			for i in count:
				indices[i] = base + i
		else:
			for i in indices.size():
				indices[i] += base
		batch.indices.append_array(indices)
	for child in get_children():
		remove_child(child)
		child.free()
	for kind: String in batches:
		var batch: Batch = batches[kind]
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = batch.points
		surface[Mesh.ARRAY_NORMAL] = batch.normals
		surface[Mesh.ARRAY_TANGENT] = batch.tangents
		surface[Mesh.ARRAY_COLOR] = batch.colors
		surface[Mesh.ARRAY_TEX_UV] = batch.uvs
		surface[Mesh.ARRAY_INDEX] = batch.indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		_display(kind, mesh)


func _mount_stock() -> bool:
	var library := load(STOCK) as MeshLibrary
	if library == null:
		return false
	var source := FileAccess.get_file_as_string(get_script().resource_path)
	if library.get_meta("recipe", "") != source.replace("\r\n", "\n").sha256_text():
		return false
	var kinds := ["wood", "metal", "cloth", "matte", "gloss", "glass"]
	var ids := library.get_item_list()
	if ids.size() != kinds.size():
		return false
	for id in ids:
		var kind := library.get_item_name(id)
		if kind not in kinds or not library.get_item_mesh(id):
			return false
		kinds.erase(kind)
	for id in ids:
		_display(library.get_item_name(id), library.get_item_mesh(id))
	return true


func _display(kind: String, mesh: Mesh) -> void:
	var baked := MeshInstance3D.new()
	baked.visibility_range_end = 27.
	baked.visibility_range_end_margin = 2.
	baked.name = "Provisions_" + kind
	baked.mesh = mesh
	baked.material_override = _shared(kind)
	if kind == "glass":
		baked.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(baked)


# ------------------------------------------------------------------ makers

func _part(parent: Node3D, mesh: Mesh, at: Vector3, finish: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = finish
	piece.position = at
	parent.add_child(piece)
	return piece


func _box(parent: Node3D, at: Vector3, extent: Vector3, finish: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = extent
	return _part(parent, mesh, at, finish)


func _drum(parent: Node3D, at: Vector3, radius: float, height: float, finish: Material, top := -1.) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0. else top
	mesh.height = height
	mesh.radial_segments = 20
	return _part(parent, mesh, at, finish)


func _bead(parent: Node3D, at: Vector3, radius: float, finish: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.
	mesh.radial_segments = 16
	mesh.rings = 8
	return _part(parent, mesh, at, finish)


func _ring(parent: Node3D, at: Vector3, radius: float, thick: float, finish: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick
	mesh.outer_radius = radius + thick
	mesh.rings = 20
	mesh.ring_segments = 8
	return _part(parent, mesh, at, finish)


func _group(at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	add_child(holder)
	return holder


# ------------------------------------------------------------------ pieces

# A board whose top is y 1.08, x 1.73..2.07, z -2.71..-1.99, on two iron
# brackets with a scroll in each.
func _shelf() -> void:
	var oak := _wood(OAK)
	var iron := _metal(IRON, .6)
	var shelf := _group(Vector3(1.9, 1.08, -2.35))
	_box(shelf, Vector3(0, -.015, 0), Vector3(.34, .03, .72), oak)
	_box(shelf, Vector3(-.165, -.02, 0), Vector3(.012, .044, .72), _wood(WALNUT))
	_box(shelf, Vector3(.158, .03, 0), Vector3(.016, .06, .72), oak)
	for end: float in [-1., 1.]:
		var bracket := Node3D.new()
		bracket.position = Vector3(0, -.03, end * .27)
		shelf.add_child(bracket)
		_box(bracket, Vector3(.158, -.13, 0), Vector3(.014, .26, .024), iron)
		_box(bracket, Vector3(.02, -.008, 0), Vector3(.28, .014, .024), iron)
		var brace := _box(bracket, Vector3(.045, -.125, 0), Vector3(.012, .30, .018), iron)
		brace.rotation.z = -.78
		var scroll := _ring(bracket, Vector3(.095, -.075, 0), .04, .006, iron)
		scroll.rotation.x = PI * .5
	# Twine and a stack of paper bags at the far end of the shelf.
	_bead(shelf, Vector3(-.02, .045, -.27), .045, _cloth(BURLAP))
	_ring(shelf, Vector3(-.02, .045, -.27), .04, .008, _cloth(BURLAP_DARK)).rotation.z = .5
	for sheet in 5:
		_box(shelf, Vector3(.03 + sheet * .003, .006 + sheet * .011, .29), Vector3(.16, .01, .12), _flat(KRAFT.lightened(.04 * (sheet % 2)), .9))


# A box mill: walnut body with a drawer, a brass hopper and an iron crank.
func _mill() -> void:
	var walnut := _wood(WALNUT)
	var brass := _metal(BRASS)
	var iron := _metal(IRON, .5)
	var mill := _group(Vector3(1.88, 1.08, -2.36))
	mill.rotation.y = .32
	_box(mill, Vector3(0, .012, 0), Vector3(.19, .024, .19), walnut)
	_box(mill, Vector3(0, .1, 0), Vector3(.16, .15, .16), walnut)
	_box(mill, Vector3(0, .182, 0), Vector3(.18, .014, .18), walnut)
	# Darker corner posts, as dovetailed ends read from a step back.
	for corner_x: float in [-1., 1.]:
		for corner_z: float in [-1., 1.]:
			_box(mill, Vector3(corner_x * .078, .1, corner_z * .078), Vector3(.012, .152, .012), _flat(WALNUT.darkened(.35), .5))
	# The drawer faces the aisle (-X) with a brass pull and a keyhole plate.
	_box(mill, Vector3(-.083, .062, 0), Vector3(.01, .056, .12), _wood(WALNUT.lightened(.08)))
	_bead(mill, Vector3(-.096, .062, 0), .012, brass)
	_drum(mill, Vector3(-.089, .062, 0), .017, .004, brass).rotation.z = PI * .5
	_box(mill, Vector3(-.082, .135, 0), Vector3(.004, .03, .07), brass)
	# Hopper: a flared brass bowl with a rolled rim and a dark throat.
	_drum(mill, Vector3(0, .2, 0), .052, .022, brass)
	_drum(mill, Vector3(0, .245, 0), .04, .07, brass, .082)
	_ring(mill, Vector3(0, .28, 0), .082, .005, brass)
	_drum(mill, Vector3(0, .276, 0), .074, .004, _flat(BEAN, .8))
	for bean in 9:
		var turn := bean * 2.4
		var kernel := _bead(mill, Vector3(.05 * cos(turn) * (.4 + .06 * bean), .281, .05 * sin(turn) * (.4 + .06 * bean)), .008, _flat(BEAN.lightened(.06), .5))
		kernel.scale = Vector3(1.3, .6, .9)
	# Bridge, spindle, acorn nut and the crank with a turned wooden knob.
	_box(mill, Vector3(0, .287, 0), Vector3(.176, .008, .016), iron)
	_drum(mill, Vector3(0, .30, 0), .008, .04, iron)
	_bead(mill, Vector3(0, .325, 0), .011, brass)
	var crank := Node3D.new()
	crank.position = Vector3(0, .312, 0)
	crank.rotation.y = -.9
	mill.add_child(crank)
	_box(crank, Vector3(.065, 0, 0), Vector3(.14, .006, .014), iron)
	_box(crank, Vector3(.131, .008, 0), Vector3(.012, .02, .014), iron)
	_drum(crank, Vector3(.131, .044, 0), .013, .05, _wood(OAK), .017)
	_bead(crank, Vector3(.131, .072, 0), .016, _wood(OAK))
	# A tin scoop beside it.
	var scoop := _drum(mill, Vector3(.02, .03, .12), .028, .08, _metal(Color(.62, .63, .62), .45), .02)
	scoop.rotation.x = PI * .5
	_drum(mill, Vector3(.02, .03, .185), .008, .06, _wood(OAK)).rotation.x = PI * .5


# Two braids hung from iron hooks high on the wall above the shelf.
func _garlic() -> void:
	var skin := _flat(CREAM, .75)
	var blush := _flat(CREAM.lerp(OXBLOOD, .12), .75)
	var straw := _cloth(BURLAP.lightened(.12))
	var iron := _metal(IRON, .6)
	for braid in 2:
		var hang := _group(Vector3(WALL - .075, 2.36, -2.2 - braid * .3))
		_box(hang, Vector3(.055, .0, 0), Vector3(.04, .012, .012), iron)
		_ring(hang, Vector3(.03, -.03, 0), .03, .004, straw).rotation.x = PI * .5
		var bulbs := 9 - braid * 2
		_drum(hang, Vector3(0, -.06 - bulbs * .034, 0), .014, bulbs * .068, straw)
		for knot in bulbs:
			var side := -1. if knot % 2 == 0 else 1.
			var at := Vector3(-.012 - .008 * (knot % 3), -.1 - knot * .066, side * .034)
			var bulb := _bead(hang, at, .037, skin if (knot + braid) % 3 != 0 else blush)
			bulb.scale = Vector3(1., .84, 1.)
			# The papery neck leans back into the braid.
			var neck := _drum(hang, at + Vector3(.006, .034, -side * .012), .012, .034, straw, .004)
			neck.rotation.x = side * .5
			_drum(hang, at + Vector3(0, -.031, 0), .008, .006, _flat(BURLAP_DARK, .9))
		# Loose tails at the foot.
		for tail: float in [-1., 1.]:
			var wisp := _drum(hang, Vector3(0, -.14 - bulbs * .066, tail * .014), .005, .09, straw, .001)
			wisp.rotation.x = PI + tail * .25


# Three open sacks on the floor under the shelf.
func _sack(at: Vector3, radius: float, tall: float, cloth: Color, fill: Color, grain: float, lean: float) -> Node3D:
	var sack := _group(at)
	sack.rotation.z = lean
	var body := _bead(sack, Vector3(0, tall * .5, 0), radius, _cloth(cloth))
	body.scale = Vector3(1., tall * .56 / radius, 1.)
	# A flat seat so it sits on the tiles, and a seam down the front.
	_drum(sack, Vector3(0, .02, 0), radius * .8, .04, _cloth(cloth.darkened(.15)))
	_box(sack, Vector3(-radius * .985, tall * .5, 0), Vector3(.008, tall * .6, .012), _cloth(cloth.darkened(.3)))
	# A printed band with no lettering.
	_drum(sack, Vector3(0, tall * .42, 0), radius * 1.005, .05, _cloth(OXBLOOD.lerp(cloth, .35)))
	# The rolled mouth and its contents, heaped.
	_ring(sack, Vector3(0, tall * .93, 0), radius * .72, .022, _cloth(cloth.lightened(.06)))
	var heap := _bead(sack, Vector3(0, tall * .93, 0), radius * .70, _flat(fill, .7))
	heap.scale = Vector3(1., .32, 1.)
	for kernel in 14:
		var turn := kernel * 2.4
		var reach := radius * .6 * sqrt((kernel + .5) / 14.)
		var bit := _bead(sack, Vector3(reach * cos(turn), tall * .93 + radius * .2 * (1. - reach / radius), reach * sin(turn)), grain, _flat(fill.lightened(.1 * (kernel % 3)), .5))
		bit.scale = Vector3(1.4, .7, 1.)
	return sack


func _sacks() -> void:
	var beans := _sack(Vector3(1.90, 0, -2.14), .15, .58, BURLAP, OXBLOOD.lerp(BEAN, .5), .014, 0.)
	_sack(Vector3(1.90, 0, -2.47), .155, .66, BURLAP.lightened(.08), CREAM, .008, .03)
	var coffee := _sack(Vector3(1.72, 0, -2.31), .14, .46, BURLAP_DARK, BEAN, .011, -.05)
	# A scoop stands in the beans and a tin measure rides the coffee.
	var handle := _drum(beans, Vector3(.03, .66, .02), .009, .16, _wood(OAK))
	handle.rotation.z = -.5
	_drum(coffee, Vector3(-.02, .46, .03), .035, .05, _metal(Color(.62, .63, .62), .45), .04).rotation.z = .35


# Two slatted crates of bottles at the rear end of the run.
func _crate(at: Vector3, yaw: float, glass: Color, cap: Color, show_bottles: bool) -> void:
	var pine := _wood(PINE)
	var end_grain := _wood(PINE.darkened(.18))
	var crate := _group(at)
	crate.rotation.y = yaw
	var wide := .40
	var deep := .30
	var tall := .25
	_box(crate, Vector3(0, .01, 0), Vector3(wide - .01, .014, deep - .01), end_grain)
	for corner_x: float in [-1., 1.]:
		for corner_z: float in [-1., 1.]:
			_box(crate, Vector3(corner_x * (wide * .5 - .014), tall * .5, corner_z * (deep * .5 - .014)), Vector3(.024, tall, .024), end_grain)
	for slat in 3:
		var height := .045 + slat * .085
		for face: float in [-1., 1.]:
			_box(crate, Vector3(0, height, face * (deep * .5 - .005)), Vector3(wide, .06, .01), pine)
			_box(crate, Vector3(face * (wide * .5 - .005), height, 0), Vector3(.01, .06, deep), pine)
	# Iron strap corners and a rope handle on the aisle face.
	for face: float in [-1., 1.]:
		_box(crate, Vector3(-wide * .5 - .002, tall * .5, face * (deep * .5 - .014)), Vector3(.004, tall, .03), _metal(IRON, .6))
	_ring(crate, Vector3(-wide * .5 - .012, tall * .62, 0), .035, .006, _cloth(BURLAP_DARK)).rotation.z = PI * .5
	if not show_bottles:
		return
	for row in 3:
		for column in 4:
			var spot := Vector3((column - 1.5) * .088, 0, (row - 1) * .086)
			_drum(crate, spot + Vector3(0, .13, 0), .034, .22, _flat(glass, .12))
			_drum(crate, spot + Vector3(0, .275, 0), .034, .07, _flat(glass, .12), .013)
			_drum(crate, spot + Vector3(0, .325, 0), .013, .03, _flat(glass, .12))
			_drum(crate, spot + Vector3(0, .345, 0), .017, .012, _metal(cap, .4))


func _crates() -> void:
	_crate(Vector3(1.82, 0, -2.87), .0, BOTTLE_BROWN, MUSTARD, false)
	_crate(Vector3(1.83, .25, -2.865), .05, BOTTLE_GREEN, CREAM, true)


# The penny candy case: x 1.74..2.08, z -1.96..-1.18, y .3..1.3 on a plinth.
# Its glass slopes from the low front edge up to the wall.
func _candy_case() -> void:
	var walnut := _wood(WALNUT)
	var oak := _wood(OAK)
	var brass := _metal(BRASS)
	var glass := _glass()
	var front := 1.74
	var middle := -1.57
	var long := .78
	# Plinth with a recessed toe and a panelled face.
	_box(self, Vector3(1.93, .03, middle), Vector3(.28, .06, long - .06), _flat(WALNUT.darkened(.4), .6))
	_box(self, Vector3(1.915, .18, middle), Vector3(.33, .24, long - .02), walnut)
	for panel in 2:
		_box(self, Vector3(front + .006, .18, middle + (panel - .5) * .37), Vector3(.008, .17, .30), _wood(WALNUT.lightened(.07)))
	# The tray the glass stands on, with a brass kick rail.
	_box(self, Vector3(1.915, .36, middle), Vector3(.33, .12, long), oak)
	_box(self, Vector3(front + .004, .415, middle), Vector3(.008, .012, long), brass)
	# Mirror-dark back and a walnut cap along the wall.
	_box(self, Vector3(WALL - .012, .86, middle), Vector3(.012, .88, long - .01), _flat(Color(.13, .12, .11), .25))
	_box(self, Vector3(WALL - .025, 1.288, middle), Vector3(.05, .024, long), walnut)
	# The slanted pane, from (1.75, .42) up to (2.05, 1.28).
	var pane := _box(self, Vector3(1.90, .85, middle), Vector3(.006, .912, long - .02), glass)
	pane.rotation.z = -.336
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for end: float in [-1., 1.]:
		var gable := PrismMesh.new()
		gable.size = Vector3(.30, .86, .006)
		gable.left_to_right = 1.
		var cheek := _part(self, gable, Vector3(1.90, .85, middle + end * (long * .5 - .004)), glass)
		cheek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Brass edging along the slope at each end.
		var edge := _box(self, Vector3(1.90, .85, middle + end * (long * .5 - .004)), Vector3(.014, .93, .014), brass)
		edge.rotation.z = -.336
	_box(self, Vector3(front + .012, .425, middle), Vector3(.014, .014, long), brass)
	# Three stepped shelves inside, each a tray row of sweets.
	var sweets := [OXBLOOD, MUSTARD, CREAM, SAGE, LICORICE, SLATE, OXBLOOD.lightened(.18), MUSTARD.darkened(.2), CREAM.darkened(.12)]
	for step in 3:
		var height := .44 + step * .25
		var inner := 1.80 + step * .085
		var depth := WALL - .03 - inner
		_box(self, Vector3(inner + depth * .5, height, middle), Vector3(depth, .014, long - .05), oak)
		_box(self, Vector3(inner + .004, height + .014, middle), Vector3(.008, .02, long - .05), brass)
		for tray in 3:
			var across := middle + (tray - 1) * .235
			var colour: Color = sweets[(step * 3 + tray) % sweets.size()]
			# Dishes narrow with the shelf so the top row clears the wall.
			var half := minf(.07, depth * .45)
			var squeeze := half / .09
			var centre := inner + .01 + half
			var dish := _drum(self, Vector3(centre, height + .02, across), .075, .026, _flat(CREAM.darkened(.08), .3), .09)
			dish.scale = Vector3(squeeze, 1., 1.)
			if (step + tray) % 3 == 1:
				# A jar of striped sticks.
				for stick in 7:
					var lean := stick * .9
					var rod := _drum(self, Vector3(centre + .36 * half * cos(lean), height + .09, across + .034 * sin(lean)), .007, .14, _flat(colour if stick % 2 == 0 else CREAM, .35))
					rod.rotation.z = -.1 * squeeze * cos(lean)
					rod.rotation.x = .16 * sin(lean)
			else:
				for drop in 16:
					var turn := drop * 2.4
					var reach := .058 * sqrt((drop + .5) / 16.)
					var sweet := _bead(self, Vector3(centre + squeeze * reach * cos(turn), height + .042 + .012 * (drop % 3) * (1. - reach / .058), across + reach * sin(turn)), .013, _flat(colour.lightened(.07 * (drop % 2)), .28))
					sweet.scale = Vector3(1., .8, 1.)
	# Small brass price-card holders on the kick rail, left blank.
	for card in 3:
		_box(self, Vector3(front + .002, .385, middle + (card - 1) * .235), Vector3(.004, .04, .06), _flat(CREAM, .8))
		_box(self, Vector3(front + .003, .362, middle + (card - 1) * .235), Vector3(.006, .008, .066), brass)
