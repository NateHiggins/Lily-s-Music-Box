extends "res://showcase/v4/negative_stage.gd"
## The attraction is local. Only a frame, a tap or the shared shutter travels.
const Device = preload("res://showcase/input_device.gd")
const Closet = preload("res://showcase/v4/closet.gd")
const Sound = preload("res://showcase/v4/negative_audio.gd")
const SECONDS = [32., 33., 17., 11.5, 11.5, 11.5, 11.5, INF, 33., 15., 15., INF]
const FILE = "user://v4_negative.cfg"
var demo
var sound
var fresh = true
var print_data = []
var saved_still = false
var beat = ""
var index = 0
var t = 0.
var acted = -1.
var taps = 0
var stamped = false
var exposed = false
var waved = false
var paused_reel = false
var last_tick = 0
var pending_reply = []
var partner = ""
var local_signal = ""
var live_roof = false
var was_moving = false
var pending_pair = false
var showing_print = false
var warning = ""
var viewfinder = 0
var roof_cover = false
var covered_view: Viewport


# Only the live rooftop shot exposes the world. Stop submitting the hidden city
# while the paper theatre fills the frame. The portrait has its own viewport.
func _cover_city():
	var view = get_viewport()
	if not view.disable_3d:
		covered_view = view
		view.disable_3d = true


func _uncover_city():
	if is_instance_valid(covered_view):
		covered_view.disable_3d = false
	covered_view = null


func _exit_tree():
	_uncover_city()


var exposed_time = -1.
var announce = 0.


func mount(d):
	demo = d
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 180
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	for path in [
		FILE,
		demo.table.save_path,
		demo.calls_path,
		demo.enamel_path,
		demo.book.file,
		demo.cinema.SETTINGS,
		"user://v4_house.key"
	]:
		if path != "" and FileAccess.file_exists(path):
			fresh = false
	var f = ConfigFile.new()
	if f.load(FILE) == OK:
		saved_still = f.get_value("ride", "still", false) == true
		var p = f.get_value("ride", "print", [])
		if (
			p is Array
			and p.size() == 5
			and Closet.valid(p[0])
			and not p[0].is_empty()
			and p[1] is int
			and abs(p[1]) <= 1
			and p[2] is bool
			and p[3] is bool
			and p[4] is bool
		):
			print_data = p


func snapshot():
	return [outfit.duplicate(), composition, early, waved, winking]


func save_visit():
	var file = ConfigFile.new()
	file.set_value("ride", "still", still)
	file.set_value("ride", "print", print_data)
	if not preload("res://showcase/v4/profile_write.gd").commit(FILE, file):
		demo.book.toast = "Could not save the picture. Available this visit."
		demo.book.timer = 5.
	fresh = false
	saved_still = still


func first_visit():
	if not fresh or not demo.roof_active or not demo.ready_for_input:
		return
	if demo.table.mode == demo.table.SOLO:
		begin()
	elif demo.table.mode in [demo.table.HOST, demo.table.GUEST]:
		pending_pair = true


func in_shop():
	if not is_instance_valid(demo.bar_scene) or demo.bill.menu or demo.district() != "arcade":
		return false
	var arcade = demo.bar_scene.post.encore
	return (
		arcade.shops.last_room == 4
		and arcade.counter.mode < 0
		and arcade.shops.reading < 0
		and not arcade.shops.kneel
	)


func bag_open():
	return is_instance_valid(demo.errands) and demo.errands.bag.visible


func begin(print_only = false):
	if visible or demo._closing or demo.atelier.visible or (print_only and print_data.is_empty()):
		return
	if get_tree().paused and not print_only:
		return
	pending_pair = false
	showing_print = print_only
	live_roof = demo.roof_active and not print_only
	paused_reel = false
	last_tick = Time.get_ticks_usec()
	was_moving = demo.player.is_physics_processing()
	demo.player.set_physics_process(false)
	demo.table.held = false
	demo.bill.menu = false
	demo.bill.input_ip = false
	demo.bill.consult = 0.
	composition = 0
	viewfinder = 0
	warning = ""
	still = saved_still
	early = false
	winking = false
	exposed = false
	exposed_time = -1.
	stamped = false
	waved = false
	partner = ""
	outfit = demo.book.outfit.duplicate()
	if outfit.is_empty():
		outfit = [demo.table.seat, 4, 2, demo.table.seat, 0]
	if print_only:
		outfit = print_data[0].duplicate()
		composition = print_data[1]
		early = print_data[2]
		waved = print_data[3]
		winking = print_data[4]
	sound = Sound.new()
	add_child(sound)
	show()
	_cover_city()
	if print_only:
		beat = "print"
		t = 0.
		fit()
	else:
		cut(0)


