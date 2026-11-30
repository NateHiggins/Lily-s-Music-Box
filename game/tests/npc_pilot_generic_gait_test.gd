extends Node
## NPC repair pilot, second resident (order w3473eaaf58a9): Malcolm Reed, on the male cast base and the generic
## resident path. His shared walk is measured on his own body and played each frame at the rate that keeps its
## planted foot on the floor; a resident outside the pilot list keeps the plain 1x walk. Headless. Writes a
## schema-2 runtime_contract receipt to OUTPUT when it is set. The foot slip itself is measured by the windowed
## NpcPilotMinaShot with RESIDENT=malcolm_reed.
const Presentation := preload("res://scripts/characters/orison_v2_resident_presentation.gd")
const RISE_PER_TREAD := 0.16 / 0.285
## The male cast base, from the hips rest and shin in design/NPC_REPAIR_PILOT_SECOND_RESIDENT_2026-11-24.md.
## The male cast base (its skin is the male MPFB base): every man on the resident list.
const LONG_LEGGED := ["cal_dwyer", "cam_ortiz", "jonah_price", "malcolm_reed", "noel_price", "omar_bell", "peter_wren", "sacha_reed",
		"transient_guests"]

var checks: Array = []
var failures: Array = []
var details := {}


func check(ok: bool, label: String) -> void:
	checks.append({"label": label, "ok": ok})
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label)


func _ready() -> void:
	run.call_deferred()


func _resident(id: String) -> Node:
	CastBodies.set_for_test([id])
	var actor := Presentation.new()
	actor.setup(id.capitalize(), id, "", CastBodies.model_for(id))
	actor.externally_driven = true
	add_child(actor)
	for _frame in 8:
		await get_tree().process_frame
	return actor


## Walks `actor` for `seconds` of frame time at `mps`; returns how many frames the rate missed the gait.
## `slope` is the route's (a stair is 0.16 / 0.285); `lowest` is the playback floor the gait should be held to.
func _walk(actor: Node, seconds: float, mps: float, slope: float = 0.0, lowest: float = ClipGait.MIN_SCALE) -> Dictionary:
	var player: AnimationPlayer = actor._animation_player
	var gait: ClipGait = actor.walk_gait
	var walked := 0.0
	var off := 0
	var rates := {}
	var slowest := INF
	var total := 0.0
	var counted := 0
	actor.set_route_motion(true, slope, mps)
	while walked < seconds:
		await get_tree().process_frame
		walked += get_process_delta_time()
		actor.set_route_motion(true, slope, mps)
		rates[snappedf(player.speed_scale, .05)] = true
		if gait != null and str(player.current_animation) == actor.preferred_walk:
			slowest = minf(slowest, player.speed_scale)
			total += player.speed_scale
			counted += 1
			# A shorter stair step plays quicker by the same share (ruling npc_stair_step_length_20261130).
			var share := maxf(float(actor.walking_feet.stride_shown), 0.2) if actor.walking_feet != null else 1.0
			off += 1 if absf(player.speed_scale - gait.scale_for(player.current_animation_position, mps / share, lowest)) > .25 else 0
	return {"off": off, "rates": rates.size(), "clip": str(player.current_animation), "slowest": snappedf(slowest, .001), "mean": snappedf(total / maxf(counted, 1), .001)}


