extends "v4_walk.gd"
## Use a copy of the completed v4_solo_stories profile under a new isolated APPDATA.

func story_scope():
	return ["v4_return", "Installed game after six calls"]


func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 240.):
		quit(2)
		return
	await create_timer(.5).timeout
	verify(demo.personal == 6 and demo.pending_reply < 0, "restored six personal replies")
	verify(not demo.negative.fresh, "returning player")
	await press(KEY_ENTER)
	verify(not demo.negative.visible and demo.table.mode == 1, "no forced replay")
	verify(demo.errands.pennies == 21, "restored 21 pennies")
	demo._finish_roof(false)
	if not await until(func(): return demo.street_scene and demo.street_scene.phase == demo.street_scene.Phase.WALK, 40.):
		quit(3)
		return
	var house = demo.street_scene.house
	house.enter(true)
	await create_timer(1.).timeout
	verify(house.open_case == 6, "tenement restores all cases")
	verify(demo.errands.pennies == 21, "no second payout")
	await shot("home")
	_save_checks()
	quit(failures)
