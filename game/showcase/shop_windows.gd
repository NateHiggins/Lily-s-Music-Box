extends Node3D
## SHOP WINDOWS: one modelled display behind the glass of each of the eleven
## arcade trades. Positions are passage metres; this node shares the
## passage's local origin. Each display stands on its own draped plinth just
## inside the shopfront, clear of the door, and faces the promenade.
##
## The look is monochrome with yellow accents. Several displays carry the
## night's thread without words: clocks and watches stopped at 2:15, one
## left shoe, a missing key, a twelfth cup. The only lettering is the number
## 215 on five tags, as Label3D.
##
## Everything is baked into one mesh per finish (five draw calls) plus the
## tags. No collision, no sound, no process, no files beyond this script.
## Call install(passage) once after add_child().

const WEST := 10.41
const EAST := 17.59
const FAR := 61.32

const INK := Color(.05, .05, .055)
const CHARCOAL := Color(.15, .15, .16)
const SLATE := Color(.33, .34, .36)
const ASH := Color(.58, .58, .57)
const IVORY := Color(.92, .90, .83)
const SILVER := Color(.74, .75, .76)
const YELLOW := Color(.97, .78, .10)
const AMBER := Color(.80, .56, .12)

var _built := false
var _tags := []
var lamps := []
var displays: Array[Vector3] = []


func install(_passage: Node3D) -> void:
	if _built:
		return
	_built = true
	_funeral(_stand(Vector3(WEST, 0, 40.6), PI * .5))
	_cobbler(_stand(Vector3(WEST, 0, 46.54), PI * .5))
	_locksmith(_stand(Vector3(WEST, 0, 51.25), PI * .5))
	# The news front has only .8 m of glass beside its doors, so this one is
	# a narrow stand with the display at reduced scale.
	_news(_stand(Vector3(WEST, 0, 54.92), PI * .5, .58))
	_photo(_stand(Vector3(EAST, 0, 40.3), -PI * .5))
	var pharmacy=_stand(Vector3(17.355,0,46.11),-PI*.5)
	pharmacy.get_parent().scale.z=.28
	_druggist(pharmacy)
	_radio(_stand(Vector3(EAST, 0, 50.83), -PI * .5))
	_pawn(_stand(Vector3(EAST, 0, 55.72), -PI * .5))
	_laundry(_stand(Vector3(3.77, 0, FAR), PI))
	_hardware(_stand(Vector3(15.4, 0, FAR), PI))
	_diner(_stand(Vector3(24.52, 0, FAR), PI))
	_bake()
	_letter()
	# Shallow pools of warm light behind the plate glass. Keep them
	# local so the promenade and the upstairs windows stay in shadow.
	lamps.append_array([Vector3(2.705,2.82,59.15), Vector3(25.295,2.82,59.9)])
	for point in lamps:
		var bulb=OmniLight3D.new()
		add_child(bulb)
		bulb.position=point
		bulb.light_color=Color("ffe3af")
		bulb.light_specular=.21
		bulb.light_energy=1.36
		bulb.omni_range=1.24
		bulb.omni_attenuation=.78
		bulb.distance_fade_enabled=true
		bulb.distance_fade_begin=7.
		bulb.distance_fade_length=2.


# ---------------------------------------------------------------- finishes

func _tone(color: Color, kind := "matte") -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.set_meta("kind", kind)
	return finish


