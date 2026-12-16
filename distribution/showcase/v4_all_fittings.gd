extends "v4_walk.gd"
## One rendered Windows client on a fresh loopback Open House.
## The QA fixture supplies a new key with 12 cents. No injected purchases,
## installation or rail values. Only the approaches and input are staged.
const KEY_FILE = "user://v4_open.key"
const NAMES = ["houses", "clock", "train", "plant", "mobile", "pianola"]
const FLOOR_MARKS = [
	Vector2(3.01, -4.83), Vector2(2.12, -5.26), Vector2(3.05, -4.38),
	Vector2(3.48, -3.16), Vector2(3.53, -4.39), Vector2(4.25, -3.12),
]
var jam
var flat
var display
var fitting
var baseline = []
var paths = []
var captures = {}
var movements = []


func run() -> void:
	create_timer(525.).timeout.connect(_abort)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 240.), "club bill ready")
	if not failures:
		await sign_in()
	if not failures:
		await furnish()
	if not failures:
		for piece in NAMES.size():
			await tour(piece)
			if failures:
				break
	if not failures:
		await reload_positions()
	demo.stand.clear()
	_save_checks()
	quit(failures)


func _abort():
	verify(false, "fitting visit time budget")
	_save_checks()
	quit(5)


func sign_in():
	var seed = FileAccess.get_file_as_bytes(folder + "/seed")
	verify(seed.size() == 32 and not FileAccess.file_exists(KEY_FILE), "fresh isolated key")
	if failures:
		return
	var key_file = FileAccess.open(KEY_FILE, FileAccess.WRITE)
	if not key_file:
		verify(false, "could not write test-only key")
		return
	key_file.store_buffer(seed)
	key_file.close()
	await press(KEY_8)
	verify(demo.bill.open_form, "Open House form")
	await press(KEY_ENTER)
	jam = demo.stand.jam
	verify(demo.stand.dedicated and jam.open_house and not demo.bill.menu, "public seat requested")
	if failures:
		return
	verify(await until(func(): return jam.seat and jam.social.size() == 32, 8.), "club connection")
	verify(jam.coins == 12 and not jam.owned and not jam.placed, "fixture funds only")
	verify(not FileAccess.file_exists("user://v4_house.key"), "private club key untouched")


func furnish():
	demo._finish_roof(false)
	var ready = await until(func(): return (demo.street_scene
		and demo.street_scene.phase == demo.street_scene.Phase.WALK), 22.)
	verify(ready, "landed on the street")
	if not ready:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	flat = demo.street_scene.house
	flat.next_practice = 99999.
	flat.enter(true)
	await create_timer(.65).timeout
	await place(flat, Vector3(1.98, 10.29, -3.14), Vector3(.18, 11.7, -3.14))
	verify(await until(func(): return jam.home and jam.room_owner == 0, 5.), "own 4B layout")
	display = demo.keepsake
	fitting = demo.arranger
	verify(is_instance_valid(display) and display.accents.size() == 6, "six room accents")
	if failures:
		return
	await press(KEY_F8)
	for piece in NAMES.size():
		if piece:
			await press(KEY_PERIOD)
		verify(jam.shelf and jam.item == piece, "selected " + NAMES[piece])
		if failures:
			return
		var mask = (1 << (piece + 1)) - 1
		await press(KEY_ENTER)
		verify(await until(func(): return jam.owned == mask, 4.)
			and jam.coins == 10 - 2 * piece, "paid once for " + NAMES[piece])
		if failures:
			return
		await press(KEY_ENTER)
		verify(await until(func(): return (jam.placed == mask and showing(piece)), 4.),
			"mounted " + NAMES[piece])
		if failures:
			return
		baseline.append(at(piece))
		paths.append(display.grip_at(piece, 14) - display.grip_at(piece, 0))
	await press(KEY_F8)
	verify(not jam.shelf and jam.furnishings == 0x777777, "all original mounts")
	await capture("complete_box")


func showing(piece):
	return (display.modules[piece].is_visible_in_tree()
		and display.accents[piece].is_visible_in_tree())


func at(piece):
	return display.accents[piece].global_position


func fitted(piece, stop):
	var goal = baseline[piece] + paths[piece] * ((stop - 7) / 14.)
	return showing(piece) and at(piece).distance_to(goal) < .002


func capture(label):
	await shot(label)
	var path = folder + "/" + label + ".jpg"
	var digest = FileAccess.get_sha256(path)
	verify(digest.length() == 64, "saved " + label)
	captures[label] = digest


func focus(piece, stop):
	var mark = FLOOR_MARKS[piece]
	var target = display.grip_at(piece, stop)
	await place(flat, Vector3(mark.x, 10.29, mark.y), flat.to_local(target))
	var eye = demo.player.camera
	var ready = await until(func(): return fitting.hover == piece and fitting.held == -1, 3.)
	var span = eye.unproject_position(display.grip_at(piece, 14)) - eye.unproject_position(
		display.grip_at(piece, 0))
	print("FITTING AIM ", NAMES[piece], " stop ", stop, " eye ", flat.to_local(eye.global_position),
		" target ", flat.to_local(target), " hover ", fitting.hover, " span ", span)
	verify(ready and eye.is_position_in_frustum(target), "framed " + NAMES[piece])
	verify(paths[piece].length() > .1 and span.length() >= 5., "discernible rail " + NAMES[piece])
	return span.normalized()


