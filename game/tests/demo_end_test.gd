extends Node
## The prologue demo's end, as Lily ruled it on 2026-11-30:
##   demo_end_point_20261130  after S01 and the first lead's slip, ending at the first fare;
##   demo_end_card_20261130   the title and "End of the prologue", nothing else;
##   demo_after_end_20261130  back to the title with a fresh BEGIN THE NIGHT, and CONTINUE
##                            never resumes past the end.
## Real loop, clock, economy, validated disk save, end card and title. No world.
const DemoBuild := preload("res://scripts/game/demo_build.gd")
const EndCard := preload("res://scripts/ui/demo_end_card.gd")
const State := preload("res://scripts/game/prologue_state.gd")
const Loop := preload("res://scripts/game/temporal_loop.gd")
const Economy := preload("res://scripts/game/caretaker_economy.gd")
const TEST_PATH := "game/tests/demo_end_test.gd"

var failures: Array[String] = []
var checks := 0
var launched: Array[String] = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", label])


func _ready() -> void:
	OS.set_environment("TITLE_SCREEN_SILENT", "1")
	_run.call_deferred()


func _labels(node: Node, into: Array[String]) -> Array[String]:
	if node is Label and (node as Label).is_visible_in_tree():
		into.append((node as Label).text)
	for child in node.get_children():
		_labels(child, into)
	return into


func _buttons(node: Node) -> int:
	var count := 1 if node is BaseButton else 0
	for child in node.get_children():
		count += _buttons(child)
	return count


func _fake_scene_change(path: String) -> Error:
	launched.append(path)
	return OK


func _accept_slip(_ledger: Dictionary, text: String, copies: Array[String]) -> bool:
	copies.append(text)
	return true


func _source_binding() -> Dictionary:
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var head: Array = []
	var digest: Array = []
	if OS.execute("git", ["-C", root, "rev-parse", "HEAD"], head) != 0 \
			or OS.execute("python", [root.path_join("tools/run_receipt.py"), "digest", "--root", root], digest) != 0:
		return {}
	return {"repository_head": str(head[0]).strip_edges(),
		"runtime_inputs_sha256": str(digest[0]).strip_edges(), "test_path": TEST_PATH,
		"test_sha256": FileAccess.get_file_as_string(root.path_join(TEST_PATH)).replace("\r\n", "\n").sha256_text(),
		"test_scene_lf_sha256": FileAccess.get_file_as_string("res://tests/DemoEndTest.tscn").replace("\r\n", "\n").sha256_text()}


func _write_contract(path: String, before: Dictionary, started: int) -> bool:
	var after := _source_binding()
	if before.is_empty() or before != after:
		failures.append("Could not bind the run to stable inputs")
	if FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var source := before.duplicate()
	source.merge({"before": before, "after": after})
	file.store_string(JSON.stringify({"schema_version": 2, "evidence_kind": "runtime_contract",
		"selector": "v2", "production_runtime": false,
		"scope": "Focused Demo and Full checks with the real temporal loop, companion printer, disk save, end card and title. No composed world or physical input route.",
		"source": source, "checks": checks, "failures": failures,
		"execution": {"completed": true, "exit_code": 0 if failures.is_empty() else 1,
			"timed_out": false, "elapsed_s": (Time.get_ticks_msec() - started) / 1000.0}}, "\t"))
	file.close()
	return true


