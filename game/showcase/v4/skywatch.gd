extends RefCounted
## Derive the programme from the same authoritative slot as the club radio.
## A private host can also offer a Vantry stop and a seasonal bill.
## No audience member moves another player's body or camera.
const Calendar = preload("res://showcase/programme.gd")
const STOP = 255
const HELD = 256
const BILL = 512
const PROGRAMME = ["aurora", "Snow", "halo_22", "Rain", "mammatus", "moon", "nacreous", "rainbow"]
const OUTDOORS = ["roof", "street", "shop", "overlook", "car"]
const CUT = 2.
var shows = []
var session = 0
var personal = false
var watching = false
var original = {}
var active = -1
var title = ""
var announce = 0.
var due = 0.
var visual_minute = INF
var fresh = true
var following = false
var last_cue = -1
var borrowed_bill = {}
var advertised = 0


# One bounded integer. Zero in either field means no selection. Both
# sides resolve the stop and poster against the same packaged repertoire.
static func valid_cue(value):
	return (
		value is int
		and value >= 0
		and value < (Calendar.ORDER.size() + 1) * BILL
		and (not (value & HELD) or (value & STOP) != 0)
	)


func publish(d, peer):
	# A local live set borrows a different date just for its exterior cuts.
	var before = d.borrowed_sky
	var index = before.get("index", d._sky_index)
	var effects = before.get("effects", d.manager.forced_phenomena)
	var cue = (Calendar.ORDER.find(d.booked_show) + 1) * BILL
	if index >= 0 and index < mini(STOP, d._stops.size()):
		cue |= index + 1
		var key = d._stops[index].get("id", "")
		if key != "emergence" and effects.has(key):
			cue |= HELD
	peer.sky_cue = cue
	return before.get("at", d.preview_clock.position_minutes)


func _venue_for(d):
	return d.bar_scene if is_instance_valid(d.bar_scene) else d.parked_bar


func _print_bill(d, show, booked):
	var venue = _venue_for(d)
	if is_instance_valid(venue) and venue.act == venue.Act.BEFORE_SHOW and venue.show_id != show:
		venue.choose_show(show)
	var face = d.world.bar_region.find_child("StreetShowbill", true, false)
	if face:
		face.get_parent().reprint(show)
	d.booked_show = booked


func _release_bill(d):
	if not borrowed_bill.is_empty():
		_print_bill(d, borrowed_bill.show, borrowed_bill.booked)
		borrowed_bill.clear()


func _follow_bill(d, cue):
	var month = (cue >> 9) - 1
	if month < 0:
		_release_bill(d)
		return
	var venue = _venue_for(d)
	if not is_instance_valid(venue) or venue.act != venue.Act.BEFORE_SHOW:
		return
	var show = Calendar.ORDER[month]
	if show == d.booked_show and show == venue.show_id:
		return
	if borrowed_bill.is_empty():
		borrowed_bill = {"show": venue.show_id, "booked": d.booked_show}
	_print_bill(d, show, show)


func _stop_index(d, cue):
	var index = (cue & STOP) - 1
	return index if index < d._stops.size() else -1


func _receive_stop(d, cue):
	var index = _stop_index(d, cue)
	d._sky_index = index
	d._sky_flash_left = 0.
	d._sky_picker.select(maxi(0, index))
	d._sky_picker.ensure_current_is_visible()
	if index < 0:
		return
	var stop = d._stops[index]
	# Do not call _visit_stop. It also frames the camera and moves the player.
	if cue & HELD and stop.has("id") and stop.id != "emergence":
		d.manager.force_phenomenon(stop.id, 1., rad_to_deg(float(stop.bearing)))


func _shared_title(d):
	var index = _stop_index(d, last_cue)
	if index >= 0 and d._stop_holds():
		return d._stops[index].title
	if last_cue >= BILL:
		return Calendar.arrangement(Calendar.ORDER[(last_cue >> 9) - 1]).title
	return "Following host"


func collect(d):
	shows.clear()
	for key in PROGRAMME:
		for stop in d._stops:
			if stop.get("id", stop.get("subject", stop.title)) == key:
				shows.append(stop)
				break


func remember(d):
	return {
		"at": d.preview_clock.position_minutes,
		"effects": d.manager.forced_phenomena.duplicate(true),
		"index": d._sky_index,
		"speed": d._sky_speed
	}