func tour(piece):
	var span = await focus(piece, 7)
	if failures:
		return
	await slide(piece, 0, -span)
	if failures:
		return
	await focus(piece, 0)
	if not failures:
		await slide(piece, 14, Vector2.ZERO)


func button(pad, code):
	for down in [true, false]:
		var e
		if pad:
			e = InputEventJoypadButton.new()
		else:
			e = InputEventMouseButton.new()
			e.position = root.get_visible_rect().get_center()
		e.button_index = code
		e.pressed = down
		root.push_input(e, true)
		await process_frame


func motion(pad, vector):
	if pad:
		await button(true, JOY_BUTTON_DPAD_RIGHT)
	else:
		var e = InputEventMouseMotion.new()
		e.position = root.get_visible_rect().get_center()
		e.relative = vector * 24.
		e.screen_relative = e.relative
		root.push_input(e, true)
		await process_frame


func slide(piece, stop, vector):
	var pad = stop == 14
	var tag = NAMES[piece] + ("_pad" if pad else "_mouse")
	var initial = 0 if pad else 7
	var button_id = JOY_BUTTON_A if pad else MOUSE_BUTTON_LEFT
	var rev = jam.revision
	var before = jam.furnishings
	var shift = piece * 4
	var saved = (before & ~(15 << shift)) | (stop << shift)
	await button(pad, button_id)
	verify(fitting.held == piece and fitting.index == initial, "grab " + tag)
	if failures:
		return
	for k in absi(stop - initial):
		await motion(pad, vector)
		var test = k + 1 if pad else 6 - k
		if fitting.held != piece or fitting.index != test or not fitted(piece, test):
			print("FITTING TRAVEL ", tag, " expected ", test, " actual ", fitting.index,
				" held ", fitting.held, " offset ", at(piece) - baseline[piece])
			verify(false, "motion to notch %d on " % test + tag)
			return
	await motion(pad, vector)
	verify(fitting.index == stop and fitted(piece, stop), "rail stops at end " + tag)
	var tick = jam.latest
	verify(await until(func(): return jam.latest >= tick + 3, 4.), "fresh replies while held " + tag)
	verify(jam.revision == rev and jam.furnishings == before, "no save during preview " + tag)
	var grip = display.grip_at(piece, stop)
	verify(fitting.reaching() and fitting.contact.distance_to(grip) < .003
		and demo.gloves.visible and demo.gloves.gesture == "shop_tap", "glove tracks " + tag)
	await capture(tag + "_grip")
	await button(pad, button_id)
	var ok = await until(func(): return (jam.revision == rev + 1 and jam.furnishings == saved
		and not jam.processing_order and not jam.fitting_order and fitting.held < 0), 5.)
	verify(ok and fitted(piece, stop), "release saves only this rail " + tag)
	if not ok:
		print("FITTING COMMIT ", tag, " reply ", jam.notice, " revision ", jam.revision,
			" expected ", saved, " got ", jam.furnishings)
		return
	movements.append({"piece": NAMES[piece], "stop": stop, "revision": jam.revision,
		"metres_from_centre": at(piece).distance_to(baseline[piece])})
	await create_timer(.52).timeout
	await capture(tag + "_fitted")


func reload_positions():
	var version = jam.revision
	verify(jam.furnishings == 0xeeeeee and jam.coins == 0 and movements.size() == 12,
		"all endpoints saved with no further charge")
	demo.stand.clear()
	await create_timer(.88).timeout
	var status = demo.stand.begin(demo, false, "127.0.0.1", "", 29442, "*", true, {}, true)
	verify(status == OK, "reconnect public household")
	if failures:
		return
	jam = demo.stand.jam
	verify(await until(func(): return (jam.seat and jam.home and jam.room_owner == 0
		and jam.furnishings == 0xeeeeee), 8.), "reloaded all high stops")
	verify(jam.revision == version and jam.coins == 0 and jam.placed == 63 and jam.owned == 63,
		"same balance, revision and inventory")
	await create_timer(.55).timeout
	for piece in NAMES.size():
		verify(fitted(piece, 14), "reconnected placement " + NAMES[piece])
	await place(flat, Vector3(3.08, 10.29, -3.39), Vector3(2.54, 11.98, -7.1))
	await capture("rejoined")


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var source = {"probe": FileAccess.get_sha256(get_script().resource_path),
		"parent": FileAccess.get_sha256(folder + "/v4_walk.gd"),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")}
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_all_fittings",
		"scope": "One local Open House profile seeded with 12 cents. Staged views, synthetic input.",
		"source": source, "captures": captures, "moves": movements, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
