extends "v4_sit_in.gd"
## Drop a real loopback connection, then accept the same part with a new seat.


func play_set():
	verify(await until(func(): return both(2, 1), 9.), "duet starts before disconnect")
	if failures:
		return
	await keyboard_part()
	var original = [a.instrument, a.pattern]
	var lost = b.seat
	var identity = b.confirmed_id
	sun.stand.clear()
	verify(await until(func(): return card(a, 2, 1, 1), 4.), "partner lost, stage stays live")
	if failures:
		return
	verify(a.sets.data[AISLE+2] <= 20 and a.sets.data[AISLE+23] == 0,
		"short timer and no solo progress")
	await together("waiting")
	var ok = sun.stand.begin(sun, false, "127.0.0.1", "", 29442, "*", true, {}, true)
	verify(ok == OK, "dial in again")
	b = sun.stand.jam
	b.key_file = "user://sun_open_house.key"
	verify(await until(func(): return card(b, 2, 1, 1) and b.sets.available(b) == b.sets.JOIN, 6.),
		"nearby returning player sees a vacancy")
	if failures:
		return
	verify(b.confirmed_id == identity and b.seat != lost and b.sets.mine < 0,
		"same profile, fresh seat, no forced enrollment")
	if not sun.bill.marquee.showing:
		await pad_press(JOY_BUTTON_LEFT_STICK)
	if not sun.bill.marquee.gigs.page:
		await pad_press(JOY_BUTTON_RIGHT_SHOULDER)
	verify(on_page(sun, true), "open the replacement invitation")
	await together("vacancy")
	await pad_press(JOY_BUTTON_A)
	verify(await until(func(): return both(2, 1), 4.), "controller fills the empty part")
	verify(original == [a.instrument, a.pattern], "surviving keyboard part preserved")
	if not failures:
		await super()
