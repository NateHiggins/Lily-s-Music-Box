extends Node3D
## STREET polish R2 (showcase only). Two fixes from the street review:
##  1. The Vantry Arcade's stepped limestone gateway beside the Harukiya read as
##     flat untextured blocks brighter than the bar. It takes the catalogue
##     limestone finish (triplanar, block joints in the plate) at 70% albedo so
##     it sits behind the Harukiya front.
##  2. The red door at the stair foot vanished into the red wash. It gets the
##     arcade's own caged pendant bulb over the leaf (warm, short reach, no
##     shadow), a dark casing and a thin line of warm light under the leaf.
## Positions are in the Harukiya source frame (the street controller's `bar`).

const GATEWAY := "VantryArcade/gateway"
const CAGE_SOURCE := "VantryArcade/PassageActors/PASSAGE_AISLE_LT_00"
const STONE_TINT := Color(0.74, 0.73, 0.70)
const WARM := Color(1.0, 0.66, 0.38)       # about 2700 K
## The red leaf, measured in the running showcase: its face is the bar-local
## x = 4.12 plane, it spans z 33.96..34.84 and y -2.80..-0.76, and the stair
## approaches from +x.
const LEAF_FACE_X := 4.12
const LEAF_Z := Vector2(33.96, 34.84)
const LEAF_Y := Vector2(-2.80, -0.76)

var restyled := 0

func install(world: Node, bar: Node3D) -> void:
	bar.add_child(self)
	_restyle_gateway(world)
	_light_red_door(world)
	print("SHOWCASE STREET POLISH gateway surfaces ", restyled, " red door lit")

func _restyle_gateway(world: Node) -> void:
	var gateway := world.get_node_or_null(GATEWAY)
	if gateway == null:
		return
	var stone := MatLib.get_mat("limestone", STONE_TINT)
	for node: Node in gateway.find_children("*limestone*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = stone
		restyled += 1

func _light_red_door(world: Node) -> void:
	var middle := (LEAF_Z.x + LEAF_Z.y) * .5
	# A caged pendant over the leaf: the arcade's accepted fixture, reused.
	var bulb_at := Vector3(LEAF_FACE_X + .26, LEAF_Y.y + .34, middle)
	var source := world.get_node_or_null(CAGE_SOURCE)
	var cage: Node3D = null
	if source != null:
		for child: Node in source.get_children():
			if child is Node3D and not child is Light3D and child.find_children("*Bulb*", "MeshInstance3D", true, false).size() > 0:
				cage = child.duplicate() as Node3D
				break
	if cage != null:
		add_child(cage)
		cage.position = Vector3.ZERO
		var bulb := cage.find_children("*Bulb*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		# Seat the copy so its own bulb sits at the chosen point.
		cage.position = bulb_at - to_local(bulb.global_transform * bulb.get_aabb().get_center())
	var lamp := OmniLight3D.new()
	lamp.name = "RedDoorLamp"
	lamp.light_color = WARM
	lamp.light_energy = 1.6
	lamp.omni_range = 2.6
	lamp.omni_attenuation = 1.4
	lamp.shadow_enabled = false
	lamp.light_specular = .4
	add_child(lamp)
	lamp.position = bulb_at + Vector3(.04, -.06, 0)
	# Dark casing: two jambs and a head on the stair face of the wall.
	var casing := MatLib.get_mat("wood_dark", Color(.30, .22, .18))
	var tall := LEAF_Y.y - LEAF_Y.x + .07
	_batten(Vector3(LEAF_FACE_X + .035, LEAF_Y.x + tall * .5, LEAF_Z.x - .045), Vector3(.05, tall, .09), casing)
	_batten(Vector3(LEAF_FACE_X + .035, LEAF_Y.x + tall * .5, LEAF_Z.y + .045), Vector3(.05, tall, .09), casing)
	_batten(Vector3(LEAF_FACE_X + .035, LEAF_Y.y + .07, middle), Vector3(.05, .10, LEAF_Z.y - LEAF_Z.x + .18), casing)
	# A thin line of warm light under the leaf: an unlit glow strip, no light.
	var sill := MeshInstance3D.new()
	sill.name = "RedDoorSillGlow"
	var strip := BoxMesh.new()
	strip.size = Vector3(.03, .012, LEAF_Z.y - LEAF_Z.x - .04)
	sill.mesh = strip
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = WARM
	glow.emission_enabled = true
	glow.emission = WARM
	glow.emission_energy_multiplier = 2.2
	sill.material_override = glow
	sill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sill)
	sill.position = Vector3(LEAF_FACE_X + .018, LEAF_Y.x + .007, middle)

func _batten(at: Vector3, size: Vector3, finish: Material) -> void:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	piece.mesh = box
	piece.material_override = finish
	add_child(piece)
	piece.position = at
