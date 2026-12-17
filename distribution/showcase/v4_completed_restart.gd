extends "v4_walk.gd"
## Start from the test household's completed copy. Never trigger the replay chord.
func story_scope():
	return ["v4_completed_restart", "Restart solo after six calls and a complete shadow box"]

func run():
	if not current_scene:
		change_scene_to_file("res://showcase/v4.tscn")
		await scene_changed
	demo = current_scene
	if not await until(func(): return demo.ready_for_input, 280.):
		quit(3)
		return
	await create_timer(.55).timeout
	await press(KEY_ENTER)
	await create_timer(1.).timeout
	var s = demo.table.state
	verify(demo.table.mode == demo.table.SOLO and not demo.table.net, "solo resumed offline")
	verify(not demo.negative.visible and demo.negative.print_data.size() == 5, "original portrait kept")
	verify(s.chapter == 8 and s.cases == 6 and demo.personal == 6, "all six calls restored")
	verify(demo.pending_reply < 0 and demo.table.line.id < 0, "no unfinished reply")
	verify(s.stock == 6 and s.purse == 13, "town and evening purse restored")
	verify("Six calls answered" in demo.bill.objective(), "completed route on resume")
	await shot("completed")
	await press(KEY_F7)
	await create_timer(.6).timeout
	verify(s.cases == 6 and s.chapter == 8 and demo.personal == 6, "plain tap cannot reset story")
	verify(s.stock == 6 and s.purse == 13, "plain tap cannot charge for a seventh piece")
	_save_checks()
	quit(failures)
