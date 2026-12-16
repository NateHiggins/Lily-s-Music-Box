extends "v4_prize_visit.gd"
## Private gallery_fixture.py club. Two rendered seats, two independent TCP
## clients. Stage travel and ticket stock only. Use the game controls to host.
const Link = preload("res://showcase/v4/club.gd")
const PARTY = 0x80
const WAITING = 8
const COSTUMES = [[2, 4, 2, 1, 3], [4, 3, 3, 2, 1]]
const MARKS = [Vector3(2.88, 10.28, -5.76), Vector3(2.88, 10.28, -4.03)]
var extras = []
var inside = false
var states = []


func printing():
	await create_timer(3.).timeout
	for city in [demo, sun]:
		city.street_scene.house.next_practice = 99999.
	verify(FileAccess.file_exists(folder + "/honors"), "private gallery fixture")
	if failures or not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	await _furnish()
	if not failures:
		await _gather()
	for size in [2, 3, 4]:
		if not failures:
			await _invite_next(size)
	if not failures:
		await _arrive()
	if not failures:
		await _inspect()
	if not failures:
		await _depart()
	if failures:
		_record("failed")
		await together("parlour-failed")
	if process_frame.is_connected(_poll_extra):
		process_frame.disconnect(_poll_extra)
	for guest in extras:
		guest.stop()


func _furnish():
	pins = int(FileAccess.get_file_as_string(folder + "/honors").strip_edges())
	var left = demo.midway_prizes.bank
	var right = sun.midway_prizes.bank
	verify(
		(
			pins == 31 and left.path != right.path and left.can_save and right.can_save
			and not left.balance and not right.balance and left.stock.is_empty()
			and right.stock.is_empty() and a.coins == 4 and b.coins == 4
		),
		"two fresh prize books and club accounts"
	)
	if failures:
		return
	_stock_room(demo, HOST_TOYS, 9)
	_stock_room(sun, GUEST_TOYS, 5)
	books = _files()
	for city in [demo, sun]:
		await enter_flat(city)
	verify(await until(_private_views, 6.), "only the host sees all five pins")
	if failures:
		return
	var started = Time.get_ticks_msec()
	await purchase(demo)
	print("PARLOUR CLOCK ", Time.get_ticks_msec() - started, " ms, owned ", a.owned,
		" placed ", a.placed, " clock ", showing_clock(demo), " home ", a.home,
		" pending ", a.processing_order, " response ", a.notice)
	if failures:
		return
	base_height = height(demo)
	purses = _money()
	verify(not showing_clock(sun), "the guest has no clock")


func _all():
	return [a, b] + extras


func _poll_extra():
	var house = demo.street_scene.house
	for i in extras.size():
		var guest = extras[i]
		if not guest.net:
			continue
		var street = house.gate + Vector3((i * 2 - 1) * .64, .08, 3.44)
		guest.home = inside
		var place = "street"
		if inside:
			place = "flat" if guest.kind == guest.VISIT else "orison"
		var pose = [place, house.to_global(MARKS[i]) if inside else street, PI * (1 - i), false]
		guest.step(demo.get_process_delta_time(), pose, COSTUMES[i], 0.)


func _qualified():
	var ids = []
	var seats = []
	for link in _all():
		if not link.parlour_enabled or not link.seat or link.open_house or link.message:
			return false
		if link.seat in seats or link.confirmed_id.size() != 32 or link.confirmed_id in ids:
			return false
		ids.append(link.confirmed_id)
		seats.append(link.seat)
	return seats.size() == 4 and _actors(demo, _all()) and _actors(sun, _all())


func _actors(city, group, framed = false):
	var stand = city.stand
	if stand.actors.size() != group.size() - 1:
		return false
	for link in group:
		if link == stand.jam:
			continue
		var actor = stand.actors.get(link.seat)
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():
			return false
		if framed and not city.player.camera.is_position_in_frustum(actor.global_position + Vector3.UP):
			return false
	return true


func _gather():
	for city in [demo, sun]:
		var house = city.street_scene.house
		house.exit_house()
		var at = house.gate + Vector3(-.72 if city == demo else .72, .08, 2.14)
		locate(city, house, house.to_local(at))
	await face_each_other()
	var code = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	for i in 2:
		var guest = Link.new()
		guest.key_file = "user://parlour_guest_%d.key" % i
		extras.append(guest)
		verify(guest.connect_club("127.0.0.1", code) == OK, "private TCP guest %d" % i)
	process_frame.connect(_poll_extra)
	verify(
		await until(_qualified, 10.),
		"four distinct private seats negotiate parlours and meet at the street gate"
	)


func _shift_v():
	for down in [true, false]:
		var event = InputEventKey.new()
		event.keycode = KEY_V
		event.physical_keycode = KEY_V
		event.shift_pressed = true
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _visit_count(members, waiting = false):
	var item = PARTY | members.size() | (WAITING if waiting else 0)
	for link in members:
		if link.kind != link.VISIT or link.gift_item != item or not link.ticket:
			return false
		if link.direction != (1 if link == a else 2) or (link != a and link.partner != a.seat):
			return false
	return true


func _offered(size):
	var guest = _all()[size - 1]
	var offer = PARTY | size
	if (
		guest.kind != guest.INVITE or guest.direction != 2 or guest.gift_item != offer
		or guest.partner != a.seat or not guest.ticket or guest.shared
	):
		return false
	if size > 2:
		return _visit_count(_all().slice(0, size - 1), true)
	return (
		a.kind == a.INVITE and a.direction == 1 and a.gift_item == offer
		and a.ticket == guest.ticket and a.partner == guest.seat
	)