func fit():
	var a = demo.atelier
	a.look = outfit.duplicate()
	a.fit()
	a.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	texture = a.view.get_texture()


func leave(keep = false):
	_uncover_city()
	if not visible:
		return
	if not showing_print:
		if keep and exposed:
			print_data = snapshot()
		save_visit()
		demo.bill.consult = 4.
		demo.bill.rearm = 0.
	if roof_cover:
		demo.gloves.show()
		roof_cover = false
	sound.queue_free()
	sound = null
	var a = demo.atelier
	a.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if a.doll:
		a.doll.queue_free()
		a.doll = null
	texture = null
	local_signal = ""
	beat = ""
	hide()
	demo.player.set_physics_process(was_moving)


func wheel_turn(which, by):
	if stamped:
		return
	var n = Closet.OPTIONS[which].size()
	for i in n:
		outfit[which] = posmod(outfit[which] + by, n)
		if which != 0 or demo.book.owns(outfit[0]):
			break
	fit()
	sound.cue("clack")


func cut(i):
	if i >= Sound.REELS.size():
		leave(true)
		return
	if beat == "mirror" and not stamped:
		outfit = demo.book.outfit.duplicate()
		if outfit.is_empty():
			outfit = [demo.table.seat, 4, 2, demo.table.seat, 0]
		fit()
	index = i
	beat = Sound.REELS[i]
	t = 0.
	acted = -1.
	taps = 0
	pending_reply.clear()
	partner = ""
	local_signal = ""
	sound.enter(beat)
	last_tick = Time.get_ticks_usec()
	if beat == "mirror":
		fit()
	if beat == "portrait":
		if not demo.atelier.doll:
			fit()
		demo.atelier.doll.follow(0., ["roof", Vector3.ZERO, PI, winking, false, 0], false, -1.)
		demo.atelier.view.render_target_update_mode = SubViewport.UPDATE_ONCE
		local_signal = "215/f/0"
		sound.cue("wind")
	if beat == "phone":
		sound.cue("ring")
	if beat == "roof" and live_roof:
		_uncover_city()
		roof_cover = demo.gloves.visible
	if beat == "roof" and not live_roof:
		leave(true)
		return
	queue_redraw()


func fire(remote = false):
	if exposed:
		return
	exposed = true
	composition = viewfinder
	early = t < 16.
	exposed_time = t
	local_signal = "215/s/" + str(composition) + "/" + str(int(early)) if not remote else ""
	sound.cue("shutter")


func duet():
	var b = demo.table
	if not live_roof or not b.connected or b.mode == b.SOLO or b.waiting_for_update():
		return
	var key = b.partner_room
	if partner == key:
		return
	partner = key
	if beat == "freedom" and key.begins_with("215/t/"):
		pending_reply.clear()
		sound.cue("tap")
		acted = 0.
	if beat != "portrait" or exposed:
		return
	# Only the peer can move our frame, never the wardrobe or a tenant reply.
	for n in range(-1, 2):
		if key == "215/f/" + str(n) and not taps:
			viewfinder = n
		for j in 2:
			if key == "215/s/" + str(n) + "/" + str(j):
				viewfinder = n
				fire(true)
				early = bool(j)


func use():
	if beat == "roof":
		leave(true)
		return
	if beat == "print":
		leave()
		return
	if beat == "portrait":
		fire()
		return
	if acted >= 0 and beat in ["phone", "car", "mirror", "revisions"]:
		return
	taps += 1
	acted = 0.
	match beat:
		"car":
			sound.cue("clack")
		"mirror":
			stamped = demo.book.apply(outfit, demo.book.gender)
			if not stamped:
				warning = "Could not save the fitting."
			sound.cue("stamp")
		"phone":
			sound.cue("lift")
		"revisions":
			waved = true
			sound.cue("wind")
		"freedom":
			local_signal = "215/t/" + str(taps)
			sound.cue("tap")
			pending_reply.append(t + .5)
		"company":
			sound.cue("bell")
		"collection":
			sound.cue("wind")
		_:
			sound.cue("clack")


