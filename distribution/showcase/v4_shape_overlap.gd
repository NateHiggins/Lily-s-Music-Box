extends "v4_walk.gd"

var trial
var seen = 0
var requested = []
var prepared = {}

func story_scope():
	return ["v4_shape_overlap", "Temporary horizon subclass. Same installer stock, independent collision comparison"]

func _observe(n):
	if n.name != &"CityHorizon" or n.get_parent().name != &"CityShells":
		return
	var frame = n.reach_frame
	var distance = n.reach_radius_m
	n.set_script(trial)
	n.reach_frame = frame
	n.reach_radius_m = distance
	n.prepared = prepared
	n.paths = requested
	seen += 1

func run():
	var active = FileAccess.file_exists(folder + "/baked")
	trial = load(folder + "/trial.gd")
	if not trial or not trial.can_instantiate():
		quit(2)
		return
	node_added.connect(_observe)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if active:
		var start = Time.get_ticks_msec()
		var records = JSON.parse_string(FileAccess.get_file_as_string(folder + "/selection.json"))
		for id in records:
			var uri = "res://trial/shape_" + id + ".res"
			if ResourceLoader.load_threaded_request(uri,"ConcavePolygonShape3D") == OK:
				requested.append(uri)
		print("SHAPE queued ",requested.size()," at ",start," cost ",Time.get_ticks_msec()-start)
	if not await until(func(): return demo.ready_for_input, 260.):
		quit(3)
		return
	print("SHAPE ready ",Time.get_ticks_msec())
	node_added.disconnect(_observe)
	var h = demo.world.find_child("CityHorizon",true,false)
	verify(seen == 1 and h.get_script() == trial, "temporary code exercised")
	if not failures:
		verify(h.collision_parts==997 and h.unreachable_parts==113, "same collision selection")
		verify(h.hits==(291 if active else 0), "expected baked count")
		var reader = load("res://scripts/building/orison_v2_native_faces.gd")
		var matches = 0
		for draw in h.find_children("*","MeshInstance3D",true,false):
			var body = draw.get_node_or_null("HorizonCollision")
			if body and draw.has_meta("v2_city_horizon_faces_mesh"):
				if body.get_child(0).shape.get_faces() == reader.read(draw.get_meta("v2_city_horizon_faces_mesh")):
					matches += 1
		verify(matches==997,"all faces equal to source")
	await shot("menu")
	_save_checks()
	quit(failures)
