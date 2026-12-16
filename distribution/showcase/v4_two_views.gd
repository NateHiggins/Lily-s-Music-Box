extends "v4_club.gd"
## Two independent connections and 3D worlds in a single lane process.
## The second client builds the real apartment, not the city or campaign.


class VisitorKey:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://visitor.key"


class Entry:
	extends Node
	var house = load("res://showcase/tenement.gd").new()


class Guest:
	extends Node3D
	var player = Node3D.new()
	var eye = Camera3D.new()
	var street_scene = Entry.new()
	var stand = load("res://showcase/v4/bandstand.gd").new()
	var model = load("res://showcase/v4/souvenir.gd").new()
	var book = {"outfit": [2, 3, 2, 1, 0]}
	var preview_clock = {"position_minutes": 1140.}
	var bill = {"signal_time": 0., "cues": {"pinned": false}}
	var orchestra
	var zone = "orison"
	var hold = false
	var h
	var j

	func district():
		return zone

	func start(city, code):
		orchestra = city
		add_child(player)
		player.add_child(eye)
		eye.position.y = 1.55
		eye.make_current()
		add_child(street_scene)
		h = street_scene.house
		street_scene.add_child(h)
		# The visitor doesn't install the street. Keep the detached exterior's
		# own freshly constructed child nodes together for teardown.
		own_unmounted(h.exterior)
		h.conductor = city
		h.position.y = -84.
		h.add_child(h.chime_player)
		h.add_child(h.cues_layer)
		h.cues_layer.add_child(h.reel)
		h.reel.hide()
		h.prepare_car()
		h.build()
		h.show()
		model.mount(h)
		add_child(stand)
		stand.dedicated = true
		j = VisitorKey.new()
		stand.jam = j
		for voice in 4:
			for note in 8:
				var audio = stand.Pit.make(stand, voice, note)
				audio.bus = "Music"
				stand.instruments.append(audio)
		sit(Vector3(2., 10.29, -3.15), Vector3(.18, 11.51, -3.15))
		return j.connect_club("127.0.0.1", code) == OK

	func sit(point, focus):
		zone = "orison"
		h.show()
		player.global_position = h.to_global(point)
		eye.look_at(h.to_global(focus))
		player.global_rotation.y = eye.global_rotation.y
		eye.rotation.y = 0.

	func _process(dt):
		if not j or not j.net:
			return
		bill.signal_time = maxf(0., bill.signal_time - dt)
		stand.update(self, dt, hold)
		if not hold:
			model.wind(dt, j.household())

	func own_unmounted(node):
		for field in node.get_property_list():
			if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var child = node.get(field.name)
				if (
					child is Node
					and child != node
					and not child.get_parent()
					and not child.is_inside_tree()
				):
					node.add_child(child)
					own_unmounted(child)

	func _exit_tree():
		if j:
			j.stop()
		if h and not h.exterior.is_inside_tree():
			h.exterior.free()


var sun_client
var panel = SubViewport.new()


func pair(label):
	await shot(label + "_host")
	var frame = panel.get_texture().get_image()
	frame.save_jpg(folder + "/" + label + "_guest.jpg", .93)


func key(k):
	verify(sun_client.j.control(k, 0), "guest input " + OS.get_keycode_string(k))
	await process_frame
	await until(
		func(): return not sun_client.j.processing_order and sun_client.j.command.is_empty(), 3.
	)