func _shared(kind: String) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	match kind:
		"gloss":
			finish.roughness = .25
		"metal":
			finish.roughness = .35
			finish.metallic = .6
		"glow":
			finish.roughness = .3
			finish.emission_enabled = true
			finish.emission = YELLOW
			finish.emission_energy_multiplier = .55
		"glass":
			finish.roughness = .04
			finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		_:
			finish.roughness = .85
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
		var count := points.size()
		for i in count:
			batch.points.append(place * points[i])
			batch.normals.append((slope * normals[i]).normalized())
			batch.colors.append(finish.albedo_color)
			batch.uvs.append(uvs[i] if i < uvs.size() else Vector2.ZERO)
			if tangents.size() >= (i + 1) * 4:
				var along := (turn * Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])).normalized()
				batch.tangents.append_array(PackedFloat32Array([along.x, along.y, along.z, tangents[i * 4 + 3]]))
			else:
				batch.tangents.append_array(PackedFloat32Array([1., 0., 0., 1.]))
		if indices.is_empty():
			for i in count:
				batch.indices.append(base + i)
		else:
			for index in indices:
				batch.indices.append(base + index)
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
		var baked := MeshInstance3D.new()
		baked.visibility_range_end = 27.
		baked.visibility_range_end_margin = 2.
		baked.name = "Windows_" + kind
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
	mesh.radial_segments = 16
	mesh.rings = 1
	return _part(parent, mesh, at, finish)


