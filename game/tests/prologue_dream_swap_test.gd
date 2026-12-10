extends Node
## Lily's ruling p4b_pill_in_prologue_20261204: a pill can take her into a dream
## before the prologue is finished. Before any arming change, this probe asks the
## one question the ruling depends on: does the prologue survive the campaign
## shell's real world swap (waking Orison freed, DreamMazeRoot built, waking
## Orison rebuilt), and a save and reload taken while she dreams?
##
## The dream here is armed as a non-consuming preview (DreamDirector's own
## debug_preview distinction: no night counted, no case boundary forged, the
## return lands at the 4B bedside). It changes no production rule.
const State := preload("res://scripts/game/prologue_state.gd")
const DEADLINE_MS := 295000

var checks := {}
var report := {}
var out := ""
var shell: CampaignShell


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("PrologueDreamSwapTest needs a windowed SHOT_DIR")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var phase := OS.get_environment("PROLOGUE_DREAM_PHASE")
	if phase.is_empty():
		phase = "cabinet_inspection"
	report.phase = phase
	GameBoot.settings.weather_network_enabled = false
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	CampaignTime.set_frozen_for_tests(true)
	RealityState.save_path = out.path_join("swap_save.json")
	RealityState.persistence_enabled = true
	RealityState.reset_campaign_for_tests()
	RealityState.data.prologue = _state_at(phase)
	checks.seeded = str(RealityState.data.prologue.get("phase", "")) == phase \
			and State.valid(RealityState.data.prologue) and RealityState.save_game()
	if not checks.seeded:
		_finish()
		return

	# 1. The waking world resumes the saved prologue phase.
	if not await _boot_shell("boot"):
		_finish()
		return
	var before := _prologue_facts()
	report.before = before
	checks.boot_resumed = before.director_phase == phase and before.saved_phase == phase
	checks.boot_door_held = before.door_held
	var dreams_had := int(RealityState.data.get("dreams_had", 0))
	var boundary := shell.core_loop.boundary()
	await _shot("1_waking_before")

	# 2. The pill's arming (p4b_pill_dream_content_20261204): the next print, Mina's,
	# as a preview that does not count. Then the director's own entry transaction.
	var loop_before: Dictionary = shell.core_loop.loop_state().duplicate(true)
	report.pill_request = shell.core_loop.pill_dream_request()
	checks.pill_previews_mina = str(report.pill_request.get("profile_id", "")) == "mina_release_print"
	var routines: Node = shell.active_world.find_child("BathRoutines4B", true, false)
	checks.pill_owner_bound = routines != null
	if routines != null:
		routines._take_pill()
	checks.armed = routines != null and bool(routines.counts.pill_dream_armed) \
			and shell.dream_director.phase() == "armed"
	checks.armed_as_preview = bool(shell.dream_director.dream_state().get("debug_preview", false))
	# The production sleep warning (drowsy) carries her in, where nothing blocks it.
	# A story beat may play on by itself while she is awake (the companion's
	# contact holds the sleep warning off). The dream answers for the prologue
	# as it stood when she fell asleep, so that is the baseline from here on.
	var at_sleep := {"saved": RealityState.data.prologue.duplicate(true)}
	var natural: bool = checks.armed and await _wait(func() -> bool:
		if shell.dream_director.phase() in ["entered", "active"]:
			return true
		at_sleep.saved = RealityState.data.prologue.duplicate(true)
		return false, 60000)
	report.natural_entry = natural
	report.sleep_blocked = str(shell.sleep_pressure.get("_blocked_reason"))
	if not natural and checks.armed:
		at_sleep.saved = RealityState.data.prologue.duplicate(true)
	checks.entered = natural or (checks.armed and shell.dream_director.enter_armed_dream())
	if not checks.entered:
		_finish()
		return
	report.awake_progress = {"from": phase, "to": str(at_sleep.saved.get("phase", ""))}
	checks.awake_progress_forward_only = State.PHASES.find(str(at_sleep.saved.get("phase", ""))) \
			>= State.PHASES.find(phase)
	phase = str(at_sleep.saved.get("phase", ""))
	before.saved = at_sleep.saved
	checks.dream_active = await _wait(func() -> bool:
		return shell.active_kind == "dream" and shell.dream_director.phase() == "active")
	checks.prologue_untouched_in_dream = _same(RealityState.data.prologue, before.saved)
	checks.one_world_in_dream = shell.world_child_count() == 1
	checks.drowsy_cleared_in_dream = not preload("res://scripts/props/bath_routines_4b.gd").drowsy()
	checks.pill_spent = int(RealityState.data.get("bath_routines", {}).get("pills", -1)) == 3
	await _shot("2_dream")

	# 3. Save while dreaming, then a fresh shell from that save resumes the dream.
	checks.dream_saved = RealityState.save_game()
	report.dream_save_result = RealityState.last_save_result()
	await _drop_shell()
	RealityState.load_game()
	checks.dream_save_loaded = RealityState.load_status().status == "loaded" \
			and str((RealityState.data.dream as Dictionary).phase) == "active" \
			and _same(RealityState.data.prologue, before.saved)
	_add_shell()
	checks.dream_resumed_after_load = await _wait(func() -> bool:
		return shell.active_kind == "dream" and shell.dream_director.phase() == "active")
	await _shot("3_dream_reloaded")

	# 4. Wake: the shell rebuilds Orison and the prologue resumes where it was.
	checks.dream_ended = shell.dream_director.end_dream("fall")
	if not await _await_waking("wake"):
		_finish()
		return
	var after := _prologue_facts()
	report.after_wake = after
	checks.wake_same_phase = after.director_phase == phase and _same(after.saved, before.saved)
	checks.wake_door_held = after.door_held
	checks.wake_dream_awake = shell.dream_director.phase() == "awake"
	checks.wake_no_night_consumed = int(RealityState.data.get("dreams_had", 0)) == dreams_had
	checks.wake_boundary_unchanged = shell.core_loop.boundary() == boundary
	checks.wake_loop_unchanged = shell.core_loop.loop_state() == loop_before
	checks.wake_in_4b = after.in_4b
	checks.wake_no_errors = after.errors.is_empty()
	await _shot("4_woken")

	# 5. Save after waking; a fresh shell resumes the same prologue phase.
	checks.after_saved = RealityState.save_game()
	await _drop_shell()
	RealityState.load_game()
	if not await _boot_shell("after_reload"):
		_finish()
		return
	var reloaded := _prologue_facts()
	report.after_reload = reloaded
	checks.reload_same_phase = reloaded.director_phase == phase and _same(reloaded.saved, before.saved)
	checks.reload_door_held = reloaded.door_held
	checks.reload_dream_awake = shell.dream_director.phase() == "awake"
	await _shot("5_reloaded")
	# A second pill before Mina's real dream previews her print again.
	checks.second_pill_same_print = str(shell.core_loop.pill_dream_request().get("profile_id", "")) == "mina_release_print"
	await _drop_shell()
	_finish()


