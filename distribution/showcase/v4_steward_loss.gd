extends "v4_steward.gd"
## Interrupt the primary client on each side of the commit boundary.
## The second connection stays live while the first is unable to read.
var original_id
var rejoined = 0


func duet():
	club_code = FileAccess.get_file_as_string(folder + "/invite")
	lead = demo.stand.jam
	original_id = lead.confirmed_id.duplicate()
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	sun_client = Guest.new()
	panel.add_child(sun_client)
	verify(sun_client.start(demo.orchestra, club_code), "independent second client")
	peer_clerk = sun_client.j
	sun_client.zone = "roof"
	sun_client.h.hide()
	sun_client.player.global_position = demo.player.global_transform * Vector3(1.4, 0., -3.6)
	verify(
		await until(func(): return demo.stand.actors.has(2) and peer_clerk.roster.has(1), 6.),
		"visible in both directions"
	)
	if not failures:
		await interrupted(false)
	if not failures:
		await interrupted(true)
	if not failures:
		verify(not lead.desk.recent, "old seats do not cross a connection boundary")
		await shifted(KEY_BRACKETLEFT)
		await shifted(KEY_BRACKETLEFT)
		verify(
			await until(func(): return lead.roster.has(2) and not lead.ticket, 3.),
			"one block and exactly one undo"
		)
		await create_timer(.45).timeout
		verify(lead.roster.has(2) and not lead.ticket, "no replay after undo")
		await shot("unblocked")
	peer_clerk.stop()


func confirm():
	var e = InputEventKey.new()
	e.keycode = KEY_Y
	e.physical_keycode = KEY_Y
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func interrupted(submitted):
	var first = lead
	var old = lead.seat
	var tag = "after" if submitted else "before"
	slip = lead.desk
	await shortcut()
	await press(KEY_DOWN)
	await press(KEY_ENTER)
	verify(
		slip.state == slip.REVIEW and slip.number == 2 and slip.subject == 1,
		tag + " • explicit review"
	)
	if failures:
		return
	# Stop just the city's automatic pump, leaving physics, rendering,
	# the other player, and the actual host running. No simulated receipt.
	demo.set_process(false)
	confirm()
	verify(
		slip.state == slip.POSTING and lead.command.size() == 10 and not lead.ticket,
		tag + " • report queued without a local block"
	)
	if submitted:
		var deadline = Time.get_ticks_msec() + 3000
		while not slip.in_flight and Time.get_ticks_msec() < deadline:
			demo.stand.update(demo, .10, false)
			if not slip.in_flight:
				await process_frame
		verify(slip.in_flight and lead.pending, "one live request in flight")
		verify(
			await until(
				func(): return peer_clerk.count == 2 and not peer_clerk.roster.has(old), 1.
			),
			"other musician separated before sender reads the receipt"
		)
		verify(not lead.ticket and not slip.result, "no invented confirmation")
	else:
		verify(not slip.in_flight and peer_clerk.roster.has(old), "cut before transmission")
	lead.net.disconnect_from_host()
	demo.set_process(true)
	verify(
		await until(func(): return demo.stand.can_redial() and peer_clerk.count == 1, 5.),
		tag + " • outage at the playbill"
	)
	verify(
		demo.bill.menu and demo.stand.jam.message.begins_with("Report unconfirmed"),
		tag + " • no success message"
	)
	await shot("loss_" + tag)
	verify(
		(
			first.command.is_empty()
			and not first.desk.recent
			and not is_instance_valid(first.desk.capture)
		),
		tag + " • no cached contacts, draft or active slip"
	)
	if failures:
		return
	await press(KEY_R)
	verify(
		await until(func(): return demo.stand.jam.seat > old and demo.stand.jam.latest >= 0, 6.),
		tag + " • rejoined by choice"
	)
	lead = demo.stand.jam
	verify(lead.confirmed_id == original_id, tag + " • same key")
	verify(
		not lead.desk.state and lead.command.is_empty() and not lead.desk.result,
		tag + " • the new connection starts without a draft or receipt"
	)
	if submitted:
		verify(
			lead.ticket > 0 and not lead.roster.has(2) and not peer_clerk.roster.has(lead.seat),
			"committed protection survives the missing receipt"
		)
	else:
		verify(
			await until(func(): return not lead.ticket and lead.roster.has(2), 3.),
			"unsent draft leaves no block"
		)
	await shot("back_" + tag)
	rejoined += 1


func _save_checks():
	var data = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_steward_loss",
		"scope":
		"One city, two loopback clients. Force network cut before send and before receipt.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"reconnections": rejoined,
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()
