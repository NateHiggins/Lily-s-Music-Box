extends "v4_enamel.gd"
## Run against a fresh radio_fixture and fresh APPDATA. Two full production
## clients share one SceneTree. Only the approaches to the venues are staged.
const PENNIES = "PENNIES PICKET THE PENNY ARCADE"
const ENCORE = "BAND CALLED BACK FOR THIRD ENCORE"

var before = []
var observations = {}


func _personal(city):
	return [city.errands.pennies, city.press.archives.duplicate(), city.errands.owned.duplicate()]


func _extra(city):
	for site in city.press.stands.outlets:
		if site.id == "extra":
			return site
	return {}


func _rack(city, offset):
	var site = _extra(city)
	var feet = site.feet + site.rack.global_basis.x.normalized() * offset
	var street = city.street_scene.bar
	locate(city, street, street.to_local(feet))


func _met(far):
	if not a.press_street() or not b.press_street() or demo.press.focus != "speaker":
		return false
	if not demo.stand.actors.has(b.seat) or not sun.stand.actors.has(a.seat):
		return false
	if not a.roster.has(b.seat) or not b.roster.has(a.seat):
		return false
	var gap = a.roster[b.seat][1].distance_to(demo.player.global_position)
	var reverse = b.roster[a.seat][1].distance_to(sun.player.global_position)
	if far:
		return minf(gap, reverse) > 4.2
	return maxf(gap, reverse) < 2.5 and sun.press.focus == "speaker"


func _meet(far = false):
	_rack(demo, -.83)
	_rack(sun, 4.75 if far else .83)
	await create_timer(.5).timeout
	for city in [demo, sun]:
		look_from(city, _extra(city).speaker)
	var ready = await until(func(): return _met(far), 6.)
	verify(ready, "only editor in reach at EXTRA" if far else "both aim at EXTRA Speaker")
	print("EXTRA ", demo.press.focus, " / ", sun.press.focus, " at ",
		demo.player.global_position, " / ", sun.player.global_position, " ", a.where, " ", b.where)
	return ready


func _assigned(kind):
	return (a.kind == kind and b.kind == kind and a.direction == 1 and b.direction == 2
		and a.partner == b.seat and b.partner == a.seat and a.ticket and a.ticket == b.ticket)


func _unpaid():
	return a.coins == 4 and b.coins == 4 and not a.archive and not b.archive


func _pitch():
	await tap(root, KEY_J)
	var sent = await until(func(): return _assigned(a.PITCH), 3.)
	verify(sent, "J pitches to the other reporter")
	if not sent:
		print("PITCH ", a.notice, " / ", b.notice, " ", a.kind, " ", b.kind)
	return sent


func _commission():
	if not await _meet(true):
		return false
	verify(not demo.stand.selected, "no selected player")
	await tap(root, KEY_J)
	await create_timer(.35).timeout
	verify(not a.direction and not b.direction and not demo.stand.selected,
		"J excludes a distant reporter")
	if failures or not await _meet():
		return false
	verify(not demo.stand.selected and not sun.stand.selected, "no manual selection at the rack")
	if not await _pitch():
		return false
	await together("newsroom-offer")
	await tap(panel, KEY_N)
	var off = await until(func(): return not a.direction and not b.direction, 3.)
	verify(off and _unpaid(), "declining clears both ends without a payout")
	if not off or not await _pitch():
		return false
	await tap(panel, KEY_Y)
	var joined = await until(func(): return _assigned(a.PRESS), 4.)
	verify(joined and not a.gift_item and not b.gift_item, "Y opens a blank assignment")
	return joined


func _file_stories():
	var street = demo.street_scene
	locate(demo, street.bar, street.gateway + Vector3.UP * .08)
	look_from(demo, street.bar.to_global(street.gateway + Vector3(0, 1.4, 5)))
	await create_timer(.5).timeout
	if not demo.bar_scene:
		street._enter()
	var other = sun.street_scene
	locate(sun, other.bar, Vector3(4.875, .11, 27.))
	look_from(sun, other.bar.to_global(Vector3(4.875, 1.55, 29.)))
	await create_timer(.5).timeout
	if not sun.bar_scene:
		other._enter()
	var inside = await until(func(): return a.where == "arcade" and b.where == "bar", 9.)
	verify(inside and _assigned(a.PRESS), "assignment survives two separate venue entries")
	if not inside:
		return false
	await together("newsroom-venues")
	await tap(root, KEY_K)
	var one = await until(func(): return a.gift_item == 2 and b.gift_item == 2, 4.)
	verify(one and _unpaid(), "K in Vantry files the penny revolt on both desks")
	if not one:
		return false
	var booking = sun.bar_scene.show_id
	await tap(panel, KEY_J)
	verify(sun.bar_scene.show_id == booking, "filing leaves the selected performance unchanged")
	var both = await until(func(): return a.gift_item == 6 and b.gift_item == 6, 4.)
	verify(both and _unpaid(), "J in Harukiya files the encore without paying early")
	if not both:
		return false
	await together("newsroom-filed")
	demo.bar_scene.post.encore.leave(true)
	sun.return_to_street(true)
	var outside = await until(func(): return a.where == "street" and b.where == "street", 9.)
	verify(outside, "both leave to print on the street")
	if not outside:
		return false
	await create_timer(.9).timeout
	return await _meet()


