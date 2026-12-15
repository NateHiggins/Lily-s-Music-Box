extends Node3D
## SHOP BACKDROPS: wall dressing for the long side walls inside the eleven
## arcade shops. Positions are passage metres; this node shares the
## passage's local origin.
##
## Wall reliefs with low fitted worktops. One guard per counter protects
## the solid footprint, leaving the doorway and middle aisle open.
## The luncheonette includes the Midnight Coffee tab sign.
##
## Baked into one mesh per finish. No sound, process or files
## beyond this script. Call install(passage) once after add_child().

const INK := Color(.06, .055, .05)
const CHARCOAL := Color(.17, .16, .15)
const SLATE := Color(.35, .33, .31)
const ASH := Color(.60, .57, .52)
const IVORY := Color(.93, .89, .80)
const SILVER := Color(.74, .73, .71)
const YELLOW := Color(.97, .78, .10)
const AMBER := Color(.55, .38, .16)

# Trade, wall axis, the two wall planes, and the run along the wall. Planes
# are the inner faces of the shop frames in shopwalk01/surfaces.txt. Runs
# stop a metre short of the shopfront so the windows stay clear.
const ROOMS := [
	["funeral", "z", 38.72, 44.08, 4.7, 9.6],
	["cobbler", "z", 44.32, 50.18, 4.4, 9.6],
	["locksmith", "z", 50.42, 54.28, 4.6, 9.6],
	["news", "z", 54.52, 57.28, 3.6, 9.6],
	["photo", "z", 38.72, 44.48, 18.4, 23.0],
	["druggist", "z", 44.72, 49.98, 18.4, 23.0],
	["radio", "z", 50.22, 53.68, 18.4, 23.4],
	["pawn", "z", 53.92, 58.78, 18.4, 24.0],
	["laundry", "x", 1.4, 9.54, 62.2, 65.6],
	["hardware", "x", 10.36, 18.16, 61.76, 64.26],
	["diner", "x", 18.52, 26.65, 62.2, 65.7],
]

var _built := false
var guards := StaticBody3D.new()


func install(_passage: Node3D) -> void:
	if _built:
		return
	_built = true
	for room: Array in ROOMS:
		var low: float = room[2]
		var high: float = room[3]
		var middle: float = (room[4] + room[5]) * .5
		var run: float = room[5] - room[4]
		var near: Node3D
		var far: Node3D
		if room[1] == "z":
			near = _wall(Vector3(middle, 0, low), 0.)
			far = _wall(Vector3(middle, 0, high), PI)
		else:
			near = _wall(Vector3(low, 0, middle), PI * .5)
			far = _wall(Vector3(high, 0, middle), -PI * .5)
		_worktop(far, room[0],run)
		if room[0] != "hardware":
			_rail(near, run)
			_rail(far, run)
		match room[0]:
			"funeral": _funeral(near, far, run)
			"cobbler": _cobbler(near, far, run)
			"locksmith": _locksmith(near, far, run)
			"news": _news(near, far, run)
			"photo": _photo(near, far, run)
			"druggist": _druggist(near, far, run)
			"radio": _radio(near, far, run)
			"pawn": _pawn(near, far, run)
			"laundry": _laundry(near, far, run)
			"hardware": _hardware(far)
			"diner": _diner(near, far, run)
	_bake()
	add_child(guards)
	# The counter ledger is missing a payment. Leave a run of twelve chalk
	# strokes on the board beneath the price list, only eleven crossed out.
	var sign=Label3D.new()
	add_child(sign)
	sign.text="MIDNIGHT COFFEE     /     TAB 215"
	sign.font=preload("res://assets/fonts/limelight/Limelight-Regular.ttf")
	sign.font_size=64
	sign.pixel_size=.00158
	sign.modulate=IVORY
	sign.outline_size=0
	sign.rotation.y=PI*.5
	sign.position=Vector3(18.568,2.24,63.95)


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
		baked.name = "Backdrops_" + kind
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


# A wall frame: origin on the wall at floor level in the middle of the run,
# +X along the wall and +Z into the room.
func _wall(at: Vector3, yaw: float) -> Node3D:
	var wall := Node3D.new()
	wall.position = at
	wall.rotation.y = yaw
	add_child(wall)
	return wall


