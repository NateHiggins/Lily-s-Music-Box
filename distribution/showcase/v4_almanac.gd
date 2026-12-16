extends "v4_walk.gd"
## Packaged solo Daybook. Only the date selector is substituted after the
## live-clock check. Keep the sky clock, movement, input, audio and saves real.
const Score = preload("res://showcase/v4/outing_score.gd")
const Daily = preload("res://showcase/v4/daily.gd")
const CIRCUIT = [0, 3, 2, 1, 4, 5, 3, 1, 4, 0, 3, 2, 1, 4, 5, 1, 3]
const MONTH_LENGTHS = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const KEYS = [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]


class TestDaybook:
	extends "res://showcase/v4/daybook.gd"
	var edition = 0

	func day(_d):
		return edition


var calendar = TestDaybook.new()
var card
var roof_dates = {}
var metrics = {}


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810.):
		verify(false, "city ready")
		_finish()
		return
	await _book()
	await press(KEY_1)
	card = demo.bill.daily
	verify(
		demo.table.mode == Table.SOLO and not demo.bill.menu and not demo.negative.visible
		and not demo.table.net and not demo.stand.jam.net and demo.district() == "roof",
		"solo roof via 1 without a network socket"
	)
	verify(await until(_live_date, 4.), "live roof sky and page agree with local civil time")
	metrics.live_sky = demo.preview_clock.local_datetime()
	_year()
	if not failures:
		demo.daybook = calendar
		calendar.start(demo)
		await _select(0)
		await _approach()
	if not failures:
		await _duet()
	if not failures:
		await _album()
	if not failures:
		await _roof_survey()
	if not failures:
		await _seasons()
	verify(not demo.table.net and not demo.stand.jam.net, "no multiplayer connection opened")
	_finish()


func _book():
	var card_menu = demo.pause_card
	var guide = demo.park_guide
	verify(guide.pages.size() == 36 and not guide.visible and not paused, "park book ready")
	await press(KEY_SLASH)
	verify(guide.is_visible_in_tree() and paused and not card_menu.stack.visible, "open from menu")
	if not guide.visible:
		return
	var original = root.size
	root.size = Vector2i(960, 540)
	await process_frame
	await process_frame
	await shot("guide-small")
	for i in guide.pages.size():
		var leaf = guide.pages[i]
		var readable = leaf.size() == 5
		for row in leaf.slice(1):
			readable = readable and row.size() == 4 and not row[0].is_empty()
			for line in row.slice(2):
				var width = ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
				readable = readable and width <= 605.
		verify(guide.page == i and readable, "four short signs on page %d" % (i+1))
		if i == 1:
			root.size = Vector2i(1600, 720)
			await process_frame
			await process_frame
		if i in [2, 9, 14, 28, 30, 33]:
			await shot("guide-%02d" % (i+1))
		await _book_key(KEY_RIGHT)
	verify(guide.page == 0, "book wraps")
	await _book_key(KEY_3)
	verify(guide.page == 12, "jump to town")
	await _book_key(KEY_ESCAPE)
	verify(not paused and demo.bill.menu and not guide.visible, "close to menu")
	root.size = original
	demo.show_pause_menu()
	guide.button.pressed.emit()
	await process_frame
	verify(guide.visible and paused, "pause button opens book")
	var key = InputEventJoypadButton.new()
	key.button_index = JOY_BUTTON_DPAD_LEFT
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await process_frame
	verify(guide.page == 11 and guide.pad, "D-pad turns page")
	await _book_key(KEY_ESCAPE)
	verify(paused and not guide.visible and card_menu.stack.visible, "back to pause")
	card_menu.dismiss()
	await process_frame
	verify(not paused and not card_menu.visible, "resume after reading")


func _book_key(code):
	for down in [true,false]:
		var key = InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await process_frame


func _live_date():
	var now = Time.get_datetime_dict_from_system()
	var today = mini(28, now.day) if now.month == 2 else now.day
	var sky = demo.preview_clock.local_datetime()
	var minute = now.hour * 60. + now.minute + now.second / 60.
	return (
		not card.page.is_empty() and card.day == TestDaybook.index_for(now.month, now.day)
		and card.page.month == now.month and card.page.date == today
		and sky.month == now.month and sky.day == today
		and absf(demo.preview_clock.minute_of_day() - minute) < .15
	)