func run() -> void:
	var started := Time.get_ticks_msec()
	RealityState.persistence_enabled = false
	ClipGait.clear_cache()
	var malcolm: Node = await _resident("malcolm_reed")
	check(malcolm.cast_body != null and malcolm.mina_animation == null, "Malcolm is on his rebuilt body and the generic path")
	var skeleton: Skeleton3D = malcolm.cast_body.skeleton if malcolm.cast_body != null else null
	var hips: int = skeleton.find_bone("Hips") if skeleton != null else -1
	if hips >= 0:
		var tilt: float = rad_to_deg(skeleton.get_bone_rest(hips).basis.get_rotation_quaternion().get_angle())
		details["hips_rest_degrees"] = snappedf(tilt, .1)
		check(tilt > 5.0, "his body is the male base, hips turned at rest (%.1f deg)" % tilt)
	var gait: ClipGait = malcolm.walk_gait
	check(gait != null, "his walk is measured on his own body")
	if gait != null:
		details["walk_mean_rate"] = snappedf(gait.mean_rate(), .001)
		details["walk_cycle_metres"] = snappedf(gait.cycle_metres, .001)
		check(gait.mean_rate() > .5 and gait.mean_rate() < 2.5, "his walk travels at 1x like a walk, not a run or a shuffle (%.2f m/s)" % gait.mean_rate())
	var level: Dictionary = await _walk(malcolm, 5.0, 1.05)
	details["level"] = level
	check(level.clip == malcolm.preferred_walk, "he walks in the shared walk (%s)" % level.clip)
	check(int(level.off) <= 4, "the playback rate follows the planted foot on the level (%d frames off)" % int(level.off))
	check(int(level.rates) >= 4, "the rate changes through the step (%d rates)" % int(level.rates))
	var stair: Dictionary = await _walk(malcolm, 3.0, .55)
	details["stair_pace"] = stair
	check(int(stair.off) <= 4, "the rate follows the stair pace too (%d frames off)" % int(stair.off))
	check(float(stair.slowest) >= ClipGait.MIN_SCALE - .001, "on the level the walk never plays below %.2fx (slowest %.3f)" % [ClipGait.MIN_SCALE, float(stair.slowest)])
	# Lily's ruling npc_stair_step_length_20261130 (replacing npc_male_stair_slide_20261125): on a stair his step is
	# pulled in to about one tread and his walk plays quicker by the same share.
	check(bool(malcolm.long_legged), "his long shin marks the long-legged walk")
	var climb: Dictionary = await _walk(malcolm, 3.0, .55, RISE_PER_TREAD)
	details["stair_climb"] = climb
	details["stair_stride"] = snappedf(malcolm.stair_stride(), .001)
	check(float(malcolm.stair_stride()) < .6, "his stair step is about one tread, under %.0f%% of his own (%.2f)" % [60.0, float(malcolm.stair_stride())])
	check(int(climb.off) <= 4, "on a stair his rate follows the shorter step (%d frames off)" % int(climb.off))
	check(float(climb.slowest) >= ClipGait.MIN_SCALE - .001 and float(climb.mean) > float(stair.mean) * 1.4,
			"on a stair his walk plays quicker than at the same pace on the level (mean %.2fx vs %.2fx)" % [float(climb.mean), float(stair.mean)])
	malcolm.set_route_motion(false, 0.0, 0.0)
	for _frame in 4:
		await get_tree().process_frame
	check(is_equal_approx(malcolm._animation_player.speed_scale, 1.0) and str(malcolm._animation_player.current_animation) != malcolm.preferred_walk,
			"stopping returns him to his idle at 1x (%s %.2f)" % [malcolm._animation_player.current_animation, malcolm._animation_player.speed_scale])
	malcolm.queue_free()
	await get_tree().process_frame
	# Only the long-legged base takes the stair floor: every resident is classed by their own shin, and a short-legged
	# resident on the same stair keeps the 0.5x floor.
	var classes := {}
	var roster: Variant = JSON.parse_string(FileAccess.get_file_as_string(CastBodies.LIST_PATH))
	for id: String in (roster.residents as Array):
		var body: Node = await _resident(id)
		if body.walk_gait != null:
			classes[id] = bool(body.long_legged)
			details["shin_" + id] = snappedf(body._shin_length(body.cast_body.skeleton), .001)
		if id == "evelyn_marsh":
			var short_climb: Dictionary = await _walk(body, 3.0, .55, RISE_PER_TREAD)
			details["evelyn_stair_climb"] = short_climb
			check(float(short_climb.slowest) >= ClipGait.MIN_SCALE - .001,
					"a short-legged resident (Evelyn) keeps the 0.5x floor on a stair (slowest %.3f)" % float(short_climb.slowest))
			body.set_route_motion(false, 0.0, 0.0)
		body.queue_free()
		await get_tree().process_frame
	details["long_legged"] = classes
	var long_ids: Array = classes.keys().filter(func(k: String) -> bool: return classes[k])
	long_ids.sort()
	check(long_ids == LONG_LEGGED, "the long-legged walk is the male base: %s" % ", ".join(long_ids))

	# Outside the pilot list the walk is untouched.
	# Every regular resident is in the gate now; Adela's rebuilt body (staff) is the outside witness.
	var peter: Node = await _resident("adela_voss")
	check(peter.cast_body != null, "Adela's rebuilt body is mounted for the witness")
	check(peter.walk_gait == null, "a body outside the gate (Adela) keeps the plain walk")
	var plain: Dictionary = await _walk(peter, 2.0, 1.05)
	check(int(plain.rates) == 1 and is_equal_approx(peter._animation_player.speed_scale, 1.0), "the witness walk plays at 1x as before")
	peter.queue_free()
	await get_tree().process_frame
	_finish(started)


func _finish(started: int) -> void:
	var passed := failures.is_empty()
	var output := OS.get_environment("OUTPUT")
	var written := true
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var result := {"schema_version": 2, "evidence_kind": "runtime_contract", "production_runtime": false, "selector": "v2",
				"suite": "NpcPilotGenericGaitTest", "status": "PASS" if passed else "FAIL",
				"scope": "Malcolm Reed's rebuilt male-base body on the generic resident path in isolation: gait measurement, per-frame distance-matched playback at the level and stair paces, stop settling, and the pilot gate. No rendered surface, no foot IK, no route.",
				"execution": {"completed": true, "exit_code": 0 if passed else 1, "timed_out": false, "elapsed_s": (Time.get_ticks_msec() - started) / 1000.0},
				"source": {"test_path": "game/" + get_script().resource_path.trim_prefix("res://"), "test_sha256": FileAccess.get_sha256(get_script().resource_path),
					"test_scene_path": "game/" + scene_file_path.trim_prefix("res://"), "test_scene_sha256": FileAccess.get_sha256(scene_file_path)},
				"checks": checks, "failures": failures, "details": details}
		var file := FileAccess.open(output.path_join("runtime_contract.json"), FileAccess.WRITE)
		written = file != null
		if written:
			file.store_string(JSON.stringify(result, "\t"))
			file.close()
	print("NPC PILOT GENERIC GAIT ", "PASS" if passed else "FAIL", " ", details)
	get_tree().quit(0 if passed and written else 1)