func _rail(wall: Node3D, run: float) -> void:
	_box(wall, Vector3(0, 2.66, .016), Vector3(run, .05, .032), _tone(CHARCOAL))
	_box(wall, Vector3(0, 2.632, .012), Vector3(run, .012, .024), _tone(INK))


# A framed plate hung from the rail on two wires. Returns a node at the
# centre of the plate's face for a pictogram.
func _plate(wall: Node3D, across: float, height: float, wide: float, tall: float, ground := IVORY) -> Node3D:
	_box(wall, Vector3(across, height, .02), Vector3(wide, tall, .04), _tone(INK, "gloss"))
	_box(wall, Vector3(across, height, .024), Vector3(wide - .08, tall - .08, .04), _tone(ground))
	for side: float in [-1., 1.]:
		_box(wall, Vector3(across + side * wide * .2, (height + tall * .5 + 2.64) * .5, .01), Vector3(.004, 2.64 - height - tall * .5, .004), _tone(INK))
	var face := Node3D.new()
	face.position = Vector3(across, height, .046)
	wall.add_child(face)
	return face


# Three evenly spaced plates along a wall, each drawn by `draw`.
func _plates(wall: Node3D, run: float, draw: Callable, ground := IVORY) -> void:
	var count := clampi(floori(run / 1.5), 2, 4)
	for i in count:
		var across := (i - (count - 1) * .5) * (run / count)
		draw.call(_plate(wall, across, 1.95, .62, .8, ground), i)


# ------------------------------------------------------------------ trades

# Funeral: arched memorial tablets with wreaths, and a crepe drape.
func _funeral(near: Node3D, far: Node3D, run: float) -> void:
	for i in 3:
		var across := (i - 1) * run * .3
		_box(near, Vector3(across, 1.85, .02), Vector3(.5, .7, .04), _tone(ASH))
		var crown := _drum(near, Vector3(across, 2.2, .02), .25, .04, _tone(ASH))
		crown.rotation.x = PI * .5
		_box(near, Vector3(across, 1.78, .042), Vector3(.36, .42, .006), _tone(CHARCOAL))
		_ring(near, Vector3(across, 2.2, .05), .13, .022, _tone(INK if i != 1 else SLATE)).rotation.x = PI * .5
		if i == 1:
			_bead(near, Vector3(across, 2.07, .06), .022, _tone(YELLOW, "glow"))
	var folds := floori(run * .6 / .12)
	for i in folds:
		var across := (i - (folds - 1) * .5) * .12
		var sag := .25 * sin(PI * (i + .5) / folds)
		_box(far, Vector3(across, 2.62 - (.5 + sag) * .5, .025 + .012 * (i % 2)), Vector3(.11, .5 + sag, .02), _tone(INK if i % 2 == 0 else CHARCOAL))
	for side: float in [-1., 1.]:
		_ring(far, Vector3(side * run * .4, 1.95, .04), .2, .035, _tone(SLATE)).rotation.x = PI * .5
		_box(far, Vector3(side * run * .4, 1.7, .05), Vector3(.05, .3, .008), _tone(INK))


# Cobbler: a peg rail of lasts, and boot plates.
func _cobbler(near: Node3D, far: Node3D, run: float) -> void:
	_box(near, Vector3(0, 2.1, .02), Vector3(run * .9, .07, .03), _tone(AMBER))
	var count := floori(run * .9 / .26)
	for i in count:
		var across := (i - (count - 1) * .5) * .26
		_drum(near, Vector3(across, 2.1, .05), .01, .06, _tone(INK)).rotation.x = PI * .5
		var last := _bead(near, Vector3(across, 1.95, .06), .05, _tone(IVORY if i != 4 else YELLOW, "gloss" if i != 4 else "glow"))
		last.scale = Vector3(.8, 2.2, .7)
		_box(near, Vector3(across, 1.84, .075), Vector3(.07, .04, .1), _tone(IVORY, "gloss"))
	_plates(far, run, _draw_boot)


