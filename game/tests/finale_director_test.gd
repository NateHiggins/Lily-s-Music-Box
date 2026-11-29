extends Node3D
## The last night's finale (rulings finale_performance_20261128 and finale_staging_20261128) in the actual V2
## runtime: at the 23:59 close of 9 November the loop marks the finale due and keeps the epilogue back; the
## director holds the clock, draws the neon look, carries the player into the Harukiya facing the stage, lights
## it with the music video's six spots and air, and starts the Harukiya cast's own show; when the show ends (or
## cannot stage) everything is given back and the epilogue prints. Proves both endings stage it, the clock
## stands still while it plays, the look and camera are restored, a save made during it plays it again, and a
## show that cannot stage never strands the epilogue. Player placement is the director's own carry. The show's
## performance itself is the Harukiya show suites' concern; this checks it starts and ends.
const Runtime := preload("res://scenes/building/orison_v2_runtime.tscn")
const State := preload("res://scripts/game/prologue_state.gd")
const REQUIRED := ["loop_marks_due", "staging", "clock_holds", "show_or_fallback", "restored", "left_ending", "saved_due"]

var world: OrisonV2RuntimeRoot
var director: Node
var loop: Node
var checks: Array[Dictionary] = []
var failures: Array[String] = []
var contracts: Dictionary = {}
var details: Dictionary = {}
var output := ""
var started := 0
var lease := false
var prior_frozen := false
var prior_mode := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks.append({"ok": ok, "label": label})
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures.append(label)
	return ok


func _contract(id: String, before: int) -> void:
	contracts[id] = {"executed": true, "status": "PASS" if failures.size() == before else "FAIL"}


