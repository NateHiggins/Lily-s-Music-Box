extends "v4_walk.gd"
## Fresh solo profile. Approach each counter in the aisle, then use the
## viewport's ordinary keys and pad events. Aim is staged for the moths.
## Both clocks, the record player, hit tests and ticket book remain live.

const NEEDLE = "Needle Drop"
const HUNT = "Moth Hunt"
var hall
var counter
var bonus
var bank
var payouts = []
var expected = []
var earned = 0
var pennies = 0
var metrics = {"notes": [], "shots": [], "receipts": []}


func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(await until(func(): return demo.ready_for_input, 810.), "city ready")
	if not failures:
		await press(KEY_1)
		demo._finish_roof(false)
		await create_timer(8.).timeout
		demo.street_scene.house.next_practice = 99999.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hall = demo.parked_bar.post.resident_hall
		counter = hall.counter
		# Even on a regression, a shot can only land inside the disposable fixture.
		counter.postcard_folder = folder.path_join("unexpected-postcards")
		bank = demo.midway_prizes.bank
		pennies = demo.errands.pennies
		counter.tickets_won.connect(_record)
		verify(
			demo.table.mode == Table.SOLO and not bank.balance and bank.can_save,
			"fresh solo ticket book"
		)
		verify(pennies > 0 and _no_print(), "photo credit and empty print folder")
	if not failures:
		await _records()
	if not failures:
		await _photo()
	if not failures:
		var book = bank.get_script().new()
		book.restore(bank.path)
		verify(
			(
				book.can_save
				and book.balance == earned
				and earned == 12
				and book.best.get(NEEDLE) == 3
				and book.best.get(HUNT) == 3
			),
			"both best results and balance survive reload"
		)
		verify(_unchanged() and _no_print(), "no late award, print or extra charge")
	if failures and counter:
		print("SIDE FAILED ", counter.mode, " ", counter.guide.text, " awards ", payouts)
		await shot("ticket-side-failed")
	_finish()


func _record(machine, amount):
	payouts.append([machine, amount])


func _no_print():
	return (
		not counter.printing
		and counter.shutter == 0.
		and not DirAccess.dir_exists_absolute(counter.postcard_folder)
	)


func _unchanged():
	return payouts == expected and bank.balance == earned and demo.errands.pennies == pennies


func _enter(slot):
	var mark = hall.MARKS[slot]
	await place(hall, Vector3(14., .06, mark.z), mark + Vector3.UP * 1.31)
	verify(
		await until(func(): return hall.target == slot and hall._aim() == slot, 4.),
		"face " + hall.TITLES[slot]
	)
	if failures:
		return false
	verify(await until(func(): return counter.bonus != null, 3.), "bonus game fitted")
	if failures:
		return false
	bonus = counter.bonus
	await press(KEY_E)
	if slot == counter.PHOTO:
		pennies -= 1
	verify(
		counter.mode == slot and not bonus.active and _unchanged(),
		"ordinary counter entry at the posted price"
	)
	return not failures


func _leave():
	await press(KEY_ESCAPE)
	verify(counter.mode < 0 and not bonus.active and _unchanged(), "exit pays nothing")


# A synchronous press reaches the same viewport dispatch as a player's tap.
# It lets the hit check sample the exact frame we observed on the turntable.
func _tap(code, pad = false):
	var event
	if pad:
		event = InputEventJoypadButton.new()
		event.device = 5
		event.button_index = code
	else:
		event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	var release = event.duplicate()
	release.pressed = false
	root.push_input(release, true)


func _toggle(pad):
	_tap(JOY_BUTTON_X if pad else KEY_F, pad)
	await process_frame
	await process_frame


func _accept(pad):
	_tap(JOY_BUTTON_A if pad else KEY_ENTER, pad)


func _start(pad):
	await _toggle(pad)
	verify(
		(bonus.active and bonus.index == 0 and bonus.hits == 0 and _unchanged()
			and not demo.midway_prizes.notice.visible),
		("X" if pad else "F") + " starts a fresh challenge"
	)


func _cancel(pad):
	await _toggle(pad)
	verify(
		not bonus.active and counter.mode >= 0 and _unchanged() and _no_print(),
		("X" if pad else "F") + " cancels without paying"
	)


func _receipt(machine, amount):
	# A final double tap must not save a postcard or stop playback.
	_accept(false)
	if amount:
		earned += amount
		expected.append([machine, amount])
	await process_frame
	await process_frame
	var label = counter.guide.text
	metrics.receipts.append([machine, amount, label, bank.balance])
	print("SIDE RECEIPT ", metrics.receipts.back())
	verify(
		not bonus.active and not bonus.result.is_empty() and _unchanged(),
		"%s settles exactly %d tickets" % [machine, amount]
	)
	if amount:
		verify(
			("%d ticket" % amount) in label and bank.best.get(machine, 0) >= amount,
			"guide agrees with ticket book"
		)
	for i in 4:
		counter._refresh()
	await create_timer(.45).timeout
	verify(_unchanged() and _no_print(), "no duplicate on redraw or delayed shutter")


func _records():
	if not await _enter(counter.RECORDS):
		return
	await _listen()
	if failures:
		return
	await _start(true)
	for note in 2:
		if failures:
			return
		await _note(note, 2)
	if failures:
		return
	await _cancel(false)
	for score in [2, 5, 8]:
		if failures:
			return
		await _round(score)
	await _leave()


