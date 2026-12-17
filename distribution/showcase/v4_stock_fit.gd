extends "v4_walk.gd"

func story_scope():
	return ["v4_stock_fit", "Bodega stock matches every generated surface"]

func run():
	var recipe = load("res://showcase/bodega_provisions.gd")
	var cached = recipe.new()
	var fresh = recipe.new()
	root.add_child(cached)
	root.add_child(fresh)
	var start := Time.get_ticks_usec()
	cached.setup()
	var elapsed := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	fresh.setup(false)
	print("STOCK usec cached ", elapsed, " live ", Time.get_ticks_usec() - start)
	var lib := load(recipe.STOCK) as MeshLibrary
	verify(lib != null and cached.get_child_count() == 6 and fresh.get_child_count() == 6, "six groups")
	if lib:
		var probe = recipe.new()
		root.add_child(probe)
		probe.setup()
		for i in lib.get_item_list():
			var a = fresh.get_child(i)
			var b = cached.get_child(i)
			verify(probe.get_child(i).mesh == lib.get_item_mesh(i), "used library " + str(i))
			verify(a.name == b.name and a.cast_shadow == b.cast_shadow and a.visibility_range_end == b.visibility_range_end and a.material_override.albedo_color == b.material_override.albedo_color, str(a.name) + " finish")
			var u = a.mesh.surface_get_arrays(0)
			var v = b.mesh.surface_get_arrays(0)
			for k in u.size():
				if u[k] != null or v[k] != null:
					verify(u[k] == v[k], "%s channel %s" % [a.name,k])
		probe.free()
		var original = lib.get_meta("recipe")
		lib.set_meta("recipe", "out of date")
		var fallback = recipe.new()
		root.add_child(fallback)
		fallback.setup()
		lib.set_meta("recipe", original)
		verify(fallback.get_child_count() == 6 and fallback.get_child(0).mesh != lib.get_item_mesh(0), "stale library rebuilds")
		fallback.free()
	fresh.free()
	cached.free()
	_save_checks()
	quit(failures)