func _run() -> void:
	started = Time.get_ticks_msec()
	output = OS.get_environment("SHOT_DIR")
	for id: String in REQUIRED:
		contracts[id] = {"executed": false, "status": "NOT_RUN"}
	if output.is_empty() or DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("SHOT_DIR is required")
		get_tree().quit(2)
		return
	lease = RealityState.begin_preview_campaign(self)
	if not _check(lease, "exclusive nonpersistent campaign preview"):
		await _finish()
		return
	prior_frozen = CampaignTime._frozen_for_tests
	prior_mode = GameBoot.launch_mode
	CampaignTime.set_frozen_for_tests(true)
	GameBoot.launch_mode = GameBoot.LaunchMode.CINEMATIC
	var clock := CampaignClock.new()
	clock.configure_date(1928, 11, 10, 1380)
	var opening := State.request_skip(State.initial())
	for index in State.PHASES.size() - 1:
		var phase: String = State.PHASES[index]
		if phase == "companion_crossing":
			opening = State.applied(opening, "companion_materialized")
		if phase == "temporal_command":
			opening = State.with_target(opening, {"utc_unix_seconds": 1856345696, "local_bias_minutes": -300, "local_zone": "Test"})
		if phase == "temporal_synchronization":
			break
		opening = State.advance(opening, State.PHASES[index + 1])
	RealityState.data.prologue = opening
	_check(clock.apply_prologue_destination() and clock.loop_calendar_active(), "the loop calendar from the normal prologue destination")
	RealityState.data.prologue = State.advance(State.advance(RealityState.data.prologue, "title_reveal"), "prologue_complete")
	RealityState.data.intro_complete = true
	RealityState.data.first_shift = {"phase": FirstShiftDirector.PHASE_COMPLETE, "report_id": ChirpHunt.JOB_ID, "filing": "fault_corrected"}
	RealityState.data.core_loop = {"safe_return_anchor": "F04_B_BED", "boundary": "wake_complete", "active_job_id": "",
			"conversation_requested": false, "conversation_complete": false, "dream_pending": false}
	_check(clock.rebase_calendar(CampaignClock.calendar_minute_of(1929, 11, 9, 23 * 60 + 50)), "9 November at 23:50 on the loop calendar")
	world = Runtime.instantiate()
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _check(not world.startup_failed and world.player != null and world.get("finale") != null, "complete actual runtime composition with its finale"):
		await _finish()
		return
	director = world.finale
	loop = world.temporal_loop
	# Every text the loop hands the paper is noted before the paper takes it (it may print and drain it).
	var receive: Callable = loop._receive_slip
	loop._receive_slip = func(book: Dictionary, text: String) -> bool:
		_sent.append(text)
		return receive.call(book, text)
	await _settle(30.0, func() -> bool: return float(world.startup_ms) > 0.0)

	# The case closed, the roof told and asked, her line finished: the close brings the finale.
	var before := failures.size()
	var deductions: Array = loop.ledger().deductions
	var closing := str(loop.table.arc.correction.after)
	if closing not in deductions:
		deductions.append(closing)
	_night("finished")
	_check(loop.last_night_open() and not loop.finale_due(), "before the close the night is open and no finale is due")
	var home: Vector3 = world.player.global_position
	_check(_close() and loop.ending() == "finished" and loop.finale_due(), "at 23:59 the ending is recorded and the finale is due")
	_check(not _epilogue_sent("finished"), "the epilogue waits for the finale")
	_contract("loop_marks_due", before)

	before = failures.size()
	await _settle(2.0, func() -> bool: return director.playing())
	_check(director.playing(), "the director opens the finale")
	_check(GameBoot.world_look() == "neon", "the neon look is drawn (%s)" % GameBoot.world_look())
	var pace: CampaignPace = get_tree().get_first_node_in_group("campaign_time_owner").pace
	await _settle(4.0, func() -> bool: return int(director.phase) != 1)  # past OPENING's fade and carry
	var bar: Node3D = world.bar_region
	var aisle: Node3D = bar.destination.get_node("Navigation/main_aisle_c")
	# Checked as soon as the carry is made: in the fallback the stage stands through the closing fade.
	var hooked: bool = world.harukiya_counter.cast.stage_show.has_method("begin_finale")
	details["skipped"] = director.skipped
	details["player_at"] = str(world.player.global_position)
	_check(world.player.global_position.distance_to(aisle.global_position) < .5,
			"the player stands in the Harukiya's main aisle (%.2f m from it)" % world.player.global_position.distance_to(aisle.global_position))
	_check(world.player.global_position.distance_to(home) > 3.0, "carried from the roof")
	var lights: Node3D = director.lights
	_check(is_instance_valid(lights) and lights.get_parent() == bar and lights.get_child_count() == 6
			and lights.get_children().all(func(l: Node) -> bool: return l is SpotLight3D and (l as SpotLight3D).shadow_enabled),
			"the video's six shadowed stage spots hang in the bar")
	var env: Environment = world.player.camera.environment
	_check(env != null and env.volumetric_fog_enabled and env.tonemap_mode == Environment.TONE_MAPPER_FILMIC and env.glow_enabled,
			"the player's camera carries the video's interior air")
	await _capture("finale_carry")
	_contract("staging", before)

	before = failures.size()
	_check(pace.stopped() and pace.seconds_for(1.0, world.campaign_clock.elapsed_minutes()) == 0.0, "the pace stands still")
	_check(loop.pace_plan().is_empty() and not pace.reason.begins_with("loop:"), "the loop plans no clock run while the finale holds (%s)" % pace.reason)
	if hooked:
		var minute: float = world.campaign_clock.calendar_minutes()
		CampaignTime.set_frozen_for_tests(false)
		await _hold(3.0)
		CampaignTime.set_frozen_for_tests(true)
		_check(is_equal_approx(world.campaign_clock.calendar_minutes(), minute) and int(world.campaign_clock.minute_of_day()) == 23 * 60 + 59,
				"three real seconds with the clock driver running leave it at 23:59")
	_contract("clock_holds", before)

	before = failures.size()
	var show: Node = world.harukiya_counter.cast.stage_show
	if show != null and show.has_method("begin_finale"):
		_check(director.skipped.is_empty() and show.busy(), "the Harukiya cast plays its own show (skipped: %s)" % director.skipped)
		var cast: Node = world.harukiya_counter.cast
		_check(bool(cast.get("finale")) and cast._adela_is_here(), "Adela is at the Harukiya for the finale")
		# The player's own view once the veil lifts, as the trio walks on, and in the song.
		await _hold(1.5)
		await _capture("finale_lit")
		for at: float in [25.0, 70.0]:
			await _hold(at - (1.5 if at == 25.0 else 25.0))
			if director.playing():
				await _capture("finale_song_%02d" % int(at))
		await _settle(280.0, func() -> bool: return not director.playing())
		_check(not director.playing() and director.skipped.is_empty(), "the show ends the finale itself (%s)" % director.skipped)
	else:
		# Without the cast's finale entry the finale must not strand the night.
		await _settle(6.0, func() -> bool: return not director.playing())
		_check(not director.playing() and director.skipped.contains("finale entry"),
				"with no finale entry on the show the finale ends at once (%s)" % director.skipped)
	_contract("show_or_fallback", before)

	before = failures.size()
	_check(not loop.finale_due() and str(loop._arc_state().get("finale", "")) == "played", "the finale is recorded as played")
	_check(_epilogue_sent("finished"), "the finished line's morning prints after it")
	_check(not pace.stopped() and GameBoot.look_override.is_empty() and GameBoot.world_look() != "neon", "the clock and look are given back")
	var air: Environment = world.player.camera.environment
	_check(not is_instance_valid(director.lights) and (air == null or not air.volumetric_fog_enabled),
			"the stage spots and the air are taken down")
	_check(not world.harukiya_counter.cast.get("finale"), "the cast's finale mark is cleared")
	_contract("restored", before)

	# The other ending stages it too.
	before = failures.size()
	_reset_night()
	_night("")
	_check(_close() and loop.ending() == "left" and loop.finale_due(), "left unfinished, the close brings the finale too")
	await _settle(2.0, func() -> bool: return director.playing())
	_check(director.playing(), "the director opens it")
	await _settle(290.0, func() -> bool: return not director.playing())
	_check(not director.playing() and _epilogue_sent("left"), "and the empty box follows it")
	_contract("left_ending", before)

	# A save made while the finale was due plays it again on Continue.
	before = failures.size()
	_reset_night()
	_night("finished")
	director.set_physics_process(false)
	_check(_close() and loop.finale_due(), "the finale is due")
	var saved: Dictionary = RealityState.data.duplicate(true)
	RealityState.data = saved.duplicate(true)
	_check(loop.finale_due() and not _epilogue_sent("finished"), "a loaded save keeps the finale due and its epilogue back")
	director.set_physics_process(true)
	await _settle(2.0, func() -> bool: return director.playing())
	_check(director.playing(), "the finale plays from the loaded save")
	await _settle(290.0, func() -> bool: return not director.playing())
	_check(_epilogue_sent("finished"), "then its epilogue prints")
	_contract("saved_due", before)
	await _finish()