func _year():
	var stops = JSON.parse_string(FileAccess.get_file_as_string(Score.STOPS))
	var counts = [0, 0, 0, 0, 0, 0]
	var tunes = {}
	var locations = {}
	var chapters = {}
	var stories = {}
	var valid = true
	var month = 11
	var date = 10
	for day in 365:
		var page = Score.page(day)
		var district = CIRCUIT[day % CIRCUIT.size()]
		var row = stops[district][counts[district] % stops[district].size()]
		var notes = Daily.phrase(day)
		counts[district] += 1
		if not (
			page.month == month and page.date == date and page.place == district
			and page.spot == row.spot and not page.spot.strip_edges().is_empty()
			and page.lead == row.lead and page.lead.length() in range(1, 61)
			and page.invitation == row.invitation and page.invitation.length() in range(1, 65)
			and page.target == Vector3(row.target[0], row.target[1], row.target[2])
			and page.target.is_finite() and page.radius == row.radius and page.radius > .78
			and not page.chapter.is_empty() and page.story.length() in range(1, 69)
			and notes.size() == 8 and notes.all(func(n): return n is int and n in [0, 1, 2, 3])
		):
			print("BAD PAGE ", day, " ", page)
			valid = false
		if district == 0 and not roof_dates.has(page.spot):
			roof_dates[page.spot] = day
		tunes[str(notes)] = true
		locations[page.spot] = true
		if not chapters.has(page.chapter):
			chapters[page.chapter] = {}
		chapters[page.chapter][page.story] = true
		stories[page.story] = true
		date += 1
		if date > MONTH_LENGTHS[month - 1]:
			month = 1 if month == 12 else month + 1
			date = 1
	verify(valid and date == 10 and month == 11, "365 civil dates, stops, ranges and eight notes")
	verify(tunes.size() == 365, "a different playable phrase every day")
	verify(locations.size() == 43 and roof_dates.size() == 6, "43 stops including six on the roof")
	verify(stories.size() == 48 and chapters.size() == 12
		and chapters.values().all(func(v): return v.size() == 4),
		"12 chapters with four weekly instalments each")
	metrics.visits = counts


func _select(index):
	calendar.edition = index
	verify(await until(func(): return card.day == index, 2.), "page " + str(index))
	await process_frame
	verify(card.notes == Daily.phrase(index), "live notes for page " + str(index))


func _approach():
	var page = card.page
	var roof = demo.world.adapter.root
	var scope = demo._scope.global_position
	verify(page.spot == "Telescope" and page.place == 0
		and page.target.distance_to(scope) < 1.5, "day zero is beside the real telescope")
	# Approach from the clear side of the telescope. Keep the city behind
	# the musician. The second mark lies just inside the duet radius.
	var start = Vector3(.72, 19.4, -8.)
	var face = roof.to_local(page.target + Vector3.UP * .77)
	await place(roof, start, face)
	await press(KEY_END)
	verify(card.showing and not card.arrival and not card.turn, "open on the approach")
	await shot("almanac_invitation")
	await press(KEY_END)
	var actor = card._actor
	var gap = demo.player.global_position - page.target
	verify(not card.showing and card.visiting and gap.length() >= 2. and gap.length() <= 3.
		and is_instance_valid(actor) and actor.is_visible_in_tree()
		and actor.global_position.distance_to(page.target) < .05
		and actor.global_basis.z.normalized().dot(gap.normalized()) > .9,
		"guest faces the player in full view after folding the card")
	await shot("almanac_guest")
	await walk_to(roof, Vector2(-.51, -8.68))
	aim(roof, face)
	await create_timer(.25).timeout
	var distance = demo.player.global_position.distance_to(page.target)
	metrics.approach_m = distance
	verify(demo.player.is_on_floor() and distance <= page.radius and card.arrival == 1
		and card.turn == 1 and is_instance_valid(actor) and actor.is_visible_in_tree(),
		"walk into the surveyed spot beside the visible musician")
	await shot("almanac_meeting")
	await press(KEY_END)
	verify(card.showing and not card.peer and card.step == 0 and not card.phase,
		"solo score opens at the first arrow")


