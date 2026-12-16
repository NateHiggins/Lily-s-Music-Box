extends "v4_fitting_visit.gd"
## Two private households in separate rendered worlds. Stage only locations,
## prize credits and buys. The club, visit, guest's E and save files are real.
const HOST_TOYS = ["duck", "bear", "pinwheel", "carousel", "lamp", "rocket", "crown", "train"]
const GUEST_TOYS = ["globe", "jack", "cat", "music_box"]
const CENTRE = Vector3(4.84, 11.77, -2.08)
const PLAYER = Vector3(4.84, 10.28, -3.60)
var pins = 0
var purses = []
var books = []
var displays = []


func printing():
	await create_timer(3.).timeout
	for city in [demo, sun]:
		city.street_scene.house.next_practice = 99999.
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	if FileAccess.file_exists(folder + "/honors"):
		pins = int(FileAccess.get_file_as_string(folder + "/honors").strip_edges())
		verify(pins == 31, "fixture requests all five club honors")
	verify(a.seat != b.seat and a.confirmed_id != b.confirmed_id, "two club identities")
	var owner = demo.midway_prizes.bank
	var visitor = sun.midway_prizes.bank
	verify(owner != visitor and owner.path != visitor.path, "separate ticket accounts")
	for city in [demo, sun]:
		var bank = city.midway_prizes.bank
		verify(bank.can_save and bank.path == city.book.file.get_basename() + "_tickets.cfg"
			and not bank.balance and bank.stock.is_empty(), "fresh ticket save per resident")
	if failures:
		return
	_stock_room(demo, HOST_TOYS, 9)
	_stock_room(sun, GUEST_TOYS, 5)
	if failures:
		return
	books = _files()
	for city in [demo, sun]:
		await enter_flat(city)
	verify(await until(_private_views, 6.), "no shared wall before invitation")
	if failures:
		return
	purses = _money()
	await _face_shelves(false)
	await _capture("own-rooms")
	await _visit()
	if not failures:
		await _admire()
	if not failures:
		await _pack(true)
	if not failures:
		await _pack(false)
	if not failures and pins:
		await _read_pins()
	if not failures:
		await _cancel()
	if not failures:
		await _visit()
	if not failures:
		await _disconnect()


func _stock_room(city, toys, wins):
	var kiosk = city.midway_prizes
	var balance = wins * 5
	for i in wins:
		kiosk.earn("¡Relevo!", 5)
	verify(kiosk.bank.balance == balance, "issued %d personal tickets" % balance)
	for toy in toys:
		balance -= kiosk.bank.LIST[toy][1]
		verify(kiosk.bank.buy(toy) and kiosk.bank.balance == balance, "bought " + toy)


func _money():
	return [a.coins, b.coins, demo.errands.pennies, sun.errands.pennies,
		demo.midway_prizes.bank.balance, sun.midway_prizes.bank.balance]


func _files():
	return [FileAccess.get_sha256(demo.midway_prizes.bank.path),
		FileAccess.get_sha256(sun.midway_prizes.bank.path)]


func _same_ids(items, expected):
	if items.size() != expected.size():
		return false
	for id in expected:
		if id not in items:
			return false
	return true


func _wall(city, toys, borrowed, count):
	var wall = city.midway_prizes.shelf
	return (is_instance_valid(wall) and wall.is_visible_in_tree() and wall.visiting == borrowed
		and wall.honors == count and _same_ids(wall.owned, toys))


func _own_guest():
	return _wall(sun, GUEST_TOYS, false, 0)


func _private_views():
	return (a.home and b.home and not a.shared and not b.shared and _own_guest()
		and _wall(demo, HOST_TOYS, false, pins))


func _shared_views(toys):
	return (a.shared and b.shared and _wall(demo, toys, false, pins)
		and _wall(sun, toys, true, pins))


func _face_shelves(sharing):
	for city in [demo, sun]:
		# Stay side by side during a visit so the other player never hides the toys.
		var offset = (-.77 if city == demo else .28) if sharing else 0.
		locate(city, city.street_scene.house, PLAYER + Vector3.RIGHT * offset)
	await create_timer(.32).timeout
	for city in [demo, sun]:
		look_from(city, city.street_scene.house.to_global(CENTRE))
	await create_timer(.22).timeout


func _capture(label):
	var shot_data = {"frame": label}
	for city in [demo, sun]:
		var wall = city.midway_prizes.shelf
		shot_data["host" if city == demo else "guest"] = {
			"items": wall.owned.duplicate(), "honors": wall.honors, "borrowed": wall.visiting
		}
	displays.append(shot_data)
	print("4B PRIZES ", shot_data)
	await together(label)


