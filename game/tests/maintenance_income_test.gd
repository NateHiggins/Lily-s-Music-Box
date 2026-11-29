extends Node3D
## Lily 2026-11-29: "the player should be able to do maintenance tasks to make money."
## In the actual V2 runtime, household care (orison_v2_caretaking.gd) holds wear and
## requests while the opening runs, then starts the first week's spread at once: the
## first paid request opens within hours, about forty fall due on the first day, and
## servicing one through the care owner's own service() pays a real tip into the pocket
## and closes its work order.
const Runtime := preload("res://scenes/building/orison_v2_runtime.tscn")
const State := preload("res://scripts/game/prologue_state.gd")
const REQUIRED := ["held_through_opening", "first_week_from_start", "paid_request_opens", "service_pays"]

var world: OrisonV2RuntimeRoot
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
	clock.configure_date(1928, 11, 29, 327)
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
	world = Runtime.instantiate()
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var care: Node = world.get_node_or_null("Caretaking")
	if not _check(not world.startup_failed and care != null and care.economy != null, "actual runtime with its household care owner"):
		await _finish()
		return
	var started_wait := Time.get_ticks_msec()
	while float(world.startup_ms) <= 0.0 and Time.get_ticks_msec() - started_wait < 120000:
		await get_tree().process_frame
	var economy: Node = care.economy
	var campaign: CampaignClock = economy.clock

	# 1. While the opening runs nothing wears and no request is issued.
	var before := failures.size()
	var phase_before: String = str(RealityState.data.prologue.phase)
	RealityState.data.prologue.phase = "bedroom_exploration"
	economy.book().care = {}
	var orders_before: int = RealityState.data.get("work_orders", {}).size()
	care.tick()
	var held_taps: Array = care.subjects.values().filter(func(prop: Node) -> bool: return prop is TapProp and prop.drain_capacity < 1.0)
	_check(economy.book().care.size() == care.subjects.size() and care.subjects.size() > 200, "every care subject gets a schedule (%d)" % care.subjects.size())
	_check(economy.book().care.values().all(func(row: Dictionary) -> bool: return str(row.request).is_empty()), "no care request during the opening")
	_check(RealityState.data.get("work_orders", {}).size() == orders_before, "no work order during the opening")
	_check(held_taps.is_empty(), "no slow drain during the opening (the tutorial shower stays sound)")
	RealityState.data.prologue.phase = phase_before
	_contract("held_through_opening", before)

	# 2. The first week's spread starts at the schedule, without a day's grace.
	before = failures.size()
	var now: float = campaign.elapsed_minutes()
	var dues: Array = economy.book().care.values().map(func(row: Dictionary) -> float: return float(row.due) - now)
	dues.sort()
	var client_dues: Array = []
	for identity: String in economy.book().care:
		var row: Dictionary = economy.book().care[identity]
		if care.clients.has(row.unit):
			client_dues.append(float(row.due) - now)
	client_dues.sort()
	var first_day: int = client_dues.filter(func(due: float) -> bool: return due < 1440.0).size()
	details["first_client_due_minutes"] = client_dues[0] if not client_dues.is_empty() else -1
	details["client_requests_first_day"] = first_day
	_check(dues[0] >= 0.0 and dues[-1] < 10080.0, "every first due falls within the coming week")
	_check(not client_dues.is_empty() and client_dues[0] < 240.0, "the first paid request is due within four hours (%.0f min)" % (client_dues[0] if not client_dues.is_empty() else -1.0))
	_check(first_day >= 20, "residents' fixtures give a day's work on the first day (%d)" % first_day)
	_contract("first_week_from_start", before)

	# 3. Time passes to the first switch or cistern a resident pays for; its request opens.
	before = failures.size()
	var chosen := ""
	var chosen_due := INF
	for identity: String in economy.book().care:
		var row: Dictionary = economy.book().care[identity]
		if care.clients.has(row.unit) and str(row.kind) in ["switch", "cistern"] and float(row.due) < chosen_due:
			chosen = identity
			chosen_due = float(row.due)
	details["chosen"] = chosen
	if not _check(not chosen.is_empty() and campaign.advance_to(chosen_due + 0.5), "the clock reaches the first switch or cistern due"):
		await _finish()
		return
	care.tick()
	var record: Dictionary = economy.book().care[chosen]
	var request := str(record.request)
	_check(not request.is_empty() and economy.orders.status(request) == "issued", "its resident's request is issued as a work order: " + request)
	_contract("paid_request_opens", before)

	# 4. Servicing it through the care owner pays a real tip and closes the order.
	before = failures.size()
	var subject: Node = care.subjects[chosen]
	var waited := Time.get_ticks_msec()
	while Time.get_ticks_msec() - waited < 10000 and ((subject.get("_refilling") == true) or (subject.has_method("at_detent") and not subject.at_detent())):
		await get_tree().process_frame
	var cash_before := int(economy.book().cash)
	var result: Dictionary = care.service(subject, true)
	details["service"] = result
	_check(int(result.get("tip", 0)) > 0, "service pays a tip: " + str(result))
	_check(int(economy.book().cash) == cash_before + int(result.get("tip", 0)), "the tip is in the pocket (%d -> %d)" % [cash_before, int(economy.book().cash)])
	_check(economy.orders.status(request) == "closed", "the work order is closed")
	_check(care.service(subject, true).get("note", "") == "Already attended to today.", "the same fixture cannot pay twice in a day")
	_contract("service_pays", before)
	await _finish()


func _finish() -> void:
	if is_instance_valid(world):
		world.shutdown_for_tests()
		world.free()
	if lease:
		_check(RealityState.end_preview_campaign(self), "preview returned")
	CampaignTime.set_frozen_for_tests(prior_frozen)
	GameBoot.launch_mode = prior_mode
	var missing := REQUIRED.filter(func(id: String) -> bool: return not contracts[id].executed)
	var receipt := {"schema_version": 2, "kind": "runtime_contract", "suite": "MaintenanceIncomeTest",
			"checks": checks.size(), "failures": failures, "contracts": contracts, "details": details,
			"elapsed_ms": Time.get_ticks_msec() - started,
			"scope": "Actual V2 runtime, fresh household care schedule on 29 November 1928: held during the opening, the first week's spread from the start, a resident's paid request opening as time passes, and its service paying a tip once. Scripted clock; no human pacing."}
	var file := FileAccess.open(output.path_join("runtime_contract.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(receipt, "\t"))
	print("MAINTENANCE INCOME RESULT: %s (%d checks, %d failures, missing %s)" % ["PASS" if failures.is_empty() and missing.is_empty() else "FAIL", checks.size(), failures.size(), missing])
	get_tree().quit(0 if failures.is_empty() and missing.is_empty() else 1)
