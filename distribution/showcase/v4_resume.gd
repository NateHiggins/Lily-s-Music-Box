extends "v4_walk.gd"
## Run twice in sequence. Seed the second isolated APPDATA with the first.
## The game plays Sun, a second ENet endpoint plays Moon on a separate save.
const HOST_FILE = "user://qa_moon.cfg"
const PORT = 32425
var returning = false


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	returning = FileAccess.file_exists(HOST_FILE)
	verify(returning == FileAccess.file_exists(demo.CALLS), "matching pair of saves")
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	var h = demo.street_scene.house
	h.next_practice = 99999.
	h.enter(true)
	guest.save_path = HOST_FILE
	var point = Vector3(-3., h.H + .09, -2.96)
	visit("orison", h.to_global(point + Vector3(1.05, 0, -.38)))
	await place(h, point, point + Vector3(0, 1.2, -2.))
	verify(h.address == 0 and h.open_case == 0, "Mina's phone")
	if not failures:
		if returning:
			await resume_question(h)
		else:
			await interrupt(h)
	guest.stop()
	verify(
		not FileAccess.file_exists("user://v4_evening.cfg"),
		"guest leaves local household untouched"
	)
	_save_checks()
	quit(failures)


func connect_pair(first):
	verify(guest.start(Table.HOST, "", PORT, "127.0.0.1") == OK, "open host socket")
	if first:
		guest.state.chapter = 8
		guest.remember()
	guest.minute = demo.preview_clock.position_minutes
	guest.room = "line0"
	verify(
		demo.table.start(Table.GUEST, "127.0.0.1", PORT, "*", guest.invite) == OK, "connect as Sun"
	)
	verify(
		await until(func(): return demo.table.packet_count > 0 and guest.packet_count > 0, 6.),
		"ENet exchange"
	)


func read_progress():
	var cfg = ConfigFile.new()
	verify(cfg.load(demo.CALLS) == OK, "private save readable")
	return cfg


func interrupt(h):
	await connect_pair(true)
	verify(await until(func(): return demo.table.joint_call() == 0, 4.), "paired call available")
	if failures:
		return
	guest.action = true
	await create_timer(.4).timeout
	await press(KEY_F7)
	verify(
		await until(func(): return demo.table.line.ready == 3 and demo.table.line.age > 0., 4.),
		"both answered"
	)
	if failures:
		return
	await hold_key(true)
	await create_timer(.3).timeout
	for tap in 3:
		guest.action = true
		await create_timer(1.).timeout
	await hold_key(false)
	verify(
		await until(func(): return h.reel.stage == "reply" and guest.line.done, 6.),
		"private question delivered"
	)
	if failures:
		return
	await create_timer(.4).timeout
	await press(KEY_RIGHT)
	await press(KEY_SPACE)
	verify(h.reel.reconsider, "reconsider locally")
	guest.stop()
	verify(await until(func(): return not demo.table.connected, 12.), "host disconnected")
	verify(
		h.reel.stage == "reply" and h.reel.reconsider and not demo.calls_dirty,
		"question survives disconnect"
	)
	var saved = read_progress()
	verify(
		saved.get_value("calls", "completed") == 0 and saved.get_value("calls", "pending") == 0,
		"unfinished case recorded"
	)
	verify(saved.get_section_keys("calls").size() == 2, "no answer stored")
	await shot("interrupted")


func resume_question(h):
	verify(
		demo.pending_reply == 0 and demo.personal == 0, "real restart restores unfinished question"
	)
	await press(KEY_F4)
	await press(KEY_0)
	verify(demo.table.mode == 0, "leave table before answering")
	await create_timer(.35).timeout
	await shot("telephone")
	await press(KEY_E)
	verify(
		h.reel.stage == "reply" and not h.reel.reconsider and h.reel.choice == 0,
		"resume without replaying or retaining the choice"
	)
	if failures:
		return
	await shot("returned")
	await press(KEY_ESCAPE)
	verify(not h.reel.visible and h.open_case == 0 and demo.pending_reply == 0, "leave unanswered")
	if failures:
		return
	await press(KEY_E)
	verify(h.reel.stage == "reply", "same phone resumes after Escape")
	await press(KEY_SPACE)
	await shot("closing")
	verify(h.reel.stage == "end" and h.reel.result, "affirm personal answer")
	var saved = read_progress()
	verify(
		(
			saved.get_value("calls", "completed") == 1
			and not saved.has_section_key("calls", "pending")
		),
		"final answer saved during closing card"
	)
	verify(
		await until(func(): return h.open_case == 1 and h.rings[1].visible, 4.),
		"first cell ring active"
	)
	# Simulate a replacement tenement while already inside.
	h.open_case = 0
	h.refresh()
	await create_timer(.2).timeout
	verify(h.open_case == 1 and h.rings[1].visible, "active house rehydrates off table")
	await connect_pair(false)
	await create_timer(.5).timeout
	verify(
		guest.state.chapter == 8 and guest.state.cases == 0 and guest.state.purse == 0,
		"Moon still needs the first call"
	)
	verify(guest.joint_call() == 0, "returning Sun can help Moon")
	visitor[5] = 1
	guest.room = "answered"
	verify(await until(func(): return demo.table.state.cases == 1, 3.), "credit waits for both")
	verify(guest.state.purse == 3 and demo.table.state.purse == 3, "one shared payment")
	guest.stop()
	demo.table.stop()
	await create_timer(.3).timeout
	await connect_pair(false)
	await create_timer(.6).timeout
	verify(
		guest.state.purse == 3 and demo.table.state.purse == 3 and demo.table.state.cases == 1,
		"no duplicate after host restart"
	)
	await shot("rejoined")


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var data = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_resume",
		"scope": "Two Windows launches. A scripted local host disconnects at Mina's question.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"returning": returning,
		"status": "FAIL" if failures else "PASS"
	}
	file.store_string(JSON.stringify(data, "  "))
	file.close()
