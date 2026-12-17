extends Label
## The venues still own focus, input and dialogue. Present their walking prompts
## through one safe-area caption after the venue and errand updates have run.
var bill
var pinned = false
var previous = ""
var age = 0.
var receipt
var entered = ""
var arrival = 0.
var last_size = Vector2.ZERO
var band := ColorRect.new()
var band_text := ""
var band_size := Vector2.ZERO


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 500
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_color_override("font_color", Color("fff1d4"))
	add_theme_color_override("font_outline_color", Color("100d16ec"))
	add_theme_color_override("font_shadow_color", Color("06040cda"))
	add_theme_constant_override("shadow_offset_y", 2)
	add_theme_constant_override("shadow_outline_size", 5)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.show_behind_parent = true
	add_child(band)
	hide()


func tag(e):
	# A luggage ticket riveted inside the folding back lip.
	if not is_instance_valid(receipt):
		var bag = e.bag
		var flap = bag.shells[0]
		bag.box(flap, 0, .116, .006, .69, .078, .008, bag.LEATHER)
		bag.box(flap, 0, .116, .011, .674, .065, .004, Color("efce95"))
		for side in [-1., 1.]:
			bag.roundel(flap, .318 * side, .116, .014, .012, .012, .006, bag.GOLD)
		receipt = Label3D.new()
		flap.add_child(receipt)
		receipt.position = Vector3(0, .116, .015)
		receipt.font_size = 45
		receipt.pixel_size = .00065
		receipt.outline_size = 0
		receipt.modulate = Color("341c13")
		receipt.double_sided = false
	receipt.text = (
		"%d/12 KEEPSAKES   ·   %d¢   ·   %d/45 FAVOURS"
		% [e.owned.size(), e.pennies, e.memory.helped.size()]
	)
	var film = bill.demo.negative
	if not film.print_data.is_empty():
		receipt.pixel_size=.00047
		receipt.text += "    •    " + preload("res://showcase/input_device.gd").pick("F2", "RB") + "   PHOTO 215"
		if not e.bag.has_meta("negative"):
			var flap = e.bag.shells[0]
			var sleeve = e.bag.joint(flap, Vector3(.228, .039, .016))
			e.bag.set_meta("negative", true)
			e.bag.box(sleeve,0,0,0,.113,.069,.004,e.bag.WHITE)
			e.bag.box(sleeve,0,.005,.003,.105,.051,.002,e.bag.NAVY)
			for row in 2:
				for col in 6:
					var x = (col-2.5)*.016
					var y = row*.019-.005
					e.bag.roundel(sleeve,x,y,.006,.010,.012,.003,e.bag.GOLD if col==2 and row==1 else e.bag.WHITE)
					e.bag.box(sleeve,x,y-.007,.006,.013,.005,.003,e.bag.LEATHER)
	# The remaining line is the current favour or the first work hint.
	e.strip.text = e.strip.text.get_slice("\n", 1)
	e.strip.reset_size()


func suppress(label):
	if not is_instance_valid(label):
		return ""
	label.self_modulate.a = 0.
	return label.text if label.is_visible_in_tree() else ""


func walking(d, zone):
	var words = ""
	if zone == "roof":
		words = suppress(d._roof_hint)
		if d._roof_panel.visible:
			return ""
		if (
			not pinned
			and not (d._touring or d._scoping or d._travel_waiting or d._travel_age >= 0.)
		):
			if d._hint_target == d._scope and d._scope:
				return preload("res://showcase/input_device.gd").pick("E", "A") + "   Telescope"
			return words.split("    •    Follow STREET")[0]
	elif is_instance_valid(d.bar_scene):
		var post = d.bar_scene.post
		if post:
			var song = suppress(post.song_hint)
			words = suppress(post.hint)
			if is_instance_valid(post.reticle):
				post.reticle.self_modulate.a = 1. if pinned or "click" in words else 0.
			if d.bar_scene.act == d.bar_scene.Act.LIVE:
				var cue = suppress(d.bar_scene.director.invitation)
				var menu = suppress(d.bar_scene.intermission_hint)
				if d.bar_scene.director.walking:
					return cue if cue or not pinned else menu
			if zone == "arcade" and is_instance_valid(post.encore):
				var visiting = suppress(post.encore.house_bill)
				# Keep direct interactions ahead of the guest cabinet programme.
				if visiting and words.begins_with("Vantry Arcade"):
					words = visiting
			if (
				zone == "bar"
				and song
				and d.stand.dedicated
				and d.stand.jam.seat
				and "click" not in words
			):
				if bill.newsroom.reviewing(bill):
					return words
				var concert = d.stand.jam.concert.hint(d, pinned, arrival)
				if concert:
					return concert
			if zone == "bar" and song and (pinned or arrival < 5.) and "click" not in words:
				return song
			if not pinned:
				words = words.split("   ·   Esc for")[0].split("   ·   Start for")[0]
	elif is_instance_valid(d.street_scene):
		words = suppress(d.street_scene.hint)
		var postal = d.street_scene.songpost
		if postal and postal.hint:
			return postal.hint
		if postal and pinned and not postal.walk.stop and zone == "street":
			words += "\n" + postal.guide(true)
		var house = d.street_scene.house
		# A passive lead used to restart the fade at every metre. Keep the
		# moving distances and the return bearing on the pinned guide.
		if zone == "street" and not pinned and is_instance_valid(house.exterior):
			var lead = house.exterior.calls.trail
			if lead and words.begins_with(lead):
				words = lead.get_slice("   •   ", 0) + "   ·   Follow the turquoise lights"
		if (
			zone == "orison"
			and d.pending_reply >= 0
			and d.pending_reply == house.address
			and not house.reel.visible
			and house.travel < 0.
			and not house.near_lift
			and words
		):
			words = (
				"%s   ·   %s   Resume your reply"
				% [
					house.Dream.PEOPLE[house.address],
					preload("res://showcase/input_device.gd").pick("E", "A")
				]
			)
	return words