func _bead(parent: Node3D, at: Vector3, radius: float, finish: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.
	mesh.radial_segments = 14
	mesh.rings = 7
	return _part(parent, mesh, at, finish)


func _ring(parent: Node3D, at: Vector3, radius: float, thick: float, finish: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick
	mesh.outer_radius = radius + thick
	mesh.rings = 16
	mesh.ring_segments = 6
	return _part(parent, mesh, at, finish)


# A draped plinth 1.0 wide, .78 high and .34 deep. The returned node's
# origin is the centre of its top, with +Z toward the promenade.
func _stand(at: Vector3, yaw: float, narrow := 1.) -> Node3D:
	var mount := Node3D.new()
	displays.append(at + Vector3.UP * 1.09)
	mount.position = at
	mount.rotation.y = yaw
	lamps.append(at+Vector3(0,1.64,.234).rotated(Vector3.UP,yaw))
	# Only the width narrows; the plinth keeps its height.
	mount.scale = Vector3(narrow, 1., 1.)
	add_child(mount)
	_box(mount, Vector3(0, .385, 0), Vector3(1., .77, .34), _tone(CHARCOAL))
	_box(mount, Vector3(0, .775, 0), Vector3(1.04, .012, .38), _tone(IVORY))
	_box(mount, Vector3(0, .764, .191), Vector3(1.04, .012, .006), _tone(YELLOW, "glow"))
	for fold in 5:
		_box(mount, Vector3((fold - 2) * .2, .38, .172), Vector3(.012, .74, .006), _tone(INK))
	var top := Node3D.new()
	top.position = Vector3(0, .781, 0)
	# The display itself shrinks evenly, so nothing on it is squashed.
	top.scale = Vector3(1., narrow, narrow)
	mount.add_child(top)
	return top


# A clock or watch face stopped at 2:15: hour hand a little past two, minute
# hand on three. Faces +Z.
func _dial(parent: Node3D, at: Vector3, radius: float) -> void:
	var face := Node3D.new()
	face.position = at
	parent.add_child(face)
	_drum(face, Vector3.ZERO, radius, .012, _tone(INK)).rotation.x = PI * .5
	_drum(face, Vector3(0, 0, .004), radius * .88, .012, _tone(IVORY)).rotation.x = PI * .5
	for hour in 12:
		var turn := hour * TAU / 12.
		_box(face, Vector3(sin(turn) * radius * .74, cos(turn) * radius * .74, .011), Vector3(radius * .06, radius * .06, .002), _tone(INK))
	var minute := _box(face, Vector3(radius * .32, 0, .012), Vector3(radius * .64, radius * .05, .003), _tone(INK))
	minute.rotation.z = 0.
	var hour_turn := (2.25 / 12.) * TAU
	var hand := _box(face, Vector3(sin(hour_turn) * radius * .21, cos(hour_turn) * radius * .21, .013), Vector3(radius * .08, radius * .42, .003), _tone(INK))
	hand.rotation.z = -hour_turn
	_bead(face, Vector3(0, 0, .014), radius * .07, _tone(YELLOW, "glow"))


# A yellow ticket with the number 215, lettered after the bake.
func _ticket(parent: Node3D, at: Vector3, tilt := 0.) -> void:
	var card := _box(parent, at, Vector3(.13, .075, .004), _tone(YELLOW, "glow"))
	card.rotation.z = tilt
	_drum(parent, at + Vector3(-.05, .0, .001), .006, .006, _tone(INK)).rotation.x = PI * .5
	var place := card.transform
	var up: Node = parent
	while up != self and up is Node3D:
		place = (up as Node3D).transform * place
		up = up.get_parent()
	_tags.append(place * Transform3D(Basis.IDENTITY, Vector3(.008, 0, .0035)))


func _letter() -> void:
	var face: Font = null
	if ResourceLoader.exists("res://assets/fonts/limelight/Limelight-Regular.ttf"):
		face = load("res://assets/fonts/limelight/Limelight-Regular.ttf")
	for place: Transform3D in _tags:
		var number := Label3D.new()
		number.text = "215"
		number.font_size = 48
		number.pixel_size = .0011
		number.outline_size = 0
		number.modulate = INK
		number.shaded = false
		number.double_sided = false
		if face != null:
			number.font = face
		number.transform = place
		add_child(number)


# ---------------------------------------------------------------- displays

# West. A mourning urn in silver with crepe, and a mantel clock at 2:15.
func _funeral(top: Node3D) -> void:
	var silver := _tone(SILVER, "metal")
	_drum(top, Vector3(-.18, .02, 0), .075, .04, silver, .05)
	_drum(top, Vector3(-.18, .07, 0), .022, .07, silver)
	var body := _bead(top, Vector3(-.18, .22, 0), .11, silver)
	body.scale = Vector3(1., 1.25, 1.)
	_drum(top, Vector3(-.18, .36, 0), .05, .05, silver, .062)
	_drum(top, Vector3(-.18, .395, 0), .07, .02, silver, .03)
	_bead(top, Vector3(-.18, .425, 0), .018, silver)
	for side: float in [-1., 1.]:
		_ring(top, Vector3(-.18 + side * .125, .26, 0), .045, .007, silver).rotation.x = PI * .5
	# Black crepe tied round the neck, with two falling ends.
	_ring(top, Vector3(-.18, .345, 0), .056, .009, _tone(INK))
	for end: float in [-1., 1.]:
		var fall := _box(top, Vector3(-.18 + end * .035, .25, .112), Vector3(.03, .2, .006), _tone(INK))
		fall.rotation.z = end * .16
	# The clock: an ebonised case with a stepped top.
	_box(top, Vector3(.22, .14, 0), Vector3(.26, .28, .12), _tone(INK, "gloss"))
	_box(top, Vector3(.22, .295, 0), Vector3(.2, .03, .1), _tone(INK, "gloss"))
	_box(top, Vector3(.22, .012, 0), Vector3(.3, .024, .14), _tone(CHARCOAL))
	_dial(top, Vector3(.22, .16, .064), .095)
	# A black-edged card, left blank where a name would go.
	_box(top, Vector3(.02, .05, .13), Vector3(.15, .1, .004), _tone(INK)).rotation.x = -.35
	_box(top, Vector3(.02, .051, .133), Vector3(.13, .08, .004), _tone(IVORY)).rotation.x = -.35


# West. Heel plates on a board, and one left boot with no partner.
func _cobbler(top: Node3D) -> void:
	var board := _box(top, Vector3(-.2, .2, -.06), Vector3(.48, .38, .02), _tone(CHARCOAL))
	board.rotation.x = -.22
	for row in 3:
		for column in 4:
			var plate := _ring(board, Vector3((column - 1.5) * .11, (1 - row) * .11, .014), .032, .008, _tone(SILVER, "metal"))
			plate.rotation.x = PI * .5
			# Open the horseshoe with a cloth-coloured gap at the bottom.
			_box(board, Vector3((column - 1.5) * .11, (1 - row) * .11 - .034, .016), Vector3(.026, .02, .02), _tone(CHARCOAL))
	# The boot stands on a cast-iron last stand, toe to the glass.
	_drum(top, Vector3(.24, .01, 0), .08, .02, _tone(INK, "metal"))
	_drum(top, Vector3(.24, .08, 0), .014, .13, _tone(INK, "metal"))
	var boot := Node3D.new()
	boot.position = Vector3(.24, .15, 0)
	boot.rotation.y = -.5
	top.add_child(boot)
	_box(boot, Vector3(0, .008, .02), Vector3(.085, .016, .27), _tone(ASH))
	_box(boot, Vector3(0, -.01, -.085), Vector3(.08, .03, .07), _tone(INK))
	var toe := _bead(boot, Vector3(0, .045, .1), .046, _tone(INK, "gloss"))
	toe.scale = Vector3(.95, .8, 1.5)
	_box(boot, Vector3(0, .05, -.01), Vector3(.08, .07, .14), _tone(INK, "gloss"))
	_drum(boot, Vector3(0, .14, -.07), .043, .17, _tone(INK, "gloss"), .05)
	for eye in 5:
		_bead(boot, Vector3(0, .09 + eye * .028, -.024 - eye * .002), .006, _tone(YELLOW, "glow"))
	# A second stand beside it, empty.
	_drum(top, Vector3(.42, .01, -.06), .06, .02, _tone(INK, "metal"))
	_drum(top, Vector3(.42, .07, -.06), .012, .11, _tone(INK, "metal"))
	_box(top, Vector3(.42, .13, -.06), Vector3(.05, .012, .11), _tone(INK, "metal"))


# West. A board of blanks with one hook bare, and a large skeleton key.
func _locksmith(top: Node3D) -> void:
	var board := _box(top, Vector3(0, .26, -.1), Vector3(.86, .5, .02), _tone(CHARCOAL))
	for row in 4:
		for column in 9:
			var at := Vector3((column - 4) * .09, .19 - row * .12, .014)
			_drum(board, at + Vector3(0, .03, .004), .004, .012, _tone(SILVER, "metal")).rotation.x = PI * .5
			# The bare hook, where a copy went out after hours.
			if row == 1 and column == 6:
				continue
			_ring(board, at, .016, .005, _tone(ASH, "metal")).rotation.x = PI * .5
			_box(board, at + Vector3(0, -.045, 0), Vector3(.009, .06, .004), _tone(ASH, "metal"))
	# The skeleton key lies on a cushion, bit to the right.
	_box(top, Vector3(0, .02, .08), Vector3(.5, .04, .16), _tone(INK))
	var brass := _tone(YELLOW, "glow")
	_ring(top, Vector3(-.17, .05, .08), .042, .009, brass)
	_ring(top, Vector3(-.17, .05, .08), .018, .006, brass)
	_drum(top, Vector3(.03, .05, .08), .009, .34, brass).rotation.z = PI * .5
	_bead(top, Vector3(-.1, .05, .08), .016, brass)
	_box(top, Vector3(.17, .05, .11), Vector3(.05, .008, .055), brass)
	_box(top, Vector3(.155, .05, .125), Vector3(.012, .009, .03), _tone(INK))
	_ticket(top, Vector3(.02, .23, -.052), -.12)


# West. Rotogravure sheets pegged on a line above a tied bundle.
func _news(top: Node3D) -> void:
	_drum(top, Vector3(0, .5, 0), .003, .9, _tone(INK)).rotation.z = PI * .5
	for sheet in 3:
		var page := Node3D.new()
		page.position = Vector3((sheet - 1) * .29, .5, 0)
		page.rotation.z = (sheet - 1) * -.04
		top.add_child(page)
		_box(page, Vector3(0, -.17, 0), Vector3(.24, .33, .003), _tone(IVORY))
		_box(page, Vector3(0, -.035, .002), Vector3(.2, .028, .002), _tone(INK))
		# The picture block, then two columns of grey type.
		_box(page, Vector3(0, -.13, .002), Vector3(.2, .13, .002), _tone(SLATE if sheet != 1 else CHARCOAL))
		if sheet == 1:
			_drum(page, Vector3(.03, -.12, .004), .034, .002, _tone(YELLOW, "glow")).rotation.x = PI * .5
		for column: float in [-1., 1.]:
			for line in 5:
				_box(page, Vector3(column * .052, -.215 - line * .022, .002), Vector3(.09, .008, .002), _tone(ASH))
		_box(page, Vector3(0, .0, .004), Vector3(.016, .04, .012), _tone(AMBER))
	for paper in 6:
		_box(top, Vector3(-.2 + paper * .004, .008 + paper * .014, .06), Vector3(.3, .013, .2), _tone(IVORY if paper % 2 == 0 else ASH))
	_box(top, Vector3(-.2, .05, .06), Vector3(.012, .09, .21), _tone(INK))
	# A cigar box, lid up, and the punchboard tab.
	_box(top, Vector3(.26, .03, .06), Vector3(.2, .06, .13), _tone(AMBER))
	_box(top, Vector3(.26, .1, 0), Vector3(.2, .12, .008), _tone(AMBER)).rotation.x = -.2
	for cigar in 6:
		_drum(top, Vector3(.185 + cigar * .03, .066, .06), .012, .11, _tone(CHARCOAL)).rotation.x = PI * .5
	# A large pawn ticket clipped to the line, clear of the heavy right mullion.
	var tab := Node3D.new()
	top.add_child(tab)
	tab.position = Vector3(-.08, .56, .035)
	tab.scale = Vector3.ONE * 2.2
	_ticket(tab, Vector3.ZERO, -.085)


# East. Two bellows cameras and a strip of negatives with one frame tagged.
func _camera(top: Node3D, at: Vector3, yaw: float, grow: float) -> void:
	var camera := Node3D.new()
	camera.position = at
	camera.rotation.y = yaw
	camera.scale = Vector3.ONE * grow
	top.add_child(camera)
	_box(camera, Vector3(0, .09, -.07), Vector3(.17, .18, .05), _tone(INK))
	_box(camera, Vector3(0, .005, .02), Vector3(.15, .01, .24), _tone(INK, "metal"))
	for pleat in 7:
		var size := .15 - pleat * .011
		_box(camera, Vector3(0, .09, -.04 + pleat * .022), Vector3(size, size, .016), _tone(CHARCOAL if pleat % 2 == 0 else INK))
	_box(camera, Vector3(0, .09, .12), Vector3(.085, .095, .012), _tone(INK, "gloss"))
	_drum(camera, Vector3(0, .09, .14), .03, .03, _tone(SILVER, "metal")).rotation.x = PI * .5
	_drum(camera, Vector3(0, .09, .157), .02, .004, _tone(INK, "gloss")).rotation.x = PI * .5
	_ring(camera, Vector3(0, .09, .15), .03, .004, _tone(YELLOW, "glow")).rotation.x = PI * .5


func _photo(top: Node3D) -> void:
	_camera(top, Vector3(-.28, 0, -.02), .35, 1.25)
	_camera(top, Vector3(.02, 0, .04), -.25, .85)
	# A hanging strip of six negatives. The fifth is marked.
	_drum(top, Vector3(.3, .56, 0), .003, .3, _tone(INK)).rotation.z = PI * .5
	_box(top, Vector3(.3, .31, 0), Vector3(.075, .5, .002), _tone(INK, "gloss"))
	for frame in 6:
		_box(top, Vector3(.3, .52 - frame * .08, .002), Vector3(.055, .062, .002), _tone(SLATE if frame != 4 else ASH, "gloss"))
		for hole: float in [-1., 1.]:
			_box(top, Vector3(.3 + hole * .032, .52 - frame * .08, .002), Vector3(.005, .03, .002), _tone(IVORY))
	_ticket(top, Vector3(.4, .2, .004), .1)
	# A group portrait in a frame: eleven pale heads and one dark.
	_box(top, Vector3(.3, .07, .1), Vector3(.24, .15, .012), _tone(INK)).rotation.x = -.3
	var portrait := _box(top, Vector3(.3, .072, .106), Vector3(.21, .12, .006), _tone(ASH))
	portrait.rotation.x = -.3
	for head in 12:
		var row := floori(head / 6.)
		_drum(portrait, Vector3((head % 6 - 2.5) * .032, .022 - row * .045, .004), .011, .003, _tone(IVORY if head != 11 else INK)).rotation.x = PI * .5


# East. Three show globes of yellow liquid on turned pedestals.
func _druggist(top: Node3D) -> void:
	for globe in 3:
		var across := (globe - 1) * .32
		var size := .1 if globe == 1 else .075
		var rise := .2 if globe == 1 else .12
		_drum(top, Vector3(across, .012, 0), size * .8, .024, _tone(INK, "gloss"))
		_drum(top, Vector3(across, rise * .5 + .02, 0), .016, rise, _tone(SILVER, "metal"))
		_drum(top, Vector3(across, rise + .03, 0), size * .45, .02, _tone(SILVER, "metal"), size * .2)
		var liquor := _bead(top, Vector3(across, rise + .03 + size * 1.02, 0), size, _tone(YELLOW, "glow"))
		liquor.scale = Vector3(1., 1.08, 1.)
		_bead(top, Vector3(across, rise + .03 + size * 1.02, 0), size * 1.06, _tone(Color(.9, .95, 1., .18), "glass"))
		_drum(top, Vector3(across, rise + .03 + size * 2.15, 0), size * .2, size * .3, _tone(Color(.9, .95, 1., .3), "glass"))
		_bead(top, Vector3(across, rise + .03 + size * 2.45, 0), size * .22, _tone(SILVER, "metal"))
	# Mortar and pestle, and a ring with two keys on it.
	_drum(top, Vector3(-.16, .04, .1), .035, .08, _tone(IVORY, "gloss"), .055)
	_drum(top, Vector3(-.14, .1, .1), .009, .12, _tone(IVORY, "gloss")).rotation.z = -.6
	_ring(top, Vector3(.17, .008, .11), .03, .004, _tone(SILVER, "metal"))
	for key: float in [-1., 1.]:
		var shank := _box(top, Vector3(.17 + key * .035, .008, .145), Vector3(.008, .005, .06), _tone(YELLOW, "glow"))
		shank.rotation.y = key * .5


# East. A cathedral set with a lit dial, and a horn speaker.
func _radio(top: Node3D) -> void:
	var wood := _tone(CHARCOAL, "gloss")
	_box(top, Vector3(-.12, .13, 0), Vector3(.34, .26, .2), wood)
	var arch := _drum(top, Vector3(-.12, .26, 0), .17, .2, wood)
	arch.rotation.x = PI * .5
	_box(top, Vector3(-.12, .012, 0), Vector3(.38, .024, .22), _tone(INK))
	# Grille cloth behind three pointed frets.
	_drum(top, Vector3(-.12, .27, .102), .115, .004, _tone(IVORY)).rotation.x = PI * .5
	for fret in 3:
		var bar := _box(top, Vector3(-.12 + (fret - 1) * .055, .27, .106), Vector3(.012, .2 - absf(fret - 1.) * .05, .004), wood)
		bar.rotation.z = (fret - 1) * -.2
	_box(top, Vector3(-.12, .27, .106), Vector3(.2, .012, .004), wood)
	# The dial window glows, with the pointer far to the right of the scale.
	_box(top, Vector3(-.12, .1, .102), Vector3(.12, .045, .004), _tone(YELLOW, "glow"))
	_box(top, Vector3(-.075, .1, .105), Vector3(.004, .04, .003), _tone(INK))
	for knob: float in [-1., 1.]:
		_drum(top, Vector3(-.12 + knob * .11, .1, .11), .02, .02, _tone(INK, "gloss")).rotation.x = PI * .5
	# The horn: a base, a goose neck and a flared bell turned to the glass.
	_drum(top, Vector3(.3, .02, 0), .075, .04, _tone(INK, "gloss"))
	_drum(top, Vector3(.3, .13, -.02), .018, .2, _tone(INK, "metal")).rotation.x = .2
	var bell := _drum(top, Vector3(.3, .27, .06), .03, .2, _tone(INK, "gloss"), .13)
	bell.rotation.x = PI * .5 - .25
	var mouth := _ring(top, Vector3(.3, .296, .155), .128, .006, _tone(YELLOW, "glow"))
	mouth.rotation.x = PI * .5 - .25


# East. The three balls on their bracket, a tray of watches and a parcel.
func _pawn(top: Node3D) -> void:
	var gold := _tone(YELLOW, "glow")
	_drum(top, Vector3(0, .62, 0), .008, .5, _tone(INK, "metal")).rotation.z = PI * .5
	_drum(top, Vector3(0, .56, 0), .008, .12, _tone(INK, "metal"))
	for ball in 3:
		var across := (ball - 1) * .17
		var drop := .14 if ball != 1 else .26
		_drum(top, Vector3(across, .62 - drop * .5, 0), .004, drop, _tone(INK, "metal"))
		_bead(top, Vector3(across, .62 - drop - .06, 0), .065, gold)
	# A velvet tray of pocket watches, every one at 2:15.
	var tray := _box(top, Vector3(-.2, .05, .06), Vector3(.42, .02, .22), _tone(INK))
	tray.rotation.x = .5
	for watch in 6:
		var spot := Vector3((watch % 3 - 1) * .13, .012, floori(watch / 3.) * .1 - .05)
		var holder := Node3D.new()
		holder.position = spot
		holder.rotation.x = -PI * .5
		tray.add_child(holder)
		_dial(holder, Vector3.ZERO, .042)
		_ring(holder, Vector3(0, .05, 0), .012, .003, _tone(SILVER, "metal")).rotation.x = PI * .5
	# An unredeemed parcel in brown paper and string, ticketed.
	_box(top, Vector3(.3, .07, .02), Vector3(.24, .14, .18), _tone(ASH))
	_box(top, Vector3(.3, .07, .02), Vector3(.012, .145, .185), _tone(INK))
	_box(top, Vector3(.3, .07, .02), Vector3(.245, .145, .012), _tone(INK))
	_ticket(top, Vector3(.3, .09, .113), -.08)


# Far end. Folded shirts, one on a hanger, and a collar with a boot print.
func _laundry(top: Node3D) -> void:
	for stack in 2:
		for shirt in 4 - stack:
			var at := Vector3(-.32 + stack * .3, .016 + shirt * .032, .02)
			_box(top, at, Vector3(.24, .03, .3), _tone(IVORY if shirt % 2 == 0 else Color(.84, .84, .82)))
			_box(top, at + Vector3(0, .012, .1), Vector3(.1, .012, .05), _tone(IVORY, "gloss"))
		_box(top, Vector3(-.32 + stack * .3, .07, .02), Vector3(.02, .15 - stack * .03, .31), _tone(YELLOW, "glow"))
	# The hanging shirt.
	_drum(top, Vector3(.3, .62, 0), .004, .1, _tone(INK, "metal"))
	_box(top, Vector3(.3, .56, 0), Vector3(.3, .014, .014), _tone(AMBER))
	_box(top, Vector3(.3, .37, 0), Vector3(.26, .36, .03), _tone(IVORY))
	for sleeve: float in [-1., 1.]:
		var arm := _box(top, Vector3(.3 + sleeve * .16, .41, 0), Vector3(.07, .3, .028), _tone(IVORY))
		arm.rotation.z = sleeve * .22
	for button in 5:
		_bead(top, Vector3(.3, .52 - button * .065, .017), .006, _tone(ASH, "gloss"))
	# A starched collar on a card, with half a muddy heel across it.
	_box(top, Vector3(.02, .05, .16), Vector3(.2, .11, .004), _tone(CHARCOAL)).rotation.x = -.5
	var collar := _ring(top, Vector3(.02, .06, .155), .05, .012, _tone(IVORY, "gloss"))
	collar.rotation.x = PI * .5 - .5
	collar.scale = Vector3(1.3, 1., .8)
	var heel := _drum(top, Vector3(.045, .075, .163), .026, .004, _tone(SLATE))
	heel.rotation.x = PI * .5 - .5
	_ticket(top, Vector3(.3, .2, .018), .14)


# Far end. A pyramid of yellow paint, and a claw hammer dipped in it.
func _hardware(top: Node3D) -> void:
	var level := 0
	for count: int in [4, 3, 2, 1]:
		for can in count:
			var at := Vector3((can - (count - 1) * .5) * .13 - .14, .065 + level * .13, 0)
			_drum(top, at, .058, .125, _tone(SILVER, "metal"))
			_drum(top, at, .0595, .07, _tone(YELLOW, "glow"))
			_ring(top, at + Vector3(0, .062, 0), .054, .004, _tone(INK, "metal"))
		level += 1
	# One can open at the front with a brush across it and a run down the side.
	_drum(top, Vector3(.27, .065, .08), .058, .125, _tone(SILVER, "metal"))
	_drum(top, Vector3(.27, .126, .08), .052, .006, _tone(YELLOW, "glow"))
	_box(top, Vector3(.27, .08, .139), Vector3(.016, .09, .004), _tone(YELLOW, "glow"))
	_box(top, Vector3(.29, .137, .08), Vector3(.2, .012, .03), _tone(AMBER)).rotation.y = .4
	# The hammer: ash handle, black head, the claw end yellow.
	var hammer := Node3D.new()
	hammer.position = Vector3(.33, .02, -.07)
	hammer.rotation.y = -.5
	top.add_child(hammer)
	_drum(hammer, Vector3.ZERO, .014, .34, _tone(ASH)).rotation.z = PI * .5
	_box(hammer, Vector3(.17, 0, 0), Vector3(.035, .035, .1), _tone(INK, "metal"))
	_box(hammer, Vector3(.17, 0, -.065), Vector3(.03, .02, .05), _tone(YELLOW, "glow"))
	_box(hammer, Vector3(.17, .0, .06), Vector3(.04, .04, .025), _tone(INK, "metal"))


# Far end. A pie under a glass cloche with one slice gone, and twelve cups.
func _diner(top: Node3D) -> void:
	_drum(top, Vector3(-.22, .01, 0), .09, .02, _tone(SILVER, "metal"))
	_drum(top, Vector3(-.22, .07, 0), .016, .1, _tone(SILVER, "metal"))
	_drum(top, Vector3(-.22, .125, 0), .15, .012, _tone(SILVER, "metal"))
	_drum(top, Vector3(-.22, .15, 0), .125, .04, _tone(AMBER), .115)
	_drum(top, Vector3(-.22, .172, 0), .112, .006, _tone(YELLOW, "glow"))
	# The missing slice shows the dark plate.
	var gap := _box(top, Vector3(-.17, .155, .06), Vector3(.07, .05, .1), _tone(INK))
	gap.rotation.y = .5
	var dome := _bead(top, Vector3(-.22, .135, 0), .145, _tone(Color(.9, .95, 1., .16), "glass"))
	dome.scale = Vector3(1., .95, 1.)
	_bead(top, Vector3(-.22, .285, 0), .016, _tone(SILVER, "metal"))
	# Eleven white cups in two rows and a twelfth in black.
	for cup in 12:
		var at := Vector3(.06 + (cup % 6) * .075, .028, -.05 + floori(cup / 6.) * .12)
		_drum(top, at + Vector3(0, -.024, 0), .036, .006, _tone(IVORY, "gloss"))
		_drum(top, at, .022, .05, _tone(IVORY if cup != 11 else INK, "gloss"), .028)
		_ring(top, at + Vector3(.03, 0, 0), .014, .003, _tone(IVORY if cup != 11 else INK, "gloss")).rotation.x = PI * .5