func duet():
	sun_client = Guest.new()
	var b = demo.stand
	var host = b.jam
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	panel.size = Vector2i(1280, 720)
	panel.own_world_3d = true
	panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(panel)
	panel.add_child(sun_client)
	verify(
		sun_client.start(demo.orchestra, FileAccess.get_file_as_string(folder + "/invite")),
		"second connection starts"
	)
	var other = sun_client.j
	verify(
		await until(func(): return other.seat == 2 and other.voices == 4, 7.),
		"independent household"
	)
	if failures:
		return
	verify(
		demo.player.get_world_3d() != sun_client.eye.get_world_3d() and host.net != other.net,
		"two worlds and sockets"
	)
	await key(KEY_F8)
	await key(KEY_COMMA)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	await key(KEY_H)
	await key(KEY_2)
	await key(KEY_PERIOD)
	await key(KEY_4)
	await key(KEY_H)
	verify(
		other.roll[0] == 2 and other.roll[1] == 8 and not host.owned,
		"visitor writes without changing host"
	)
	await press(KEY_F8)
	await press(KEY_COMMA)
	await press(KEY_ENTER)
	await until(func(): return host.owned == 32, 3.)
	await press(KEY_F8)
	sun_client.zone = "roof"
	sun_client.h.hide()
	sun_client.player.global_position = demo.player.global_position + Vector3(1.5, 0, 0)
	verify(
		await until(func(): return b.actors.has(2) and sun_client.stand.actors.has(1), 4.),
		"appear to each other"
	)
	await press(KEY_BRACKETLEFT)
	await press(KEY_V)
	verify(await until(func(): return other.kind == other.INVITE, 3.), "invitation reaches visitor")
	await key(KEY_Y)
	verify(await until(func(): return host.kind == host.VISIT, 3.), "visit accepted")
	if failures:
		return
	sun_client.sit(Vector3(2.25, 10.29, -4.48), Vector3(.18, 11.51, -3.15))
	demo._finish_roof(false)
	await create_timer(9.).timeout
	var h = demo.street_scene.house
	h.next_practice = 99999.
	verify(
		not h.built and not h.cell and not h.cabin and not h.shade,
		"apartment props wait for first visit"
	)
	h.enter(true)
	verify(
		h.built and h.cell.get_parent() == h and h.cabin.get_parent() == h
		and h.shade.get_parent() == h.cues_layer and not h.cabin.visible,
		"first entry attaches waking cell, lift and fade"
	)
	await create_timer(1.).timeout
	verify(h.shade.color.a == 0., "lift shade clears after arrival")
	await place(h, Vector3(1.98, 10.29, -2.61), Vector3(.18, 11.51, -3.15))
	verify(
		await until(
			func():
				return (
					host.shared
					and other.shared
					and b.actors.has(2)
					and sun_client.stand.actors.has(1)
				),
			5.
		),
		"two independent visitors in flat"
	)
	if failures:
		return
	verify(not sun_client.stand.actors[1].get_node("PlayerTag").visible, "no idle visitor label")
	var tag = sun_client.stand.actors[1].get_node("PlayerTag")
	var eye = sun_client.eye
	var native_point = eye.unproject_position(tag.global_position)
	print(
		"4B tag before wave ",
		native_point,
		" head ",
		eye.unproject_position(sun_client.stand.actors[1].actor.head.global_position)
	)
	await press(KEY_F6)
	verify(other.roster.has(1) and other.roster[1][3], "wave reaches visitor")
	verify(
		await until(func(): return sun_client.stand.actors[1].get_node("PlayerTag").visible, 2.),
		"wave identifies host"
	)
	var at = eye.unproject_position(tag.global_position)
	print("4B greeting in pixels ", at)
	verify(
		eye.get_viewport().get_visible_rect().grow(-12.).has_point(at), "wave label inside image"
	)
	await pair("greeting")
	sun_client.bill.signal_time = 1.6
	await press(KEY_F8)
	await press(KEY_ENTER)
	verify(
		await until(func(): return other.decor == 32 and host.placed == 32, 4.),
		"install reaches guest"
	)
	await press(KEY_H)
	await press(KEY_1)
	await until(func(): return host.roll[0] == 1, 3.)
	await press(KEY_5)
	verify(await until(func(): return other.roll[0] == 17, 4.), "edits replicate")
	await press(KEY_H)
	await press(KEY_U)
	verify(await until(func(): return other.voices == 5, 3.), "one consent")
	verify(other.roll[16] == 0 and host.roll[16] == 0, "second roll private")
	await key(KEY_U)
	verify(await until(func(): return host.voices == 7 and other.voices == 7, 3.), "joint playback")
	verify(
		host.roll == other.roll and host.roll[16] == 2 and host.roll[17] == 8, "two scores match"
	)
	await create_timer(4.7).timeout
	print(
		"DUET ",
		demo.keepsake.played,
		sun_client.model.played,
		" clock gap ",
		absf(host.clock - other.clock)
	)
	verify(
		sun_client.model.played.min() > 0 and demo.keepsake.played.min() > 0,
		"both clients perform both voices"
	)
	verify(absf(host.clock - other.clock) < .18, "within one beat")
	await pair("music")
	sun_client.eye.look_at(demo.player.global_position + Vector3.UP)
	sun_client.player.global_rotation.y = sun_client.eye.global_rotation.y
	sun_client.eye.rotation.y = 0.
	aim(h, h.to_local(sun_client.player.global_position) + Vector3.UP)
	await create_timer(.6).timeout
	await pair("faces")
	sun_client.hold = true
	await create_timer(.65).timeout
	verify(host.roster.has(2) and host.roster[2][7], "visitor can pause separately")
	sun_client.hold = false
	# Return the first visitor to their own room before reconnecting.
	await key(KEY_N)
	verify(
		await until(
			func():
				return (
					not host.shared
					and not other.shared
					and b.actors.is_empty()
					and sun_client.stand.actors.is_empty()
				),
			4.
		),
		"exit hides both visitors"
	)
	verify(
		host.roll[0] == 17 and other.roll[0] == 2 and other.roll[1] == 8, "separate rolls restored"
	)
	sun_client.sit(Vector3(2., 10.29, -3.15), Vector3(.18, 11.51, -3.15))
	aim(h, Vector3(.18, 11.51, -3.15))
	await create_timer(.6).timeout
	await pair("private")
	other.stop()
	verify(await until(func(): return host.count == 1, 4.), "server releases guest seat")
	var returning = VisitorKey.new()
	sun_client.j = returning
	sun_client.stand.jam = returning
	var code = FileAccess.get_file_as_string(folder + "/invite")
	verify(returning.connect_club("127.0.0.1", code) == OK, "reconnect starts")
	verify(
		await until(func(): return returning.seat > 2 and returning.voices == 4, 5.),
		"return with fresh seat"
	)
	verify(
		(
			returning.placed == 32
			and returning.coins == 2
			and returning.roll.size() == 32
			and returning.roll[0] == 2
			and returning.roll[1] == 8
		),
		"returning player restores own work"
	)
	verify(
		(
			not host.shared
			and not returning.shared
			and host.roster.is_empty()
			and returning.roster.is_empty()
		),
		"previous invitation expires"
	)
	await pair("return")
	returning.stop()


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_two_views",
		"scope": "One city and one apartment view in one process, two connections.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
