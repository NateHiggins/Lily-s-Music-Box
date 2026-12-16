extends SceneTree
## Reader-only package proof. Club and desk remain off-tree and never connect,
## charge a purse, mount a street or open a save. Only the packed reader draws.
const ISSUES = [5, 6, 9, 10]
const HEAD = [
	"NINE CLOCKS WALK OUT", "PENNIES PICKET THE PENNY ARCADE",
	"BAND CALLED BACK FOR THIRD ENCORE", "TABLES TURN AT HARUKIYA"
]
const INSIDE = ["All hands out", "A cent goes a long way", "An extra bar", "Room on the floor"]
const PAIRS = ["Clocks + Encore", "Pennies + Encore", "Clocks + Tables", "Pennies + Tables"]
const TITLE = "THE ORISON NIGHT EDITION"
const FULL = Vector2i(1280, 720)
const COMPACT = Vector2i(640, 480)
var folder = OS.get_environment("ORISON_SHOWCASE_QA").replace("\\", "/").trim_suffix("/")
var view = SubViewport.new()
var reader
var desk
var club
var checks = []
var errors = []
var pictures = []
var turns = []
var folds = 0
var headless = DisplayServer.get_name() == "headless"


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func run():
	var start = Time.get_ticks_msec()
	var original = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var prior = Input.mouse_mode
	desk = load("res://showcase/v4/news_desk.gd").new()
	club = load("res://showcase/v4/club.gd").new()
	reader = desk.reader
	view.size = FULL
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(reader)
	reader.browse.connect(desk._browse)
	reader.browse.connect(func(direction): turns.append(direction))
	reader.closed.connect(func(): folds += 1)
	await process_frame
	_check("bad issue cannot open or borrow pointer",
		not reader.open_night(7, 15) and not reader.is_open() and Input.mouse_mode == prior)
	_archives()
	for size in [FULL, COMPACT]:
		view.size = size
		await process_frame
		_check("reader fits " + str(size), reader._desk.size == Vector2(size))
		for i in 4:
			await _spread(i, size == COMPACT)
	_controls()
	view.size = FULL
	await process_frame
	await _daily()
	_check("K folds and restores original pointer", folds == 1 and not reader.is_open()
		and Input.mouse_mode == prior)
	reader.open_night(9, 4)
	_press(JOY_BUTTON_B, true)
	_check("pad fold", folds == 2 and not reader.is_open() and Input.mouse_mode == prior)
	reader.open_night(10, 8)
	_press(KEY_ESCAPE)
	_check("Escape folds", folds == 3 and not reader.is_open() and Input.mouse_mode == prior)
	_check("image proofs", pictures.size() == (0 if headless else 11))
	_check("all layouts and file writes", errors.is_empty())
	view.free()
	desk.stands.free()
	desk.free()
	Input.mouse_mode = original
	_finish(Time.get_ticks_msec() - start)


func _archives():
	# For every four-bit archive test all four codes, all unused nibbles
	# and out-of-range values. A rejected open must leave the last copy intact.
	var valid = 0
	var invalid = 0
	for mask in range(-1, 18):
		for code in range(-1, 17):
			var index = ISSUES.find(code)
			var expected = index >= 0 and mask > 0 and mask <= 15 and (mask & (1 << index)) != 0
			var before = _identity()
			var opened = reader.open_night(code, mask)
			if opened != expected:
				_problem("issue %d archive %d accepted=%s" % [code, mask, opened])
			elif opened:
				valid += 1
				_check_page(index, mask, false)
				_press(KEY_RIGHT)
				_check_page(index, mask, true)
			else:
				invalid += 1
				if before != _identity():
					_problem("invalid open changed reader")
	_check("32 owned pairs and 310 refused opens", valid == 32 and invalid == 310)


func _identity():
	return [reader.paper_id, reader.date, reader.page_index, reader.page_text,
		reader.issue_count, reader.zoom, reader.scroll_y, Input.mouse_mode]


func _check_page(index, mask, back):
	var words = reader.page_text
	var owned = 0
	var ok = reader.is_open() and reader.paper_id == "night" and reader.date == ""
	ok = ok and reader.page_count() == 2 and reader.page_index == int(back)
	ok = ok and words.begins_with(TITLE + "\n") and "No. %02d" % (index + 1) in words
	var pictures_on_page = []
	for run in reader._runs:
		if run[0] is int and run[0] < 4:
			pictures_on_page.append(run[0])
	var expected = [index & 1, 2 + (index >> 1)]
	ok = ok and pictures_on_page == ([] if back else expected)
	for i in 4:
		var have = (mask & (1 << i)) != 0
		owned += int(have)
		var title = INSIDE[i] if back else HEAD[i]
		ok = ok and (title in words) == (i in expected)
		if back:
			var state = "In hand" if i == index else ("Filed" if have else "Missing")
			ok = ok and (PAIRS[i] + "    ·    " + state) in words
	ok = ok and reader.issue_count == owned and reader.scroll_y == 0 and reader.zoom == 1.
	if not ok:
		_problem("wrong page issue %d archive %d back=%s" % [ISSUES[index], mask, back])