func _input(event):
	if demo._closing:
		return
	var k = 0
	var j = -1
	if event is InputEventKey:
		k = event.keycode if event.keycode else event.physical_keycode
	if event is InputEventJoypadButton:
		j = event.button_index
	if not visible:
		if not event.is_pressed() or event.is_echo():
			return
		if k == KEY_F2 or j == JOY_BUTTON_RIGHT_SHOULDER:
			if (
				bag_open()
				and not print_data.is_empty()
				and demo.errands.bag.elapsed >= 1.35
				and not demo.errands.bag.closing
			):
				begin(true)
			elif not get_tree().paused and in_shop():
				begin()
			else:
				return
			Device.observe(event)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.alt_pressed and k == KEY_F4:
		return
	get_viewport().set_input_as_handled()
	Device.observe(event)
	# New arrivals often try to walk in the carriage. Only an explicit skip
	# should mark that first ride seen before reaching the rooftop.
	var walk_away = not paused_reel and (not fresh or beat == "roof")
	if event is InputEventJoypadMotion:
		if (
			walk_away and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]
			and absf(event.axis_value) > .62
			and t > .4
		):
			leave(beat == "roof")
		return
	if not event.is_pressed() or event.is_echo():
		return
	if k == KEY_ESCAPE or j == JOY_BUTTON_B or (walk_away and k in [KEY_W, KEY_A, KEY_S, KEY_D]):
		leave(beat == "roof")
		return
	if not showing_print and (k == KEY_P or j == JOY_BUTTON_START):
		paused_reel = not paused_reel
		last_tick = Time.get_ticks_usec()
		for node in sound.get_children():
			if node is AudioStreamPlayer:
				node.stream_paused = paused_reel
		queue_redraw()
		return
	if paused_reel:
		return
	if k == KEY_M or j == JOY_BUTTON_Y:
		still = not still
		announce = 1.75
		return
	if k == KEY_SPACE or j == JOY_BUTTON_RIGHT_SHOULDER:
		if showing_print:
			leave()
		elif beat == "portrait" and not exposed:
			fire()
		elif beat == "phone" and acted < 0:
			use()
		else:
			cut(index + 1)
		return
	var left = k == KEY_LEFT or j == JOY_BUTTON_DPAD_LEFT
	var right = k == KEY_RIGHT or j == JOY_BUTTON_DPAD_RIGHT
	var up = k == KEY_UP or j == JOY_BUTTON_DPAD_UP
	var down = k == KEY_DOWN or j == JOY_BUTTON_DPAD_DOWN
	if left or right or up or down:
		var n = -1 if left or down else 1
		if beat == "mirror":
			wheel_turn(0 if left or right else 3, n)
		if beat == "portrait" and not exposed:
			taps += 1
			viewfinder = clampi(viewfinder + n, -1, 1)
			local_signal = "215/f/" + str(viewfinder)
			sound.cue("clack")
		return
	if beat == "mirror" and (k == KEY_Q or j == JOY_BUTTON_X) and not stamped:
		winking = not winking
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		use()
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_E] or j in [JOY_BUTTON_A, JOY_BUTTON_X]:
		use()


