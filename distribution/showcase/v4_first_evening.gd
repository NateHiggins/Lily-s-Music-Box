extends "v4_first_train.gd"

func story_scope():
	return ["v4_first_evening", "Continuous solo introduction, first errand, train and dance with scripted inputs and gaze"]

var fired = {}
var film
var sequences = []
var started = 0

func key(code):
	var e = InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)


func at(mark, sec, code):
	if film.beat == mark and film.t >= sec and not fired.has([mark, sec]):
		fired[[mark, sec]] = true
		key(code)


func perform():
	at("car", 5.5, KEY_E)
	at("mirror", 10., KEY_RIGHT)
	at("mirror", 13., KEY_RIGHT)
	at("mirror", 16., KEY_RIGHT)
	at("mirror", 18., KEY_RIGHT)
	at("mirror", 20., KEY_UP)
	at("mirror", 23., KEY_Q)
	at("mirror", 26., KEY_E)
	at("company", 10.7, KEY_E)
	at("work", 3.5, KEY_E)
	at("home", 4.5, KEY_E)
	at("improvement", 5., KEY_E)
	for k in [2., 2.25, 3.25, 4.]:
		at("freedom", k, KEY_E)
	at("portrait", 9., KEY_LEFT)
	at("portrait", 18., KEY_E)
	at("revisions", 5., KEY_E)
	at("collection", 9., KEY_E)
	at("phone", 3.4, KEY_E)
	at("roof", 10., KEY_E)


func press(k):
	if k != KEY_1 or started:
		await super(k)
		return
	film = demo.negative
	verify(film.fresh, "first visit")
	started = Time.get_ticks_msec()
	key(k)
	await process_frame
	while film.visible and Time.get_ticks_msec()-started < 330000:
		if film.beat not in sequences:
			sequences.append(film.beat)
			print("INTRO ", film.beat," ",Time.get_ticks_msec()-started)
		perform()
		await process_frame
	await create_timer(.55).timeout
	verify(sequences.size()==12 and Time.get_ticks_msec()-started > 200000 and not film.visible, "twelve scenes without seeks")
	verify(demo.district()=="roof" and demo.player.is_physics_processing(),"roof control")
	await shot("arrival_roof")


func errand():
	await super()
	if failures: return
	var street = demo.street_scene
	var state = demo.table.state
	for point in [Vector2(26.5,15.),Vector2(16.,16.),Vector2(5.14,25.5),Vector2(5.14,28.08),Vector2(5.14,30.7),Vector2(5.14,33.8)]:
		aim(street.bar, Vector3(point.x,1.45 if point.y<29. else -1.,point.y))
		await walk_to(street.bar,point)
		print("HARUKIYA ", point, " ",street.bar.to_local(demo.player.global_position))
		if failures:
			await shot("obstruction")
			return
	verify(street._near_leaf(),"red door in reach")
	demo.player.global_rotation.y=street.bar.global_rotation.y+PI*.5
	demo.player.camera.rotation.x=0.
	await shot("red_door")
	Input.action_press("move_forward")
	var entered=await until(func():return demo.bar_scene!=null,6.)
	Input.action_release("move_forward")
	verify(entered,"walk through bar door")
	if not entered:return
	await create_timer(1.5).timeout
	verify(demo.district()=="bar","bar open")
	await shot("bar")
	await press(KEY_F7)
	await create_timer(3.).timeout
	verify(state.chapter==7 and demo.record.playing,"solo dance starts")
	await shot("dance")
	verify(await until(func():return state.time>=16.,27.),"dance to dream")
	await shot("dream")
	for i in 8: await press(KEY_F7)
	verify(state.chapter==8 and state.purse==7,"dance pays two cents")
	await shot("cases")
	var saved = ConfigFile.new()
	verify(saved.load(demo.table.save_path)==OK and saved.get_value("party","chapter",-1)==8 and saved.get_value("party","purse",-1)==7,"disk checkpoint at seven cents")
	print("EVENING seconds ",(Time.get_ticks_msec()-started)*.001)