# Locksmith: the board of 98 blanks, and one great key.
func _locksmith(near: Node3D, far: Node3D, run: float) -> void:
	var wide := minf(2.4, run * .8)
	_box(near, Vector3(0, 1.95, .015), Vector3(wide, 1.06, .03), _tone(CHARCOAL))
	_box(near, Vector3(0, 2.5, .02), Vector3(wide + .06, .04, .04), _tone(INK))
	for row in 7:
		for column in 14:
			var at := Vector3((column - 6.5) * wide / 14.6, 2.38 - row * .14, .034)
			var odd := row == 3 and column == 9
			var metal := _tone(YELLOW if odd else SILVER, "glow" if odd else "metal")
			_ring(near, at, .022, .007, metal).rotation.x = PI * .5
			_box(near, at + Vector3(0, -.055, 0), Vector3(.012, .07, .005), metal)
	var key := Node3D.new()
	key.position = Vector3(0, 1.95, .03)
	key.rotation.z = .12
	far.add_child(key)
	_ring(key, Vector3(-.55, 0, 0), .2, .035, _tone(INK, "metal")).rotation.x = PI * .5
	_ring(key, Vector3(-.55, 0, 0), .09, .02, _tone(INK, "metal")).rotation.x = PI * .5
	_box(key, Vector3(.1, 0, 0), Vector3(1., .06, .04), _tone(INK, "metal"))
	_box(key, Vector3(.5, -.13, 0), Vector3(.18, .22, .03), _tone(INK, "metal"))
	_box(key, Vector3(.47, -.14, .002), Vector3(.05, .12, .03), _tone(ASH))
	_bead(key, Vector3(-.3, 0, 0), .05, _tone(INK, "metal"))


# News: pinned pages on one wall, cigar-band roundels on the other.
func _news(near: Node3D, far: Node3D, run: float) -> void:
	var count := floori(run / .4)
	for row in 2:
		for i in count:
			var across := (i - (count - 1) * .5) * .4
			var page := Node3D.new()
			page.position = Vector3(across, 2.3 - row * .52, .012)
			page.rotation.z = .03 * sin(i * 2.3 + row)
			near.add_child(page)
			_box(page, Vector3.ZERO, Vector3(.32, .46, .004), _tone(IVORY if (i + row) % 3 != 0 else ASH))
			_box(page, Vector3(0, .19, .003), Vector3(.27, .035, .002), _tone(INK))
			_box(page, Vector3(-.04, .06, .003), Vector3(.18, .14, .002), _tone(SLATE))
			for line in 4:
				_box(page, Vector3(0, -.06 - line * .035, .003), Vector3(.27, .012, .002), _tone(ASH))
			_bead(page, Vector3(0, .21, .006), .008, _tone(YELLOW if (row == 0 and i == 1) else INK, "glow" if (row == 0 and i == 1) else "matte"))
	_plates(far, run, _draw_band)


# Photo: prints and negative strips pegged on lines along both walls.
func _photo(near: Node3D, far: Node3D, run: float) -> void:
	for wall: Node3D in [near, far]:
		_drum(wall, Vector3(0, 2.38, .05), .003, run, _tone(INK)).rotation.z = PI * .5
		var count := floori(run / .44)
		for i in count:
			var across := (i - (count - 1) * .5) * .44
			var hung := Node3D.new()
			hung.position = Vector3(across, 2.38, .05)
			hung.rotation.z = .05 * sin(i * 1.9)
			wall.add_child(hung)
			_box(hung, Vector3(0, .0, .004), Vector3(.02, .05, .014), _tone(AMBER))
			if (i + (0 if wall == near else 1)) % 3 == 2:
				_box(hung, Vector3(0, -.36, 0), Vector3(.07, .68, .003), _tone(INK, "gloss"))
				for frame in 7:
					_box(hung, Vector3(0, -.08 - frame * .092, .002), Vector3(.05, .07, .002), _tone(SLATE, "gloss"))
				continue
			_box(hung, Vector3(0, -.22, 0), Vector3(.3, .4, .004), _tone(IVORY))
			_box(hung, Vector3(0, -.22, .003), Vector3(.25, .34, .002), _tone(ASH))
			var odd := wall == far and i == 1
			var sitter := _tone(YELLOW if odd else CHARCOAL, "glow" if odd else "matte")
			var head := _drum(hung, Vector3(0, -.16, .005), .055, .003, sitter)
			head.rotation.x = PI * .5
			head.scale = Vector3(1., 1., 1.25)
			_box(hung, Vector3(0, -.31, .005), Vector3(.17, .13, .003), sitter)