func take_back(d, posting = false):
	if posting:
		# select_performance has just printed the new local bill.
		borrowed_bill.clear()
	else:
		_release_bill(d)
	following = false
	last_cue = -1
	personal = true
	watching = false
	active = -1
	announce = 0.
	original.clear()


func leave(d):
	_release_bill(d)
	following = false
	last_cue = -1
	advertised = 0
	if not original.is_empty():
		if not d.borrowed_sky.is_empty():
			d.borrowed_sky = original.duplicate(true)
		else:
			d.manager.forced_phenomena.clear()
			d.manager.forced_phenomena.merge(original.effects)
			d._sky_index = original.index
			d.preview_clock.seek(original.at)
			d._published_position = INF
			d.refresh_weather()
		d._sky_picker.select(maxi(original.index, 0))
		d._sky_picker.ensure_current_is_visible()
		d._sky_speed = original.speed
		d._speed_picker.select(d.SPEEDS.find(original.speed))
	original.clear()
	session = 0
	# An explicitly chosen personal visit survives a disconnect.
	watching = false
	fresh = true
	active = -1
	announce = 0.


func current(d):
	var jam = d.stand.jam
	if jam.net and not jam.hosting and not jam.message:
		return jam.net.get_instance_id()
	if d.table.mode == d.SessionTable.GUEST and d.table.net and d.table.connected:
		return d.table.net.get_instance_id()
	return 0


func free_view(d):
	return d.district() in OUTDOORS and _free_clock(d)


func _free_clock(d):
	return (
		d.borrowed_sky.is_empty()
		and d.bill_elapsed < 0.
		and not d._roof_panel.visible
		and not d._touring
		and not d._travel_waiting
		and d._travel_age < 0.
	)


func toggle(d):
	if (not session and not personal) or not free_view(d) or d.bill.tucked():
		return false
	var jam = d.stand.jam
	if personal:
		personal = false
		d.daybook.resume(d)
		if not session:
			return true
		original = remember(d)
	elif (
		d.stand.dedicated
		and jam.net
		and jam.seat
		and jam.slot >= 0
		and shows.size() == PROGRAMME.size()
	):
		watching = not watching
	elif not d.stand.dedicated:
		following = not following
		if not following:
			_release_bill(d)
	else:
		return false
	title = "Shared time"
	fresh = true
	announce = 4.
	return true


# Other venues use Up for local actions. On the street the player
# has to be looking at the poster. Leave an active dispatch alone.
func pad_available(d):
	if not session and not personal:
		return false
	if d.district() == "roof":
		return true
	if d.district() != "street":
		return false
	var street = d.street_scene
	return (
		street.phase == street.Phase.WALK
		and not street.zoom
		and not street.subway.inside
		and street._reading_bill()
		and not street.house.exterior.calls.shipment()
	)


func hint(d):
	if (not session and not personal) or not free_view(d):
		return ""
	var key = d.bill.sky_key()
	if personal:
		return key + ("   Rejoin shared time" if session else "   Return to local time")
	if following:
		return _shared_title(d) + direction(d) + "   ·   " + key + "   Leave host’s tour"
	if not d.stand.dedicated:
		return "Shared time   ·   " + key + "   Follow host’s sky and posters"
	var line = ""
	if watching:
		line = "Skywatch   ·   %s%s   ·   %s   Leave" % [title, direction(d), key]
	elif d.stand.jam.net and shows.size() == PROGRAMME.size():
		line = "Shared time   ·   " + key + "   Skywatch"
	return line


