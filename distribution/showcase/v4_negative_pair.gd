extends "v4_walk.gd"
## One rendered private host and the inherited scripted loopback visitor.
## v4_walk guards APPDATA, loads the package and pumps guest.step each frame.
const PAIR_PORT = 32457
var samples = []
var ride
var baseline = []
var prior_print = []
var was_moving = false


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	verify(
		await until(func():
			return demo.get("ready_for_input") == true and demo.get("negative") != null \
				and demo.negative.is_inside_tree() and demo.roof_active, 810.),
		"roof and projector ready"
	)
	if not failures:
		await exercise()
	guest.stop()
	if is_instance_valid(demo) and demo.get("table") != null:
		demo.table.stop()
	_save_checks()
	quit(1 if failures else 0)


func progress():
	return [
		demo.table.state.chapter, demo.table.state.cases, demo.table.state.purse,
		demo.personal, demo.errands.pennies, demo.table.line.id
	]


func sample(label):
	var row = {
		"moment": label, "beat": ride.beat, "seconds": ride.t,
		"paired": demo.table.connected, "frame": ride.viewfinder,
		"exposed": ride.exposed, "early": ride.early,
		"cases": demo.table.state.cases, "purse": demo.table.state.purse
	}
	samples.append(row)
	print("NEGATIVE PAIR ", row)


func portrait():
	was_moving = demo.player.is_physics_processing()
	ride.begin()
	verify(ride.visible and ride.live_roof and ride.beat == "car", "enter local ride from roof")
	if not ride.visible:
		return
	ride.cut(7)
	verify(
		await until(func(): return guest.partner_room == "215/f/0", 4.),
		"scripted visitor receives a centred finder via the host world"
	)
	verify(not ride.exposed and not demo.player.is_physics_processing(), "control belongs to finder")


func skip():
	await press(KEY_ESCAPE)
	verify(
		not ride.visible and ride.local_signal == "" and demo.roof_active
		and demo.player.is_physics_processing() == was_moving,
		"skip returns control to this roof"
	)
	verify(ride.print_data == prior_print, "skipping before collection preserves the prior print")
	verify(progress() == baseline, "shutter and skip leave both purses and case progress alone")


func exercise():
	var host = demo.table
	ride = demo.negative
	prior_print = ride.print_data.duplicate(true)
	host.save_path = ""
	guest.save_path = ""
	verify(host.start(Table.HOST, "", PAIR_PORT, "127.0.0.1") == OK, "private loopback host")
	if failures:
		return
	# A nonzero balance catches both an accidental award and a reset.
	host.state.purse = 7
	baseline = progress()
	guest.appearance = [4, 4, 3, 2, 3]
	visit("roof", demo.player.to_global(Vector3(0, 0, -2.)))
	verify(
		guest.start(Table.GUEST, "127.0.0.1", PAIR_PORT, "*", host.invite) == OK,
		"invited scripted peer"
	)
	verify(
		await until(func(): return host.packet_count > 0 and guest.packet_count > 0, 8.),
		"both private endpoints exchange frames"
	)
	if failures:
		return
	verify(guest.state.purse == 7, "scripted peer sees existing balance")
	await portrait()
	if failures:
		return
	var local_look = ride.outfit.duplicate()
	guest.room = "215/f/-1"
	verify(
		await until(func(): return ride.viewfinder == -1, 4.),
		"partner can frame this portrait"
	)
	await press(KEY_RIGHT)
	verify(
		await until(func(): return guest.partner_room == "215/f/0" and ride.taps > 0, 4.),
		"local keyboard reframes through the same wire"
	)
	guest.room = "215/f/1"
	verify(
		await until(func(): return ride.partner == "215/f/1", 4.) and ride.viewfinder == 0,
		"another frame does not wrest the finder from an active player"
	)
	sample("framing")
	await shot("pair_finder")
	# The guest has held longer than this host. Its exposure carries both
	# composition and timing, but the local wardrobe stays on this machine.
	guest.room = "215/s/-1/0"
	verify(await until(func(): return ride.exposed, 4.), "remote shutter reaches host")
	verify(
		ride.composition == -1 and not ride.early and ride.local_signal == ""
		and ride.snapshot()[0] == local_look and ride.outfit != guest.appearance,
		"remote shutter selects framing and timing only, with no echo"
	)
	sample("remote shutter")
	guest.room = ""
	await shot("pair_remote_shutter")
	verify(
		await until(func(): return ride.beat == "revisions", 6.),
		"remote exposure releases the hold"
	)
	await skip()
	verify(
		await until(func(): return guest.partner_room == "" and host.partner_room == "", 4.),
		"both portrait signals clear while the table remains connected"
	)
	if failures:
		return

	# A local exposure travels back, and a skip need not close the pair.
	await portrait()
	await press(KEY_RIGHT)
	await press(KEY_ENTER)
	verify(
		await until(func(): return guest.partner_room == "215/s/1/1", 1.),
		"host shutter and early timing reach the scripted visitor"
	)
	sample("local shutter")
	await skip()
	verify(
		await until(func(): return guest.partner_room == "" and host.connected, 4.),
		"skipping one ride leaves the partner connected"
	)
	if failures:
		return

	# Let the real hold outlast the early-picture window. No forced time,
	# fake partner_room assignment or campaign prompt can release the shutter.
	await portrait()
	guest.room = "215/f/1"
	verify(
		await until(func(): return ride.viewfinder == 1 and ride.t > 16.2, 42.),
		"unexposed portrait holds past the early window"
	)
	if failures:
		return
	guest.net.disconnect_peer(guest.remote)
	verify(
		await until(func(): return not host.connected and host.partner_room == "", 13.),
		"disconnect observed by host during the hold"
	)
	guest.stop()
	verify(
		ride.visible and ride.beat == "portrait" and not ride.exposed and ride.viewfinder == 1,
		"losing the peer neither abandons nor fires the portrait"
	)
	sample("disconnected hold")
	await shot("pair_hold")
	await press(KEY_LEFT)
	await press(KEY_ENTER)
	verify(
		ride.exposed and ride.composition == 0 and not ride.early
		and ride.local_signal == "215/s/0/0",
		"remaining player can reframe and take a late photograph alone"
	)
	sample("independent shutter")
	await shot("pair_independent_shutter")
	verify(
		await until(func(): return ride.beat == "revisions", 6.),
		"independent exposure advances after disconnect"
	)
	await skip()
	sample("roof restored")
	await shot("pair_return")


func _save_checks():
	var f = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	var report = {
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_negative_pair",
		"scope": "Negative 215 private portrait, one rendered host and a scripted loopback guest",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks, "samples": samples, "status": "PASS" if not failures else "FAIL"
	}
	f.store_string(JSON.stringify(report, "  "))
	f.close()
