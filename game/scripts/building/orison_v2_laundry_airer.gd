extends LaundryAirerProp
## Blender presentation follows the original mechanism, including settling.
const MODEL := preload("res://assets/props/basement_airer.glb")
var suspension: Array[Node3D] = []

func _build_visual() -> void:
	super._build_visual()
	for parent in [_fixed, _rack]:
		for child in parent.get_children():
			if child is MeshInstance3D: child.free()
	var model := MODEL.instantiate() as Node3D
	_skin(model)
	var fixed := model.get_node("Fixed") as Node3D
	var moving := model.get_node("Rack") as Node3D
	model.remove_child(fixed); _fixed.add_child(fixed)
	model.remove_child(moving); _rack.add_child(moving)
	var template := model.get_node("Rope") as Node3D
	for side in [-1., 1.]:
		var instance := template.duplicate() as Node3D
		instance.name = "SuspensionLeft" if side < 0 else "SuspensionRight"
		add_child(instance); suspension.append(instance)
	model.free()
	_update_suspension()
	set_meta("v2_native_airer",true)


func mount_ceiling_contact(ceiling: MeshInstance3D) -> bool:
	if ceiling == null or ceiling.mesh == null:
		return false
	var fixed := _fixed.get_node_or_null("Fixed")
	if fixed == null:
		return false
	var contacts: Array[Vector3] = []
	for child in fixed.get_children():
		var plate := child as MeshInstance3D
		if plate == null or not str(plate.name).begins_with("CeilingPlate") or plate.mesh == null:
			continue
		var bounds := plate.get_aabb()
		var top := bounds.get_center()
		top.y = bounds.end.y
		contacts.append(plate.to_global(top))
	if contacts.size() != 2 or contacts[0].distance_to(contacts[1]) <= .001:
		return false
	var center := contacts[0].lerp(contacts[1], .5)
	var faces := ceiling.mesh.get_faces()
	for contact: Vector3 in [contacts[0], center, contacts[1]]:
		var start := ceiling.to_local(contact - Vector3.UP * .002)
		var finish := ceiling.to_local(contact + Vector3.UP * .002)
		var touches := false
		for index in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(
					start, finish, faces[index], faces[index + 1], faces[index + 2]) != null:
				touches = true
				break
		if not touches:
			return false
	var carrier := Marker3D.new()
	carrier.name = "B1_LAUNDRY_JOIST"
	add_child(carrier)
	carrier.global_position = center
	return true


func _skin(root: Node) -> void:
	root.owner=null
	if root is MeshInstance3D:
		for index in root.mesh.get_surface_count():
			var source: Material = root.mesh.surface_get_material(index)
			root.set_surface_override_material(index,MatLib.get_mat(source.resource_name))
	for child in root.get_children(): _skin(child)

func _process(_delta: float) -> void:
	_update_suspension()

func _update_suspension() -> void:
	for index in suspension.size():
		var side := -1. if index == 0 else 1.
		var bottom := Vector3(side * .56,_rack.position.y + .075,0)
		var top := Vector3(side * .52,2.42,0)
		var direction := top-bottom
		suspension[index].transform = Transform3D(Basis(Quaternion(Vector3.UP,direction.normalized()))*Basis.from_scale(Vector3(1,direction.length(),1)),bottom)

func set_airer_lowered(lowered: bool, duration := .55) -> void:
	super.set_airer_lowered(lowered,duration)
	_update_suspension()
