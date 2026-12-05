extends Node
## Lily, prologue_mirror_haunt_20261204: "shield the prologue and flag the mirror
## reveal for re imagining". This witnesses the shield only.
##
## The building's own intrusion signal, sanity.intruded("noel_domestic_museum", 4),
## is routed by the domestic witnesses to 4B's wrong-mirror relay (tier 4 ignores
## being watched). During the prologue's mirror reveal the cabinet door must not
## move and the drawn rig must stay synchronized through the borrowed mirror.
## After the prologue has handed over the year, the same signal possesses the
## mirror as before and the door comes back when the lease ends.
##
## Nothing here closes the door, disables the director or replaces the relay.
const State := preload("res://scripts/game/prologue_state.gd")
const CABINET := "F04_4B_MIRROR_01"
const CASE := "noel_domestic_museum"
const TIER := 4
# The tell's lease is 8 + 2 * tier seconds (orison_v2_possessed_tell.gd).
const LEASE := 8.0 + 2.0 * TIER
const TARGET := {"utc_unix_seconds": 1876183200, "local_bias_minutes": -300, "local_zone": "Fixed EST fixture"}
const DEADLINE_MS := 295000

var checks := {}
var report := {}
var out := ""
var shell: CampaignShell
var _routed: Array = []
var _hand_node: Node


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("PrologueMirrorShieldTest needs a windowed SHOT_DIR")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	GameBoot.settings.weather_network_enabled = false
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	CampaignTime.set_frozen_for_tests(true)
	RealityState.save_path = out.path_join("shield_save.json")
	RealityState.persistence_enabled = true

	# 1. The prologue's mirror reveal: the house relay is refused.
	RealityState.reset_campaign_for_tests()
	RealityState.data.prologue = _state_at("protagonist_reveal")
	checks.reveal_seeded = State.valid(RealityState.data.prologue) and RealityState.save_game()
	if checks.reveal_seeded and await _boot_shell("reveal"):
		await _during_reveal()
	await _drop_shell()

	# 2. After the handover: the same signal possesses the mirror and it returns.
	RealityState.reset_campaign_for_tests()
	checks.complete_seeded = _seed_completed()
	if checks.complete_seeded and await _boot_shell("handover"):
		await _after_handover()
	await _drop_shell()
	_finish()