func _process(dt):
	if pending_pair and not visible:
		if not demo.roof_active or demo.table.mode not in [2, 3] or demo.stand.jam.net:
			pending_pair = false
		elif (
			demo.table.connected
			and not demo.bill.menu
			and not demo.bill.tucked()
			and not get_tree().paused
		):
			begin()
	if not visible or demo._closing:
		return
	if beat == "roof" and live_roof:
		demo.gloves.hide()
	if paused_reel:
		return
	# Keep the projection on the same real-time clock as the sound. A
	# costly frame can cap the simulation delta during capture. Limit a
	# single hitch so a wake from sleep cannot skip a whole scene.
	var now = Time.get_ticks_usec()
	var elapsed = clampf((now - last_tick) * .000001, 0., .4)
	last_tick = now
	t += elapsed
	announce = maxf(0., announce - dt)
	if acted >= 0:
		acted += elapsed
	duet()
	sound.follow(t, acted, exposed, taps)
	talking = is_instance_valid(sound.narrator) and sound.narrator.playing
	if (
		texture
		and demo.atelier.doll
		and (
			beat == "mirror"
			or not demo.atelier.doll.is_visible_in_tree()
			or beat == "print" and t < .12
		)
	):
		demo.atelier.doll.follow(
			dt,
			[
				"roof",
				Vector3.ZERO,
				PI + (.10 * sin(t) if beat == "mirror" and not still else 0.),
				winking,
				false,
				0
			],
			false,
			-1.
		)
	if showing_print:
		if not bag_open():
			leave()
		return
	if not pending_reply.is_empty() and t >= pending_reply[0]:
		pending_reply.pop_front()
		sound.cue("tap")
	if beat == "portrait":
		if exposed and t - exposed_time > 1.55:
			cut(index + 1)
	elif beat == "phone":
		if acted < 0 and t > 4.8:
			use()
		elif acted > 9.9:
			cut(index + 1)
	elif t >= SECONDS[index]:
		cut(index + 1)
	queue_redraw()


func words():
	match beat:
		"car":
			if t < 5:
				return "[ Wheels over a joint. A latch gives way. ]"
			if t < 12:
				return "Everyone deserves a place in the real world."
			if t < 15.8:
				return "Subject to eligibility."
			if t < 25:
				return "Would you mind taking one of us? Before they do."
			return "[ The rails give way to a painted belt. ]"
		"mirror":
			if warning:
				return warning
			if stamped and not talking:
				return "A perfect likeness. Next, please."
			if t < 9:
				return "A little to your left, please. We’d like to keep the whole of you on file."
			return "Try on a silhouette, or keep the one you came in."
		"company":
			if t < 6:
				return "Good evening. You’re in the care of the Company Man."
			if t < 11:
				return "Each of my features was contributed by a member of staff."
			if t > 12:
				return "I understand they were delighted."
		"work":
			return (
				"♪ Give us a smile for the company file ♪"
				if t < 6
				else "♪ The smile goes home with you ♪"
			)
		"home":
			return (
				"♪ The plate stays here for a hundred years ♪"
				if t < 6
				else "♪ In case we need another you ♪"
			)
		"improvement":
			return "Our artists are trained to remove the slightest imperfection."
		"freedom":
			if taps and acted < 1.:
				return "[ A hand taps back. ]" if acted > .5 else "[ Knuckles on brass. ]"
			return "That part isn’t on the record." if taps else "You may choose any tune you like."
		"portrait":
			if exposed:
				return "[ The shutter clicks. ]"
			if t < 7:
				return "Eleven clerks for the company file. Hold, please."
			return "Hold … hold … hold …"
		"revisions":
			if t < 9:
				return "[ Water drips. A paper hand stirs. ]"
			if t < 17:
				return "If you would be so kind as to forget this corridor."
			if t < 24:
				return "I have to come through it every night."
		"collection":
			if acted >= 0:
				return ""
			if t < 8:
				return "The print is yours. We keep the negative."
			return "Eleven clerks. Twelve faces."
		"phone":
			if acted < 0:
				return "[ A telephone rings inside the camera case. ]"
			if acted < 5:
				return "Vantry     “I was watching your hands.”"
			return "“You never let go of the camera.”"
	return ""


func how():
	var main = Device.pick("E", "A")
	match beat:
		"car":
			return main + "   Release the strap" if acted < 0 else ""
		"mirror":
			if not stamped:
				return Device.pick(
					"← →  Form     ↑ ↓  Outfit     Q  Pose     E  Wear",
					"D-pad  Form / outfit     X  Pose     A  Wear"
				)
		"company":
			return main + "   Ring for service"
		"work":
			return main + "   Pass the milk"
		"home":
			return main + "   Turn the frame"
		"improvement":
			return main + "   Return the tail"
		"freedom":
			return main + "   Tap the rail"
		"portrait":
			if exposed:
				return ""
			return (
				Device.pick("← →", "D-pad")
				+ "   Frame     "
				+ main
				+ "   Squeeze the bulb"
				+ (
					"     •     Shared shutter"
					if partner.begins_with("215/f/") and demo.table.connected
					else ""
				)
			)
		"revisions":
			return main + "   Wave back" if not waved else ""
		"collection":
			return main + "   Inspect the print" if acted < 0 else ""
		"phone":
			return main + "   Answer" if acted < 0 else ""
		"roof":
			return main + "   Slip the photograph into your carpetbag"
		"print":
			return Device.pick("E", "A") + "   Return to carpetbag"
	return ""