func _visit():
	await invite_at_gate()
	if failures:
		return
	await enter_flat(sun)
	verify(await until(func(): return b.home and not a.home and not b.shared and _own_guest(),
		5.), "early guest still sees only their own prizes")
	if failures:
		return
	await enter_flat(demo)
	verify(await until(func(): return _shared_views(HOST_TOYS), 6.),
		"host shelf and pins reach the visitor only after both arrive")
	if failures:
		return
	await _face_shelves(true)
	verify(_shared_views(HOST_TOYS) and _files() == books and _money() == purses,
		"looking at the same display leaves both households unchanged")


func _admire():
	var wall = sun.midway_prizes.shelf
	look_from(sun, wall.prize_at("duck"))
	verify(await until(func(): return wall.focus(sun.player) == "duck", 2.),
		"guest aims at the host's bath duck")
	if failures:
		return
	var cue = sun.bill.cues
	var can_ring = func():
		return cue.is_visible_in_tree() and "Ring" in cue.text and "Bath duck" in cue.text
	verify(await until(can_ring, 3.), "on-screen use hint beats visit status")
	var own = demo.midway_prizes
	var other = sun.midway_prizes
	var revisions = [own.bank.revision, other.bank.revision]
	await tap(panel, KEY_E)
	verify(not paused and not own.visible and not other.visible
		and not sun.street_scene.house.reel.visible, "guest E never opens a book or practice call")
	if failures:
		return
	var admired = func():
		return (own.notice.is_visible_in_tree() and other.notice.is_visible_in_tree()
			and "Bath duck" in own.notice.text and "Bath duck" in other.notice.text)
	verify(await until(admired, 3.), "the admiration reaches both players")
	verify(_shared_views(HOST_TOYS) and _files() == books and _money() == purses
		and revisions == [own.bank.revision, other.bank.revision],
		"admire spends nothing and writes neither prize book")
	if not failures:
		await _capture("admire-duck")


func _pack(hide_duck):
	# Run the real Pack/Show transaction without pausing both cities in this tree.
	var shown = HOST_TOYS.duplicate()
	if hide_duck:
		shown.erase("duck")
	var bank = demo.midway_prizes.bank
	verify(bank.use("duck") and bank.hidden.has("duck") == hide_duck,
		"host packs duck" if hide_duck else "host restores duck")
	verify(await until(func(): return _shared_views(shown), 4.),
		"the display changes live without a new visit")
	verify(_files()[1] == books[1] and _money() == purses
		and _same_ids(sun.midway_prizes.bank.room(), GUEST_TOYS),
		"visitor's save and both purses untouched")
	if hide_duck and not failures:
		await _capture("duck-packed")
	if not hide_duck:
		verify(_files() == books, "show restores the original saved collection")


func _read_pins():
	var wall = sun.midway_prizes.shelf
	var local = demo.midway_prizes.shelf
	for i in 5:
		verify(wall.honor_at(i) != Vector3.ZERO and wall.honor_at(i).is_equal_approx(
			local.honor_at(i)), "both worlds show pin %d at the same place" % i)
	if failures:
		return
	look_from(sun, wall.honor_at(4))
	var orbit = func():
		return wall.pin_focus(sun.player) == 4 and "Orbit" in sun.street_scene.house.shop.hint.text
	verify(await until(orbit, 2.), "guest reads the Brass Orbit honor")
	var cue = sun.bill.cues
	var can_read = func():
		return cue.is_visible_in_tree() and "See pin" in cue.text and "Orbit" in cue.text
	verify(await until(can_read, 3.), "the visible caption explains the pin")
	await tap(panel, KEY_E)
	verify("Brass Orbit" in sun.midway_prizes.notice.text
		and not sun.street_scene.house.reel.visible, "visitors can inspect a host pin")
	await _capture("honor-pins")


func _cancel():
	await tap(panel, KEY_N)
	verify(await until(func(): return not a.kind and not b.kind and _private_views(), 3.),
		"N ends sharing and restores both rooms")
	verify(_files() == books and _money() == purses, "ending a visit changes neither account")
	if not failures:
		await _face_shelves(false)
		await _capture("after-cancel")


func _disconnect():
	var start = Time.get_ticks_msec()
	demo.stand.clear()
	verify(await until(func(): return not b.shared and _own_guest(), 3.),
		"lost host restores guest prizes and removes all borrowed pins")
	print("4B PRIZE RESTORE ms ", Time.get_ticks_msec() - start)
	verify(_files() == books and _money().slice(1) == purses.slice(1),
		"no visitor account changes on disconnection")


func _save_checks():
	var sources = {"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")}
	for helper in ["v4_walk", "v4_city_pair", "v4_enamel", "v4_second_city", "v4_fitting_visit"]:
		sources[helper] = FileAccess.get_sha256(folder + "/" + helper + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_prize_visit",
		"scope": "Two rendered cities, staged purchases, real guest input and private club visits.",
		"source": sources, "displays": displays, "checks": checks,
		"honors_expected": pins, "status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
