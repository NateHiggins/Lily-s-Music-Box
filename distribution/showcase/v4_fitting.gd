extends "v4_walk.gd"


## Boundary fittings using the existing casting room and an isolated profile.
func run() -> void:
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.get("ready_for_input") == true, 810):
		quit(3)
		return
	check_wardrobe()
	await press(KEY_F5)
	var room = demo.atelier
	verify(room.visible, "open from front menu")
	if room.visible:
		for i in demo.book.FORMS.size():
			room.look[0] = i
			room.fit()
			await process_frame
			await process_frame
			await shot("look%02d" % i)
		for i in 6:
			room.look = (
				[
					[30, 0, 6, 5, 5],
					[25, 7, 0, 4, 4],
					[5, 7, 6, 1, 2],
					[32, 0, 0, 2, 3],
					[17, 3, 3, 3, 0],
					[14, 6, 4, 0, 1]
				][i]
				. duplicate()
			)
			room.identity = i
			room.spin = .44 if i % 2 else -.32
			room.fit()
			await create_timer(.36).timeout
			await shot("fit" + str(i))
			verify(
				room.doll.actor.hands.size() == 2 and room.doll.actor.shoes.size() == 2,
				"attachments " + str(i)
			)
		await press(KEY_ESCAPE)
		await press(KEY_1)
		await press(KEY_F5)
		await press(KEY_UP)
		await press(KEY_RIGHT)
		await press(KEY_DOWN)
		await press(KEY_DOWN)
		await press(KEY_RIGHT)
		await press(KEY_DOWN)
		await press(KEY_LEFT)
		await press(KEY_DOWN)
		await press(KEY_RIGHT)
		await press(KEY_DOWN)
		await press(KEY_RIGHT)
		await press(KEY_ENTER)
		verify(
			not paused and demo.book.outfit == [4, 5, 1, 1, 1],
			"edit silhouette and costume independently"
		)
		demo.table.start(Table.HOST, "", 32426, "127.0.0.1")
		guest.start(Table.GUEST, "127.0.0.1", 32426, "*", demo.table.invite)
		visit("roof", demo.player.to_global(Vector3(0, 0, -2.6)))
		verify(
			await until(
				func(): return guest.packet_count > 0 and guest.partner_look == [4, 5, 1, 1, 1], 3.
			),
			"partner sees tailored cat"
		)
		await press(KEY_F5)
		await create_timer(.35).timeout
		verify(guest.away and guest.connected, "casting keeps partner online")
		await press(KEY_RIGHT)
		await press(KEY_ESCAPE)
		verify(guest.partner_look == [4, 5, 1, 1, 1] and not guest.away, "cancel is private")
		guest.stop()
	_save_checks()
	quit(failures)


func check_wardrobe():
	const Wardrobe = preload("res://showcase/v4/closet.gd")
	var keys = {}
	for i in Wardrobe.FORMS.size():
		var form = Wardrobe.FORMS[i]
		var gate = form[3]
		var profile = Wardrobe.new()
		profile.file = "user://fitting_probe.cfg"
		var look = [
			i,
			i % Wardrobe.HEIGHT.size(),
			i % Wardrobe.BUILD.size(),
			i % Wardrobe.CUT.size(),
			i % Wardrobe.TRIM.size()
		]
		var gender = i % Wardrobe.GENDER.size()
		var ok = (
			not keys.has(form[0])
			and gate >= 0
			and gate < Wardrobe.NEED.size()
			and form[2] >= 0
			and form[2] < Wardrobe.GROUP.size()
		)
		keys[form[0]] = true
		if gate:
			for other in range(1, Wardrobe.NEED.size()):
				if other != gate:
					profile.earned |= 1 << other
			ok = ok and not profile.apply(look, gender)
			profile.earned = 1
			profile.award(gate, true)
		ok = ok and profile.apply(look, gender)
		var restored = Wardrobe.new()
		restored.file = profile.file
		restored.load_profile()
		verify(
			(
				ok
				and restored.outfit == look
				and restored.gender == gender
				and restored.earned == (1 | (1 << gate))
			),
			"wardrobe " + form[1]
		)
