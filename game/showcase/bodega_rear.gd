extends Node3D
## BODEGA REAR: the back of the shop made into a small scene. Oak cladding
## over the existing icebox, a curtain across the back door, a cast-iron
## radiator and a wall telephone with a face.
##
## All coordinates are the shop's own local metres; add this node at the
## shop origin with an identity transform. No collision, no sound and no
## files beyond this script. Call setup() once after add_child().
##
## After building, every rigid group is fused into one mesh (see _fuse), so
## the vignette draws about 35 meshes and not about 150. Each moving part
## keeps its own node: the latches, the slip, the pleats, the radiator, the
## vent, the puffs, the phone, its bells, pupils, dial and receiver.
##
##   sample(t, steam, ring)  pose everything for time t in seconds.
##                           steam 0-1 opens the radiator vent and lifts a
##                           puff. ring 0-1 hops the receiver and rattles
##                           the bells. The caller owns triggers and sound.

const OAK := Color(.50, .33, .17)
const OAK_DARK := Color(.33, .21, .10)
const BRASS := Color(.80, .58, .22)
const IRON := Color(.11, .11, .12)
const CLOTH := Color(.36, .07, .08)
const CLOTH_DARK := Color(.25, .04, .05)
const IVORY := Color(.95, .93, .86)
const INK := Color(.03, .03, .035)
const PUFF := Color(.96, .96, .93, .5)
## Radiators of the period were painted in aluminium bronze. It also keeps
## this one visible against the dark wainscot.
const RADIATOR := Color(.66, .64, .58)

## Hand-acted parts are posed on twos.
const ACTING_FPS := 12.

var _built := false
var _pleats: Array[Node3D] = []
var _radiator := Node3D.new()
var _vent := Node3D.new()
var _puffs: Array[MeshInstance3D] = []
var slip := Node3D.new()
var flutter := 0.

func pipe_mark() -> Vector3:
	return _radiator.to_global(Vector3(0,.76,.075))

func slip_mark() -> Vector3:
	return slip.to_global(Vector3(-.105,-.258,.005))

var _phone := Node3D.new()
var _receiver := Node3D.new()
var _bells: Array[Node3D] = []
var _pupils: Array[MeshInstance3D] = []
var _dial := Node3D.new()
var _latches: Array[Node3D] = []


func setup() -> void:
	if _built:
		return
	_built = true
	_icebox()
	_curtain()
	_heater()
	_telephone()
	_batch()
	sample(0., 0., 0.)


func sample(t: float, steam: float, ring: float) -> void:
	if not _built:
		return
	steam = clampf(steam, 0., 1.)
	ring = clampf(ring, 0., 1.)
	var cel := floorf(t * ACTING_FPS) / ACTING_FPS
	slip.rotation.x=-.055-.36*flutter*absf(sin(PI*flutter*2.))
	# The curtain breathes with the door's draught.
	for i in _pleats.size():
		_pleats[i].rotation.z = .018 * sin(t * 1.1 + i * .55)
		_pleats[i].rotation.x = .012 * sin(t * .8 + i * .9)
	# Steam: the radiator shudders on twos, the vent cap lifts and five
	# puffs climb from it, swelling and thinning as they go.
	_radiator.rotation.x = .012 * steam * sin(cel * 37.)
	_vent.position.y = .78 + .03 * steam * (.6 + .4 * sin(cel * 29.))
	_vent.rotation.z = .5 * steam * sin(cel * 23.)
	for i in _puffs.size():
		var rise := fposmod(t * .55 + i / 5., 1.)
		var puff := _puffs[i]
		puff.visible = steam > .01
		puff.position = Vector3(.39 + .07 * sin(rise * 5. + i), .84 + rise * .95, .1 + .16 * rise)
		puff.scale = Vector3.ONE * steam * (.25 + 1.1 * sin(PI * rise)) * (1. + .12 * sin(cel * 11. + i))
	# Ring: the receiver hops on its hook, the bells shake against each
	# other and the pupils dart toward the shop.
	var hop := absf(sin(cel * 21.)) * ring
	_receiver.position.y = .02 + .055 * hop
	_receiver.rotation.z = .5 * ring * sin(cel * 17.)
	_dial.rotation.z = t * .2 + 1.4 * ring * sin(cel * 9.)
	_phone.rotation.z = .035 * ring * sin(cel * 31.)
	for i in _bells.size():
		var side := -1. if i == 0 else 1.
		_bells[i].rotation.z = side * .22 * ring * sin(cel * 43.)
		_bells[i].scale = Vector3.ONE * (1. + .12 * hop)
		var glance := Vector2(.012 * sin(t * .7), -.004 + .006 * sin(t * .43 + 1.))
		if ring > .01:
			glance = Vector2(.014 * sin(cel * 13.), .01 * hop)
		_pupils[i].position = Vector3(glance.x, glance.y, .034)
	# The icebox latches tick now and then, as cold metal does.
	for i in _latches.size():
		_latches[i].rotation.z = .06 * maxf(0., sin(t * .37 + i * 2.1) - .96) * 25.