func _copy(jam):
	return not jam.direction and jam.coins == 6 and jam.archive == 2 and jam.edition == 6


func _preview(jam):
	return jam.paper_until > jam.age and is_finite(jam.paper_until) and jam.reading == 6


func _print_issue():
	await tap(panel, KEY_J)
	var paid = await until(func(): return _copy(a) and _copy(b), 4.)
	verify(paid, "critic prints one joint issue and both earn two club pennies")
	if not paid:
		print("PRINT ", a.notice, " / ", b.notice, " ", a.gift_item, " ", b.gift_item)
		return false
	observations["coins"] = [a.coins, b.coins]
	observations["archives"] = [a.archive, b.archive]
	verify(_preview(a) and _preview(b) and not paused, "both see the timed preview")
	await together("newsroom-preview")
	for city in [demo, sun]:
		verify(city.book.owns(43) and not city.book.owns(44), "inkpot earned, set still locked")
	await tap(root, KEY_K)
	verify(a.paper_until <= a.age and _preview(b), "editor folds only the editor preview")
	await tap(panel, KEY_K)
	verify(b.paper_until <= b.age and not demo.press.active() and not sun.press.active(),
		"critic folds preview without opening the full paper")
	return not paused


func _read(city, label):
	# A shared SceneTree pauses both cities. Read in turn while both clients tick.
	var other = sun if city == demo else demo
	var view = city.get_viewport()
	var reader = city.press.reader
	await tap(view, KEY_K)
	var opened = await until(func(): return city.press.active() and reader.paper_id == "night", 2.)
	verify(opened and paused and not other.press.active(), label + " opens own Night Edition")
	if not opened:
		return []
	var seen = []
	var text = reader.page_text.to_upper().replace("\n", " ")
	for title in [PENNIES, ENCORE]:
		if title in text:
			seen.append(title)
	verify(seen == [PENNIES, ENCORE], label + " reads both filed headlines")
	observations[label] = seen
	await together("newsroom-" + label)
	if city == demo:
		await tap(view, KEY_RIGHT)
		verify(reader.page_index == 1 and "A cent goes a long way" in reader.page_text
			and "An extra bar" in reader.page_text, "flip to both full stories")
		await shot("newsroom-back")
	verify(before == [_personal(demo), _personal(sun)], label + " stays off the private ledgers")
	await tap(view, KEY_K)
	verify(not paused and not city.press.active() and a.net and b.net, label + " folds and resumes")
	return seen


func _return_critic():
	var identity = b.confirmed_id.duplicate()
	var seat = b.seat
	sun.stand.clear()
	var left = await until(func(): return a.count == 1 and not demo.stand.actors.has(seat), 5.)
	verify(left, "critic disconnects")
	if not left or not await sign_in(sun):
		return
	b = sun.stand.jam
	verify(b.confirmed_id == identity and _copy(b), "same critic recovers the paid issue")
	if not await _meet():
		return
	await _read(sun, "returning-critic")
	if paused:
		return
	if not demo.stand.selected:
		await tap(root, KEY_BRACKETLEFT)
	verify(demo.stand.selected == b.seat, "select the rejoined critic")
	await tap(root, KEY_J)
	var cooling = await until(func(): return a.notice.contains("cooling"), 3.)
	verify(cooling and _copy(a) and _copy(b), "cooldown blocks a repeat commission and payout")
	await shot("newsroom-cooldown")


func printing():
	if not await sign_in(demo) or not await sign_in(sun):
		return
	a = demo.stand.jam
	b = sun.stand.jam
	verify(a.seat != b.seat and a.confirmed_id != b.confirmed_id, "two distinct club members")
	var installed = func(): return not _extra(demo).is_empty() and not _extra(sun).is_empty()
	var ready = await until(installed, 5.)
	verify(ready and _unpaid(), "fresh club and two installed newsstands")
	for city in [demo, sun]:
		verify(not city.book.owns(43) and not city.book.owns(44), "starts without press awards")
	before = [_personal(demo), _personal(sun)]
	if not ready or not await _commission() or not await _file_stories():
		return
	if not await _print_issue():
		return
	var first = await _read(demo, "editor")
	if not paused:
		var second = await _read(sun, "critic")
		verify(not first.is_empty() and first == second, "both readers agree")
	if not paused:
		await _return_critic()
	verify(before == [_personal(demo), _personal(sun)], "personal purses, bags and papers unchanged")


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	for file in ["v4_walk.gd", "v4_city_pair.gd", "v4_second_city.gd", "v4_enamel.gd"]:
		source[file] = FileAccess.get_sha256(folder + "/" + file)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_newsroom",
		"scope": "Two rendered cities in one SceneTree. Staged approaches, live club TCP.",
		"source": source, "checks": checks, "measurements": observations,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
