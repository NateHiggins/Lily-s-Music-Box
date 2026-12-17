extends "v4_fitting_visit.gd"
## Two isolated 4B homes. The fixture earned the original copies on the
## packaged server. All offers, consents and wall changes use viewport keys.
const START_A = [3, 3, 3, 3, 3]
const START_B = [2, 2, 2, 2, 2]
const GIVEN_A = [2, 3, 3, 3, 3]
const GIVEN_B = [3, 2, 2, 2, 2]
const FINAL_A = [2, 4, 2, 3, 3]
const FINAL_B = [3, 1, 3, 2, 2]
const GIVE = 60
const SWAP = 61
var wallets = []
var events = []


func _keyfile(seed_name, path):
	var bytes = FileAccess.get_file_as_bytes(folder + "/" + seed_name)
	if bytes.size() != 32 or FileAccess.file_exists(path):
		return false
	var file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(bytes)
	file.close()
	return FileAccess.get_file_as_bytes(path) == bytes


func printing():
	await create_timer(3.).timeout
	verify(
		(
			_keyfile("moon.seed", "user://v4_house.key")
			and _keyfile("sun.seed", "user://sun_club_house.key")
		),
		"fresh isolated private test keys"
	)
	if failures or not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(
		(
			a.seat != b.seat
			and a.confirmed_id != b.confirmed_id
			and not a.open_house
			and not b.open_house
		),
		"independent private club profiles"
	)
	verify(
		await until(func(): return _counts(START_A, START_B), 6.),
		"repeated honors gave both players five stacks"
	)
	if failures:
		return
	wallets = _purses()
	await _meet()
	if not failures:
		await _offers()
	if not failures:
		await _rooms()
	if not failures:
		await _reconnect()


func _counts(left, right):
	return (
		a.cards_ready
		and b.cards_ready
		and a.card_counts == PackedByteArray(left)
		and b.card_counts == PackedByteArray(right)
	)


func _purses():
	return [
		a.coins,
		b.coins,
		demo.errands.pennies,
		sun.errands.pennies,
		demo.midway_prizes.bank.balance,
		sun.midway_prizes.bank.balance,
		a.owned,
		b.owned,
		a.placed,
		b.placed
	]


func _record(label):
	var note = {
		"state": label,
		"host": Array(a.card_counts),
		"guest": Array(b.card_counts),
		"displays": [a.card_display, b.card_display],
		"views": [a.card_view, b.card_view],
		"pending": [a.kind, b.kind],
		"balances": _purses()
	}
	events.append(note)
	print("CARD VISIT ", note)
	verify(wallets == _purses(), label + " preserves purses, tickets and furniture")


func _kerb(city, x):
	var home = city.street_scene.house
	locate(city, home, home.to_local(home.gate + Vector3(x, .08, 2.14)))


func _meet():
	_kerb(demo, -.72)
	_kerb(sun, .72)
	await face_each_other()
	verify(
		await until(
			func(): return demo.stand.nearby.has(b.seat) and sun.stand.nearby.has(a.seat), 5.
		),
		"two players meet at the gate"
	)
	if demo.stand.selected != b.seat:
		await tap(root, KEY_BRACKETLEFT)
	verify(demo.stand.selected == b.seat, "selected the other resident")


func _pick_card(city, index):
	var view = city.get_viewport()
	var jam = city.stand.jam
	if not jam.shelf:
		await tap(view, KEY_F8)
		verify(jam.shelf and not jam.cards_open, "F8 opens the original furnishing shelf")
	if not jam.cards_open:
		await tap(view, KEY_TAB)
	verify(jam.shelf and jam.cards_open, "Tab opens the card album")
	if failures:
		return false
	for step in posmod(index - jam.card_item, 5):
		await tap(view, KEY_PERIOD)
	verify(jam.card_item == index, "selected card %d" % (index + 1))
	return not failures


func _put_away(city):
	if city.stand.jam.shelf:
		await tap(city.get_viewport(), KEY_F8)
	verify(not city.stand.jam.shelf, "closed collection")


func _clear_offer():
	return not a.direction and not b.direction and not a.kind and not b.kind


func _offer(index, kind, left, right):
	if not await _pick_card(demo, index):
		return false
	if kind != GIVE:
		await tap(root, KEY_F2)
		await tap(root, KEY_F2)
		verify(a.card_request == 1, "F2 selects a Paper Jam card as payment")
	await tap(root, KEY_F3)
	var pending = func():
		return (
			a.direction == 1
			and b.direction == 2
			and a.partner == b.seat
			and b.partner == a.seat
			and a.kind == kind
			and b.kind == kind
			and a.ticket
			and a.ticket == b.ticket
			and a.gift_item == index
			and b.gift_item == index
		)
	verify(await until(pending, 4.), "F3 sends the right offer to both players")
	verify(_counts(left, right), "no card changes before consent")
	_record("offer %d" % kind)
	return not failures


func _slip(city, expected):
	var jam = city.stand.jam
	var view = city.get_viewport()
	for down in [true, false]:
		var event = InputEventKey.new()
		event.keycode = KEY_F8
		event.physical_keycode = KEY_F8
		event.shift_pressed = true
		event.pressed = down
		view.push_input(event, true)
		await process_frame
	verify(await until(func(): return jam.shelf and jam.caption(0) == expected, 4.), expected)
	if failures:
		print("SLIP ACTUAL ", jam.caption(0), " ", jam.notice)
	else:
		await together("slip-" + str(events.size()))
	await _put_away(city)


