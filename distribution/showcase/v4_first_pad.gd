extends "v4_first_evening.gd"
## No physical controller. Dispatch joypad buttons through the viewport.
## Inherit route movement actions and staged gaze from the first evening.
const PAD_KEYS = {
	KEY_1: JOY_BUTTON_A, KEY_E: JOY_BUTTON_A, KEY_Q: JOY_BUTTON_X,
	KEY_LEFT: JOY_BUTTON_DPAD_LEFT, KEY_RIGHT: JOY_BUTTON_DPAD_RIGHT,
	KEY_UP: JOY_BUTTON_DPAD_UP, KEY_DOWN: JOY_BUTTON_DPAD_DOWN,
	KEY_F7: JOY_BUTTON_RIGHT_SHOULDER
}


func story_scope():
	return ["v4_first_pad", "First evening using synthetic pad buttons, scripted movement and gaze"]


func _send(button, down):
	var e = InputEventJoypadButton.new()
	e.device = 0
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(code):
	_send(PAD_KEYS[code], true)
	_send(PAD_KEYS[code], false)


func press(code):
	if code == KEY_1:
		key(KEY_DOWN)
		await process_frame
		verify(demo.bill.Device.is_pad() and demo.bill.pick_row == 1, "D-pad moves to My look")
		await shot("pad-menu")
		key(KEY_UP)
		await process_frame
		verify(demo.bill.pick_row == 0, "D-pad returns to solo")
		if failures: return
		await super(code)
		return
	var chapter = demo.table.state.chapter
	var goal = demo.bill.objective()
	print("PAD ", chapter, " ", goal)
	verify(demo.bill.Device.is_pad() and "F7" not in goal, "pad prompt chapter " + str(chapter))
	_send(PAD_KEYS[code], true)
	await process_frame
	_send(PAD_KEYS[code], false)
	await create_timer(.32).timeout
	verify(not demo.table.held, "button released chapter " + str(chapter))
