extends "v4_club.gd"
## Run alongside phone_recovery_fixture.py with fresh APPDATA. The helper
## joins through its own TCP socket. Only the approach and failed save are staged.
var home
var key_before
var facts = {}
var pennies_before = 0


func run() -> void:
	create_timer(980.).timeout.connect(_timeout)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 810.), "playbill")
	if not failures:
		verify(not FileAccess.file_exists(demo.calls_path), "fresh local call history")
		verify(await enter("invite"), "private club admission")
	if not failures:
		await _approach()
	if not failures:
		await _clock()
	if not failures:
		await _rejoin()
	if not failures:
		await _recover()
	if not failures:
		await _answer()
	if failures:
		await shot("phone-failure")
	demo.stand.clear()
	mark("end")
	_save_checks()
	quit(1 if failures else 0)


func _timeout():
	verify(false, "timeout")
	mark("end")
	_save_checks()
	quit(3)


func _seen(label):
	return FileAccess.file_exists(folder + "/" + label)


func _number(label):
	return int(FileAccess.get_file_as_string(folder + "/" + label)) if _seen(label) else -1


func _approach():
	var club = demo.stand.jam
	key_before = club.confirmed_id.duplicate()
	verify(not key_before.is_empty() and club.coins == 4, "new four-penny club account")
	demo._finish_roof(false)
	verify(
		await until(
			func():
				var road = demo.street_scene
				return road and road.phase == road.Phase.WALK,
			30.
		),
		"landed"
	)
	if failures:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	home = demo.street_scene.house
	home.next_practice = 99999.
	home.enter(true)
	await create_timer(.65).timeout
	var loc = home.FLATS[0]
	var feet = Vector3(loc[1] + .54, loc[0] * home.H + .09, -3.37)
	await place(home, feet, feet + Vector3(-.54, 1.25, -2.5))
	verify(
		await until(func(): return home.address == 0 and club.dreams.room == 0, 5.)
		and not club.dreams.helper and demo.pending_reply == -1 and demo.personal == 0,
		"Mina's telephone eligible on arrival"
	)
	pennies_before = demo.errands.pennies
	mark("save-path", ProjectSettings.globalize_path(demo.calls_path))


func _clock():
	var call = demo.stand.jam.dreams
	var d = call.line
	await press(KEY_F7)
	verify(await until(func(): return d.ready == 1, 4.), "F7 offers the first call")
	if failures:
		return
	mark("offer")
	verify(
		await until(func(): return d.ready == 3 and d.age >= 0. and d.holds[1], 8.)
		and not call.paused and call.role == 0 and d.lead == 0,
		"independent helper steadies the clock"
	)
	if failures:
		return
	facts.generation = d.serial
	for i in 3:
		verify(await until(func(): return d.age >= .84 * i and d.holds[1], 3.), "cue " + str(i))
		await press(KEY_F7)
		verify(await until(func(): return d.count == i + 1, 2.), "clock stroke " + str(i + 1))
		if failures:
			return
	verify(await until(func(): return d.progress > .10, 3.), "both let go")
	await shot("phone-clock")
	verify(
		await until(func(): return demo.stand.can_redial() and _seen("helper-gone"), 16.)
		and _number("lost") == facts.generation,
		"club committed, discarded DONE and denied the helper a private receipt"
	)
	verify(
		not home.reel.visible and demo.pending_reply == -1 and not demo.calls_dirty
		and not FileAccess.file_exists(demo.calls_path),
		"disconnected before receiving or saving a private reply"
	)


func _rejoin():
	await press(KEY_F4)
	verify(demo.bill.menu and demo.stand.can_redial(), "rejoin on playbill")
	await press(KEY_R)
	verify(
		await until(
			func():
				var club = demo.stand.jam
				return club.seat and club.coins == 7 and club.dreams.room == 0 and not demo.bill.menu,
			10.
		),
		"reconnect alone at the first phone with one club payment"
	)
	var club = demo.stand.jam
	verify(
		club.confirmed_id == key_before and club.count == 1 and not club.dreams.active()
		and home.address == 0 and not home.reel.visible and not _seen("recovered"),
		"same household, no partner, no automatic recovery"
	)
	await shot("phone-return")


func _history(answered):
	var saved = ConfigFile.new()
	if saved.load(demo.calls_path) != OK:
		return false
	var keys = saved.get_section_keys("calls")
	if answered:
		return keys.size() == 1 and saved.get_value("calls", "completed", -1) == 1
	return (
		keys.size() == 2 and saved.get_value("calls", "completed", -1) == 0
		and saved.get_value("calls", "pending", -1) == 0
	)


func _recover():
	var original = demo.calls_path
	# A real failed ConfigFile.save, followed by the ordinary retry timer.
	demo.calls_path = "user://no_such_dir/probe.cfg"
	await press(KEY_F7)
	verify(
		await until(
			func():
				return home.reel.visible and home.reel.stage == "reply" and demo.calls_dirty,
			5.
		)
		and demo.pending_reply == 0 and demo.bill.private_card(home.reel)
		and _number("recovered") == facts.generation and demo.table.message == demo.SAVE_WARNING,
		"F7 recovered Mina's private question despite a failed local save"
	)
	await create_timer(.72).timeout
	verify(
		not _seen("acked") and demo.calls_dirty and not FileAccess.file_exists(original)
		and demo.stand.jam.coins == 7 and demo.errands.pennies == pennies_before,
		"no ACK or repeat payment while checkpoint is dirty"
	)
	demo.calls_path = original
	if failures:
		return
	mark("retry")
	verify(
		await until(func(): return not demo.calls_dirty and _seen("acked"), 9.)
		and _history(false) and _number("acked") == facts.generation
		and demo.table.message != demo.SAVE_WARNING,
		"retry saved only a pending index before exact-generation ACK cleared delivery"
	)
	await shot("phone-recovered")


func _answer():
	var reel = home.reel
	mark("answering")
	if reel.choice == reel.YES[0]:
		await press(KEY_RIGHT)
	await press(KEY_ENTER)
	verify(reel.stage == "reply" and reel.reconsider and _history(false), "private reconsideration")
	await press(KEY_RIGHT)
	await press(KEY_ENTER)
	verify(
		await until(func(): return home.open_case == 1 and not reel.visible, 6.)
		and demo.personal == 1 and demo.pending_reply == -1 and not demo.calls_dirty
		and _history(true),
		"answered once and saved only the completion counter"
	)
	mark("answered")
	verify(await until(func(): return _number("quiet") >= 3, 5.), "only hidden idle frames on wire")
	facts.hidden_frames = _number("quiet")
	facts.club_coins = demo.stand.jam.coins
	facts.personal_gain = demo.errands.pennies - pennies_before
	verify(
		facts.club_coins == 7 and facts.personal_gain == 3 and demo.stand.jam.count == 1
		and demo.stand.jam.net and not demo.stand.jam.dreams.active(),
		"one club prize, one local payment and a free line"
	)
	await shot("phone-answered")


func _save_checks():
	var sources = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"parent": FileAccess.get_sha256(folder + "/v4_club.gd"),
		"base": FileAccess.get_sha256(folder + "/v4_walk.gd"),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_phone_recovery",
		"scope": "Packaged caller, independent TCP helper, dropped settlement, real failed save.",
		"source": sources, "measurements": facts, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
