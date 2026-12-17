extends "v4_walk.gd"


func story_scope():
	return ["v4_street_clearance", "Distant shop fronts, pane clearance and early roof skips"]


func run():
	var street = load("res://showcase/main.gd")
	verify(street != null and street.can_instantiate(), "showcase main script loads")
	var gallery = load("res://showcase/ward_galleries.gd")
	for budget in [0, 1, 1600]:
		var g = gallery.new()
		var city := Node3D.new()
		root.add_child(city)
		var fronts := []
		for x in [-168., -159., 0.]:
			var front := MeshInstance3D.new()
			front.name = "t11__brick_" + str(fronts.size())
			front.mesh = BoxMesh.new()
			city.add_child(front)
			front.position = Vector3(x, 0., -195.)
			fronts.append(front)
		var windows := MultiMeshInstance3D.new()
		windows.name = "Panes_test"
		var glass := MultiMesh.new()
		glass.transform_format = MultiMesh.TRANSFORM_3D
		glass.mesh = BoxMesh.new()
		glass.instance_count = 2
		windows.multimesh = glass
		city.add_child(windows)
		glass.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(-168., 1.5, -195.)))
		glass.set_instance_transform(1, Transform3D(Basis.IDENTITY, Vector3.ZERO))
		var before := glass.get_instance_transform(0)
		print("PRE ",before)
		verify(before.origin == Vector3(-168.,1.5,-195.), "renderer retains MultiMesh transforms")
		var complete = g.prepare_paths(city, budget)
		if not complete:
			verify(g.prepare_paths(city), "early exit finishes pending lifts")
		print("POST ",g.changed," ",g.panes," ",glass.get_instance_transform(0))
		verify(g.changed == 2 and g.panes == 1, "two fronts and one pane raised")
		verify(fronts[0].get_aabb().position.y > 1.65 and fronts[1].get_aabb().position.y > 1.81, "different storefront heights")
		verify(fronts[2].mesh is BoxMesh and glass.get_instance_transform(1).origin == Vector3.ZERO, "near street unchanged")
		var pose = glass.get_instance_transform(0)
		verify(is_equal_approx(pose.origin.y + pose.basis.y.y * .5, 2.) and is_equal_approx(pose.origin.y - pose.basis.y.y * .5, 1.66), "pane top fixed, base cropped")
		verify(g.prepare_paths(city) and g.changed == 2 and g.panes == 1, "completed work never repeats")
		city.free()
	_save_checks()
	quit(1 if failures else 0)