func _offers():
	if not await _pick_card(demo, 0):
		return
	await tap(root, KEY_COMMA)
	verify(a.card_item == 4, "comma wraps back to Brass Orbit")
	await tap(root, KEY_PERIOD)
	verify(a.card_item == 0, "period wraps ahead to WYRM")
	await together("cards-shelf")
	if not await _offer(0, GIVE, START_A, START_B):
		return
	await tap(panel, KEY_N)
	verify(
		await until(_clear_offer, 4.) and _counts(START_A, START_B),
		"N refuses a gift without moving any copy"
	)
	if not await _offer(0, GIVE, START_A, START_B):
		return
	_kerb(sun, 6.4)
	verify(
		await until(_clear_offer, 5.) and _counts(START_A, START_B),
		"walking away cancels the offer"
	)
	if failures:
		return
	await _meet()
	if not await _offer(0, GIVE, START_A, START_B):
		return
	await tap(panel, KEY_Y)
	verify(
		await until(func(): return _clear_offer() and _counts(GIVEN_A, GIVEN_B), 4.),
		"Y delivers exactly one Wyrm card"
	)
	_record("gift delivered")
	if not await _offer(2, SWAP + 1, GIVEN_A, GIVEN_B):
		return
	await together("cards-swap")
	await tap(panel, KEY_Y)
	verify(
		await until(func(): return _clear_offer() and _counts(FINAL_A, FINAL_B), 4.),
		"Midway for Paper Jam changes both albums together"
	)
	_record("swap completed")
	await _slip(demo, "Last cards   •   Gave Lily’s Midway   •   Got Paper Jam")


func _visible(city):
	var frame = city.midway_prizes.card_frame
	return is_instance_valid(frame) and frame.is_visible_in_tree()


func _display(city, index):
	if not await _pick_card(city, index):
		return false
	var jam = city.stand.jam
	await tap(city.get_viewport(), KEY_ENTER)
	verify(
		await until(func(): return jam.card_display == index + 1 and _visible(city), 4.),
		"Enter puts the selected card on a physical wall in 4B"
	)
	await _put_away(city)
	return not failures


func _private_frames():
	return (
		a.home
		and b.home
		and not a.shared
		and not b.shared
		and _visible(demo)
		and _visible(sun)
		and a.card_display == 5
		and b.card_display == 1
		and _counts(FINAL_A, FINAL_B)
	)


func _wall_shot(label):
	for city in [demo, sun]:
		var frame = city.midway_prizes.card_frame
		if not is_instance_valid(frame):
			verify(false, label + " has a card frame")
			return
		look_from(city, frame.global_position)
	await process_frame
	for city in [demo, sun]:
		var frame = city.midway_prizes.card_frame
		verify(
			_visible(city) and city.player.camera.is_position_in_frustum(frame.global_position),
			label + " framed in both homes"
		)
	_record(label)
	await together(label)


func _rooms():
	for city in [demo, sun]:
		await enter_flat(city)
	verify(
		await until(func(): return a.home and b.home and a.voices == 4 and b.voices == 4, 5.),
		"both private apartments ready"
	)
	verify(
		not a.card_display and not b.card_display and not _visible(demo) and not _visible(sun),
		"no unearned display at arrival"
	)
	if failures or not await _display(sun, 0) or not await _display(demo, 4):
		return
	if not await _pick_card(demo, 4):
		return
	await tap(root, KEY_ENTER)
	verify(
		(
			await until(func(): return not a.card_display and not _visible(demo), 4.)
			and _counts(FINAL_A, FINAL_B)
		),
		"packing hides the frame without losing a copy"
	)
	await _put_away(demo)
	if failures or not await _display(demo, 4):
		return
	verify(_private_frames(), "Orbit and WYRM displayed in separate homes")
	if failures:
		return
	await _wall_shot("cards-private")
	await invite_at_gate()
	if failures:
		return
	await enter_flat(sun)
	verify(
		await until(
			func():
				return (
					b.home
					and not a.home
					and not b.shared
					and b.card_display == 1
					and _visible(sun)
				),
			5.
		),
		"early visitor keeps their own display"
	)
	await enter_flat(demo)
	var shared = func():
		return (
			a.shared
			and b.shared
			and b.card_view == 5
			and b.card_display == 1
			and _visible(demo)
			and _visible(sun)
			and _counts(FINAL_A, FINAL_B)
		)
	verify(await until(shared, 6.), "visitor sees host Orbit while keeping their own WYRM")
	if failures:
		return
	await _wall_shot("cards-shared")
	await tap(panel, KEY_N)
	verify(
		await until(
			func(): return _clear_offer() and _private_frames() and b.card_view != 5, 5.
		),
		"ending visit restores private displays and counts"
	)
	if not failures:
		await _wall_shot("cards-restored")


func _reconnect():
	var before = b.confirmed_id.duplicate()
	sun.stand.clear()
	await create_timer(.9).timeout
	if not await sign_in(sun):
		return
	b = sun.stand.jam
	verify(
		await until(_private_frames, 6.) and before == b.confirmed_id,
		"returning guest retains their received cards, trade and display"
	)
	_record("rejoined")
	await _slip(sun, "Last cards   •   Gave Paper Jam   •   Got Lily’s Midway")


func _save_checks():
	var sources = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for helper in [
		"v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel", "v4_fitting_visit"
	]:
		sources[helper] = FileAccess.get_sha256(folder + "/" + helper + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_card_visit",
				"scope": "Two club views, staged honors and places, real trade controls.",
				"source": sources,
				"events": events,
				"checks": checks,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