# Druggist: 54 drawers on one wall, bottle plates on the other.
func _druggist(near: Node3D, far: Node3D, run: float) -> void:
	var wide := minf(2.34, run * .8)
	_box(near, Vector3(0, 1.93, .03), Vector3(wide + .08, 1.1, .06), _tone(INK, "gloss"))
	_box(near, Vector3(0, 2.5, .04), Vector3(wide + .16, .05, .08), _tone(INK, "gloss"))
	for row in 6:
		for column in 9:
			var at := Vector3((column - 4) * wide / 9., 2.36 - row * .17, .064)
			_box(near, at, Vector3(wide / 9. - .02, .15, .012), _tone(AMBER if (row + column) % 2 == 0 else AMBER.lightened(.08)))
			_box(near, at + Vector3(0, .03, .007), Vector3(.09, .035, .003), _tone(IVORY))
			var odd := row == 4 and column == 7
			_bead(near, at + Vector3(0, -.03, .012), .011, _tone(YELLOW if odd else SILVER, "glow" if odd else "metal"))
	_plates(far, run, _draw_bottle)


# Radio: an aerial wire with insulators , and a valve chart.
func _radio(near: Node3D, far: Node3D, run: float) -> void:
	_drum(near, Vector3(0, 2.45, .06), .003, run * .94, _tone(AMBER)).rotation.z = PI * .5
	for i in 5:
		var across := (i - 2) * run * .22
		_bead(near, Vector3(across, 2.45, .06), .025, _tone(IVORY, "gloss")).scale = Vector3(1.6, 1., 1.)
		_drum(near, Vector3(across, 2.45, .03), .008, .06, _tone(INK)).rotation.x = PI * .5
	for j in 7:
		var x=(j-3)*.22
		var h=.18+.32*absf(sin(j*.91))
		_drum(near,Vector3(x,1.65+h*.5,.04),.016,h,_tone(AMBER,"metal"))
		_bead(near,Vector3(x,1.65+h,.04),.029,_tone(IVORY,"gloss"))
	var wide := minf(2.6, run * .8)
	_box(far, Vector3(0, 1.95, .015), Vector3(wide, .8, .03), _tone(IVORY))
	_box(far, Vector3(0, 1.95, .012), Vector3(wide + .06, .86, .024), _tone(INK))
	var count := floori(wide / .3)
	for i in count:
		var across := (i - (count - 1) * .5) * .3
		var tall := .26 + .08 * (i % 3)
		_box(far, Vector3(across, 1.72, .04), Vector3(.1, .06, .02), _tone(INK))
		_drum(far, Vector3(across, 1.75 + tall * .5, .045), .045, tall, _tone(SLATE, "gloss")).scale = Vector3(1., 1., .3)
		_bead(far, Vector3(across, 1.75 + tall, .045), .045, _tone(SLATE, "gloss")).scale = Vector3(1., 1., .3)
		for pin: float in [-1., 1.]:
			_box(far, Vector3(across + pin * .025, 1.67, .04), Vector3(.008, .05, .008), _tone(SILVER, "metal"))


# Pawn: pledged instruments hung high, and plates of the three balls.
func _pawn(_near: Node3D, far: Node3D, run: float) -> void:
	var count := clampi(floori(run / 1.1), 2, 5)
	for i in count:
		var across := (i - (count - 1) * .5) * (run / count)
		var hung := Node3D.new()
		hung.position = Vector3(across, 2.0, .05)
		hung.rotation.z = .1 * sin(i * 2.7)
		far.add_child(hung)
		_drum(hung, Vector3(0, .5, -.03), .008, .05, _tone(INK)).rotation.x = PI * .5
		match i % 3:
			0:
				# A fiddle.
				var lower := _bead(hung, Vector3(0, -.18, 0), .13, _tone(AMBER, "gloss"))
				lower.scale = Vector3(1., 1.05, .28)
				var upper := _bead(hung, Vector3(0, .02, 0), .1, _tone(AMBER, "gloss"))
				upper.scale = Vector3(1., 1., .28)
				_box(hung, Vector3(0, .26, .02), Vector3(.03, .42, .02), _tone(INK))
				_box(hung, Vector3(0, .47, .02), Vector3(.05, .06, .03), _tone(INK))
			1:
				# A banjo.
				_drum(hung, Vector3(0, -.14, 0), .15, .05, _tone(IVORY)).rotation.x = PI * .5
				_ring(hung, Vector3(0, -.14, .02), .15, .012, _tone(SILVER, "metal")).rotation.x = PI * .5
				_box(hung, Vector3(0, .22, .01), Vector3(.035, .5, .02), _tone(AMBER))
			_:
				# A bugle.
				_drum(hung, Vector3(0, .1, 0), .012, .5, _tone(SILVER, "metal"))
				_drum(hung, Vector3(0, -.22, 0), .09, .16, _tone(SILVER, "metal"), .014)
				_ring(hung, Vector3(.04, .1, 0), .05, .01, _tone(SILVER, "metal")).rotation.x = PI * .5



