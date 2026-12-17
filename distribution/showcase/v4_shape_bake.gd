extends "v4_walk.gd"

func story_scope():
	return ["v4_shape_bake", "Independent cooked shape load without touching the running physics world"]

func run():
	var source = JSON.parse_string(FileAccess.get_file_as_string(folder + "/selection.json"))
	var horizon = load("res://scripts/building/orison_v2_city_horizon.gd")
	var config = JSON.parse_string(FileAccess.get_file_as_string(horizon.FINISHES))
	var reader = load("res://scripts/building/orison_v2_native_faces.gd")
	var lookup = {}
	var total_bytes = 0
	var paths = []
	var write_us = 0
	for path in horizon.asset_paths(config,false):
		var scene = load(path).instantiate()
		for draw in scene.find_children("*","MeshInstance3D",true,false):
			var id = str(draw.name)
			if not source.has(id): continue
			var mesh = draw.mesh
			var faces = reader.read(mesh)
			verify(faces.size() == int(source[id]), "original " + id)
			var shape = ConcavePolygonShape3D.new()
			shape.set_faces(faces)
			var uri = "user://shape_" + id + ".res"
			lookup[uri] = shape
			var start = Time.get_ticks_usec()
			var error = ResourceSaver.save(shape,uri,ResourceSaver.FLAG_COMPRESS)
			write_us += Time.get_ticks_usec() - start
			if error != OK:
				verify(false, "save " + id)
				continue
			total_bytes += FileAccess.open(uri, FileAccess.READ).get_length()
			paths.append(uri)
		scene.free()
	verify(paths.size() == source.size() and source.size() > 100,"all large shapes")
	var rows = []
	if not failures:
		for batch in [8,32,64]:
			var pending = []
			var fetched = {}
			var start = Time.get_ticks_usec()
			var stall = 0
			for uri in paths:
				if ResourceLoader.load_threaded_request(uri,"ConcavePolygonShape3D",false,ResourceLoader.CACHE_MODE_IGNORE) == OK:
					pending.append(uri)
				if pending.size() == batch or uri == paths.back():
					while pending.size():
						var t = Time.get_ticks_usec()
						for file in pending.duplicate():
							if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
							fetched[file] = ResourceLoader.load_threaded_get(file)
							pending.erase(file)
						stall = maxi(stall, Time.get_ticks_usec()-t)
						if pending.size(): await process_frame
			var elapsed = Time.get_ticks_usec() - start
			var mismatch = 0
			for file in paths:
				var copy = fetched.get(file)
				if not copy or copy == lookup[file] or copy.get_faces() != lookup[file].get_faces(): mismatch += 1
			verify(mismatch == 0, "all independent shape faces identical " + str(batch))
			var row = {"batch":batch, "elapsed_us":elapsed, "poll_peak_us":stall,"mismatch":mismatch}
			print("SHAPE ",row)
			rows.append(row)
	var f = FileAccess.open(folder + "/bake.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"load":rows, "count":paths.size(), "bytes":total_bytes, "save_us":write_us},"  "))
	f.close()
	_save_checks()
	quit(failures)