func _invite_next(size):
	var members = _all().slice(0, size)
	var guest = members.back()
	for i in 3:
		if demo.stand.selected == guest.seat:
			break
		await tap(root, KEY_BRACKETLEFT)
	verify(demo.stand.selected == guest.seat, "[ selects guest %d" % guest.seat)
	if failures:
		return
	await _shift_v()
	verify(
		await until(func(): return _offered(size), 4.),
		"Shift+V offers a group of %d without adding anyone before consent" % size
	)
	if failures:
		return
	_record("invite-%d" % size)
	if guest == b:
		await together("parlour-invitation")
		await tap(panel, KEY_Y)
	else:
		guest.control(KEY_Y, a.seat)
	verify(
		await until(func(): return _visit_count(members), 4.),
		"Y confirms the same group size of %d at each seat" % size
	)
	_record("accepted-%d" % size)


func _arrive():
	await enter_flat(sun)
	verify(
		await until(func(): return b.home and not a.home and not b.shared and _own_guest(), 5.),
		"first guest alone sees a private wall"
	)
	if failures:
		return
	inside = true
	await enter_flat(demo)
	var house = demo.street_scene.house
	locate(demo, house, Vector3(1.36, 10.29, -4.9))
	locate(sun, sun.street_scene.house, Vector3(4.4, 10.29, -4.9))
	await face_each_other()
	verify(
		await until(_full_room, 8.),
		"both cameras frame three guests, all four seats share the host's clock and exhibit"
	)
	if not failures:
		_record("four-in-4b")
		await together("parlour-four")


func _sharing(group, stop):
	if not _visit_count(group) or not positioned(demo, stop):
		return false
	for link in group:
		if not link.shared or link.ticket != a.ticket or link.room_pins != pins:
			return false
		if link != a and (
			link.room_owner != a.seat or link.decor != BIT or stop_of(link) != stop
			or not a.displayed_toys or link.borrowed_toys != a.displayed_toys
		):
			return false
		for other in group:
			if other != link and not link.roster.has(other.seat):
				return false
	return true


func _full_room():
	return (
		_sharing(_all(), NEUTRAL) and _shared_views(HOST_TOYS) and positioned(sun, NEUTRAL)
		and _actors(demo, _all(), true) and _actors(sun, _all(), true)
	)


func _inspect():
	await _face_shelves(true)
	await _capture("parlour-exhibit")
	await _admire()
	if failures:
		return
	await position_at_bed(demo)
	await position_at_bed(sun)
	verify(sun.arranger.hover == CLOCK, "visitor aims directly at host clock")
	if failures:
		return
	await check_guest()
	if failures:
		return
	await shift_clock(demo, HIGH)
	var moved = func(): return _sharing(_all(), HIGH) and positioned(sun, HIGH)
	verify(await until(moved, 6.), "host moves clock and all three visitors see the new height")
	if not failures:
		_record("moved-clock")
		await together("parlour-clock")


func _left_one():
	var group = [a] + extras
	return (
		_sharing(group, HIGH) and _actors(demo, group) and sun.stand.actors.is_empty()
		and not b.kind and not b.shared and b.room_owner == 0 and not showing_clock(sun)
		and _own_guest() and _wall(demo, HOST_TOYS, false, pins)
		and not a.roster.has(b.seat) and not extras[0].roster.has(b.seat)
		and not extras[1].roster.has(b.seat)
	)


func _apart():
	for link in _all():
		if (
			not link.seat or link.message or link.kind or link.direction or link.shared
			or link.room_owner != 0 or link.borrowed_toys or link.gallery_visit
		):
			return false
	return (
		_private_views() and positioned(demo, HIGH) and not showing_clock(sun)
		and demo.stand.actors.is_empty() and sun.stand.actors.is_empty()
	)


func _depart():
	var room = a.ticket
	await tap(panel, KEY_N)
	verify(
		await until(_left_one, 6.) and a.ticket == room,
		"N restores a guest's own 4B and leaves three together in the same parlour"
	)
	if failures:
		return
	_record("three-remain")
	await together("parlour-three")
	await tap(root, KEY_N)
	verify(
		await until(_apart, 6.),
		"host N ends the room for everyone without disconnecting any seat"
	)
	verify(
		_money() == purses and _files() == books and a.placed == BIT and not b.owned,
		"both private prize books, wallets and furniture ownership survive"
	)
	if not failures:
		_record("restored")
		await _face_shelves(false)
		await _capture("parlour-restored")
		verify(_apart(), "no borrowed wall returns after the next few snapshots")


func _record(label):
	var event = {"stage": label, "seats": []}
	for link in _all():
		event.seats.append({
			"seat": link.seat, "kind": link.kind, "item": link.gift_item,
			"owned": link.owned, "placed": link.placed, "message": link.message,
			"parlour": link.parlour_enabled, "shared": link.shared,
			"room_owner": link.room_owner, "clock": stop_of(link), "pins": link.room_pins,
			"roster": link.roster.keys(), "toys": link.borrowed_toys
		})
	states.append(event)
	print("PARLOUR ", event)


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for helper in [
		"v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel", "v4_fitting_visit",
		"v4_prize_visit"
	]:
		source[helper] = FileAccess.get_sha256(folder + "/" + helper + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(
		JSON.stringify(
			{
				"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
				"production_runtime": false, "suite": "v4_club_parlour",
				"scope": "Two rendered cities and two TCP guests. Staged travel and toy credits.",
				"source": source, "states": states, "displays": displays,
				"moves": samples, "checks": checks, "status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	receipt.close()