func _listen():
	var n = counter.tracks.size()
	verify(n >= 2, "at least two playable records")
	if failures:
		return
	var next = (counter.pick + 1) % n
	await press(KEY_DOWN)
	verify(counter.pick == next and not counter.music.playing, "Down picks without playing")
	await press(KEY_ENTER)
	verify(
		counter.current == next and counter.music.playing and counter.music.stream != null,
		"Enter starts the selected record"
	)
	if failures:
		return
	var start = counter.music.get_playback_position()
	verify(
		await until(func(): return counter.music.get_playback_position() > start + .1, 3.),
		"record playback advances"
	)
	metrics["track"] = counter.tracks[next]
	await shot("ticket-listen")
	_accept(true)
	await process_frame
	verify(counter.current < 0 and not counter.music.playing and _unchanged(), "A stops the record")
	if failures:
		return
	await press(KEY_ENTER)


func _round(score):
	await _start(score == 5)
	for note in 8:
		if failures:
			return
		await _note(note, score)
	if failures:
		return
	await _receipt(NEEDLE, {2: 1, 5: 2, 8: 3}[score])
	verify(
		counter.music.playing and counter.current == counter.pick, "record continues after result"
	)
	if score == 8:
		await shot("ticket-needle-win")


func _note(note, score):
	var previous = mini(note, score)
	verify(
		bonus.active and bonus.index == note and bonus.hits == previous and _unchanged(),
		"needle up for note %d" % (note + 1)
	)
	if failures:
		return
	var strike = note < score
	if strike:
		var near = func():
			return not bonus.active or bonus.index != note or bonus.seconds_to_hit() <= .01
		verify(
			(
				await until(near, 5.)
				and bonus.active
				and bonus.index == note
				and counter.music.playing
			),
			"record cue %d reaches the needle" % (note + 1)
		)
		if failures:
			return
		_accept(note % 2 == 1)
	# Silently letting the record pass must count as a miss.
	var settled = func(): return not bonus.active or bonus.index != note
	verify(await until(settled, 5.), "beat resolved in real time")
	metrics.notes.append([score, note, strike, bonus.hits, counter.music.get_playback_position()])
	verify(
		bonus.hits == previous + int(strike) and bonus.active == (note < 7),
		"only a timed press scores"
	)
	if not failures and note == 2 and score == 8:
		await shot("ticket-needle-live")


func _photo():
	if not await _enter(counter.PHOTO):
		return
	var style = counter.negative
	await press(KEY_RIGHT)
	verify(
		counter.negative == (style + 1) % counter.PRINTS.size() and _no_print(),
		"Right cycles the ordinary lens without saving"
	)
	if not failures:
		await _start(false)
	if not failures:
		await _expose(0, 1)
	if failures:
		return
	await _cancel(true)
	for score in 4:
		if failures:
			return
		await _hunt(score)
	if failures:
		return
	_tap(JOY_BUTTON_DPAD_LEFT, true)
	await process_frame
	verify(counter.negative == style and _no_print(), "ordinary lens controls restored")
	await _leave()


func _hunt(score):
	await _start(score % 2 == 0)
	for frame in 3:
		if failures:
			return
		await _expose(frame, score)
	if failures:
		return
	await _receipt(HUNT, score)
	if score == 3:
		await shot("ticket-hunt-win")


func _expose(frame, score):
	var previous = mini(frame, score)
	var hit = frame < score
	var camera = demo.player.camera
	await create_timer(.38).timeout
	verify(
		(
			bonus.active
			and bonus.index == frame
			and bonus.hits == previous
			and _unchanged()
			and _no_print()
		),
		"ready for moth %d" % (frame + 1)
	)
	if failures:
		return
	var point = bonus.target
	camera.look_at(point, Vector3.UP)
	verify(await until(func(): return bonus.ready_shot(), 1.5), "moth in the finder")
	if not hit:
		camera.rotate_y(.55)
		await process_frame
	if score == 3 and frame == 1:
		await shot("ticket-hunt-live")
	if score == 0 and frame == 0:
		await shot("ticket-hunt-miss")
	verify(bonus.ready_shot() == hit, "lens alignment decides the shot")
	if failures:
		return
	_accept((frame + score) % 2 == 1)
	var advanced = func(): return not bonus.active or bonus.index != frame
	verify(await until(advanced, 1.5), "one exposure used")
	metrics.shots.append([score, frame, hit, bonus.hits])
	verify(
		bonus.hits == previous + int(hit) and bonus.active == (frame < 2) and _no_print(),
		"only a framed moth counts and no postcard is saved"
	)


func _finish():
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	metrics["awards"] = payouts
	metrics["earned"] = earned
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_ticket_sides",
		"scope": "Solo. Staged approaches and camera aim. Live record, viewport input and wallet.",
		"source":
		{
			"probe": FileAccess.get_sha256(get_script().resource_path),
			"v4_walk.gd": FileAccess.get_sha256(folder + "/v4_walk.gd"),
			"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
		},
		"metrics": metrics,
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	receipt.store_string(JSON.stringify(report, "  "))
	receipt.close()
	quit(failures)
