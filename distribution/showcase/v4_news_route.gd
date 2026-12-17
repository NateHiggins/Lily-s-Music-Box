extends "v4_walk.gd"
## Solo purchases use the fresh profile and its starting three pennies.
## After restoring those receipts, stage a separate neighbour order on its own save.
const SATURDAY = "1928-12-22"
const SUNDAY = "1928-12-23"
const SLOT = 3
var news
var wallet
var coordinates
var stands_seen = []
var samples = []


func run() -> void:
	create_timer(990.).timeout.connect(_expired)
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.get("ready_for_input") == true, 810.), "playbill ready")
	if not failures:
		await press(KEY_1)
		verify(demo.table.mode == Table.SOLO and not demo.bill.menu, "solo")
		demo._finish_roof(false)
		verify(await until(_landed, 30.), "landed with the new press")
	if not failures:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		demo.street_scene.house.next_practice = 99999.
		coordinates = demo.street_scene.bar
		news = demo.press
		wallet = demo.errands
		_deadlines()
		await _evening(-2)
		_balance("fresh", 3, 0, false)
		verify(await until(func(): return _outlet("extra") != null, 10.), "street kiosk installed")
	if not failures:
		await _kiosk()
	if not failures:
		await _courts()
	if not failures:
		await _shop()
	if not failures:
		_restore_purchases()
	if not failures:
		await _client_order()
	Input.action_release("move_back")
	_save_checks()
	quit(1 if failures else 0)


func _landed():
	var road = demo.street_scene
	return road and road.phase == road.Phase.WALK and demo.get("press") != null


func _expired():
	verify(false, "timeout")
	_save_checks()
	quit(3)


func _deadlines():
	for paper in ["record", "speaker"]:
		var opening = 360 if paper == "record" else 1020
		verify(
			news.issue_at(paper, "1929-05-24", opening - 1) == "1929-05-23"
			and news.issue_at(paper, "1929-05-24", opening) == "1929-05-24"
			and news.issue_at(paper, "1928-11-10", opening - 1) == "",
			paper + " publication boundary"
		)


func _evening(offset):
	demo.preview_clock.seek(demo.concert_minute("pull_up_a_chair") + offset * 1440.)
	demo.refresh_weather()
	await create_timer(.56).timeout


func _outlet(id):
	if not news.stands:
		return null
	for site in news.stands.outlets:
		if site.id == id:
			return site
	return null


func _balance(label, pennies, copies, keepsake):
	var packed = wallet.owned.has(SLOT)
	samples.append({
		"step": label, "pennies": wallet.pennies, "keepsake": packed,
		"issues": news.archives.duplicate()
	})
	verify(
		wallet.pennies == pennies and news.archives.size() == copies and packed == keepsake,
		"%s: %d pennies, %d issues, Speaker item %s" % [label, pennies, copies, keepsake]
	)


func _pad(code):
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await create_timer(.32).timeout


func _aim_copy(site, paper):
	aim(coordinates, coordinates.to_local(site[paper]))
	if site.id.begins_with("court_"):
		var title = "Borough Record" if paper == "record" else "Loud Speaker"
		var price = "Buy 2" if paper == "record" else "Buy 1"
		var hint = news.hint(paper)
		verify(
			hint.begins_with(price) and title in hint and "23 Dec 1928" in hint
			and await until(
				func():
					var cues = demo.bill.cues
					return news.focus == paper and cues.visible and hint in cues.text,
				5.
			),
			site.id + " offer on screen: " + hint
		)
	else:
		await create_timer(.28).timeout
	if site.id.begins_with("court_"):
		if news.focus != paper:
			print("PRESS MISS ", site.id, " ", paper, " feet ", demo.player.global_position,
				" goal ", site.feet, " camera ", demo.player.camera.global_position,
				" target ", site[paper], " district ", demo.district(), " free ", news._free())
			await shot("news-miss-" + site.id + "-" + paper)
		# Aiming at the nameplate must work as well as aiming at the middle.
		aim(coordinates, coordinates.to_local(site[paper] + site.rack.global_basis.y * .17))
		await process_frame
		verify(await until(func(): return news.focus == paper, .7)
			and news.stands.target(demo.player.camera, site.zone) == paper,
			site.id + " masthead " + paper)
	verify(
		demo.district() == site.zone and news.focus == paper,
		site.id + " aimed at " + paper + ", resolved " + news.focus
	)