func _arrow(pitch):
	var e = InputEventKey.new()
	e.keycode = KEYS[pitch]
	e.physical_keycode = e.keycode
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	var up = e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func _duet():
	_arrow((card.notes[0] + 1) % 4)
	await process_frame
	verify(card.turn == 1 and card.step == 0 and card._alert.begins_with("Try"),
		"wrong arrow invites a retry without consuming the first beat")
	await shot("almanac_retry")
	for i in range(0, 8, 2):
		var own = card.notes[i]
		var answer = card.notes[i + 1]
		_arrow(own)
		verify(card.showing and card.turn == 2 and card.step == i + 1,
			"played note " + str(i + 1))
		if failures:
			return
		_arrow(answer)
		verify(card.step == i + 1 and card.turn == 2, "cannot play for the guest")
		verify(await until(func(): return demo.bells[own].playing, .28), "player bell")
		if i == 0:
			await shot("almanac_answering")
		verify(await until(func(): return card.step == i + 2, 2.),
			"the guest answers without further input " + str(i + 2))
		var heard = await until(func(): return demo.bells[answer].playing, .28)
		verify(heard and card.turn == (1 if i < 6 else 0),
			"matching answer bell and handover " + str(i + 2))
		if failures:
			return
		await create_timer(.2).timeout
	verify(card.step == 8 and not card._stamped, "all eight notes before the postmark")
	await press(KEY_ENTER)
	verify(card.showing and card.phase == 5 and card._stamped, "Enter stamps a solo performance")
	await shot("almanac_stamped")
	await press(KEY_TAB)
	verify(card.reverse and not demo.errands.bag.visible, "today's activities on the reverse")
	await shot("almanac_across_town")
	await press(KEY_TAB)
	await press(KEY_ENTER)
	verify(not card.showing and card.phase == 5, "Enter folds a stamped card")


func _album():
	var saved = ConfigFile.new()
	var path = card._path
	verify(path.begins_with("user://") and saved.load(path) == OK
		and saved.get_value("marks", "0", 0) == 1 and not saved.has_section_key("marks", "1"),
		"album on disk contains the solo postmark for day zero only")
	var artist = weakref(card._actor)
	await _select(1)
	verify(card.page.spot == "Brass Orbit" and card.page.date == 11 and card.page.month == 11
		and not card._stamped and not card.flags and not card.arrival and not card.turn
		and not card.phase and not card.step and not card.visiting and not artist.get_ref(),
		"the new day retires the guest, clears the duet and leads to Brass Orbit")
	if not card.showing:
		await press(KEY_END)
	await shot("almanac_next_day")
	await _select(0)
	verify(card._stamped and not card.step and card._path == path
		and saved.load(path) == OK and saved.get_value("marks", "0", 0) == 1,
		"the original postmark survives a change of date")
	if card.showing:
		await press(KEY_END)


func _roof_survey():
	# Independent contact checks. Stage above each mark, then let the real
	# player fall to the deck. A page selector never moves the body itself.
	var deck = demo.world.adapter.root
	var marks = {}
	for spot in roof_dates:
		if roof_dates[spot] == 0:
			continue
		await _select(roof_dates[spot])
		var point = deck.to_local(card.page.target)
		await place(deck, point + Vector3.UP * .24, point + Vector3(0., 1., -2.))
		var feet = demo.player.global_position
		var error = feet.distance_to(card.page.target)
		marks[spot] = {"metres": error, "feet": str(feet)}
		verify(demo.district() == "roof" and demo.player.is_on_floor()
			and card.arrival == 1 and error <= card.page.radius,
			"player can stand at " + spot)
	metrics.roof = marks


func _seasons():
	var Catalogue = preload("res://showcase/programme.gd")
	var venue = demo.parked_bar
	var box = venue.post.jukebox
	var counter = venue.post.resident_hall.counter
	var prior = []
	for month in range(1, 13):
		calendar.edition = TestDaybook.index_for(month, 11)
		await process_frame
		await process_frame
		var expected = Catalogue.calendar(demo.programme, {"month": month, "year": 1929})
		var title = box.cabinet._jukebox_catalog[expected.records[0]].title
		verify(venue.show_id == expected.performance and demo.programme.performance == venue.show_id
			and box.tracks == expected.records and counter.tracks == expected.records
			and box.tracks != prior and box.tracks.size() == 8 and title in box.choices[0].text,
			"stage, jukebox and arcade change together in month %d" % month)
		prior = box.tracks.duplicate()
	# Let the record finish before applying the next bank.
	box._change_record(0)
	counter._play_record(0)
	calendar.edition = TestDaybook.index_for(1, 11)
	await process_frame
	await process_frame
	verify(box.tracks == prior and counter.tracks == prior and box.next_month and counter.next_month,
		"season change leaves both players on the current record")
	box._finished()
	counter._advance_record()
	verify(box.tracks == demo.programme.records and counter.tracks == demo.programme.records
		and box.current == 0 and counter.current == 0, "fresh shelf when the needle lifts")
	box._change_record(-1)
	counter._play_record(-1)


func _finish():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_almanac",
		"scope": "Solo calendar, live sky, six roof marks, eight-note duet and album on disk",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "metrics": metrics, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
	quit(failures)
