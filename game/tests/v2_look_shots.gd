extends "res://tests/v2_performance_matrix.gd"
## The matrix's stations and headings, one picture each, for comparing a change's look
## (storey shadows, frame-time order wc1f19fbf0c21). SHOT_DIR; ORISON_STOREY_SHADOWS=0 for the "before".

# A visual comparison must never replace a performance receipt.
func _write(_startup: Dictionary, _rows: Array) -> void:
	pass


func _measure(station: Dictionary) -> Dictionary:
	print("LOOK SHOT station ", station.name)
	var notice := get_node_or_null("/root/SaveStatusNotice")
	if notice is CanvasLayer:
		(notice as CanvasLayer).visible = false
	var placed := _place(station)
	var row := {"name": str(station.name)}
	if not placed.ok:
		failures.append("%s: %s" % [station.name, placed.why])
		row["valid"] = false
		return row
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not await _settle():
		failures.append("%s: streaming did not settle" % station.name)
		return row
	var out := OS.get_environment("SHOT_DIR")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		failures.append("Set a writable SHOT_DIR")
		return row
	for index in HEADINGS:
		player.velocity = Vector3.ZERO
		player.global_position = placed.position
		player.rotation.y = TAU * float(index) / float(HEADINGS)
		for i in 40:
			await get_tree().process_frame
		var image := get_viewport().get_texture().get_image()
		var err := image.save_png(out.path_join("%s_%d.png" % [station.name, index])) if image != null else -1
		if err != OK:
			failures.append("%s: failed view %d" % [station.name, index])
		print("LOOK SHOT saved ", station.name, " ", index, " err ", err)
	row["valid"] = true
	return row