# Laundry: a board of starched collars, and washboards.
func _laundry(near: Node3D, far: Node3D, run: float) -> void:
	var wide := run * .8
	_box(near, Vector3(0, 1.98, .015), Vector3(wide, .8, .03), _tone(CHARCOAL))
	var count := floori(wide / .34)
	for row in 2:
		for i in count:
			var across := (i - (count - 1) * .5) * .34
			var odd := row == 1 and i == count - 2
			var collar := _ring(near, Vector3(across, 2.18 - row * .38, .05), .1, .022, _tone(YELLOW if odd else IVORY, "glow" if odd else "gloss"))
			collar.rotation.x = PI * .5
			collar.scale = Vector3(1., .5, .7)
			_bead(near, Vector3(across, 2.11 - row * .38, .06), .008, _tone(SILVER, "metal"))
	_plates(far, run, _draw_washboard)


# Hardware & Paint. The original drawer bank takes the sign press. The
# opposite wall is at 18.16, but its retained pegboard projects to 17.999.
# Leave the bottom tool row and the missing hammer's silhouette in view.
const ENAMELS := [
	Color("933c33"), Color("d57838"), Color("f2bd38"), Color("ded0ad"),
	Color("619e88"), Color("28626a"), Color("304361"), Color("612c44")
]


func _hardware(far: Node3D) -> void:
	var oak := _tone(Color("643a25"))
	var jade := _tone(Color("17433e"), "gloss")
	var gold := _tone(Color("e2b161"), "metal")
	var paper := _tone(IVORY)
	var iron := _tone(CHARCOAL, "metal")
	var bristle := _tone(Color("dbb775"))
	# Cornice, divider and shelf lip follow the actual board, Z 61.60–64.26.
	for y: float in [2.037, 2.738]:
		_box(far, Vector3(-.08, y, .129), Vector3(2.68, .054, .13), jade)
		_box(far, Vector3(-.08, y, .197), Vector3(2.63, .012, .009), gold)
	# Hanging sash brushes, graduating to broad flat varnish brushes.
	for i in 6:
		var u := -1.258 + i * .184
		var w := .064 + i * .017
		var h := 2.383 + .022 * (i % 2)
		_drum(far, Vector3(u, 2.62, .17), .014, .103, iron).rotation.x = PI * .5
		_drum(far, Vector3(u, (h + 2.67) * .5, .18), .021, 2.67 - h, oak, .032)
		_box(far, Vector3(u, h, .18), Vector3(w, .09, .048), gold)
		_box(far, Vector3(u, h - .127, .18), Vector3(w, .167, .04), bristle)
		for j in 3:
			_box(far, Vector3(u + (j - 1) * w * .235, h - .128, .201), Vector3(.006, .153, .004), oak)
		_box(far, Vector3(u, h - .2, .18), Vector3(w, .037, .045), _tone(ENAMELS[i], "gloss"))
	# Move the sample chart from the press to the top of the tool board.
	_box(far, Vector3(.484, 2.386, .145), Vector3(1.37, .566, .058), jade)
	_box(far, Vector3(.484, 2.386, .177), Vector3(1.325, .521, .013), paper)
	for col in ENAMELS.size():
		for row in 3:
			var color: Color = ENAMELS[col].lerp(IVORY, row * .325)
			var at := Vector3(-.073 + col * .159, 2.23 + row * .155, .188)
			_box(far, at, Vector3(.138, .137, .011), _tone(color, "gloss"))

	# Rear partition, not the shop's outer shell. Both cases stop short
	# of the stockroom door (13.45–14.61) and below the borrowed lights.
	var east := _wall(Vector3(16.264, 0, 65.13), PI)
	var west := _wall(Vector3(11.969, 0, 65.13), PI)
	_paint_case(east, 2.93, oak, jade, gold)
	_paint_case(west, 2.56, oak, jade, gold)
	# A trade display of enamel tins on the counter side. The back wall
	# clears the counter by .35 m. The cases project only .254 m.
	for i in 11:
		var u := (i - 5) * .242
		_paint_tin(east, Vector3(u, 1.238, .125), ENAMELS[(i + 3) % 8], 1.)
		if i != 5:
			_paint_tin(east, Vector3(u, 1.719, .125), ENAMELS[(i + 5) % 8], .80)
			if i in [0, 1, 3, 7, 9, 10]:
				_paint_tin(east, Vector3(u, 1.913, .125), ENAMELS[(i + 4) % 8], .80)
	# One tin of yellow open on the middle shelf, its lid set on edge.
	_paint_tin(east, Vector3(0, 1.719, .125), YELLOW, 1.)
	_drum(east, Vector3(0, 1.962, .125), .088, .006, _tone(YELLOW, "glow"))
	var lid := _drum(east, Vector3(.113, 1.82, .113), .099, .014, iron)
	lid.rotation.z = PI * .48
	# Bolts of striped duck above the scales. Metal spindles, layered
	# edges and uneven hanging lengths break up the regular stock bays.
	for i in 5:
		var u := (i - 2) * .465
		var dye := _tone(ENAMELS[(i * 3) % 8])
		var drop := .167 + .044 * (i % 3)
		_drum(west, Vector3(u, 1.987, .132), .096, .402, paper).rotation.z = PI * .5
		_drum(west, Vector3(u, 1.987, .132), .025, .464, gold).rotation.z = PI * .5
		_box(west, Vector3(u, 1.99 - drop * .5, .222), Vector3(.398, drop, .013), paper)
		for s: float in [-1., 1.]:
			_drum(west, Vector3(u + s * .146, 1.987, .132), .098, .028, dye).rotation.z = PI * .5
			_box(west, Vector3(u + s * .146, 1.99 - drop * .5, .23), Vector3(.028, drop, .005), dye)
		for j in 3:
			var folded := Vector3(u, 1.275 + j * .071, .119)
			_box(west, folded, Vector3(.404, .068, .191), paper if j != 1 else dye)
			_box(west, folded, Vector3(.057, .072, .198), bristle)


