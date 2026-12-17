extends SceneTree
func _initialize():
	var d = OS.get_environment("ORISON_SHOWCASE_QA")
	if d.is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(d+"/"):
		quit(9)
		return
	if not ProjectSettings.load_resource_pack(d+"/media.zip"):
		quit(8)
		return
	run.call_deferred(d)

func run(d):
	var frame = Node3D.new()
	root.add_child(frame)
	var script = load("res://probe_horizon.gd")
	var data = JSON.parse_string(FileAccess.get_file_as_string(script.FINISHES))
	var stock = []
	for path in script.asset_paths(data):
		stock.append(load(path))
	# Register the stock at the same front door as the live runtime.
	var layout = load("res://scenes/building/orison_v2_blockout.tscn").instantiate()
	var connection = load("res://scripts/building/orison_v2_world_connection.gd")
	var resolver = load("res://scripts/building/orison_v2_exterior_spatial_resolver.gd").load_default()
	var geometry = load("res://scripts/building/orison_v2_exterior_cell.gd").GEOMETRY_PATH
	var registration = connection.prepare(connection.read_object(layout.layout_path),
		connection.read_object(geometry), resolver, connection.read_object(connection.CONFIG_PATH))
	layout.free()
	var runs = []
	for i in 2:
		var horizon = script.new()
		horizon.transform = registration.interior_transform
		horizon.reach_frame = frame
		horizon.reach_radius_m = 256. # Showcase override in main.gd
		var start = Time.get_ticks_usec()
		frame.add_child(horizon)
		var m = horizon.times.duplicate()
		m.total = Time.get_ticks_usec()-start
		m.windows = horizon.get_meta("window_optical_preparation_ms")
		m.parts = horizon.collision_parts
		m.outside = horizon.unreachable_parts
		print("HORIZON PROFILE ", m)
		runs.append(m)
		horizon.free()
		if m.parts!=997 or m.outside!=113:
			quit(1)
			return
	FileAccess.open(d+"/profile.json", FileAccess.WRITE).store_string(JSON.stringify(runs,"  "))
	quit(0)
