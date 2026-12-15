extends "v4_walk.gd"


## Reverse the controls. The live game plays Sun against a scripted Moon.
## Run with v4_walk.gd beside this file in an isolated test directory.
func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	await press(KEY_1)
	demo._finish_roof(false)
	await create_timer(6.5).timeout
	var h = demo.street_scene.house
	h.next_practice = 99999.
	h.enter(true)
	var sun = demo.table
	guest.save_path = ""
	verify(guest.start(Table.HOST, "", 32421, "127.0.0.1") == OK, "scripted Moon")
	guest.state.chapter = 8
	guest.minute = demo.preview_clock.position_minutes
	verify(sun.start(Table.GUEST, "127.0.0.1", 32421, "*", guest.invite) == OK, "play as Sun")
	verify(await until(func(): return sun.packet_count > 0, 5.), "receive table")
	if not failures:
		await answer(h, sun)
	guest.stop()
	_save_checks()
	quit(failures)


func answer(h, sun):
	var d = sun.line
	for i in 6:
		var loc = h.FLATS[i]
		var point = Vector3(loc[1], loc[0] * h.H + .09, -2.96)
		visit("orison", h.to_global(point + Vector3(1.05, 0, -.38)))
		guest.room = "line" + str(i)
		await place(h, point, point + Vector3(0, 1.2, -2.))
		verify(sun.joint_call() == i, "Sun at " + str(i))
		if failures:
			return
		guest.action = true
		await create_timer(.4).timeout
		await press(KEY_F7)
		verify(
			await until(func(): return d.ready == 3 and d.age > 0., 4.), "answer as Sun " + str(i)
		)
		if failures:
			return
		verify(demo.street_scene.hint.self_modulate.a == 0., "no solo prompt " + str(i))
		await shot("sun" + str(i))
		match i:
			0:
				await hold_key(true)
				await create_timer(.3).timeout
				for j in 3:
					guest.action = true
					await create_timer(1.).timeout
				await hold_key(false)
			1:
				for j in 2:
					guest.action = true
					await create_timer(.41).timeout
					await press(KEY_F7)
			2:
				guest.held = true
				await until(func(): return d.dial > .39, 3.)
				await hold_key(true)
				await until(func(): return d.dial > .61, 2.)
				guest.held = false
				await until(func(): return d.done, 2.)
				await hold_key(false)
			3:
				verify(
					(
						demo.sunday.playing
						and demo.rain.playing
						and demo.sunday.volume_db > demo.rain.volume_db
					),
					"record leads"
				)
				await until(func(): return d.dial > .39 and d.dial < .55, 4.)
				await press(KEY_F7)
				guest.held = true
				await until(func(): return d.progress > .76, 2.5)
				verify(
					demo.rain.volume_db > demo.sunday.volume_db and demo.rain.playing,
					"street takes over"
				)
				await until(func(): return d.done, 3.)
				guest.held = false
			4:
				for j in 3:
					await until(func(): return absf(d.dial - .5) < .055, 3.)
					await hold_key(true)
					await create_timer(.21).timeout
					await until(func(): return d.progress > .66 and d.progress < .86, 3.)
					guest.action = true
					await create_timer(.2).timeout
					await hold_key(false)
					await create_timer(.2).timeout
			5:
				await press(KEY_F7)
				guest.action = true
		verify(
			await until(func(): return h.reel.stage == "reply" and guest.line.done, 5.),
			"Sun personal reply " + str(i)
		)
		if failures:
			return
		verify(
			(
				not demo.street_scene.hint.is_visible_in_tree()
				and not demo.bill.cues.is_visible_in_tree()
				and not demo.rain.playing
				and not demo.sunday.playing
			),
			"clean reply " + str(i)
		)
		verify(
			h.reel.self_modulate.a == 0. and demo.bill.private_card(h.reel),
			"compact reply " + str(i)
		)
		await shot("reply" + str(i))
		guest.room = "answered"
		visitor[5] = i + 1
		await create_timer(.6).timeout
		verify(sun.state.cases == i, "Moon waits for Sun " + str(i))
		if h.reel.YES[i]:
			await press(KEY_RIGHT)
		await press(KEY_SPACE)
		verify(
			await until(func(): return h.open_case == i + 1 and sun.state.cases == i + 1, 4.),
			"shared answer " + str(i)
		)
		if failures:
			return
		verify(h.rings[i + 1].visible, "Sun cell " + str(i))
		verify(
			await until(
				func():
					return (
						demo.street_scene.hint.visible
						and not demo.street_scene.hint.text.is_empty()
						and not h.reel.visible
						and h.reel.self_modulate.a == 1.
					),
				1.
			),
			"restore venue after reply " + str(i)
		)
		verify(
			await until(
				func():
					return (
						demo.bill.cues.is_visible_in_tree()
						and demo.bill.cues.modulate.a > .5
						and demo.bill.cues.text != ""
					),
				2.
			),
			"walking captions return " + str(i)
		)
	verify(sun.state.purse == 18 and demo.personal == 6, "guest finished six")
	verify(not FileAccess.file_exists("user://v4_evening.cfg"), "guest never writes host purse")