func _during_reveal() -> void:
	var world := shell.active_world as OrisonV2RuntimeRoot
	var cabinet := world.adapter.resolve(CABINET) as MedicineCabinetProp
	var hand := _hand(world)
	checks.reveal_owners = cabinet != null and hand != null and world.prologue_director.mirror == cabinet
	if not checks.reveal_owners:
		return
	await _stand_at_mirror(world, cabinet)
	report.reveal_phase_before = str(world.prologue_director.state.phase)
	checks.reveal_synchronized_before = await _wait(func() -> bool: return _synchronized(world, cabinet), 10000)
	checks.reveal_shield_reads_prologue = hand.prologue_holds_mirror()
	var shut := cabinet.is_door_open()
	var swing := float(cabinet._swing)
	await _shot("1_reveal_before")
	_routed.clear()
	world.sanity.intruded.emit(CASE, TIER)
	report.reveal_routed = _routed.duplicate()
	checks.reveal_routed_to_mirror = _routed.has("wrong_mirror")
	var moved := false
	var unsynced := 0
	var frames := 0
	var phases := {}
	var until := Time.get_ticks_msec() + int((LEASE + 2.0) * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		frames += 1
		phases[str(world.prologue_director.state.phase)] = true
		moved = moved or cabinet.is_door_open() != shut or not is_equal_approx(float(cabinet._swing), swing) or hand.possessed
		if not _synchronized(world, cabinet):
			unsynced += 1
		if frames == 30:
			await _shot("2_reveal_after_intrusion")
	report.reveal_frames = frames
	report.reveal_unsynchronized_frames = unsynced
	report.reveal_phases = phases.keys()
	checks.reveal_door_never_moved = not moved
	checks.reveal_reflection_stayed_synchronized = unsynced == 0
	checks.reveal_still_prologue = not phases.has("prologue_complete")
	await _shot("3_reveal_after_lease")


func _after_handover() -> void:
	var world := shell.active_world as OrisonV2RuntimeRoot
	var cabinet := world.adapter.resolve(CABINET) as MedicineCabinetProp
	var hand := _hand(world)
	checks.handover_owners = cabinet != null and hand != null
	if not checks.handover_owners:
		return
	report.handover_phase = str(world.prologue_director.state.phase) if is_instance_valid(world.prologue_director) else ""
	checks.handover_complete = report.handover_phase == "prologue_complete"
	checks.handover_shield_released = not hand.prologue_holds_mirror()
	await _stand_at_mirror(world, cabinet)
	var left_open := cabinet.is_door_open()
	report.handover_left_open = left_open
	await _shot("4_handover_before")
	_routed.clear()
	world.sanity.intruded.emit(CASE, TIER)
	checks.handover_routed_to_mirror = _routed.has("wrong_mirror")
	report.handover_routed = _routed.duplicate()
	for tick in 3:
		await get_tree().process_frame
	checks.handover_possessed = hand.possessed and cabinet.is_door_open() != left_open
	await _shot("5_handover_possessed")
	var started := Time.get_ticks_msec()
	# What the lease runs on: the tell's own tween in game time. Sample it beside the
	# wall clock so a slow lease says whether game time, the tween or the tree stalled.
	var witnesses: Node = world.domestic_witnesses
	var tell: Node = witnesses.find_child("PossessedTell_player_wrong_mirror", true, false) if witnesses != null else null
	var lease := {"game_s": 0.0, "paused_frames": 0, "frames": 0, "max_delta": 0.0, "min_time_scale": Engine.time_scale,
		"told": 0, "tell_found": tell != null}
	var on_told := func(_id: String, _case: String, _tier: int): lease.told += 1
	if tell != null:
		tell.told.connect(on_told)
	# The lease is game time, and project.godot caps a frame's game time at
	# max_physics_steps_per_frame physics steps; frames slower than that stretch it in
	# wall time (two of five lane runs waited past a 20 s wall deadline). Wait in game
	# time, with a wall cap only so a stalled tree cannot hang the suite.
	var restored := false
	var wall_cap := started + int((LEASE + 4.0) * 4000.0)
	while lease.game_s < LEASE + 4.0 and Time.get_ticks_msec() < wall_cap:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		lease.frames += 1
		lease.game_s += delta
		lease.max_delta = maxf(lease.max_delta, delta)
		lease.min_time_scale = minf(lease.min_time_scale, Engine.time_scale)
		if get_tree().paused:
			lease.paused_frames += 1
		if not hand.possessed:
			restored = true
			break
	if tell != null:
		var tween: Tween = tell.get("_tween")
		lease.tell_busy = bool(tell.get("busy"))
		lease.tween_valid = tween != null and tween.is_valid()
		lease.tween_running = lease.tween_valid and tween.is_running()
		lease.tween_elapsed_s = tween.get_total_elapsed_time() if lease.tween_valid else -1.0
		lease.tell_in_tree = tell.is_inside_tree()
		lease.tell_can_process = tell.can_process()
		tell.told.disconnect(on_told)
	lease.possessed_at_end = hand.possessed
	lease.door_open_at_end = cabinet.is_door_open()
	lease.left_open = left_open
	report.handover_lease = lease
	report.handover_lease_s = (Time.get_ticks_msec() - started) / 1000.0
	checks.handover_restored_after_lease = restored and cabinet.is_door_open() == left_open \
			and float(lease.game_s) >= LEASE - 0.5
	await _shot("6_handover_restored")


## The route's own test of the reveal (prologue_tutorial_route.gd): the drawn rig
## is visible and reflected through this cabinet's borrowed mirror.
func _synchronized(world: OrisonV2RuntimeRoot, cabinet: MedicineCabinetProp) -> bool:
	return world.player_avatar.visible and world.player_avatar.reflected \
			and world.mirror_renderer.active_mirror() == cabinet


func _stand_at_mirror(world: OrisonV2RuntimeRoot, cabinet: MedicineCabinetProp) -> void:
	# standing_point() is at eye height; the feet keep her own floor.
	var stand := cabinet.standing_point()
	world.player.global_position = Vector3(stand.x, world.player.global_position.y, stand.z)
	world.player.velocity = Vector3.ZERO
	world.player.face_world_point(cabinet.mirror_center())
	await get_tree().create_timer(1.5).timeout


func _hand(world: OrisonV2RuntimeRoot) -> Node:
	var hand: Node = world.possessed_objects.get("objects", {}).get("player_wrong_mirror")
	var witnesses := world.domestic_witnesses
	_hand_node = hand
	if witnesses != null and not witnesses.intrusion_routed.is_connected(_on_routed):
		witnesses.intrusion_routed.connect(_on_routed)
	return hand


func _on_routed(case_id: String, tier: int, answered: Array) -> void:
	# The witnesses answer with the relay's tell; the tell's target is the hand.
	if case_id == CASE and tier == TIER:
		for relay: Variant in answered:
			if is_instance_valid(relay) and (relay == _hand_node or relay.get("target") == _hand_node \
					or str(relay.get("prop_id")) == "player_wrong_mirror"):
				_routed.append("wrong_mirror")
			elif is_instance_valid(relay):
				_routed.append(str(relay.get("prop_id")))


func _state_at(phase: String) -> Dictionary:
	var built := State.initial()
	for at: String in State.PHASES:
		if at == phase:
			break
		for event: String in State.GATES.get(at, []):
			built = State.observe(built, event)
		if at == "companion_crossing":
			built = State.applied(built, "companion_materialized")
		built = State.advance(built, State.PHASES[State.PHASES.find(at) + 1])
	return built


## The accepted skipped-opening builder (harukiya_continue_witness.gd): sequential
## transitions with the real CampaignClock acknowledging the destination.
func _seed_completed() -> bool:
	RealityState.data.intro_complete = true
	RealityState.data.first_shift = {"phase": FirstShiftDirector.PHASE_COMPLETE, "report_id": ChirpHunt.JOB_ID, "filing": "fault_corrected"}
	RealityState.data.core_loop = {"safe_return_anchor": "F04_B_BED", "boundary": "wake_complete", "active_job_id": "",
		"conversation_requested": false, "conversation_complete": false, "dream_pending": false}
	var clock := CampaignClock.new()
	var opening := State.request_skip(State.initial())
	for index in State.PHASES.size() - 1:
		var phase: String = State.PHASES[index]
		if phase == "companion_crossing":
			opening = State.applied(opening, "companion_materialized")
		if phase == "temporal_command":
			opening = State.with_target(opening, TARGET)
		if phase == "temporal_synchronization":
			RealityState.data.prologue = opening
			if not (clock.bind_state() and clock.apply_prologue_destination()):
				return false
			opening = State.restore(RealityState.data.prologue)
		opening = State.advance(opening, State.PHASES[index + 1])
	RealityState.data.prologue = opening
	return State.valid(opening) and opening.phase == "prologue_complete" and RealityState.save_game()


func _add_shell() -> void:
	shell = (load("res://scenes/campaign/CampaignShell.tscn") as PackedScene).instantiate() as CampaignShell
	get_tree().root.add_child(shell)
	get_tree().current_scene = shell


func _boot_shell(label: String) -> bool:
	_add_shell()
	var ok: bool = await _wait(func() -> bool:
		var world := shell.active_world as OrisonV2RuntimeRoot
		if shell.active_kind != "waking" or world == null:
			return false
		if world.startup_failed:
			return true
		return world.startup_ms > 0.0 and not shell.owns_opening_veil(world) \
				and is_instance_valid(world.prologue_director) and world.sanity != null)
	var world := shell.active_world as OrisonV2RuntimeRoot
	checks[label + "_world_ready"] = ok and world != null and not world.startup_failed
	if world != null and world.startup_failed:
		report[label + "_failure"] = world.startup_failure_reason
	for tick in 3:
		await get_tree().physics_frame
	return checks[label + "_world_ready"]


func _drop_shell() -> void:
	if shell == null:
		return
	RealityState.flush_background_saves()
	var world := shell.active_world as OrisonV2RuntimeRoot
	if world != null:
		world.shutdown_for_tests()
	shell.teardown_active_world()
	shell.queue_free()
	shell = null
	for tick in 4:
		await get_tree().process_frame


func _wait(done: Callable, limit_ms: int = DEADLINE_MS) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if done.call():
			return true
	return false


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func _finish() -> void:
	RealityState.persistence_enabled = false
	var file := FileAccess.open(out.path_join("prologue_mirror_shield.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"evidence_class": "INERT", "checks": checks, "report": report}, "\t", false))
		file.close()
	for label: String in checks:
		print("PROLOGUE MIRROR SHIELD: ", label, " = ", checks[label])
	var passed := file != null and not checks.is_empty() and not checks.values().has(false)
	print("PROLOGUE MIRROR SHIELD RESULT ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)