func _visit(site, capture = true):
	stands_seen.append(site.id)
	if not capture:
		await place(coordinates, coordinates.to_local(site.feet), coordinates.to_local(site.speaker))
		await _aim_copy(site, "speaker")
		await _aim_copy(site, "record")
		if site.id == "court_114_-122":
			await shot("news-" + site.id)
		return
	var centre = site.record.lerp(site.speaker, .5)
	await place(coordinates, coordinates.to_local(site.feet), coordinates.to_local(centre))
	if site.id != "arcade":
		aim(coordinates, coordinates.to_local(centre + Vector3.UP * .52))
		await create_timer(.24).timeout
		await shot("news-setting-" + site.id)
	await _aim_copy(site, "speaker")
	await shot("news-" + site.id)
	await _aim_copy(site, "record")


func _reading(paper, date, label):
	var reader = news.reader
	var headline = "Boulder Canyon Act" if paper == "record" else "Valves run low"
	var correct = (
		news.active() and reader.is_open() and reader.paper_id == paper and reader.date == date
		and reader.page_index == 0 and reader.page_count() >= 2
		and headline in reader.page_text and paper in reader.page_text.to_lower()
		and news.owns(paper, date) and news.latest(paper) == date
	)
	verify(not demo.gloves.visible, "only the paper hands are visible for " + label)
	verify(correct, label + " opens " + paper + " " + date)
	await shot("news-" + label)
	return correct


func _close(bag):
	await press(KEY_ESCAPE)
	verify(
		not news.active() and paused == bag and wallet.bag.visible == bag
		and (wallet.bag.focus == SLOT if bag else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED),
		"reader returns to " + ("same bag pocket" if bag else "world")
	)


func _kiosk():
	var kiosk = _outlet("extra")
	await _visit(kiosk)
	await shot("news-record-price")
	await press(KEY_E)
	_balance("Record sale", 1, 1, false)
	if not await _reading("record", SATURDAY, "record-front"):
		return
	var reader = news.reader
	var before = demo.player.global_position
	Input.action_press("move_back")
	await create_timer(.24).timeout
	Input.action_release("move_back")
	verify(demo.player.global_position.distance_to(before) < .05, "reading stops walking")
	await press(KEY_RIGHT)
	verify(reader.page_index == 1 and "Advertisements" in reader.page_text, "back page ads")
	await press(KEY_PLUS)
	verify(reader.zoom > 1., "zoom in")
	await press(KEY_END)
	verify(reader.scroll_y > 0. and is_equal_approx(reader.scroll_y, reader.max_scroll), "bottom")
	await shot("news-record-detail")
	await press(KEY_0)
	verify(is_equal_approx(reader.zoom, 1.), "restore scale")
	await _close(false)
	await _aim_copy(kiosk, "record")
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = root.get_visible_rect().size * .5
	click.pressed = true
	Input.parse_input_event(click)
	await process_frame
	click.pressed = false
	Input.parse_input_event(click)
	await process_frame
	_balance("same Record", 1, 1, false)
	if not await _reading("record", SATURDAY, "record-duplicate"):
		return
	await _close(false)
	var old_stamp = kiosk.dates[0].text
	await _evening(-1)
	verify(kiosk.dates[0].text != old_stamp, "physical issue date changed overnight")
	await _aim_copy(kiosk, "record")
	await press(KEY_E)
	verify(not news.active() and not news.owns("record", SUNDAY), "one penny cannot buy Record")
	_balance("declined", 1, 1, false)
	await shot("news-declined")
	if failures:
		return
	await _pocket(false)
	if not await _reading("record", SATURDAY, "record-from-bag"):
		return
	await _close(true)
	await press(KEY_I)
	await _regain()


func _pocket(pad):
	var bag = wallet.bag
	await press(KEY_I)
	verify(await until(func(): return bag.visible and bag.elapsed >= 1.4, 5.), "unpack")
	if not bag.visible:
		return
	for i in posmod(SLOT - bag.focus, 12):
		await press(KEY_RIGHT)
	verify(bag.focus == SLOT, "focus the newsprint pocket")
	await shot("news-bag-" + ("both" if pad else "record"))
	if pad:
		await _pad(JOY_BUTTON_X)
	else:
		await press(KEY_F)


