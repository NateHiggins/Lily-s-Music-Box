extends "v4_first_pad.gd"
## Test controller help through real focus changes, including pause and resume.

func story_scope():
	return ["v4_pad_guide", "Controller guide, first street and remembered page"]

func tap(button):
	_send(button, true)
	await process_frame
	_send(button, false)
	await create_timer(.18).timeout

func press(code):
	if code == KEY_1:
		await tap(JOY_BUTTON_A)
		verify(demo.negative.visible, "first ride on pad")
		await tap(JOY_BUTTON_B)
		verify(not demo.negative.visible, "B ends ride")
		return
	await super(code)

func open_book():
	await tap(JOY_BUTTON_START)
	var guide = demo.park_guide
	verify(paused and demo.pause_card.visible, "Start opens pause")
	if failures: return
	for step in 10:
		if root.gui_get_focus_owner() == guide.button:
			break
		await tap(JOY_BUTTON_DPAD_DOWN)
	verify(root.gui_get_focus_owner() == guide.button, "D-pad finds How to play")
	if failures: return
	await tap(JOY_BUTTON_A)
	verify(guide.visible and guide.pad and paused, "A opens controller guide")

func close_book():
	await tap(JOY_BUTTON_B)
	verify(not demo.park_guide.visible and paused, "B returns to pause")
	await tap(JOY_BUTTON_B)
	verify(not paused and not demo.pause_card.visible, "B resumes")

func errand():
	var guide = demo.park_guide
	await open_book()
	await shot("street_help")
	if failures: return
	verify(guide.pages[guide.page][0] == "Story walk", "route page on landing")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	var saved = guide.page
	await close_book()
	await open_book()
	verify(guide.page == saved, "reader bookmark")
	await close_book()
	if failures: return
	# Isolate the final stage help trigger here. Full walk uses real chapters.
	demo.table.state.chapter = 8
	await open_book()
	await shot("home_help")
	verify(guide.pages[guide.page][0] == "When you get back", "home help after dance")
	await close_book()
	demo.table.state.cases = 1
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	verify(demo.memorial.touring, "RB starts a walk after one call")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	verify(not demo.memorial.touring, "RB ends walk")
	demo.table.state.cases = 0
	demo.table.state.chapter = 0
	var speaking = await until(func(): return demo.bill.cues.voice_active(demo), 12.)
	verify(speaking, "landing dialogue plays")
	demo.book.award(6)
	await create_timer(.35).timeout
	verify(demo.book.timer > 4.95, "unlock waits for the voice caption")
	var shown = await until(func(): return demo.bill.cues.visible and "Barn owl" in demo.bill.cues.text, 15.)
	verify(shown and demo.book.timer > 4., "full unlock after voice")
	verify("Barn owl" in demo.book.toast_text(true) and "F5" not in demo.book.toast_text(true), "controller reward")
	verify(demo.book.toast_text(false).begins_with("F5"), "keyboard reward")
	await shot("unlock")
	await milk_route()
	var shop = demo.street_scene.grocery.get_parent()
	var screens = shop.find_children("GroceryScreen", "OccluderInstance3D", true, false)
	print("GROCERY SCREENS ", screens.size())
	verify(screens.size() >= 4, "solid grocery screens installed")