# ------------------------------------------------------------------ makers

func _metal(color: Color, rough := .34) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	# Kept low: with little to reflect indoors, full metal turns brass orange.
	finish.metallic = .5
	finish.roughness = rough
	return finish


func _flat(color: Color, rough := .7) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = rough
	return finish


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


func _part(parent: Node3D, mesh: Mesh, at: Vector3, finish: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = finish
	piece.position = at
	parent.add_child(piece)
	return piece


func _mount(at: Vector3, yaw: float) -> Node3D:
	var frame := Node3D.new()
	frame.position = at
	frame.rotation.y = yaw
	add_child(frame)
	return frame


# ----------------------------------------------------------------- batching

const FUSED := "shader_type spatial;\nvoid fragment() {\n\tvec3 c = COLOR.rgb;\n\tALBEDO = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));\n\tROUGHNESS = UV2.x;\n\tMETALLIC = UV2.y;\n}\n"

var _fused_finish: ShaderMaterial


# Fuses each rigid group into one mesh. Colour rides in the vertex colour,
# roughness and metallic in UV2, so one material serves every group.
func _batch() -> void:
	var shader := Shader.new()
	shader.code = FUSED
	_fused_finish = ShaderMaterial.new()
	_fused_finish.shader = shader
	var moving: Array = [_radiator, _vent, slip, _phone, _dial, _receiver]
	moving.append_array(_pleats)
	moving.append_array(_latches)
	moving.append_array(_bells)
	var stops: Array = moving.duplicate()
	stops.append_array(_puffs)
	stops.append_array(_pupils)
	_fuse(self, stops)
	for group: Node3D in moving:
		_fuse(group, stops)
	# A puff and its three lobes become one translucent mesh on the puff.
	for puff in _puffs:
		var lobes: Array[MeshInstance3D] = [puff]
		_gather(puff, stops, lobes)
		puff.mesh = _weld(puff, lobes)
		for i in range(lobes.size() - 1, 0, -1):
			lobes[i].free()


func _fuse(root: Node3D, stops: Array) -> void:
	var parts: Array[MeshInstance3D] = []
	_gather(root, stops, parts)
	if parts.is_empty():
		return
	var solid := MeshInstance3D.new()
	solid.visibility_range_end = 27.
	solid.visibility_range_end_margin = 2.
	solid.name = "Fused"
	solid.mesh = _weld(root, parts)
	solid.material_override = _fused_finish
	# Leaves go first, so a part that only carried other parts goes too. A
	# part that still carries a moving node stays as an empty holder.
	for i in range(parts.size() - 1, -1, -1):
		if parts[i].get_child_count() == 0:
			parts[i].free()
		else:
			parts[i].mesh = null
			parts[i].material_override = null
	root.add_child(solid)


func _gather(node: Node, stops: Array, parts: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if stops.has(child):
			continue
		var piece := child as MeshInstance3D
		if piece != null and piece.mesh != null:
			parts.append(piece)
		_gather(child, stops, parts)


func _weld(root: Node3D, parts: Array[MeshInstance3D]) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var finishes := PackedVector2Array()
	var indices := PackedInt32Array()
	for piece in parts:
		var placed := Transform3D.IDENTITY
		var holder: Node3D = piece
		while holder != root:
			placed = holder.transform * placed
			holder = holder.get_parent() as Node3D
		var facing := placed.basis.inverse().transposed()
		var color := Color.WHITE
		var finish := Vector2(.7, 0.)
		var paint := piece.material_override as StandardMaterial3D
		if paint != null:
			color = paint.albedo_color
			finish = Vector2(paint.roughness, paint.metallic)
		var arrays := piece.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var faces: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var first := vertices.size()
		vertices.append_array(placed * points)
		for i in faces.size():
			faces[i] = (facing * faces[i]).normalized()
		normals.append_array(faces)
		var tints := PackedColorArray()
		tints.resize(points.size())
		tints.fill(color)
		colors.append_array(tints)
		var coats := PackedVector2Array()
		coats.resize(points.size())
		coats.fill(finish)
		finishes.append_array(coats)
		for i in order.size():
			order[i] += first
		indices.append_array(order)
	var arrays_out := []
	arrays_out.resize(Mesh.ARRAY_MAX)
	arrays_out[Mesh.ARRAY_VERTEX] = vertices
	arrays_out[Mesh.ARRAY_NORMAL] = normals
	arrays_out[Mesh.ARRAY_COLOR] = colors
	arrays_out[Mesh.ARRAY_TEX_UV2] = finishes
	arrays_out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_out)
	return mesh


# ------------------------------------------------------------------ pieces

# The existing icebox is the box x 1.2-1.9, y 0-1.9, z -8.87..-7.27. Its
# front faces -X. The frame below looks along its own +Z, which is the
# shop's -X, with its own +X running toward the shop's +Z.
func _icebox() -> void:
	var oak := _flat(OAK, .55)
	var rail := _flat(OAK_DARK, .5)
	var brass := _metal(BRASS)
	var front := _mount(Vector3(1.2, 0, -8.07), -PI * .5)
	_box(front, Vector3(0, .95, .012), Vector3(1.62, 1.9, .024), rail)
	# Two tall doors below, two short ice doors above, each a raised panel.
	for column: float in [-1., 1.]:
		for level in 2:
			var high := 1.08 if level == 0 else .56
			var middle := .64 if level == 0 else 1.54
			var door := _box(front, Vector3(column * .39, middle, .034), Vector3(.72, high, .03), oak)
			_box(door, Vector3(0, 0, .018), Vector3(.56, high - .18, .012), _flat(OAK.lightened(.08), .5))
			# Hinges on the outer stile, the latch at the meeting stile.
			for end: float in [-1., 1.]:
				_box(door, Vector3(column * .335, end * (high * .5 - .12), .02), Vector3(.05, .1, .014), brass)
			var latch := Node3D.new()
			latch.position = Vector3(-column * .3, 0, .024)
			door.add_child(latch)
			_box(latch, Vector3(-column * .04, 0, 0), Vector3(.13, .035, .016), brass)
			_drum(latch, Vector3.ZERO, .028, .02, brass).rotation.x = PI * .5
			_latches.append(latch)
	# The night clerk pencils a warning on the delivery ticket.
	front.add_child(slip)
	slip.position=Vector3(.39,1.692,.066)
	slip.rotation.z=-.055
	_box(slip,Vector3(0,-.134,0),Vector3(.292,.31,.003),_flat(Color("eadbb2")))
	var blue := _flat(Color("263949"))
	for y in [-.061,-.145,-.27]:
		_box(slip,Vector3(0,y,.002),Vector3(.27,.003,.001),blue)
	_bead(slip,Vector3.ZERO,.011,brass)
	for row in [["ORISON ICE CO.",-.036,46],["25 LB    /    NIGHT RUN",-.089,34],["RECEIVED     B.  4B",-.121,30],["Sort the ledger.",-.18,42],["Mind the drawer.",-.228,42]]:
		var line:=Label3D.new()
		slip.add_child(line)
		line.font=preload("res://assets/fonts/oldstandardtt/OldStandard-Bold.ttf")
		line.text=row[0]
		line.font_size=row[2]
		line.outline_size=0
		line.pixel_size=.00069
		line.position=Vector3(0,row[1],.003)
		line.modulate=Color("7e2621") if row[1]<-.15 else Color("162734")
	# Plinth, cornice, lid and the end that faces the shop.
	_box(front, Vector3(0, .05, .03), Vector3(1.66, .1, .06), rail)
	_box(front, Vector3(0, 1.915, -.33), Vector3(1.68, .05, .78), rail)
	_box(front, Vector3(0, 1.87, .04), Vector3(1.68, .07, .05), oak)
	_box(front, Vector3(.812, .95, -.35), Vector3(.024, 1.9, .70), oak)
	_box(front, Vector3(.826, .95, -.35), Vector3(.012, 1.6, .5), _flat(OAK.lightened(.08), .5))
	# The drain cock and its drip pan at the foot.
	_drum(front, Vector3(.6, .14, .07), .012, .06, brass).rotation.x = PI * .5
	_box(front, Vector3(.6, .012, .14), Vector3(.22, .024, .16), _metal(IRON.lightened(.25), .5))


# The back door is x .125-1.175 at z -10.42. The curtain hangs just proud of
# it, facing the shop along +Z.
func _curtain() -> void:
	var cloth := _flat(CLOTH, .9)
	var fold := _flat(CLOTH_DARK, .9)
	var brass := _metal(BRASS)
	var rod := _mount(Vector3(.65, 2.29, -10.36), 0.)
	_drum(rod, Vector3.ZERO, .016, 1.2, brass).rotation.z = PI * .5
	for end: float in [-1., 1.]:
		_bead(rod, Vector3(end * .6, 0, 0), .03, brass)
		_box(rod, Vector3(end * .56, 0, -.03), Vector3(.02, .02, .06), brass)
	for i in 13:
		var pleat := Node3D.new()
		pleat.position = Vector3(-.51 + i * .085, -.03, 0)
		rod.add_child(pleat)
		_drum(pleat, Vector3(0, .012, 0), .021, .012, brass).rotation.x = PI * .5
		var fall := _drum(pleat, Vector3(0, -1.11, .012 * (i % 2)), .05, 2.2, cloth if i % 2 == 0 else fold)
		fall.scale.z = .55
		_pleats.append(pleat)
	# A braided hem, clear of the floor.
	_box(rod, Vector3(0, -2.2, .01), Vector3(1.09, .035, .05), _flat(BRASS.darkened(.2), .6))


# The radiator stands at x -1.95, z -8.3 against the left wall and faces +X.
func _heater() -> void:
	var iron := _flat(RADIATOR, .45)
	iron.metallic = .35
	var brass := _metal(BRASS)
	var base := _mount(Vector3(-1.95, 0, -8.3), PI * .5)
	base.add_child(_radiator)
	_radiator.position = Vector3(0, 0, .1)
	for i in 9:
		var x := (i - 4) * .075
		_box(_radiator, Vector3(x, .42, 0), Vector3(.055, .68, .15), iron)
		_drum(_radiator, Vector3(x, .76, 0), .075, .055, iron).rotation.z = PI * .5
		_drum(_radiator, Vector3(x, .08, 0), .075, .055, iron).rotation.z = PI * .5
	for end: float in [-1., 1.]:
		_box(_radiator, Vector3(end * .3, .03, 0), Vector3(.05, .06, .19), iron)
	# Supply valve at one end, the air vent at the other.
	_drum(_radiator, Vector3(-.39, .12, 0), .02, .12, brass).rotation.z = PI * .5
	_drum(_radiator, Vector3(-.43, .19, 0), .035, .02, _flat(INK, .4))
	_drum(_radiator, Vector3(.36, .70, 0), .014, .06, brass).rotation.z = PI * .5
	_vent.position = Vector3(.39, .78, 0)
	_radiator.add_child(_vent)
	_drum(_vent, Vector3.ZERO, .022, .05, brass, .012)
	var cloud := StandardMaterial3D.new()
	cloud.albedo_color = PUFF
	cloud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud.roughness = 1.
	for i in 5:
		var puff := _bead(base, Vector3.ZERO, .075, cloud)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Three lobes, so a puff is a small cloud and not a disc.
		for lobe in 3:
			var turn := lobe * 2.1 + i
			var billow := _bead(puff, Vector3(.07 * cos(turn), .035 * sin(turn * 1.7), .06 * sin(turn)), .055, cloud)
			billow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position.x = .39
		puff.visible = false
		_puffs.append(puff)


# The telephone hangs at x -1.62, y 1.42, z -7.45 and faces +X.
func _telephone() -> void:
	var oak := _flat(OAK, .5)
	var rail := _flat(OAK_DARK, .5)
	var brass := _metal(BRASS)
	var black := _flat(INK, .35)
	var wall := _mount(Vector3(-1.62, 1.42, -7.45), PI * .5)
	wall.add_child(_phone)
	_phone.position = Vector3(0, 0, .01)
	_box(_phone, Vector3(0, 0, .0), Vector3(.26, .52, .02), rail)
	_box(_phone, Vector3(0, -.03, .06), Vector3(.22, .40, .11), oak)
	_box(_phone, Vector3(0, -.25, .09), Vector3(.24, .03, .17), rail)
	# Two gongs for eyes, with pupils that look about.
	for side: float in [-1., 1.]:
		var bell := Node3D.new()
		bell.position = Vector3(side * .058, .2, .05)
		_phone.add_child(bell)
		var gong := _bead(bell, Vector3.ZERO, .05, _flat(IVORY, .3))
		gong.scale.z = .62
		_drum(bell, Vector3(0, 0, -.01), .052, .012, brass).rotation.x = PI * .5
		var pupil := _bead(bell, Vector3(0, 0, .034), .017, black)
		pupil.scale.z = .5
		_bells.append(bell)
		_pupils.append(pupil)
	_bead(_phone, Vector3(0, .2, .075), .012, brass)
	# The dial for a mouth, the transmitter horn for a nose.
	_drum(_phone, Vector3(0, .07, .135), .03, .06, black, .018).rotation.x = PI * .5
	_dial.position = Vector3(0, -.08, .118)
	_phone.add_child(_dial)
	_drum(_dial, Vector3.ZERO, .062, .012, black).rotation.x = PI * .5
	for hole in 10:
		var turn := hole * TAU / 12. + .5
		_drum(_dial, Vector3(.044 * cos(turn), .044 * sin(turn), .007), .008, .004, _flat(IVORY, .4)).rotation.x = PI * .5
	_box(_dial, Vector3(.05, -.035, .009), Vector3(.02, .008, .004), brass)
	# The hook on the visitor's left of the box and the receiver that hops.
	_box(_phone, Vector3(-.15, .0, .06), Vector3(.08, .014, .02), brass)
	var hook := Node3D.new()
	hook.position = Vector3(-.185, -.02, .06)
	_phone.add_child(hook)
	hook.add_child(_receiver)
	_drum(_receiver, Vector3(0, -.06, 0), .019, .15, black)
	_drum(_receiver, Vector3(0, .03, 0), .034, .04, black, .02)
	_drum(_receiver, Vector3(0, -.145, 0), .026, .03, black)
	# A braided cord back to the box.
	_drum(_phone, Vector3(-.13, -.2, .06), .006, .12, _flat(CLOTH_DARK, .9)).rotation.z = .9
