extends "res://tests/golden/route_stairs.gd"

var prints: Array[String] = []

func walk_last_night() -> void:
	var loop: Node = world.temporal_loop
	var clock: CampaignClock = world.campaign_clock
	var carrier: Node = world.service_set_carrier
	var session: Node = carrier.session
	var paper: Node = carrier.device.teletype
	var night: Dictionary = loop.table.arc.last_night
	var capture := func(card: Dictionary, _serial: int): prints.append(str(card.get("body", "")))
	paper.card_presenting.connect(capture)
	if not _tea_check("the case wall leaves the earned complete case ready for Last Night",
			loop.case_closed() and loop.last_night_open() and loop.ending() == "" and loop.ledger().items.size() == 11):
		return
	var elapsed_before := clock.elapsed_minutes()
	if not await _command("last"):
		return
	await _clear_reading()
	print("LAST NIGHT ENTRY ", loop.today(), " civil minute ", clock.minute_of_day(), " elapsed ", clock.elapsed_minutes(), " previous ", elapsed_before)
	if not _tea_check("typing LAST enters November 9 at 21:30 without ending the case",
			loop.today() == str(night.date) and floori(clock.minute_of_day()) == 1290
			and is_equal_approx(clock.elapsed_minutes(), elapsed_before) and loop.ending() == ""
			and _count_prints(night.entered) == 1):
		return
	var path: Array[Vector3] = [Vector3(-11.95,9.6,7.25),Vector3(-9.8,9.6,7.25),Vector3(-9.8,9.6,5.5),
		Vector3(-10.05,9.6,4),Vector3(-10.05,9.6,2.25),Vector3(-10.8,9.6,2.25),Vector3(-10.8,9.6,0),
		Vector3(-8.3,9.6,0),Vector3(-6.65,9.6,0),Vector3(-4.65,9.6,0),Vector3(-1.75,9.6,0),Vector3(-1.75,9.6,-3.4),
		Vector3(1.925,9.6,-3.4)]
	for floor: float in [9.6,12.8]:
		path.append_array([Vector3(1.925,floor+1.6,1.3),Vector3(3.975,floor+1.6,1.3),Vector3(3.975,floor+3.2,-2.4),
			Vector3(3.85,floor+3.2,-3.3),Vector3(1.925,floor+3.2,-3.4)])
	# Turn on the roof landing before the fire cabinet.
	path.append_array([Vector3(1.925,17.6,1.3),Vector3(3.975,17.6,1.3),Vector3(3.975,19.2,-3),
		Vector3(4.9,19.2,-3),Vector3(4.9,19.2,2.5),Vector3(-1.35,19.2,2.5),
		Vector3(-1.35,19.2,0),Vector3(-3.9,19.2,0)])
	if not await _walk_all(path.slice(7)):
		return
	if not _tea_check("ordinary movement crosses the roof door and reaches the deck",
			await _until(func(): return loop.here == "roof") and player.is_on_floor() and not player.noclip):
		return
	# The typed command owns the night date. Position only its elapsed minute.
	if not _tea_check("the clock reaches the minute before the roof message",
			clock.advance_to(clock.elapsed_minutes() + (1419.01 - clock.minute_of_day()))):
		return
	await get_tree().create_timer(1.25).timeout
	if not _tea_check("standing on the roof before 23:40 prints no M6",
			not bool(loop.ledger().arc.get("told", false)) and _count_prints(night.message) == 0):
		return
	var m6_seen := func() -> bool: return _count_prints(night.message) == 1 and _count_prints(night.answer) == 1 \
			and paper.copy_delivered() and session._loop_slips.is_empty()
	if not _tea_check("23:40 prints M6 and the companion answer once",
			clock.advance_to(clock.elapsed_minutes() + (1420.01 - clock.minute_of_day())) and await _until(m6_seen, 105)):
		return
	var prompt_seen := func() -> bool: return loop.awaiting_choice() and _count_prints(night.unfinished) > 0 \
			and paper.copy_delivered() and session._loop_slips.is_empty()
	if not _tea_check("23:57 prints the unfinished line and opens the choice",
			clock.advance_to(clock.elapsed_minutes() + (1437.01 - clock.minute_of_day())) and await _until(prompt_seen, 80)):
		return
	RealityState.flush_background_saves()
	var fork_file := FileAccess.open(OS.get_environment("SHOT_DIR").path_join("choice_checkpoint.json"), FileAccess.WRITE)
	if fork_file == null:
		_tea_check("the earned unanswered choice can be preserved", false)
		return
	fork_file.store_buffer(FileAccess.get_file_as_bytes(RealityState.save_path))
	fork_file.close()
	if not carrier.reading:
		await _key(KEY_E)
	await _key(KEY_ENTER)
	if not _tea_check("the native keyboard types Adela's authored completion", await _until(
			func(): return session.typing and session._edit.text == str(night.finish) and carrier.rig.typing_ready(), 25)):
		return
	if not _tea_check("the unsent line leaves the choice uncommitted", loop.ledger().arc.get("choice", "") == ""):
		return
	await _key(KEY_ENTER)
	var card_sent := func() -> bool: return _count_prints(night.card) == 1 and paper.copy_delivered() \
			and loop.ledger().arc.get("choice", "") == "finished"
	if not _tea_check("the real send prints and commits the selected line", await _until(card_sent, 90)):
		return
	var ended := func() -> bool: return loop.ending() == "finished" and _count_prints(night.epilogues.finished) == 1 \
			and paper.copy_delivered() and session._loop_slips.is_empty()
	if not _tea_check("the bridge closes on the finished-line epilogue",
			clock.advance_to(clock.elapsed_minutes() + (1439.01 - clock.minute_of_day())) and await _until(ended, 420)):
		return
	RealityState.flush_background_saves()
	var retained: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RealityState.save_path))
	_tea_check("the finale played its show before the epilogue", world.finale != null and world.finale.skipped == "" and not world.finale.playing() and str(loop.ledger().arc.get("finale", "")) == "played")
	_tea_check("the native save records the printed finished ending and all eleven clues",
			retained.temporal.arc.get("ending") == "finished" and retained.temporal.items.size() == 11
			and "the_case" in retained.temporal.deductions)
	_write_prints()

func _count_prints(line: String) -> int:
	return prints.filter(func(body: String) -> bool: return body.contains(line)).size()

func _write_prints() -> void:
	var file := FileAccess.open(OS.get_environment("SHOT_DIR").path_join("printed_bodies.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(prints, "\t"))

