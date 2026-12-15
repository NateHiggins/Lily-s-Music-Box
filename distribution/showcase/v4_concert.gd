extends "v4_club.gd"
## One rendered city and a second, scripted club client. Both use the packaged
## server. The second clock is a reference, not another renderer or speaker.
const SONG = "waiting_for_the_cloudburst"


class Visitor:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://concert_visitor.key"


var other = Visitor.new()
var spot = ["bar", Vector3.ZERO, 0., false]
var samples = []


func _process(delta):
	if other.net:
		other.step(delta, spot, [4, 4, 3, 2, 3], 0.)
	return false


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_concert",
				"scope":
				"One rendered performance, two club sockets and a scripted second listener",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"clock_samples": samples,
				"status": "PASS" if not failures else "FAIL"
			},
			"  "
		)
	)
	file.close()


func duet():
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var road = demo.street_scene
	await place(road.bar, Vector3(4.875, .11, 27.), Vector3(4.875, 1.55, 29.))
	if not demo.bar_scene:
		road._enter()
	var band = demo.stand
	var host = band.jam
	verify(
		await until(func(): return demo.district() == "bar" and host.where == "bar", 8.),
		"entered Harukiya"
	)
	if failures:
		return
	var bar = demo.bar_scene
	var stage_target = bar.room.to_global(Vector3(-1.53, -1.42, 36.31))
	spot[1] = bar.post.entry - bar.room.global_basis.x * 2.4 - Vector3.UP * .05
	var facing = spot[1] - stage_target
	spot[2] = atan2(facing.x, facing.z)
	verify(
		other.connect_club("127.0.0.1", FileAccess.get_file_as_string(folder + "/invite")) == OK,
		"second listener connects"
	)
	verify(
		await until(
			func(): return other.seat == 2 and band.actors.has(2) and other.roster.has(1), 6.
		),
		"two listeners in the aisle"
	)
	if not failures:
		await attend(bar, host)
	other.stop()


func attend(bar, host):
	var film = demo.cinema
	var a = host.concert
	var b = other.concert
	await press(KEY_F)
	verify(
		bar.director.current and bar.act == bar.Act.HOUSE and a.phase == 0 and b.phase == 0,
		"F still cues a personal show"
	)
	if failures:
		return
	bar._back_to_bar()
	await create_timer(.7).timeout
	verify(bar.post.can_start_song() and not bar.whole_song_heard, "walk-on exit awards no bow")
	demo.select_performance(SONG)
	await press(KEY_Z)
	await press(KEY_Z)
	verify(bar.show_id == SONG and film.mode == 2, "April with director view")
	await press(KEY_1)
	other.pattern = 255
	verify(
		await until(func(): return other.roster.has(1) and other.roster[1][5] == 1, 3.),
		"my jam reaches the second seat before curtain"
	)
	await press(KEY_H)
	verify(
		await until(func(): return a.participant and b.phase == 1, 3.), "shared invitation arrives"
	)
	if failures:
		return
	verify(not b.participant and bar.post.can_start_song(), "no automatic admission")
	verify(
		b.song == bar.Calendar.ORDER.find(SONG) and b.generation == a.generation, "matching bill"
	)
	# Step into the next place in the aisle while the curtain is down.
	var target = spot[1] + bar.room.global_basis.x * .8
	create_tween().tween_method(func(at): spot[1] = at, spot[1], target, .85)
	b.reserve(b.song, b.generation)
	verify(await until(func(): return b.participant and a.count == 2, 3.), "two opt in")
	await create_timer(1.55).timeout
	await shot("booking")
	for index in [41, 42]:
		var patron = demo.orchestra.neighbours.actors[index]
		verify(patron.base.y == 0. and patron.base.z < 33., "balcony visitor off stage")
	print("BOOKING ", demo.bill.cues.text, " ", film.shot, " ", film.boom)
	verify(demo.bill.cues.visible and "Leave" in demo.bill.cues.text, "booking visible over jam")
	verify(
		await until(func(): return b.phase == 2 and bar.director.current, 12.),
		"walk-on after boarding"
	)
	if failures:
		return
	await shot("house")
	b.ready()
	verify(await until(func(): return a.phase == 3 and b.phase == 3, 50.), "both ready for curtain")
	if failures:
		return
	verify(a.start == b.start and a.start > other.clock, "one future downbeat")
	verify(
		await until(func(): return bar.act == bar.Act.LIVE and bar.director.score_time > 1., 8.),
		"music running"
	)
	if failures:
		return
	await performance(bar, host)