func _run() -> void:
	var started := Time.get_ticks_msec()
	var receipt_dir := OS.get_environment("SHOT_DIR")
	var source := _source_binding() if not receipt_dir.is_empty() else {}
	var old_path: String = RealityState.save_path
	var old_persistence: bool = RealityState.persistence_enabled
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	RealityState.persistence_enabled = false
	RealityState.save_path = "user://tests/demo_end_test.json"
	RealityState.start_new_campaign()
	RealityState.persistence_enabled = true
	DemoBuild.forced = false

	# The full build is untouched: an ended mark means nothing without the demo feature.
	RealityState.data["demo"] = {"ended": true, "at": "tea"}
	check(not DemoBuild.active() and RealityState.can_continue(), "the full build ignores the demo's end mark")
	RealityState.data.erase("demo")

	# The prologue, handed over to the year, as the loop test sets it.
	var clock := CampaignClock.new()
	check(clock.configure_date(1928, 11, 10, 1380) and clock.advance_to(5.25), "fixture campaign has run a little")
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
	check(clock.apply_prologue_destination(), "the prologue hands over the repeating year")
	var economy := Economy.new()
	add_child(economy)
	var loop := Loop.new()
	add_child(loop)
	var copies: Array[String] = []
	check(loop.setup(clock, economy, _accept_slip.bind(copies)), "the anchors load")
	var ended := [0]
	loop.demo_ended.connect(func() -> void: ended[0] += 1)
	RealityState.data.prologue.phase = "prologue_complete"

	# S01, then the first lead's slip.
	DemoBuild.forced = true
	check(DemoBuild.active(), "the demo feature is on for the rest of the test")
	var guard := 0
	var last_reply := ""
	while loop.awaiting_introduction() and guard < 8:
		guard += 1
		var draft: String = loop.arc_draft()
		if guard == 2:
			DemoBuild.forced = false
			var full_reply := str(loop.command(draft).get("text", ""))
			DemoBuild.forced = true
			check(full_reply.ends_with(str(loop.table.arc.s01.handoff)),
					"the Full introduction keeps its authored handoff")
		var told: Dictionary = loop.command(draft if not draft.is_empty() else "leads")
		last_reply = str(told.get("text", ""))
		if told.get("on_printed") is Callable:
			(told.on_printed as Callable).call()
	check(not loop.awaiting_introduction(), "in the demo S01 is answered as in the full game")
	check(last_reply.ends_with(DemoBuild.CASE_HANDOFF) and not last_reply.contains("HOME BRINGS YOU BACK"),
			"Demo S01 closes the exchange with the case handoff")
	loop.here = "4B"
	loop._attend_copies()
	check(copies.size() == 1 and copies[0].begins_with("RECEIVED COPY 1.\n")
			and copies[0].ends_with(str(loop.table.arc.copies[0].text)),
			"the first received copy keeps its number and authored text")
	check(str(loop.command("leads").get("text", "")) == loop.leads_text()
			and loop.unlocked() == (["tea"] as Array[String]) and loop.state() == "CHOOSE_NEXT_ACTION",
			"the leads are handed over and the first lead is open")
	var demo_leads := str(loop.command("leads").get("text", ""))
	check(demo_leads.contains("FARE") and demo_leads.begins_with(DemoBuild.FIRST_FARE_GUIDE)
			and not demo_leads.contains("BANKED"),
			"the Demo lead gives the exact command and says where play ends")
	check(str(loop.command("hint").get("text", "")) == DemoBuild.FIRST_FARE_GUIDE,
			"the Demo hint repeats the next action instead of sending the player to earn fare")

	var device := ServiceSetProp.new()
	device.model_scene = load("res://assets/props/service_companion_v2.glb")
	device.stock_applier = preload("res://scripts/device/companion_stock.gd").apply
	device.phosphor_stock = true
	add_child(device)
	check(device.presentation_ready, "the native companion printer loads")
	if device.presentation_ready:
		var paper: Node = device.teletype
		var correspondence := {"title": "CORRESPONDENCE", "body": copies[0] if not copies.is_empty() else ""}
		check(device.print_telegram_card(correspondence, true, paper.FACE_COPY_ROWS)
				and not paper.pages.is_empty() and paper.pages[0].contains(DemoBuild.READ_FIRST_LEAD),
				"the live companion printer puts LEADS on the first page of the received copy")
		correspondence = {"title": "CORRESPONDENCE", "body": demo_leads}
		check(device.print_telegram_card(correspondence, true, paper.FACE_COPY_ROWS)
				and not paper.pages.is_empty() and paper.pages[0].contains(DemoBuild.FIRST_FARE_GUIDE)
				and paper.pages[0].contains("THE RADIATOR IN 6C"),
				"the live companion printer puts the jump and the first lead on the same first page")
	device.queue_free()

	DemoBuild.forced = false
	check(str(loop.command("leads").get("text", "")).contains("AGAIN. HOME. BANK. WALL. HINT."),
			"the Full lead keeps its banking and travel instructions")
	DemoBuild.forced = true
	check(ended[0] == 0 and not DemoBuild.ended(RealityState.data), "nothing has ended before the first fare")

	# The first fare is the end.
	var bank := loop.bank_cents()
	var cash := int(economy.book().cash)
	var calendar := clock.calendar_minutes()
	var elapsed := clock.elapsed_minutes()
	var typed: Dictionary = loop.command("jump 1")
	check(str(typed.get("intent", "")) == "temporal" and str(typed.get("text", "")).is_empty(),
			"JUMP to the first lead prints nothing on the paper")
	check(ended[0] == 1 and not loop.in_visit() and loop.state() == "CHOOSE_NEXT_ACTION",
			"the first fare ends the demo instead of travelling")
	check(clock.calendar_minutes() == calendar and is_equal_approx(clock.elapsed_minutes(), elapsed)
			and loop.bank_cents() == bank and int(economy.book().cash) == cash,
			"no fare is paid and neither the calendar nor the player's time moves")
	var again: Dictionary = loop.jump("tea")
	check(not again.ok and str(again.get("code", "")) == "demo_end" and ended[0] == 2 and not loop.in_visit(),
			"a second attempt ends again and never travels")
	RealityState.flush_background_saves()
	var on_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	check(on_disk is Dictionary and DemoBuild.ended(on_disk)
			and preload("res://scripts/game/reality_save_document.gd").validate(on_disk, RealityState.SAVE_VERSION).ok,
			"the end is written to the validated save")

	# The end card: the title and "End of the prologue", nothing else.
	var card = EndCard.new()
	var returned := [0]
	card.return_to_title = func() -> void: returned[0] += 1
	get_tree().root.add_child(card)
	await get_tree().process_frame
	await get_tree().process_frame
	var words := _labels(card, [] as Array[String])
	check(words == ([DemoBuild.END_TITLE, "End of the prologue"] as Array[String]) and _buttons(card) == 0,
			"the end card shows the title and \"End of the prologue\" and nothing else (%s)" % str(words))
	check(DemoBuild.END_TITLE == "PLEASE STAY ON THE LINE", "the card's title is the game's")
	card.shown = EndCard.HOLD_SECONDS
	await get_tree().process_frame
	await get_tree().process_frame
	check(returned[0] == 1 and not is_instance_valid(card), "the card returns to the title once, and goes")

	# The title after the end: a fresh BEGIN THE NIGHT; CONTINUE never resumes.
	RealityState.load_game()
	check(str(RealityState.load_status().get("status", "")) == "loaded" and DemoBuild.ended(RealityState.data),
			"a fresh launch reads the ended save")
	check(not RealityState.can_continue(), "an ended save cannot be continued")
	check(not GameBoot.begin_game(GameBoot.LaunchMode.CINEMATIC, false)
			and str(GameBoot.last_launch_result().get("code", "")) == "continue_unavailable",
			"a direct Continue launch is refused")
	GameBoot.set_scene_change_for_tests(_fake_scene_change)
	var title = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame
	check(title._primary_button.visible and title._primary_button.text == "BEGIN THE NIGHT"
			and not title._new_campaign_button.visible and not title._save_notice.visible,
			"the title offers BEGIN THE NIGHT, with no Continue and no New Campaign")
	title._primary_button.pressed.emit()
	var deadline := Time.get_ticks_msec() + 5000
	while launched.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(launched.size() == 1 and RealityState.can_continue() and not DemoBuild.ended(RealityState.data)
			and str(RealityState.data.get("prologue", {}).get("phase", "")) != "prologue_complete",
			"BEGIN THE NIGHT starts a fresh night from the beginning")

	GameBoot.set_scene_change_for_tests(Callable())
	title.queue_free()
	DemoBuild.forced = false
	RealityState.flush_background_saves()
	var folder := ProjectSettings.globalize_path("user://tests")
	for file in DirAccess.get_files_at(folder):
		if file.begins_with("demo_end_test"):
			DirAccess.remove_absolute(folder.path_join(file))
	RealityState.persistence_enabled = false
	RealityState.save_path = old_path
	RealityState.persistence_enabled = old_persistence
	if not receipt_dir.is_empty() and not _write_contract(receipt_dir.path_join("demo_end.runtime.json"), source, started):
		failures.append("Could not write a new demo end contract")
	print("DEMO END TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("  FAILED: " + failure)
	print("DEMO END TEST %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)