func _regain():
	verify(
		await until(func(): return not wallet.bag.visible and not paused, 5.),
		"close the carpetbag"
	)
	var at = demo.player.global_position
	Input.action_press("move_back")
	await create_timer(.24).timeout
	Input.action_release("move_back")
	var moved = demo.player.global_position - at
	verify(
		Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Vector2(moved.x, moved.z).length() > .08,
		"recaptured and walking in " + demo.district()
	)


func _courts():
	var courts = []
	for site in news.stands.outlets:
		if site.zone == "street" and site.id != "extra":
			courts.append(site)
	verify(courts.size() == 16, "all sixteen street kiosks carry papers")
	if courts.size() <= 4:
		for site in courts:
			await _visit(site)
	else:
		# Capture at the corners, exercise both live offers at every other stand.
		for direction in [Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(-1, 0, -1)]:
			var farthest = courts.front()
			for site in courts:
				if site.feet.dot(direction) > farthest.feet.dot(direction):
					farthest = site
			courts.erase(farthest)
			await _visit(farthest)
		for site in courts:
			await _visit(site, false)
	_balance("window shopping", 1, 1, false)


func _shop():
	var hall = demo.parked_bar.post.resident_hall
	var shops = hall.shops
	await place(hall, Vector3(12., .06, 55.9), Vector3(7., 1.25, 55.9))
	verify(
		await until(func(): return demo.district() == "arcade" and _outlet("arcade") != null, 8.),
		"News & Cigars rack installed"
	)
	if failures:
		return
	await shot("news-setting-arcade")
	var kiosk = _outlet("arcade")
	await _visit(kiosk)
	await _aim_copy(kiosk, "speaker")
	await _pad(JOY_BUTTON_A)
	_balance("Speaker sale", 0, 2, true)
	if not await _reading("speaker", SUNDAY, "speaker-front"):
		return
	var reader = news.reader
	verify(reader.page_count() == 3, "Sunday supplement included")
	_sunday_riddle()
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _sunday_strip("news-paid-strip")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	verify(
		reader.page_index == 2 and "Sunday Picture Section" in reader.page_text
		and "College Point rehearses" in reader.page_text,
		"Sunday art loaded with its caption"
	)
	await shot("news-sunday-art")
	await _close(false)
	await _aim_copy(kiosk, "speaker")
	await press(KEY_E)
	if not await _reading("speaker", SUNDAY, "speaker-empty-purse"):
		return
	await _close(false)
	_balance("empty purse reread", 0, 2, true)
	await _pocket(true)
	if not await _reading("speaker", SUNDAY, "speaker-from-bag"):
		return
	await press(KEY_COMMA)
	if not await _reading("record", SATURDAY, "previous-issue"):
		return
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _reading("speaker", SUNDAY, "next-issue"):
		return
	await _kept_pages()
	await _close(true)
	await press(KEY_ENTER)
	await _regain()
	verify(wallet.selected == SLOT and is_instance_valid(wallet.held), "take the evening paper")
	await shot("news-in-hand")
	await place(shops, shops.to_local(kiosk.feet), shops.marks[SLOT].origin + Vector3.UP * .26)
	verify(shops.focus == SLOT and news.focus == "", "original punchboard wins its own aim")
	await press(KEY_E)
	verify(
		await until(func(): return shops.notes.has(SLOT) and not shops.kneel, 5.),
		"read the shop ledger"
	)
	verify(not news.active(), "punchboard never opens a newspaper")
	await shot("news-punchboard")
	_balance("ledger", 0, 2, true)


func _sunday_riddle():
	var text = news.reader.page_text
	verify("I am a cut across the grain" in text and "The Blue Note's west branch" in text,
		"December 23 question and December 22 answer printed together")


func _sunday_strip(label):
	var reader = news.reader
	var panels = reader._runs.filter(func(item): return item[0] is Dictionary and item[0].has("marks"))
	verify(reader.page_index == 1 and panels.size() == 3 and "Around the Stoop" in reader.page_text
		and "No. 7" in reader.page_text and "Just what I wanted." in reader.page_text,
		"December 23 strip and three illustrated panels")
	if panels.size() == 3:
		reader._scroll(panels[0][1].position.y - 80.)
		await shot(label)