func _clear_prompt():
	# After a voice line or menu the next shot can be wordless. Reset
	# both the cache and the rendered label before making it visible again.
	hide()
	previous = ""
	text = ""
	age = 0.


func _process(dt):
	# Let the existing rail marker share the first objective's fade. Keep it
	# off the title, photo, bag and guide pages even when F1 is pinned.
	if bill.demo and bill.demo.roof_active and is_instance_valid(bill.demo._jump_beacon):
		var alpha = 0.
		if bill.visible and not bill.menu and not bill.daily.showing and not get_tree().paused:
			if pinned:
				alpha = 1.
			elif bill.table.connected and not bill.demo.stand.jam.net and (
				bill.table.state.chapter == 0
				or (bill.table.mode == bill.table.SOLO and bill.table.state.chapter == 8 and bill.table.state.cases < 6)
			):
				alpha = smoothstep(0., .42, bill.consult)
		bill.demo._jump_beacon.self_modulate.a = alpha
	if not bill.visible or not bill.demo or bill.demo._closing or bill.daily.showing:
		hide()
		return
	var d = bill.demo
	if get_tree().paused:
		hide()
		if is_instance_valid(d.errands) and d.errands.bag.visible:
			tag(d.errands)
			d.errands.strip.self_modulate.a = 1.
			bill.queue_redraw()
		return
	var zone = d.district()
	if zone != entered:
		entered = zone
		arrival = 0.
	arrival += dt
	var words = walking(d, zone)
	var e = d.errands
	var shopping = is_instance_valid(e) and e.bag.visible
	if is_instance_valid(e):
		e.strip.self_modulate.a = 1. if shopping or pinned else 0.
		if shopping:
			tag(e)
		elif not pinned and e.strip.is_visible_in_tree():
			var info = e.strip.text.split("\n")
			if e.remaining > 0.:
				words = e.toast
			elif (
				info.size() > 1 and info[1] != e.objective() and not info[1].begins_with("In hand")
			):
				words = info[1]
	if (
		(is_instance_valid(d.street_scene) and d.street_scene.house.reel.visible)
		or bill.shared_card()
		or (d.stand.dedicated and (d.stand.jam.dreams.active() or bill.marquee.showing))
		or (zone == "bar" and bill.table.state.chapter == 7 and bill.table.connected and not pinned)
	):
		_clear_prompt()
		return
	if shopping or d.atelier.visible or bill.menu or (zone == "roof" and d._roof_panel.visible):
		_clear_prompt()
		return
	# Existing voice captions honour player-selected placement and font size.
	if voice_active(d):
		_clear_prompt()
		return
	var booking_visible = false
	var keep = pinned or "to resume" in words
	var playing_box = false
	var jam = d.stand.jam
	if (
		d.stand.dedicated
		and jam.net
		and jam.home
		and jam.voices
		and not pinned
		and not jam.shelf
		and (not jam.direction or jam.kind == jam.VISIT)
	):
		if jam.editing or jam.direction or (jam.placed & 32 and bill.consult > 0.):
			playing_box = true
			words = jam.caption(d.stand.selected)
			keep = jam.editing or jam.kind == jam.VISIT and not jam.shared
	if pinned or d.skywatch.announce > 0.:
		var sky = d.skywatch.hint(d)
		if sky and not "to resume" in words:
			# Keep the actual title, date and cycle controls in view while
			# reading a poster. The borrowed tour only needs its exit key.
			if zone == "street" and d.street_scene._reading_bill():
				words = d.street_scene.hint.text
				if d.skywatch.following:
					var key = bill.sky_key()
					words += "    •    " + key + "   Leave tour"
				else:
					words += "\n" + sky
			else:
				words = sky + ("\n" + words if pinned and words else "")
			keep = true
	if (
		not pinned
		and d.book.timer > 0.
		and not d.call_reward_visible()
		and zone != "performance"
	):
		words = d.book.toast_text(bill.Device.is_pad())
		keep = true
	if d.stand.dedicated and jam.walk.guiding(d, jam):
		var route = d.memorial.hint
		if route and (d.memorial.touring or bill.consult > 0.):
			words = route + ("\n" + d.book.toast_text(bill.Device.is_pad()) if d.book.timer > 0. else "")
			keep = true
			booking_visible = true
	if d.cinema.notice > 0. and not playing_box and not d._scoping:
		words = d.cinema.caption
		keep = true
	elif pinned and not playing_box and zone == "roof":
		words += (
			"\n"
			+ preload("res://showcase/input_device.gd").pick("Z", "View")
			+ "   Camera   ·   "
			+ d.cinema.caption
		)
	if (
		not pinned
		and not playing_box
		and d.cinema.shot in ["stage", "gallery", "solo", "duet", "local"]
		and d.cinema.notice <= 0.
	):
		words = ""
	var desk = d.street_scene.songpost if is_instance_valid(d.street_scene) else null
	if desk and not playing_box and not desk.hint and d.cinema.notice <= 0.:
		var direction = desk.walk.caption(desk, pinned)
		if direction:
			words = direction
			keep = true
			booking_visible = true
	if desk and desk.hint and not playing_box:
		words = desk.hint
		keep = true
	# Five seconds to join. Don't let a jam close-up hide a live invitation.
	if (zone == "bar" and d.stand.dedicated and jam.seat and "click" not in words
		and not bill.newsroom.reviewing(bill)):
		var booking = jam.concert
		if booking.phase == booking.BOARDING or booking.reserved() or booking.now < booking.expires or arrival < 6. or pinned:
			var notice = booking.hint(d, pinned, arrival)
			if notice:
				words = notice
				booking_visible = true
				keep = true
	if zone == "performance" and not pinned and d.cinema.notice <= 0.:
		words = ""
	if zone == "arcade" and d.negative.in_shop() and not playing_box:
		words += ("\n" if words else "") + preload("res://showcase/input_device.gd").pick("F2", "RB") + "   View Negative 215"
	if zone == "orison" and d.arranger.hint:
		words = d.arranger.hint
		keep = true
		playing_box = true
	elif zone == "orison" and d.turntable.hint:
		words = d.turntable.hint
		keep = true
		playing_box = true
	# Aiming at a shelf is more specific than the visit status or today's outing.
	# Keep the actual use key visible, even on a long look.
	elif zone == "orison" and d.street_scene.house.prize_hint and not (
		d.stand.dedicated and (jam.editing or jam.shelf)
	):
		words = d.street_scene.house.prize_hint
		keep = true
		playing_box = true
	# At a tenant's telephone the personal action belongs beside the club
	# invitation. Never replace it with an unrelated daily destination.
	if zone == "orison" and d.stand.dedicated and (jam.dreams.room >= 0 or bill.marquee.route(d) >= 0):
		keep = true
	elif not playing_box and not booking_visible and (pinned or not keep):
		var daily = bill.daily.hint(bill)
		if daily:
			if pinned and words and not "\n" in words:
				words += "\n" + daily
			elif not pinned or not words:
				words = daily
			keep = true
	if words != previous:
		previous = words
		# Each tick changes the countdown text. Keep its ink at full opacity.
		var directing = zone == "orison" and d.stand.dedicated and bill.marquee.route(d) >= 0
		age = .14 if playing_box or booking_visible or directing else 0.
		text = words.replace("•", "·").strip_edges()
	age += dt
	var screen = get_viewport_rect().size
	if last_size != screen:
		last_size = screen
		var px = clampi(roundi(screen.y * .024), 16, 42)
		add_theme_font_size_override("font_size", px)
		add_theme_constant_override("outline_size", maxi(3, roundi(px * .16)))
		offset_left = screen.x * .07
		offset_right = -offset_left
		offset_top = -screen.y * .23
		offset_bottom = -screen.y * .065
	modulate.a = smoothstep(0., .14, age) * (1. if keep else 1. - smoothstep(3.8, 4.55, age))
	visible = text != "" and modulate.a > 0.
	if visible:
		_fit_band()


func _fit_band():
	band.color = Color(Color("100d16"), SubtitleStyle.background())
	if text == band_text and size == band_size:
		return
	band_text = text
	band_size = size
	var px := get_theme_font_size("font_size")
	var font := get_theme_font("font")
	var width := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var rows := maxi(1, get_line_count())
	var height := rows * get_line_height() + (rows - 1) * get_theme_constant("line_spacing")
	band.size = Vector2(minf(size.x, width) + px * 1.6, height + px * .6).ceil()
	band.position = Vector2((size.x - band.size.x) * .5, size.y - height - px * .3).round()


func voice_active(d):
	if is_instance_valid(d.bar_scene) and d.bar_scene.post:
		var post = d.bar_scene.post
		return (post.banter and not post.banter.quiet()) or (post.escort and post.escort.speaking())
	if is_instance_valid(d.street_scene):
		var bot = d.street_scene.escort
		return is_instance_valid(bot) and bot.speaking()
	return false
