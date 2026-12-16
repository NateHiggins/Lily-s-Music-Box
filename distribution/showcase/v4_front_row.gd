extends "v4_club.gd"
## Same rooftop formation as v4_ensemble, with one renderer. Each additional
## house uses the shipping protocol, key and decoder without a second camera.


class Seat:
	extends Node
	var jam = load("res://showcase/v4/club.gd").new()
	var pose
	var outfit

	func dial(i, base, code):
		var pos = base * Vector3(((i - 1) % 5 - 2) * 1.65, 0, -4.2 - floorf((i - 1) / 5.) * 1.65)
		pose = [
			"roof",
			pos,
			Transform3D(Basis.IDENTITY, pos).looking_at(base.origin).basis.get_euler().y,
			false
		]
		outfit = [i, i % 8, i % 7, i % 6, (i + 2) % 6]
		jam.key_file = "user://front_row_%d.key" % i
		return jam.connect_club("127.0.0.1", code) == OK

	func _process(dt):
		if jam.net:
			jam.step(dt, pose, outfit, 1140.)

	func _exit_tree():
		jam.stop()


var seats = []
var windows = []
var ready_ms = 0
var joined_ms = 0


func enter(key):
	ready_ms = Time.get_ticks_msec()
	return await super(key)


func players():
	var band = [demo.stand.jam]
	for seat in seats:
		band.append(seat.jam)
	return band


func together(n):
	if demo.stand.actors.size() != n - 1:
		return false
	var ids = {}
	for j in players():
		if not j.seat or ids.has(j.seat) or j.count != n or j.roster.size() != n:
			return false
		ids[j.seat] = true
	return ids.size() == n


func performing(n):
	if not together(n) or demo.district() != "roof":
		return false
	for j in players():
		var row = demo.stand.jam.roster.get(j.seat)
		if not row or row[0] != "roof" or row[7] or not row[6]:
			return false
		if row[5] != (1 << (j.seat % 8)) or row[8] != j.seat % 4:
			return false
		if j != demo.stand.jam:
			var actor = demo.stand.actors.get(j.seat)
			if not actor or not actor.is_visible_in_tree() or not actor.playing:
				return false
			if actor.voice != row[8] or not actor.rig.is_visible_in_tree():
				return false
	return true


func state():
	var clocks = []
	for j in players():
		clocks.append({"seat": j.seat, "clock": j.clock, "snapshots": j.latest})
	return {
		"players": clocks,
		"actors": demo.stand.actors.size(),
		"played": demo.stand.played,
		"minute": demo.preview_clock.position_minutes,
		"camera": str(root.get_camera_3d().global_transform),
	}


func measure(label, n):
	var initial = state()
	verify(performing(n), label + " all playing before timing")
	var intervals = PackedInt64Array()
	var draws = PackedInt32Array()
	var matched = true
	await process_frame
	var start = Time.get_ticks_usec()
	var last = start
	while last - start < 5000000:
		await process_frame
		var now = Time.get_ticks_usec()
		intervals.append(now - last)
		last = now
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		matched = (
			matched and demo.stand.actors.size() == n - 1 and demo.stand.jam.roster.size() == n
		)
	var final = state()
	verify(matched and performing(n), label + " all playing after timing")
	verify(final.played > initial.played, label + " new notes during timing")
	var active = true
	for i in n:
		var a = initial.players[i]
		var b = final.players[i]
		active = active and a.seat == b.seat and b.clock > a.clock and b.snapshots > a.snapshots
	verify(active, label + " each socket advances")
	(
		windows
		. append(
			{
				"label": label,
				"seats": n,
				"before": initial,
				"after": final,
				"frame_us": intervals,
				"draws": draws,
				"start_us": start,
				"end_us": last,
			}
		)
	)
	print("FRONT ROW ", label, " frames ", intervals.size(), " in ", last - start, " us")
	await shot(label)


func session(label, n):
	var code = FileAccess.get_file_as_string(folder + "/invite")
	var base = demo.player.global_transform
	for i in range(seats.size() + 1, n):
		var peer = Seat.new()
		root.add_child(peer)
		seats.append(peer)
		verify(peer.dial(i, base, code), "dial %d" % i)
		await process_frame
	verify(await until(func(): return together(n), 18.), label + " all connected")
	if failures:
		return
	var notes = demo.stand.played
	for j in players():
		j.instrument = j.seat % 4
		j.pattern = 1 << (j.seat % 8)
		j.dancing = true
	verify(await until(func(): return performing(n), 8.), label + " visible band")
	if failures:
		return
	await create_timer(3.).timeout
	verify(demo.stand.played > notes, label + " notes before timing")
	await measure(label, n)


func duet():
	joined_ms = Time.get_ticks_msec()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await session("opening", 1)
	if not failures:
		await session("eight", 8)
	if not failures:
		await session("sixteen", 16)
	for seat in seats:
		seat.queue_free()
	seats.clear()
	if not failures:
		await session("return", 1)


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var result = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_front_row",
		"scope": "One complete city and 15 additional scripted club sockets in one process.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"ready_ms": ready_ms,
		"joined_ms": joined_ms,
		"device": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"viewport": str(root.get_visible_rect().size),
		"window": str(root.size),
		"max_fps": Engine.max_fps,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"windows": windows,
		"checks": checks,
		"status": "PASS" if not failures else "FAIL"
	}
	file.store_string(JSON.stringify(result, "  "))
	file.close()