func _paint_case(wall: Node3D, width: float, oak: Material, jade: Material, gold: Material) -> void:
	_box(wall, Vector3(0, 1.693, .013), Vector3(width, 1.018, .026), oak)
	for s: float in [-1., 1.]:
		var u := s * (width * .5 - .047)
		_box(wall, Vector3(u, 1.661, .123), Vector3(.094, 1.154, .232), jade)
		_box(wall, Vector3(u, 1.669, .24), Vector3(.016, 1.05, .009), gold)
		_box(wall, Vector3(u, 1.129, .126), Vector3(.132, .082, .238), oak)
	for y: float in [1.21, 1.691, 2.153]:
		_box(wall, Vector3(0, y, .118), Vector3(width, .056, .236), jade)
		_box(wall, Vector3(0, y, .238), Vector3(width, .011, .006), gold)
	_box(wall, Vector3(0, 2.213, .126), Vector3(width + .084, .07, .246), oak)
	for i in 16:
		var x := (i - 7.5) * width / 16.
		_box(wall, Vector3(x, 2.193, .246), Vector3(.068, .048, .016), gold)


func _paint_tin(wall: Node3D, base: Vector3, shade: Color, size: float) -> void:
	var tin := _tone(SILVER, "metal")
	var paint := _tone(shade, "gloss")
	_drum(wall, base + Vector3.UP * (.122 * size), .096 * size, .234 * size, tin)
	_drum(wall, base + Vector3.UP * (.12 * size), .098 * size, .18 * size, paint)
	for y: float in [.008, .234]:
		_drum(wall, base + Vector3.UP * (y * size), .101 * size, .016 * size, tin)
	var pos := base + Vector3(0, .123, .098) * size
	_box(wall, pos, Vector3(.086, .086, .005) * size, _tone(IVORY)).rotation.z = PI * .25
	_box(wall, pos + Vector3.BACK * .004, Vector3(.044, .044, .004) * size, paint).rotation.z = PI * .25


