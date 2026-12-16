extends "v4_traffic_queue.gd"
## Stage separate ticket wins and street viewpoints. Both clients use their
## own Open House identity. Only Moon presses Light in the real prize book.
const SkyReward = preload("res://showcase/v4/prize_fireworks.gd")
const Tickets = preload("res://showcase/v4/ticket_book.gd")
const TITLE = "MidwaySky_star"
var starts = [0, 0]
var buyer
var watcher
var watcher_file = ""
var balances = []


func printing():
	buyer = demo.midway_prizes.bank
	watcher = sun.midway_prizes.bank
	for city in [demo, sun]:
		var road = city.world.period_traffic
		var x = -3.8 if city == demo else 3.8
		locate(city, road, Vector3(x, .1, 3.38))
		look_from(city, road.to_global(Vector3(-3.8, 37., 23.)))
		var bank = city.midway_prizes.bank
		verify(bank.can_save and bank.path == city.book.file.get_basename() + "_tickets.cfg"
			and not bank.balance and bank.stock.is_empty(), "fresh local ticket book")
	verify(buyer != watcher and buyer.path != watcher.path, "independent prize files")
	if failures or not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(a.open_house and b.open_house and a.seat > 0 and b.seat > 0 and a.seat != b.seat
		and a.confirmed_id != b.confirmed_id, "two Open House identities")
	verify(await until(_together, 12.), "neighbours on the same pavement")
	if failures:
		return
	metrics["owner"] = a.seat
	metrics["observer"] = b.seat
	for i in 2:
		var city = [demo, sun][i]
		city.skywatch.take_back(city)
		city.preview_clock.seek(1320.)
		city.child_entered_tree.connect(_count_sky.bind(i))
		city.midway_prizes.earn("Brass Orbit", 3)
	for city in [demo, sun]:
		var receipt = city.midway_prizes.notice
		verify(receipt.visible and receipt.position.y >= 64., "ticket receipt clears the club bill")
	# Give Sun a star too so an erroneous replay cost cannot be hidden by
	# an empty inventory. Buy through the persistent local ticket ledger.
	verify(buyer.buy("star") and buyer.buy("star") and buyer.balance == 1
		and buyer.stock.get("star") == 2, "Moon buys two gold stars for two tickets")
	verify(watcher.buy("star") and watcher.balance == 2 and watcher.stock.get("star") == 1,
		"Sun buys one gold star with a separate ticket")
	watcher_file = FileAccess.get_sha256(watcher.path)
	balances = _funds()
	if not failures:
		await _light(1)
	if not failures:
		await _compare_bursts()
	if not failures:
		await _mute_show()
	for i in 2:
		var city = [demo, sun][i]
		city.child_entered_tree.disconnect(_count_sky.bind(i))
	metrics["starts"] = starts
	if paused:
		await tap(root, KEY_ESCAPE)


func _together():
	return a.net and b.net and a.roster.has(b.seat) and b.roster.has(a.seat) and (
		a.where == "street" and b.where == "street" and not a.resting and not b.resting
		and demo.neighbourhood_walkers().size() == 1 and sun.neighbourhood_walkers().size() == 1
	)


func _count_sky(node, index):
	if node.get_script() == SkyReward:
		starts[index] += 1


func _funds():
	return [buyer.balance, watcher.balance, a.coins, b.coins,
		demo.errands.pennies, sun.errands.pennies]


func _check_books(remaining):
	var saved = Tickets.new()
	saved.restore(buyer.path)
	verify(saved.can_save and buyer.stock.get("star", 0) == remaining and saved.stock == buyer.stock
		and saved.balance == buyer.balance, "single local use saved with %d left" % remaining)
	verify(watcher.stock.get("star") == 1 and not watcher_file.is_empty()
		and FileAccess.get_sha256(watcher.path) == watcher_file and _funds() == balances,
		"viewing spends no tickets, prizes, coins or pennies")


func _light(remaining):
	var prizes = demo.midway_prizes
	await tap(root, KEY_INSERT)
	verify(paused and prizes.visible and prizes.open_air and not prizes.buying,
		"Insert opens My prizes outdoors")
	if failures:
		return
	if prizes.tab == 0:
		await tap(root, KEY_LEFT)
	verify(prizes.item() == "star" and prizes._action("star") == "Light",
		"Fireworks offers Light on Gold stars")
	if failures:
		return
	if remaining == 1:
		await shot("sky-prizes-pocket")
	await tap(root, KEY_ENTER)
	verify(not paused and not prizes.visible and demo.has_node(TITLE),
		"Enter spends one star and returns directly to the street")
	_check_books(remaining)
	await process_frame
	var show = demo.get_node_or_null(TITLE)
	if is_instance_valid(show):
		print("SKY sent ", a._sky_expiry, " now ", a.age, " pose ", show.global_position,
			" size ", show._radius, " feet ", demo.player.global_position,
			" view ", b.sky_received, " sender ", a._avenue_service)