func _state_at(phase: String) -> Dictionary:
	var built := State.initial()
	for at: String in State.PHASES:
		if at == phase:
			break
		for event: String in State.GATES.get(at, []):
			built = State.observe(built, event)
		# The director records the companion's arrival before first contact.
		if at == "companion_crossing":
			built = State.applied(built, "companion_materialized")
		built = State.advance(built, State.PHASES[State.PHASES.find(at) + 1])
	return built


func _add_shell() -> void:
	shell = (load("res://scenes/campaign/CampaignShell.tscn") as PackedScene).instantiate() as CampaignShell
	get_tree().root.add_child(shell)
	get_tree().current_scene = shell


func _boot_shell(label: String) -> bool:
	_add_shell()
	return await _await_waking(label)


func _await_waking(label: String) -> bool:
	var ok: bool = await _wait(func() -> bool:
		var world := shell.active_world as OrisonV2RuntimeRoot
		if shell.active_kind != "waking" or world == null:
			return false
		if world.startup_failed:
			return true
		return world.startup_ms > 0.0 and not shell.owns_opening_veil(world) \
				and is_instance_valid(world.prologue_director) and world.prologue_director._running)
	var world := shell.active_world as OrisonV2RuntimeRoot
	checks[label + "_waking_ready"] = ok and world != null and not world.startup_failed \
			and shell.world_child_count() == 1
	if world != null and world.startup_failed:
		report[label + "_failure"] = world.startup_failure_reason
	for tick in 3:
		await get_tree().physics_frame
	return checks[label + "_waking_ready"]


func _drop_shell() -> void:
	RealityState.flush_background_saves()
	var world := shell.active_world as OrisonV2RuntimeRoot
	if world != null:
		world.shutdown_for_tests()
	shell.teardown_active_world()
	shell.queue_free()
	for tick in 4:
		await get_tree().process_frame


func _prologue_facts() -> Dictionary:
	var world := shell.active_world as OrisonV2RuntimeRoot
	var director: Node = world.prologue_director if world != null else null
	var facts := {"director_phase": "", "saved": RealityState.data.get("prologue", {}).duplicate(true),
		"saved_phase": str(RealityState.data.get("prologue", {}).get("phase", "")),
		"door_held": false, "in_4b": false, "errors": ["no director"]}
	if not is_instance_valid(director):
		return facts
	facts.director_phase = str(director.state.get("phase", ""))
	facts.errors = director.errors.duplicate()
	var opening := world.adapter.resolve("F04_DOOR_03") as Node3D
	var door: DoorProp = opening.get_node_or_null("F04_DOOR_03_Leaf") as DoorProp if opening != null else null
	facts.door_held = door != null and door._story_holds.has(director.get_instance_id())
	# 4B's bedside and bath lie inside the unit's survey box (frame-local metres).
	var local: Vector3 = world.adapter.root.to_local(world.player.global_position)
	facts.player_local = [snappedf(local.x, 0.01), snappedf(local.y, 0.01), snappedf(local.z, 0.01)]
	facts.in_4b = local.y > 9.0 and local.y < 13.0 and local.x < -6.0 and local.x > -12.5
	return facts


## Saved facts compared as the save file holds them (JSON numbers are floats).
func _same(a: Variant, b: Variant) -> bool:
	return JSON.stringify(JSON.parse_string(JSON.stringify(a)), "", true) \
			== JSON.stringify(JSON.parse_string(JSON.stringify(b)), "", true)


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
	var file := FileAccess.open(out.path_join("prologue_dream_swap.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"evidence_class": "INERT", "checks": checks,
			"report": report}, "\t", false))
		file.close()
	for label: String in checks:
		print("PROLOGUE DREAM SWAP: ", label, " = ", checks[label])
	var passed := file != null and not checks.is_empty() and not checks.values().has(false)
	print("PROLOGUE DREAM SWAP RESULT ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)