func performance(bar, host):
	var film = demo.cinema
	var a = host.concert
	var b = other.concert
	compare_time(bar, "start")
	await shot("wide")
	var beats = demo.stand.played
	var before = other.clock
	paused = true
	await create_timer(1., true).timeout
	paused = false
	verify(
		other.clock > before + .7 and a.participant and b.participant,
		"club keeps time during local pause"
	)
	verify(await until(func(): return bar.director.score_time > 4., 6.), "song resumes")
	compare_time(bar, "resume")
	verify(await until(func(): return bar.director.walking, 5.), "listener gets the floor")
	if failures:
		return
	await create_timer(1.65).timeout
	var partner = demo.stand.actors.get(other.seat)
	verify(
		(
			is_instance_valid(partner)
			and partner.visible
			and not partner.get_node("PlayerTag").visible
		),
		"guest returns without a floating name"
	)
	print(
		"CINEMA ",
		film.shot,
		" at ",
		bar.director.score_time,
		" boom ",
		film.boom,
		" seat ",
		film.companion
	)
	verify(
		not demo.bill.cues.visible and bar.director.invitation.self_modulate.a == 0.,
		"gallery frame clear of controls"
	)
	verify(
		film.shot == "gallery" and film.lens.current and film.body.visible,
		"director frames the two listeners"
	)
	if film.lens.current and is_instance_valid(partner):
		verify(
			(
				film.lens.is_position_in_frustum(film.body.actor.head.global_position)
				and film.lens.is_position_in_frustum(partner.actor.head.global_position)
			),
			"both heads inside the frame"
		)
	await shot("floor")
	compare_time(bar, "floor")
	verify(
		host.here[5] == 0 and host.pattern == 1 and not host.tuned and not host.offer,
		"pattern retained but silent"
	)
	Input.action_press("move_forward")
	await create_timer(.24).timeout
	Input.action_release("move_forward")
	verify(film.shot == "shoulder", "walking takes the camera back")
	await shot("shoulder")
	verify(
		await until(func(): return bar.director.current and not bar.director.walking, 6.),
		"cut back to scored camera"
	)
	await create_timer(.6).timeout
	verify(demo.stand.played == beats, "no club notes during the walking verse")
	verify(not film.body.visible and not demo.gloves.visible, "no listener in authored shots")
	verify(await until(func(): return bar.director.score_time > 14., 8.), "vocal close-up")
	await shot("band")
	compare_time(bar, "band")
	verify(await until(func(): return bar.director.score_time > 29.2, 23.), "final bow")
	if bar.act == bar.Act.LIVE:
		compare_time(bar, "bow")
		await shot("bow")
	verify(await until(func(): return bar.act == bar.Act.CREDITS, 4.), "credits")
	if bar.act != bar.Act.CREDITS:
		return
	b.leave()
	await create_timer(.8).timeout
	verify(bar.whole_song_heard and bar.explore_button.has_focus(), "completed performance")
	await shot("credits")
	await press(KEY_ENTER)
	verify(
		await until(
			func():
				return (
					bar.act == bar.Act.EXPLORE
					and not a.participant
					and b.phase == 0
					and host.where == "bar"
				),
			5.
		),
		"back to free play with attendance cleared"
	)
	verify(
		await until(func(): return other.roster.has(1) and other.roster[1][5] == 1, 4.),
		"jam resumes"
	)
	await shot("return")


func compare_time(bar, cue):
	var expected = other.clock - other.concert.start
	var actual = bar.director.score_time
	var gap = absf(actual - expected)
	samples.append({"cue": cue, "score": actual, "guest": expected, "gap": gap})
	print("CONCERT ", cue, " ", actual, " vs ", expected, " gap ", gap)
	verify(
		other.concert.participant and demo.stand.jam.concert.participant and gap < .30,
		cue + " within 300 ms of second seat clock"
	)