func _kept_pages():
	# Temporary editions only. Keep all real purchases and save files unchanged.
	var reader = news.reader
	var copies = news.archives
	news.archives = [copies[0], "speaker:1929-02-30", copies[1]]
	var morning = news._edition(SATURDAY).record
	var evening = news._edition(SUNDAY).speaker
	var old_morning = morning.duplicate(true)
	var old_evening = evening.duplicate(true)
	morning.notice = {"body": "One shoe. Left."}
	evening.corner = {"headline": "Two steps", "body": "A shoe waits for its mate."}
	evening.riddle = {"ask": "What runs in pairs?", "answer": "The station clock."}
	evening.card = {"no": 7, "title": "Two of a kind", "residents": [
		{"name":"Left", "home":"Stairs", "hours":"Nine", "greeting":"Tap once.", "says":"After you."},
		{"name":"Right", "home":"Landing", "hours":"Ten", "greeting":"Tap twice.", "says":"No, after you."}
	]}
	await press(KEY_COMMA)
	verify(reader.date == SATURDAY and "One shoe. Left." in reader.page_text,
		"previous skips missing issue and prints notice")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(reader.date == SUNDAY and "Two steps" in reader.page_text
		and "What runs in pairs?" in reader.page_text and "Yesterday’s answer — The station clock." in reader.page_text,
		"next skips missing issue and keeps question and answer distinct")
	await press(KEY_RIGHT)
	verify("No. 07" in reader.page_text and "Tap once." in reader.page_text
		and "No, after you." in reader.page_text and "Advertisements" in reader.page_text
		and reader.page_count() == 3, "two residents share the back with ads and preserve Sunday pages")
	await shot("news-sample-card")
	verify(news.archives.size() == 3 and wallet.pennies == 0, "missing receipt retained and no charge")
	news.archives = copies
	news._edition(SATURDAY).record = old_morning
	news._edition(SUNDAY).speaker = old_evening


func _restore_purchases():
	# Neither the memory object nor the recipient shares any state with this run.
	var fresh = wallet.memory.get_script().new()
	fresh.save_path = wallet.memory.save_path
	var restored = {
		"pennies": -1, "owned": {}, "finished": {}, "client": "",
		"order": -1, "address": -1, "fetched": false
	}
	fresh.restore(restored)
	verify(
		fresh.previous != "" and restored.pennies == 0 and restored.owned.has(SLOT)
		and fresh.papers == ["record:" + SATURDAY, "speaker:" + SUNDAY],
		"primary save restores zero pennies, the evening item and exactly both dated copies"
	)
	samples.append({
		"step": "disk restore", "pennies": restored.pennies,
		"keepsake": restored.owned.has(SLOT), "issues": fresh.papers.duplicate()
	})


func _client_order():
	# Step out to dismiss the punchboard before returning to the same shop.
	var hall = demo.parked_bar.post.resident_hall
	await place(hall, Vector3(12., .06, 55.9), Vector3(7., 1.25, 55.9))
	var kiosk = _outlet("arcade")
	await place(coordinates, coordinates.to_local(kiosk.feet), coordinates.to_local(kiosk.speaker))
	# Stage a first conversation. Use the actual favour picker, wallet and counter.
	var original = {}
	for key in ["memory", "owned", "pennies", "selected", "nearby", "client", "address",
			"order", "fetched", "remaining", "toast"]:
		original[key] = wallet.get(key)
	wallet.memory = wallet.memory.get_script().new()
	wallet.memory.save_path = "user://news_client_order.json"
	news.archives = wallet.memory.papers
	wallet.pennies = 3
	wallet.owned = {}
	wallet.selected = -1
	wallet.nearby = "Peter Wren"
	wallet.visit()
	await _aim_copy(kiosk, "speaker")
	verify(
		wallet.order == SLOT and not wallet.fetched and news.hint("speaker").begins_with("Collect"),
		"neighbour requests the evening edition on account"
	)
	await press(KEY_E)
	verify(
		wallet.fetched and wallet.has_good(SLOT) and not news.active()
		and not news.owns("speaker", SUNDAY) and wallet.memory.papers.is_empty(),
		"client's copy is deliverable without opening or keeping it"
	)
	_balance("on account", 3, 0, false)
	for key in original:
		wallet.set(key, original[key])
	news.archives = wallet.memory.papers


func story_scope():
	return ["v4_news_route", "Staged approaches and dates, solo purchases, disk restore and isolated favour."]


func _save_checks():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var sources = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"parent": FileAccess.get_sha256(folder + "/v4_walk.gd"),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": story_scope()[0],
		"scope": story_scope()[1],
		"source": sources, "outlets": stands_seen, "balances": samples, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
