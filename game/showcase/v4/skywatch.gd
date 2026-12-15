extends RefCounted
## Derive the programme from the same authoritative slot as the club radio.
## No time or camera instructions are sent by other audience members.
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
var fresh = true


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


func take_back():
	personal = true
	watching = false
	active = -1
	announce = 0.
	original.clear()


func leave(d):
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
		d._sky_speed = original.speed
		d._speed_picker.select(d.SPEEDS.find(original.speed))
	original.clear()
	session = 0
	personal = false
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
	return (
		d.district() in OUTDOORS
		and d.borrowed_sky.is_empty()
		and d.bill_elapsed < 0.
		and not d._roof_panel.visible
		and not d._touring
		and not d._travel_waiting
		and d._travel_age < 0.
	)


func toggle(d):
	if not session or not free_view(d) or d.bill.tucked():
		return false
	var jam = d.stand.jam
	if personal:
		personal = false
		original = remember(d)
	elif (
		d.stand.dedicated
		and jam.net
		and jam.seat
		and jam.slot >= 0
		and shows.size() == PROGRAMME.size()
	):
		watching = not watching
	else:
		return false
	title = "Shared time"
	fresh = true
	announce = 4.
	return true


func hint(d):
	if not session or not free_view(d):
		return ""
	if personal:
		return "L   Rejoin shared time"
	if watching:
		return "Skywatch   ·   %s%s   ·   L   Leave" % [title, direction(d)]
	if d.stand.dedicated and d.stand.jam.net and shows.size() == PROGRAMME.size():
		return "Shared time   ·   L   Skywatch"
	return ""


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
				d._sky_index >= 0
				or d._touring
				or d._travel_waiting
				or d._travel_age >= 0.
				or d._sky_speed != 1.
				or d.booked_show != ""
			)
	if not session or personal or not free_view(d):
		return
	var jam = d.stand.jam
	var at = 0.
	if jam.net:
		if not jam.seat or jam.latest < 0:
			return
		at = jam.minute
	else:
		if d.table.packet_count < 1 or not d.table.connected:
			return
		at = d.table.state.minute
	due -= dt
	if not fresh and due > 0.:
		return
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
	due = .075 if watching and phase < CUT else .15
	if fresh or active != next:
		active = next
		d.manager.forced_phenomena.clear()
		d._sky_index = -1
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
	if active < 0 or active >= shows.size():
		return Vector3.ZERO
	var stop = shows[active]
	match PROGRAMME[active]:
		"moon":
			return d.manager.sky.get_shader_parameter("moon_direction")
		"halo_22", "nacreous", "rainbow":
			var sun: Vector3 = d.manager.sky.get_shader_parameter("sun_direction")
			return (
				Vector3(-sun.x, .33, -sun.z).normalized() if PROGRAMME[active] == "rainbow" else sun
			)
		"Snow", "Rain":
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