func _batch(show):
	if not is_instance_valid(show):
		return null
	for node in show.get_children():
		if node is MultiMeshInstance3D and node.is_visible_in_tree() and node.multimesh:
			return node.multimesh
	return null


func _compare_bursts():
	var both = await until(func(): return (
		_batch(demo.get_node_or_null(TITLE)) and _batch(sun.get_node_or_null(TITLE))
	), 6.)
	verify(both, "both viewpoints draw the gold star")
	if not both:
		print("SKY missing batch ", starts, " link ", a.where, " ", b.where, " ", a.seat, " ", b.seat,
			" queued ", a._sky_request.size(), " received ", b.sky_received, " time ", b.age)
		return
	var local = demo.get_node(TITLE)
	var distant = sun.get_node(TITLE)
	var first = _batch(local)
	var other = _batch(distant)
	# _publish moves _cloud into the GPU batch and clears the scratch array.
	verify(first != other and first.use_custom_data and other.use_custom_data
		and first.instance_count == other.instance_count and first.instance_count > 500,
		"independent instanced clouds with all star trajectories")
	var position_gap = local.global_position.distance_to(distant.global_position)
	var yaw_gap = local._basis.x.angle_to(distant._basis.x)
	var pitch_gap = absf(asin(local._basis.z.y) - asin(distant._basis.z.y))
	var radius_gap = absf(local._radius - distant._radius)
	metrics["burst"] = {
		"position": str(local.global_position), "observer": str(distant.global_position),
		"metres": position_gap, "yaw": yaw_gap, "pitch": pitch_gap, "radius": local._radius,
		"radius_error": radius_gap, "instances": first.instance_count}
	print("SKY pose ", metrics.burst)
	verify(local.kind == "star" and distant.kind == "star" and local.get_viewport() == root
		and distant.get_viewport() == panel and starts == [1, 1], "one star in each world")
	verify(position_gap < .02 and yaw_gap <= .051 and pitch_gap <= .051 and radius_gap <= .101
		and local._basis.y.dot(distant._basis.y) > .995, "same sky position, direction and radius")
	verify(demo.player.camera.is_position_in_frustum(local.global_position)
		and sun.player.camera.is_position_in_frustum(distant.global_position),
		"visible from both pavement cameras")
	var worst = 0.
	var samples = 0
	var shot_taken = false
	var limit = Time.get_ticks_msec() + 11000
	while is_instance_valid(local) and is_instance_valid(distant) and Time.get_ticks_msec() < limit:
		worst = maxf(worst, absf(local._age - distant._age))
		samples += 1
		if not shot_taken and minf(local._age, distant._age) >= 1.65:
			metrics["capture_age"] = [local._age, distant._age]
			await shot("sky-prizes")
			var image = panel.get_texture().get_image()
			verify(image.save_jpg(folder + "/sky-prizes_guest.jpg", .93) == OK, "Sun burst frame")
			shot_taken = true
		await process_frame
	metrics["peak_age_error"] = worst
	metrics["samples"] = samples
	print("SKY sync ", worst, " seconds in ", samples, " frames")
	verify(shot_taken and samples > 2 and worst <= .55, "synchronised throughout shared burst")
	verify(await until(func(): return not demo.has_node(TITLE) and not sun.has_node(TITLE),
		6.) and starts == [1, 1], "both bursts retire without echo")
	_check_books(1)


func _mute_show():
	await create_timer(2.2).timeout
	verify(_together(), "both residents still live before local mute")
	await tap(panel, KEY_BRACKETLEFT)
	await tap(panel, KEY_BRACKETRIGHT)
	verify(sun.stand.selected == a.seat and b.muted.has(a.seat), "Sun mutes Moon with brackets")
	if failures:
		return
	var offer_before = a._sky_expiry
	await _light(0)
	if failures:
		return
	await create_timer(5.).timeout
	verify(a._sky_expiry > offer_before, "Moon offered the second launch to Open House")
	verify(a.net and b.net and b.roster.has(a.seat) and b.muted.has(a.seat)
		and starts == [2, 1] and not demo.has_node(TITLE) and not sun.has_node(TITLE),
		"second star local only while the connected observer is muted")
	await tap(panel, KEY_BRACKETRIGHT)
	verify(await until(_together, 6.), "Sun restores Moon without leaving")
	await create_timer(.7).timeout
	verify(starts == [2, 1] and not sun.has_node(TITLE), "unmuting does not replay old fireworks")
	_check_books(0)


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for file in ["v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel",
		"v4_shared_day", "v4_traffic_queue"]:
		source[file] = FileAccess.get_sha256(folder + "/" + file + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_sky_prizes",
		"scope": "Two rendered Open House cities. Staged tickets, purchases and pavement cameras.",
		"source": source, "metrics": metrics, "checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
