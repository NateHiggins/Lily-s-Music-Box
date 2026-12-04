extends "res://tests/v2_adela_aura_walk.gd"
## Evidence class: INERT capture. An audit of Adela's aura against Lily's
## rulings (adela_presence_rule "Live", adela_presence_turn "slow bleed",
## adela_aura_size "keep"): the comic world with her centred at conversation
## distance, turned just off-screen to the side, behind the camera, far, and
## hidden behind a wall; and frame time with the aura full against empty.
## Each case holds long enough for the bleed to finish before its shot. Like the
## walk, it shows her body for the pictures if she is not on stage at the
## frozen time, and never moves or poses her.
##
##   SHOT_DIR   where adela_aura_audit.json and the PNGs are written

const SETTLE_S := 2.5
const TIMING_FRAMES := 120


func _measure(station: Dictionary) -> Dictionary:
	if _done:
		return {"name": str(station.name), "valid": true, "skipped": true}
	_done = true
	OS.set_environment("ORISON_WORLD_LOOK", "comic")
	var body: Node3D = null
	for node: Node in get_tree().root.find_children("*adela_voss*", "Node3D", true, false):
		if node is CastModel:
			body = node as Node3D
			break
	if body == null:
		failures.append("Adela's cast body was not found")
		return {"name": str(station.name), "valid": false}
	var staged: bool = not body.is_visible_in_tree()
	if staged:
		body.call("set_active", true)
	_record = {"staged_for_preview": staged, "body": str(body.get_path()), "cases": []}
	var focus := body.global_position + Vector3.UP * 1.35
	var origin := body.global_position + Vector3.UP * 1.2
	var space := player.get_world_3d().direct_space_state
	# The clearest run of floor away from her, and a spot about 4 m out whose
	# sight line to her head is blocked by the building.
	var clear := Vector3.FORWARD
	var clear_reach := 0.0
	var blocked := Vector3.ZERO
	for i in 48:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 48.0)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 14.0)
		query.exclude = [player.get_rid()]
		var hit := space.intersect_ray(query)
		var reach := 14.0 if hit.is_empty() else origin.distance_to(hit.position)
		if reach > clear_reach:
			clear_reach = reach
			clear = direction
		if blocked == Vector3.ZERO and not hit.is_empty() and reach > 0.8 and reach < 3.2:
			var behind := origin + direction * 4.2
			var back := PhysicsRayQueryParameters3D.create(behind + Vector3.UP * 0.4, behind + Vector3.DOWN * 3.0)
			back.exclude = [player.get_rid()]
			var floor := space.intersect_ray(back)
			if not floor.is_empty() and absf((floor.position as Vector3).y - body.global_position.y) < 0.3:
				blocked = direction
	_record["clear_reach_m"] = snappedf(clear_reach, 0.01)
	var presentation := _presentation()
	var cases := [
		["talk_centred", clear, TALK_M, 0.0],
		["talk_offscreen_side_40", clear, TALK_M, 40.0],
		["talk_offscreen_side_60", clear, TALK_M, 60.0],
		["talk_behind_camera", clear, TALK_M, 180.0],
		["far_centred_8m", clear, minf(8.0, clear_reach - 0.6), 0.0],
	]
	if blocked != Vector3.ZERO:
		cases.append(["hidden_behind_wall_4m", blocked, 4.2, 0.0])
	else:
		_record["hidden_case"] = "no blocked spot found within 4 m of her"
	for case: Array in cases:
		await _hold(body, case[1], float(case[2]), focus, float(case[3]), SETTLE_S)
		await RenderingServer.frame_post_draw
		_save("audit_" + str(case[0]))
		_record.cases.append(_row(str(case[0]), presentation, float(case[2]), float(case[3]), body))
	# Frame time with the aura full (looking at her) and empty (turned away).
	for timing: Array in [["timing_aura_full", 0.0], ["timing_aura_empty", 180.0]]:
		await _hold(body, clear, TALK_M, focus, float(timing[1]), SETTLE_S)
		var total := 0.0
		for i in TIMING_FRAMES:
			_stand_turned(body, clear, TALK_M, focus, float(timing[1]))
			await get_tree().process_frame
			total += get_process_delta_time()
		var row := _row(str(timing[0]), presentation, TALK_M, float(timing[1]), body)
		row["mean_frame_ms"] = snappedf(total * 1000.0 / TIMING_FRAMES, 0.01)
		_record.cases.append(row)
	_record["look"] = presentation.look() if presentation != null else "missing"
	if staged:
		body.call("set_active", false)
	return {"name": str(station.name), "valid": true}


func _hold(body: Node3D, away: Vector3, distance: float, focus: Vector3, yaw_deg: float, seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		_stand_turned(body, away, distance, focus, yaw_deg)
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _stand_turned(body: Node3D, away: Vector3, distance: float, focus: Vector3, yaw_deg: float) -> void:
	_stand(body, away, distance, focus)
	player.rotation.y += deg_to_rad(yaw_deg)


func _row(label: String, presentation: Presentation, distance: float, yaw_deg: float, body: Node3D) -> Dictionary:
	var presence: Node = presentation.presence if presentation != null else null
	var aura: Dictionary = presence.aura() if presence != null else {}
	var head := body.global_position + Vector3.UP * 1.35
	var on_screen := not player.camera.is_position_behind(head)
	if on_screen:
		var uv := player.camera.unproject_position(head) / get_viewport().get_visible_rect().size
		on_screen = uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0
	var row := {"case": label, "distance_m": snappedf(distance, 0.01), "yaw_deg": yaw_deg,
		"her_head_on_screen": on_screen,
		"presence": snappedf(float(presence.presence), 0.001) if presence != null else -1.0,
		"target": snappedf(float(presence.target_presence), 0.001) if presence != null else -1.0,
		"aura_strength": snappedf(float(aura.get("strength", 0.0)), 0.001),
		"aura_radius": snappedf(float(aura.get("radius", 0.0)), 0.001),
		"aura_feather": snappedf(float(aura.get("feather", 0.0)), 0.001),
		"aura_center": [snappedf(aura.get("center", Vector2.ZERO).x, 0.001), snappedf(aura.get("center", Vector2.ZERO).y, 0.001)]}
	print("[AURA AUDIT] ", JSON.stringify(row))
	return row


func _write(startup: Dictionary, rows: Array) -> void:
	var directory := OS.get_environment("SHOT_DIR")
	DirAccess.make_dir_recursive_absolute(directory)
	_record.merge({"schema": "orison.v2-adela-aura-audit.v1", "evidence_class": "INERT", "failures": failures})
	var file := FileAccess.open(directory.path_join("adela_aura_audit.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_record, "\t"))
	file.close()