func _night(choice: String) -> void:
	var arc: Dictionary = loop._arc_state()
	loop.here = "roof"
	arc["told"] = true
	arc["asked"] = true
	if not choice.is_empty():
		arc["choice"] = choice


func _reset_night() -> void:
	var arc: Dictionary = loop._arc_state()
	for key: String in ["ending", "choice", "told", "asked", "finale", "last_night_paper"]:
		arc.erase(key)
	_sent.clear()
	world.campaign_clock.rebase_calendar(CampaignClock.calendar_minute_of(1929, 11, 9, 23 * 60 + 50))


func _close() -> bool:
	return world.campaign_clock.rebase_calendar(CampaignClock.calendar_minute_of(1929, 11, 9, 23 * 60 + 59)) and loop._attend_last_night()


var _sent: Array[String] = []


## Whether that ending's epilogue has gone to the paper (pending custody or the companion's queue).
func _epilogue_sent(ending: String) -> bool:
	var text := str(loop.table.arc.last_night.epilogues[ending])
	var pending: Array = loop._arc_state().get("last_night_paper", [])
	return text in _sent or text in pending


func _settle(limit: float, ready := Callable()) -> void:
	var waited := 0.0
	while waited < limit:
		if ready.is_valid() and ready.call():
			return
		await get_tree().physics_frame
		waited += 1.0 / Engine.physics_ticks_per_second


func _hold(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	var path := output.path_join(name + ".png")
	if picture != null and not picture.is_empty() and picture.save_png(path) == OK:
		details[name] = path


func _finish() -> void:
	if is_instance_valid(world):
		world.shutdown_for_tests()
		world.free()
	if lease:
		_check(RealityState.end_preview_campaign(self), "preview returned")
	CampaignTime.set_frozen_for_tests(prior_frozen)
	GameBoot.launch_mode = prior_mode
	GameBoot.look_override = ""
	var missing := REQUIRED.filter(func(id: String) -> bool: return not contracts[id].executed)
	var receipt := {"schema_version": 2, "kind": "runtime_contract", "suite": "FinaleDirectorTest",
			"checks": checks.size(), "failures": failures, "contracts": contracts, "details": details,
			"elapsed_ms": Time.get_ticks_msec() - started,
			"scope": "Actual V2 runtime on 9 November 1929 at the 23:59 close: finale due in both endings, clock stop, neon look, carry to the Harukiya aisle, the music video's six spots and air, the cast's show or its bounded fallback, restoration, epilogue after, and a loaded save replaying it. No artistic acceptance."}
	var file := FileAccess.open(output.path_join("runtime_contract.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(receipt, "\t"))
	print("FINALE RESULT: %s (%d checks, %d failures, missing %s)" % ["PASS" if failures.is_empty() and missing.is_empty() else "FAIL", checks.size(), failures.size(), missing])
	get_tree().quit(0 if failures.is_empty() and missing.is_empty() else 1)
