extends "v4_first_errand.gd"

func story_scope():
	return ["v4_walk_contrast", "Fresh solo, skip ride, check walking prompt shade and finish the first errand and relay."]

func press(k):
	if k == KEY_1 and demo.bill.menu:
		await super(KEY_ENTER)
		verify(demo.negative.visible, "ride opens")
		await super(KEY_ESCAPE)
		verify(not demo.negative.visible, "skip to roof")
		return
	await super(k)

func descend():
	await super()
	if failures: return
	var cue = demo.bill.cues
	verify(cue.visible and cue.band.is_visible_in_tree(), "landing cue readable")
	verify(cue.band.size.x <= root.get_visible_rect().size.x and cue.band.size.y >= cue.get_line_height(), "band fits")
	var prefs = load("res://showcase/preferences.gd")
	var old = prefs.caption_shade()
	verify(old == 65 and is_equal_approx(cue.band.color.a, .65), "default caption shade")
	prefs.set_caption_shade(0)
	await create_timer(.12).timeout
	verify(is_zero_approx(cue.band.color.a), "clear setting")
	await shot("clear")
	prefs.set_caption_shade(old)
	await create_timer(.12).timeout
	verify(is_equal_approx(cue.band.color.a, .65), "shade restored")
