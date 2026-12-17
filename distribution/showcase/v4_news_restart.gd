extends "v4_news_route.gd"

func story_scope():
	return ["v4_news_restart", "Fresh process with saved newspaper receipts and a later newsstand date."]


func run() -> void:
	create_timer(720.).timeout.connect(_expired)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 600.), "playbill ready")
	if not failures:
		await press(KEY_1)
		verify(demo.table.mode == Table.SOLO and not demo.bill.menu, "solo")
		demo._finish_roof(false)
		verify(await until(_landed, 30.), "landed after restart")
	if not failures:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		demo.street_scene.house.next_practice = 99999.
		news = demo.press
		wallet = demo.errands
		await _evening(4)
		_balance("cold start", 0, 2, true)
		verify(news.archives == ["record:" + SATURDAY, "speaker:" + SUNDAY], "exact purchase order")
		verify(news._stock.speaker > SUNDAY and news._stock.record > SUNDAY, "both stands have newer editions")
	if not failures:
		await _pocket(false)
		if await _reading("speaker", SUNDAY, "restored-sunday"):
			_sunday_riddle()
			await press(KEY_RIGHT)
			await _sunday_strip("news-restored-strip")
			await press(KEY_RIGHT)
			verify(news.reader.page_index == 2 and "College Point rehearses" in news.reader.page_text,
				"restored picture section belongs to the paid date")
			await _pad(JOY_BUTTON_LEFT_SHOULDER)
			await _reading("record", SATURDAY, "restored-saturday")
			await _close(true)
			await press(KEY_I)
			await _regain()
			_balance("all rereads free", 0, 2, true)
	Input.action_release("move_back")
	_save_checks()
	quit(1 if failures else 0)