func _spread(i, compact):
	var mask = (1 << (i + 1)) - 1
	var label = ("compact" if compact else "night") + "-%02d" % (i + 1)
	if not reader.open_night(ISSUES[i], mask):
		_problem("missing " + label)
		return
	_check_page(i, mask, false)
	var clip = reader._clip.size
	for row in reader._runs:
		var rect = row[1]
		if row[0] is TextParagraph:
			rect = Rect2(row[1], row[0].get_size())
		if rect.position.x < 0. or rect.position.y < 0. or rect.end.x > clip.x + 1.:
			_problem(label + " horizontal overflow " + str(rect))
		if rect.end.y > clip.y + 1.:
			_problem(label + " front below fold " + str(rect))
	if not compact or i == 1:
		await _proof(label + "-front")
	_press(JOY_BUTTON_DPAD_RIGHT, true)
	_check_page(i, mask, true)
	if not compact or i == 1:
		await _proof(label + "-back")
	_press(KEY_RIGHT)
	_check_page(i, mask, true)
	_press(KEY_LEFT)
	_press(JOY_BUTTON_DPAD_LEFT, true)
	_check_page(i, mask, false)


func _controls():
	# The two non-adjacent copies exercise skipping holes and wrapping via
	# the shipped desk callback. A back issue cannot change the latest print.
	desk._night_club = club
	club.archive = 9
	club.edition = 10
	club.reading = 10
	reader.open_night(10, 9)
	_press(KEY_PERIOD)
	_check_page(0, 9, false)
	_press(KEY_COMMA)
	_check_page(3, 9, false)
	_press(JOY_BUTTON_LEFT_SHOULDER, true)
	_check_page(0, 9, false)
	_press(JOY_BUTTON_RIGHT_SHOULDER, true)
	_check_page(3, 9, false)
	_check("browse directions and independent club album", turns == [1, -1, -1, 1]
		and club.edition == 10 and club.archive == 9 and desk.archives.is_empty())
	desk._night_club = null
	_press(KEY_PLUS)
	_check("keyboard enlarges", reader.zoom > 1.)
	for i in 6:
		_press(JOY_BUTTON_A, true)
	_press(KEY_END)
	_check("zoom clamp and end scroll", reader.zoom == 2. and reader.max_scroll > 0.
		and reader.scroll_y == reader.max_scroll)
	_press(JOY_BUTTON_DPAD_UP, true)
	_check("pad scroll", reader.scroll_y < reader.max_scroll)
	_press(JOY_BUTTON_X, true)
	_check("pad reduces", reader.zoom < 2.)
	_press(JOY_BUTTON_Y, true)
	_press(KEY_HOME)
	_check_page(3, 9, false)


func _daily():
	# An actual Sunday has an extra sheet. It must not survive the change
	# back to a two-sided club paper, or inherit K as a city paper shortcut.
	var day = "1928-12-23"
	var row = desk._edition(day)
	_check("packed Sunday available", reader.open_issue("speaker", day, row))
	_press(KEY_K)
	_press(KEY_RIGHT)
	_press(KEY_RIGHT)
	_check("daily intact and K ignored", reader.date == day and reader.paper_id == "speaker"
		and reader.page_index == 2 and reader.page_count() == 3
		and "Sunday Picture Section" in reader.page_text and TITLE not in reader.page_text)
	await _proof("daily-sunday")
	var next_day = "1929-10-24"
	_check("another date and paper", reader.open_issue("record", next_day, desk._edition(next_day))
		and reader.date == next_day and reader.page_index == 0 and reader.page_count() == 2
		and "The Borough Record" in reader.page_text)
	reader.open_night(6, 2)
	_check_page(1, 2, false)
	_check("club holds no daily sheet", reader._extras.is_empty() and reader._copy.is_empty())
	_press(KEY_K)


func _press(code, pad = false):
	var event = InputEventJoypadButton.new() if pad else InputEventKey.new()
	if pad:
		event.button_index = code
	else:
		event.keycode = code
		event.physical_keycode = code
	for down in [true, false]:
		event.pressed = down
		view.push_input(event, true)


func _proof(label):
	if headless:
		return
	await create_timer(.28).timeout
	await RenderingServer.frame_post_draw
	var image = view.get_texture().get_image()
	if not image or image.is_empty() or image.get_size() != view.size:
		_problem(label + " readback")
	elif image.save_jpg(folder + "/" + label + ".jpg", .97) != OK:
		_problem(label + " write")
	else:
		pictures.append(label)


func _problem(message):
	if errors.size() < 20:
		errors.append(message)
		print("PRESS ALBUM ERROR ", message)


func _check(claim, result):
	checks.append({"claim": claim, "passed": result})
	print("SHOWCASE CHECK ", claim, " ", result)


func _finish(elapsed):
	var ok = checks.all(func(item): return item.passed)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	if not receipt:
		quit(1)
		return
	var pack = OS.get_executable_path().get_base_dir() + "/Orison.pck"
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_press_album",
		"scope": "Packaged reader and club browse. No city, purchase or network session.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path),
			"pack": FileAccess.get_sha256(pack)},
		"headless": headless, "pictures": pictures, "errors": errors, "checks": checks,
		"elapsed_ms": elapsed, "status": "PASS" if ok else "FAIL"
	}, "  "))
	receipt.close()
	quit(0 if ok else 1)
