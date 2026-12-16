extends "v4_newsroom.gd"
## Run open_fixture.py against an empty test profile. Same venues and receipt
## checks as v4_newsroom, but join without an invite and work from the public bill.


func sign_in(city):
	var view = city.get_viewport()
	var bill = city.bill
	await tap(view, KEY_F4)
	await tap(view, KEY_8)
	verify(bill.menu and bill.input_ip and bill.open_form, "F4 then 8 offers Open House")
	if not bill.open_form:
		return false
	# A release may suggest a public host. Empty the field using the normal
	# edit controls. Never confirm an address outside this rehearsal.
	for i in bill.marquee.host.length():
		await send_key(view, KEY_BACKSPACE, true)
		await send_key(view, KEY_BACKSPACE, false)
	if not bill.marquee.host.is_empty():
		verify(false, "local rehearsal address only")
		return false
	var enter = InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	view.push_input(enter, true)
	var band = city.stand
	if not band.dedicated or not band.jam.open_house:
		verify(false, "Enter started Open House")
		return false
	# Both cities share user://. Separate the guest identity synchronously,
	# before the first club poll can generate or load the profile key.
	if city == sun:
		band.jam.key_file = "user://sun_open_house.key"
	await send_key(view, KEY_ENTER, false)
	var live = await until(func(): return bill.marquee.ready(bill), 10.)
	verify(live and band.jam.host_ip == "127.0.0.1" and not bill.menu, "public loopback seat")
	return live


func _pad_event(view, button):
	for down in [true, false]:
		var event = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = down
		view.push_input(event, true)
		await process_frame
	await create_timer(.29).timeout


# Inherited filing, printing and preview-fold stages all use the d-pad.
func tap(view, k):
	if k in [KEY_J, KEY_K]:
		if view == panel and sun.stand.jam.where == "bar":
			verify("Left / right" not in sun.bill.cues.text or not sun.bill.cues.visible,
				"critic is not prompted to change shows with the filing controls")
		await _pad_event(view, JOY_BUTTON_DPAD_RIGHT if k == KEY_J else JOY_BUTTON_DPAD_LEFT)
	else:
		await super.tap(view, k)


func _board(city):
	var bill = city.bill
	return (bill.marquee.showing and bill.marquee.ready(bill) and not bill.marquee.gigs.page
		and not city.errands.bag.visible and not city.press.active() and not paused)


func _clean(label):
	for city in [demo, sun]:
		var jam = city.stand.jam
		verify(jam.net and jam.seat and not jam.social_key and not jam.queued_chorus
			and jam.social.size() == 32 and not jam.social[7] and not city.bill.marquee.waiting
			and jam.sets.mine < 0, label + " stays out of Street Chorus and Sit In")
	verify(before == [_personal(demo), _personal(sun)], label + " leaves private accounts intact")


func _commission():
	if not await _meet():
		return false
	verify(a.social[4] == 2 and b.social[4] == 2, "two public neighbours on both bills")
	verify(not demo.stand.selected and demo.bill.newsroom.candidates(demo.stand) == [b.seat],
		"one eligible guest without manual selection")
	await _pad_event(panel, JOY_BUTTON_LEFT_STICK)
	await tap(root, KEY_HOME)
	var ready = _board(demo) and _board(sun)
	verify(ready, "critic already on L3 and editor on Home")
	if not ready:
		return false
	var pitch = demo.bill.newsroom.line(demo.bill, true, false)
	verify(("Ask seat %d" % b.seat) in pitch, "editor sees only the intended seat")
	await together("newsroom-public-bills")
	await _pad_event(root, JOY_BUTTON_Y)
	var pending = await until(func(): return _assigned(a.PITCH), 4.)
	var invite = sun.bill.newsroom.line(sun.bill, true, true)
	observations["invite"] = invite
	verify(pending and _board(sun) and not demo.bill.marquee.showing
		and "Y Join" in invite and "X Decline" in invite and ("Seat %d" % a.seat) in invite,
		"Y sends a live invitation to the open guest bill")
	if not pending:
		return false
	await together("newsroom-public-invitation")
	_clean("offering")
	await _pad_event(panel, JOY_BUTTON_Y)
	var joined = await until(func(): return _assigned(a.PRESS), 4.)
	verify(joined and not sun.bill.marquee.showing and not a.gift_item and not b.gift_item
		and _unpaid(), "guest Y accepts and returns both reporters to the street")
	_clean("accepting")
	return joined


func _read(city, label):
	var view = city.get_viewport()
	var other = sun if city == demo else demo
	var bill = city.bill
	if city == demo:
		await tap(view, KEY_HOME)
	else:
		await _pad_event(view, JOY_BUTTON_LEFT_STICK)
	var cue = bill.newsroom.line(bill, true, true)
	verify(_board(city) and "X Read" in cue, label + " offered X after timed card was folded")
	if not _board(city):
		return []
	await _pad_event(view, JOY_BUTTON_X)
	var reader = city.press.reader
	var active = await until(func(): return reader.paper_id == "night" and paused, 3.)
	verify(active and not bill.marquee.showing and not other.press.active(),
		label + " X opens only own joint paper")
	if not active:
		return []
	var seen = []
	for headline in [PENNIES, ENCORE]:
		if headline in reader.page_text.to_upper():
			seen.append(headline)
	observations[label] = seen
	verify(seen == [PENNIES, ENCORE], label + " reads the two reports filed on d-pad")
	await together("newsroom-public-" + label)
	await _pad_event(view, JOY_BUTTON_B)
	verify(not paused and not city.press.active() and not bill.marquee.showing
		and not city.errands.bag.visible and not bill.menu, label + " B folds back to play")
	_clean(label)
	return seen


func _return_critic():
	# Reconnect and cooldown are covered on the private route. Here check
	# that neither public client remains in a modal or joined another game.
	_clean("return")
	verify(_copy(a) and _copy(b), "both public members keep one paid copy")
	verify(await until(func(): return _met(false), 3.), "back in control at EXTRA")


func _save_checks():
	var source = {
		"probe": FileAccess.get_sha256(get_script().resource_path),
		"pack": FileAccess.get_sha256(OS.get_executable_path().get_base_dir() + "/Orison.pck")
	}
	var support = ["v4_walk", "v4_city_pair", "v4_second_city", "v4_enamel", "v4_newsroom"]
	for file in support:
		source[file] = FileAccess.get_sha256(folder + "/" + file + ".gd")
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_open_newsroom",
		"scope": "Two public loopback seats, one SceneTree. Staged entrances and live pad inputs.",
		"source": source, "checks": checks, "measurements": observations,
		"status": "PASS" if not failures else "FAIL"
	}, "  "))
	receipt.close()
