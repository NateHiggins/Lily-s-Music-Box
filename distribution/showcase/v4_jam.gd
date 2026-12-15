extends "v4_walk.gd"
const Jam = preload("res://showcase/v4/plaza.gd")
var band = []
var points = []


func _process(delta):
	for j in band.size():
		band[j].step(delta, points[j], [27 + j, 4, 2, j % 6, 0], 0.)
	return false


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	await shot("menu")
	await press(KEY_4)
	var b = demo.stand
	var h = b.jam
	verify(h.net and h.hosting and not demo.table.mode, "jam host via menu")
	if not h.net:
		quit(4)
		return
	var base = demo.player.global_transform
	for j in 15:
		var peer = Jam.new()
		var spot = base * Vector3((j % 5 - 2) * 1.28, 0, -3.8 - floorf(j / 5.) * 1.7)
		points.append(["roof", spot, base.basis.get_euler().y + PI, j % 2 == 1])
		peer.start(false, "127.0.0.1", h.code)
		peer.pattern = 1 << (j % 8)
		peer.dancing = true
		band.append(peer)
	verify(await until(func(): return b.actors.size() == 15, 8.), "render 15 neighbours")
	await create_timer(1.2).timeout
	await shot("roofjam")
	verify(b.played >= 3, "music pulses")
	await press(KEY_1)
	await press(KEY_8)
	await press(KEY_F7)
	verify(
		h.pattern == 129 and h.dancing and band[2].roster.get(1, []) == h.here,
		"score and dance replicated"
	)
	await press(KEY_BRACKETLEFT)
	await press(KEY_BRACKETRIGHT)
	verify(b.selected > 1 and b.actors.size() == 14, "local hide")
	await press(KEY_BRACKETRIGHT)
	verify(b.actors.size() == 15, "local unhide")
	await press(KEY_F5)
	await create_timer(.7).timeout
	verify(paused and band[2].roster[1][7], "away status")
	await press(KEY_ESCAPE)
	await press(KEY_0)
	verify(h.pattern == 0 and not paused, "clear pattern and resume")
	demo._finish_roof(false)
	await create_timer(5.).timeout
	verify(b.actors.is_empty(), "remove rooftop actors on street")
	base = demo.player.global_transform
	for j in 7:
		points[j] = [
			"street", base * Vector3((j - 3) * 1.1, 0, -5), base.basis.get_euler().y + PI, true
		]
	await create_timer(1.3).timeout
	verify(b.actors.size() == 7, "seven reappear on street")
	await shot("streetjam")
	await press(KEY_F4)
	await press(KEY_1)
	verify(not h.net and b.actors.is_empty() and demo.table.mode == 1, "return solo")
	for peer in band:
		peer.stop()
	band.clear()
	var host = Jam.new()
	verify(host.start(true, "", "", Jam.PORT, "127.0.0.1") == OK, "visitor fixture")
	band.append(host)
	points[0] = ["street", base * Vector3(0, 0, -2.6), base.basis.get_euler().y + PI, true]
	host.pattern = 85
	await press(KEY_F4)
	await press(KEY_5)
	await type_digits("127.0.0.1")
	await press(KEY_ENTER)
	verify(demo.bill.entering_code, "address accepted")
	await type_digits(host.code)
	await press(KEY_ENTER)
	h = b.jam
	verify(
		await until(func(): return h.seat == 2 and b.actors.has(1), 5.), "join jam from playbill"
	)
	await press(KEY_2)
	verify(
		host.roster.get(2, []).size() == 8 and host.roster[2][5] == 2, "guest writes second beat"
	)
	await shot("joined")
	host.stop()
	band.clear()
	verify(
		await until(func(): return not h.seat and b.actors.is_empty(), 5.), "host exit clears stage"
	)
	await press(KEY_F4)
	await press(KEY_0)
	verify(not h.net and not demo.table.mode, "close disconnected jam")
	_save_checks()
	quit(failures)


func type_digits(value):
	for c in value:
		var e = InputEventKey.new()
		e.pressed = true
		e.keycode = c.unicode_at(0)
		e.physical_keycode = e.keycode
		e.unicode = e.keycode
		Input.parse_input_event(e)
		await process_frame
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		await process_frame
