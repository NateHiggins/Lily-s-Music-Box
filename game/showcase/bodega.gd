extends "res://showcase/ink_stage.gd"
## Half Baked Grocery. Local coordinates follow the existing SHOP_BODEGA
## instance. One player, one street camera, and the native pair of doors.
const Device := preload("res://showcase/input_device.gd")
const Board := preload("res://scripts/device/wyrm_stack_board.gd")
var street
var body: PlayerController
var door: DoorProp
var inside := false
var close_by := false
var front := Vector3.ZERO
var held := false

func install(host,world) -> void:
	street = host
	body = street.player
	conductor = street.get_parent().orchestra
	var shop: Node3D = world.exterior_cell.instance_node("SHOP_BODEGA")
	door = world.exterior_cell.interaction_leaf("SHOP_BODEGA_STOREFRONT_LEAF")
	name = "HalfBaked"
	shop.add_child(self)
	front = street.bar.to_local(global_position)

func approach(local: Vector3) -> bool:
	var spot := local-front
	var here := absf(spot.x)<2.19 and spot.z<-.01
	close_by = absf(spot.x)<1.46 and absf(spot.z)<2.33
	if close_by and not held:
		if door.request_passage(body): held = true
	if held:
		if close_by:
			door.hold_passage(body)
		else:
			door.release_passage(body)
			held = false
	if inside != here:
		inside = here
		if is_instance_valid(street.escort):
			if inside: street.escort.withdraw()
			else: street.escort.reappear()
	return inside

func confine(local: Vector3) -> Vector3:
	var spot := local-front
	if inside:
		spot.x = clampf(spot.x,-1.83,1.83)
		spot.z = maxf(spot.z,-9.67)
		return front+spot
	# Only the shop mouth opens the existing sidewalk boundary.
	if absf(spot.x)<.94 and spot.z<1.15:
		return local
	return Vector3(clampf(local.x,street.FRONTAGE.position.x,street.FRONTAGE.end.x),local.y,clampf(local.z,street.FRONTAGE.position.y,street.FRONTAGE.end.y))

func prompt() -> String:
	return "HALF BAKED GROCERY    /    Walk in" if not inside else "HALF BAKED GROCERY    /    Barnaby at the counter"
