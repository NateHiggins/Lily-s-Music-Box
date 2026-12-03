extends Node
## Nearby physics and readout contract for Vantry's five-metre echo sounder.
const Sounder := preload("res://scripts/device/companion_density_sounder.gd")
var world := Node3D.new()
var camera := Camera3D.new()
var failed := 0

func _ready() -> void:
	call_deferred("_run")

func _slab(key: String, distance: float, thickness: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 1, thickness)
	holder.shape = box
	holder.set_meta("material_key", key)
	body.add_child(holder)
	world.add_child(body)
	body.position.z = -distance
	return body

func _check(ok: bool, label: String) -> void:
	print(label, ": ", ok)
	if not ok: failed += 1

func _run() -> void:
	_check(PhotoSales.valid({"waiting": false}), "legacy photo bench defaults to no fittings")
	for invalid: Variant in [-1, 4, 1.5, true, "2"]:
		_check(not PhotoSales.valid({"waiting": false, "density_tier": invalid}), "reject invalid fitting tier " + str(invalid))
	add_child(world)
	world.add_child(camera)
	var first := _slab("glass_clear", 1.0, 0.04)
	var back := _slab("concrete", 2.0, 0.18)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sensor := Sounder.new()
	var exclude: Array[RID] = []
	var space := world.get_world_3d().direct_space_state
	var echo := sensor.sample_pixel(space, camera, exclude, 9, 5)
	_check(echo.size() == 2 and echo[0].kind == "glass" and echo[1].kind == "masonry" and absf(float(echo[1].depth)-1.91)<0.015, "real back surface through glass")
	_check(sensor.sample_pixel(space, camera, exclude, 9, 5, Vector2i(20,12), false).size() == 1, "vapor fitting shows only the front surface")
	var unobstructed: Array[RID] = [first.get_rid()]
	var direct := sensor.sample_pixel(space, camera, unobstructed, 9, 5)
	_check(direct.size()==1 and echo.size()==2 and float(echo[1].strength)<float(direct[0].strength), "attenuation")
	var owner := first.get_child(0) as CollisionShape3D
	owner.set_meta("material_key","oak")
	_check(sensor.sample_pixel(space,camera,exclude,9,5).size()==2,"timber transmits")
	owner.set_meta("material_key","steel")
	_check(sensor.sample_pixel(space,camera,exclude,9,5).size()==1,"steel blocks return")
	owner.set_meta("material_key","unknown")
	_check(sensor.sample_pixel(space,camera,exclude,9,5).size()==1,"unknown blocks return")
	owner.set_meta("material_key","glass")
	var overlap := _slab("iron",1.013,.012)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(sensor.sample_pixel(space,camera,exclude,9,5).size()==1,"embedded steel vetoes transmission")
	overlap.free()
	back.add_to_group("animated_residents")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(sensor.sample_pixel(space,camera,exclude,9,5).size()==1,"character excluded")
	var plate := preload("res://scripts/device/companion_density_plate.gd").new()
	plate.clear()
	plate.publish()
	var blank: Image = plate.image.duplicate()
	for y in 12:
		for x in 10: plate.set_sample(x, y, echo)
	plate.publish()
	var exposed: Image = plate.image
	var left := Vector2i(exposed.get_width()/4, exposed.get_height()/2)
	var right := Vector2i(3*exposed.get_width()/4, exposed.get_height()/2)
	_check(exposed.get_pixelv(left).get_luminance() < exposed.get_pixelv(right).get_luminance(), "measured structure darkens only the exposed side")
	plate.clear()
	plate.publish()
	_check(plate.image.get_data() == blank.get_data(), "fresh exposure clears old structure")
	print("VANTRY ECHO SOUNDER: ", "PASS" if failed == 0 else "FAIL")
	get_tree().quit(1 if failed else 0)