func caption(y, txt, px, color):
	if not txt:
		return
	var font = ThemeDB.fallback_font
	var w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	box(624 - w * .5, y - px - 4, w + 32, px + 15, Color("0b101de9"))
	draw_string(font, Vector2(640. - w * .5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw():
	if not visible:
		return
	unit = minf(size.x / 1280., size.y / 720.)
	origin = (size - Vector2(1280, 720) * unit) * .5
	if beat != "roof":
		draw_rect(Rect2(Vector2.ZERO, size), INK)
	plane()
	var moving = 0. if still else 1.
	match beat:
		"car":
			car_art.paint(self, t, acted, moving)
		"mirror":
			reflection(t, acted, [Closet.FORMS[outfit[0]][1], Closet.CUT[outfit[3]]])
			proscenium(t, true)
		"company":
			company(t)
			proscenium(t, false)
		"work", "home", "improvement", "freedom":
			tableaux.paint(self, beat, t, acted, taps)
		"portrait":
			finder(t, viewfinder, t - exposed_time if exposed else -1.)
			if exposed:
				fly_loft(t - exposed_time)
		"revisions":
			revisions(t, acted)
		"collection", "phone":
			collection(t, beat == "phone", acted)
			if beat == "collection" and acted >= 0:
				box(0, 0, 1280, 720, Color("101522ba"))
				print_at(192, 26, .70)
		"roof":
			var lower = smoothstep(0., 3., t) if not still else 1.
			if lower < 1.:
				box(0, 0, 1280, 720, Color(0.05, .09, .15, .61 * (1. - lower)))
			var y = 133 + 276 * lower
			print_at(148, y, .57 - .32 * lower, .016 - .087 * lower)
			gloves(181, y + 346 - 211 * lower, 1. - lower * .4, -1, .87)
			gloves(841 - 401 * lower, y + 344 - 240 * lower, 1. - lower * .4, 1, .92)
			if t < 9.5:
				passing_title(t)
		"print":
			print_at(128, 48, .8)
	plane()
	if not still and beat not in ["print", "roof"]:
		# Soft vignetting over the four corners, never the lettering.
		for i in 20:
			var a = Color(.02, .03, .10, .044)
			box(i * 4, 0, 4, 720, Color(.02, .03, .1, .38 - i * .018))
			box(1276 - i * 4, 0, 4, 720, Color(.02, .03, .1, .38 - i * .018))
			rim(-11 + i, -11 + i, 1302 - 2 * i, 742 - 2 * i, a, 4.)
		if t < .32:
			box(0, 0, 1280, 720, Color(.04, .06, .1, 1. - smoothstep(0., .32, t)))
	# Mask drifting scenery on ultrawide and portrait displays.
	if beat != "roof":
		draw_set_transform(Vector2.ZERO)
		if origin.x > 0:
			box(0, 0, origin.x, size.y, INK)
			box(size.x - origin.x, 0, origin.x, size.y, INK)
		if origin.y > 0:
			box(0, 0, size.x, origin.y, INK)
			box(0, size.y - origin.y, size.x, origin.y, INK)
		plane()
	if paused_reel:
		caption(
			587,
			Device.pick("P   Resume    ·    Esc   Leave", "Start   Resume    ·    B   Leave"),
			24,
			PEARL
		)
		return
	caption(587, words(), 24, PEARL)
	caption(635, how(), 21, BRASS)
	if beat not in ["roof", "print"]:
		var footer = Device.pick(
			"Space   Next     ·     P   Pause     ·     M   Motion     ·     Esc   Skip",
			"RB   Next     ·     Start   Pause     ·     Y   Motion     ·     B   Skip"
		)
		if announce > 0:
			footer = "Reduced motion" if still else "Full motion"
		caption(686, footer, 17, MINT)