# Diner: a chalk tab below the price list, and round cup plates.
func _diner(near: Node3D, far: Node3D, run: float) -> void:
	var wide := minf(2.4, run * .8)
	_box(near, Vector3(0, 1.98, .012), Vector3(wide + .1, 1.0, .024), _tone(AMBER))
	_box(near, Vector3(0, 1.98, .018), Vector3(wide, .9, .024), _tone(INK))
	for i in 12:
		var x=(i-5.5)*.16
		_box(near,Vector3(x,1.91,.04),Vector3(.014,.31,.004),_tone(IVORY if i<11 else YELLOW,"glow" if i==11 else "matte"))
		if i<11:_box(near,Vector3(x,1.91,.045),Vector3(.014,.23,.004),_tone(ASH)).rotation.z=.62
	_box(near, Vector3(0, 1.5, .05), Vector3(wide, .02, .06), _tone(AMBER))
	var count := clampi(floori(run / 1.2), 2, 4)
	for i in count:
		var across := (i - (count - 1) * .5) * (run / count)
		_drum(far, Vector3(across, 2.0, .015), .3, .03, _tone(INK, "gloss")).rotation.x = PI * .5
		_drum(far, Vector3(across, 2.0, .02), .27, .03, _tone(IVORY, "gloss")).rotation.x = PI * .5
		_box(far, Vector3(across, 1.98, .04), Vector3(.2, .16, .006), _tone(INK))
		_ring(far, Vector3(across + .13, 1.98, .04), .05, .012, _tone(INK)).rotation.x = PI * .5
		_box(far, Vector3(across, 1.87, .04), Vector3(.34, .02, .006), _tone(INK))
		for wisp: float in [-1., 1.]:
			_box(far, Vector3(across + wisp * .04, 2.13, .04), Vector3(.012, .1, .004), _tone(SLATE)).rotation.z = wisp * .25


# ---------------------------------------------------------- plate pictures

func _draw_boot(face: Node3D, _i: int) -> void:
	_box(face, Vector3(-.03, .08, 0), Vector3(.16, .36, .014), _tone(INK))
	_box(face, Vector3(.07, -.12, 0), Vector3(.36, .12, .014), _tone(INK))
	_box(face, Vector3(.06, -.2, 0), Vector3(.4, .03, .016), _tone(SLATE))
	_box(face, Vector3(-.08, -.23, 0), Vector3(.1, .05, .016), _tone(SLATE))


func _draw_band(face: Node3D, _i: int) -> void:
	_ring(face, Vector3.ZERO, .17, .03, _tone(AMBER)).rotation.x = PI * .5
	_drum(face, Vector3.ZERO, .13, .012, _tone(CHARCOAL)).rotation.x = PI * .5
	var cigar := _drum(face, Vector3(0, 0, .012), .022, .3, _tone(AMBER))
	cigar.rotation.z = PI * .5 - .4


func _draw_bottle(face: Node3D, i: int) -> void:
	_drum(face, Vector3(0, -.08, 0), .1, .3, _tone(SLATE if i != 1 else CHARCOAL, "gloss")).scale = Vector3(1., 1., .12)
	_drum(face, Vector3(0, .12, 0), .035, .12, _tone(SLATE if i != 1 else CHARCOAL, "gloss")).scale = Vector3(1., 1., .2)
	_box(face, Vector3(0, .19, 0), Vector3(.09, .03, .014), _tone(INK))
	_box(face, Vector3(0, -.08, .014), Vector3(.14, .1, .003), _tone(IVORY))


func _draw_washboard(face: Node3D, _i: int) -> void:
	_box(face, Vector3(0, -.03, 0), Vector3(.34, .5, .014), _tone(AMBER))
	_box(face, Vector3(0, -.08, .008), Vector3(.26, .32, .008), _tone(SILVER, "metal"))
	for rib in 8:
		_box(face, Vector3(0, .06 - rib * .04, .014), Vector3(.26, .014, .008), _tone(SLATE, "metal"))
	for leg: float in [-1., 1.]:
		_box(face, Vector3(leg * .16, -.05, 0), Vector3(.03, .62, .016), _tone(AMBER))