func tick(d, dt):
	announce = maxf(0., announce - dt)
	var id = current(d)
	if id != session:
		if session:
			leave(d)
		session = id
		if id:
			collect(d)
			personal = (
				personal
				or d._sky_index >= 0
				or d._touring
				or d._travel_waiting
				or d._travel_age >= 0.
				or d._sky_speed != 1.
				or d.booked_show != ""
			)
	if not session or personal:
		return
	var jam = d.stand.jam
	var at = 0.
	var offer = 0
	if jam.net:
		if not jam.seat or jam.latest < 0:
			return
		at = jam.minute
		if not d.stand.dedicated:
			offer = jam.sky_cue
	else:
		if d.table.packet_count < 1 or not d.table.connected:
			return
		at = d.table.state.minute
		offer = d.table.state.sky_cue
	if offer != advertised:
		advertised = offer
		if offer and not following:
			announce = 4.
	if following and d.borrowed_sky.is_empty() and d.bill_elapsed < 0.:
		_follow_bill(d, offer)
	# Keep the clock and the city outside interior windows moving together.
	# An active concert or a personal trip retains its own sky.
	var live = d.daybook.club_live(d) and not watching
	if not _free_clock(d) or (not live and d.district() not in OUTDOORS):
		return
	if live:
		# Advance fractions between packets, never the server's release date.
		var age = clampf(jam.age - jam.press_snapshot, 0., .25)
		at = minf((floorf(at / 1440.) + 1.) * 1440. - .000001, at + age / 60.)
		d.preview_clock.seek(at)
	var cue = offer if following else 0
	if cue != last_cue:
		fresh = true
		if following and cue:
			announce = 4.
	due -= dt
	if original.is_empty():
		original = remember(d)
	var target = {}
	var phase = 0.
	var next = -1
	if watching:
		next = jam.slot % shows.size()
		target = shows[next]
		phase = clampf(jam.clock - jam.slot * jam.SLOT, 0., float(jam.SLOT))
		at = sample(next, phase, jam.SLOT)
	# The club programme already has a compensated musical clock. For
	# private tables ease only small packet steps, never a deliberate seek.
	var jump = fresh or next != active or not is_finite(visual_minute)
	var gap = 0. if jump else wrapf(at - visual_minute, -262800., 262800.)
	if jump or watching or absf(gap) > 2. or absf(gap) < .000001:
		visual_minute = at
	else:
		visual_minute = fposmod(visual_minute + gap * (1. - exp(-dt * 14.)), 525600.)
	var crossing = watching and phase < CUT
	if not jump and not crossing and due > 0.:
		d.manager.present_sky_motion(visual_minute * 60.)
		return
	due = .15
	if fresh or active != next:
		active = next
		d.manager.forced_phenomena.clear()
		last_cue = cue
		_receive_stop(d, cue)
		d._sky_speed = 1.
		d._speed_picker.select(d.SPEEDS.find(1.))
		if watching:
			title = target.title
			announce = 4.
		d._published_position = INF
		fresh = false
	if (
		watching
		and target.has("id")
		and phase >= CUT * .5
		and not d.manager.forced_phenomena.has(target.id)
	):
		d.manager.force_phenomenon(target.id, 1., rad_to_deg(float(target.bearing)))
		d._published_position = INF
	d.preview_clock.seek(at)
	d.refresh_weather()
	if visual_minute != at:
		d.manager.present_sky_motion(visual_minute * 60.)
	# The roof's own refresh can resume as soon as the player takes over.
	d.tick_left = .2


func sample(index, phase, seconds):
	var finish = float(shows[index].minute)
	if phase >= CUT:
		return finish + (phase - CUT) * .1
	var start = float(shows[posmod(index - 1, shows.size())].minute) + (seconds - CUT) * .1
	var arc = wrapf(finish - start, -720., 720.)
	var t = smoothstep(0., CUT, phase)
	return (start if t < .5 else finish - arc) + arc * t


# Short stage directions from the live ephemeris. Never steer the lens.
func sightline(d):
	var stop
	if following:
		var index = _stop_index(d, last_cue)
		if index < 0 or not d._stop_holds():
			return Vector3.ZERO
		stop = d._stops[index]
	elif active >= 0 and active < shows.size():
		stop = shows[active]
	else:
		return Vector3.ZERO
	match stop.get("id", stop.get("subject", stop.title)):
		"moon", "lunar":
			return d.manager.sky.get_shader_parameter("moon_direction")
		"halo_22", "nacreous", "rainbow":
			var sun: Vector3 = d.manager.sky.get_shader_parameter("sun_direction")
			return Vector3(-sun.x, .33, -sun.z).normalized() if stop.id == "rainbow" else sun
	if not stop.has("bearing"):
		return Vector3.ZERO
	var bearing = float(stop.bearing)
	return Vector3(sin(bearing), .58, -cos(bearing)).normalized()


func direction(d):
	var at = sightline(d)
	if at == Vector3.ZERO:
		return ""
	var local = d.player.camera.global_basis.inverse() * at
	if local.z > .8:
		return "   ·   Behind you"
	if absf(local.x) > .48:
		return "   ·   Look left" if local.x < 0. else "   ·   Look right"
	if local.y > .36:
		return "   ·   Look up"
	if local.y < -.36:
		return "   ·   Lower the lens"
	return ""