# Built into the low side wall, below the existing trade relief. Keep the
# hinge end, ledger and central return path clear. Bake before fitting guards.
func _worktop(wall: Node3D, trade: String, run: float) -> void:
	var oak = _tone(AMBER)
	var dark = _tone(CHARCOAL)
	var edge = _tone(SILVER,"metal")
	var paper = _tone(IVORY)
	var light = _tone(YELLOW,"glow")
	var width = minf(2.28,run*.64)
	var depth = .39 if trade!="news" else .27
	var guard=CollisionShape3D.new()
	guard.shape=BoxShape3D.new()
	guard.shape.size=Vector3(width,.98,depth)
	guards.add_child(guard)
	guard.transform=wall.transform.translated_local(Vector3(0,.49,depth*.5))
	_box(wall,Vector3(0,.435,depth*.45),Vector3(width-.06,.78,depth*.9),dark)
	_box(wall,Vector3(0,.831,depth*.5),Vector3(width,.075,depth),oak)
	_box(wall,Vector3(0,.85,depth),Vector3(width,.013,.01),edge)
	var count=4 if width>2. else 3
	for x in count:
		var u=(x+.5-count*.5)*(width-.08)/count
		for y in 2:
			var v=.252+y*.358
			_box(wall,Vector3(u,v,depth*.92),Vector3((width-.1)/count-.018,.33,.024),oak)
			_box(wall,Vector3(u,v,depth*.92+.016),Vector3((width-.1)/count-.075,.264,.009),dark)
			_box(wall,Vector3(u,v+.066,depth*.92+.036),Vector3(.143,.026,.035),edge)
	for j in 4:
		var u=(j-1.5)*width*.223
		var at=Vector3(u,.87,depth*.52)
		match trade:
			"funeral":
				_drum(wall,at+Vector3.UP*.019,.126,.038,edge)
				var h=.14+.045*(j%3)
				_drum(wall,at+Vector3.UP*(.038+h*.5),.039,h,paper)
				_bead(wall,at+Vector3.UP*(h+.087),.029,light).scale=Vector3(.65,1.72,.65)
			"cobbler":
				_drum(wall,at+Vector3.UP*.094,.021,.188,edge)
				var last=_bead(wall,at+Vector3.UP*.207,.085,oak if j%2 else dark)
				last.scale=Vector3(2.04,.87,1.)
				last.rotation.z=.18
				_box(wall,at+Vector3(-.081,.285,0),Vector3(.088,.094,.12),oak)
			"news","laundry":
				for k in (4+j%3):
					var sheet=_box(wall,at+Vector3.UP*(.023+k*.045),Vector3(width*.197,.043,depth*.78),paper if k%2 else _tone(ASH))
					sheet.rotation.y=sin(j+k)*.057
				_box(wall,at+Vector3.UP*.14,Vector3(.023,.286,depth*.84),oak)
			"druggist","diner":
				var h=.18+j*.029
				_drum(wall,at+Vector3.UP*h*.5,.095,h,oak if trade=="druggist" else edge,.074)
				_drum(wall,at+Vector3.UP*h*.55,.097,.074,paper)
				_drum(wall,at+Vector3.UP*(h+.028),.045,.056,dark)
				if trade=="diner":
					_box(wall,at+Vector3(.066,h+.059,0),Vector3(.184,.03,.038),edge)
					_bead(wall,at+Vector3.UP*(h+.09),.038,light)
			"hardware":
				_drum(wall,at+Vector3.UP*.13,.132,.26,_tone([SLATE,AMBER,IVORY,YELLOW][j]))
				_drum(wall,at+Vector3.UP*.26,.135,.016,edge)
				_ring(wall,at+Vector3.UP*.155,.134,.008,dark).rotation.x=PI*.5
			"radio","photo":
				_box(wall,at+Vector3.UP*.135,Vector3(.366,.27,.202),dark)
				_drum(wall,at+Vector3(0,.14,.12),.101,.072,edge).rotation.x=PI*.5
				_drum(wall,at+Vector3(0,.14,.16),.078,.014,_tone(INK)).rotation.x=PI*.5
				_bead(wall,at+Vector3(.134,.222,.11),.019,light)
			"pawn","locksmith":
				_box(wall,at+Vector3.UP*.081,Vector3(.32,.162,.244),dark)
				_box(wall,at+Vector3.UP*.18,Vector3(.334,.041,.25),oak)
				_box(wall,at+Vector3(0,.139,.13),Vector3(.074,.091,.019),edge)
				_ring(wall,at+Vector3(0,.104,.144),.043,.007,light).rotation.x=PI*.5
