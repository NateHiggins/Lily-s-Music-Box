extends RefCounted
## Civil dates belong to the calendar. The tram, freight shift and musical
## clocks retain their own elapsed seconds even when a visitor changes sky.
const Calendar = preload("res://showcase/programme.gd")
const MONTH_START = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365]
const OPENING = 313  # Nov 10 is day zero in the detached 1928-29 year.
var _second = -1
var _stamp = 0.
var _year = 0
var _expected = INF
var _posted = 0
var _started = false


static func index_for(month: int, date: int) -> int:
	if month < 1 or month > 12:
		return -1
	if month == 2 and date == 29:
		date = 28
	if date < 1 or date > MONTH_START[month] - MONTH_START[month - 1]:
		return -1
	return posmod(MONTH_START[month - 1] + date - 1 - OPENING, 365)


func local_minute():
	# Read local wall time rather than assuming a fixed UTC offset. Retain
	# the fractional second between samples so motion never steps at 1 Hz.
	var now = Time.get_unix_time_from_system()
	var second = floori(now)
	if second != _second:
		var local = Time.get_datetime_dict_from_system()
		_year = local.year
		_stamp = index_for(local.month, local.day) * 1440. + local.hour * 60.
		_stamp += local.minute + local.second / 60.
		_second = second
	return _stamp + (now - second) / 60.


func club_live(d):
	var jam = d.stand.jam
	return (d.stand.dedicated and jam.net and jam.seat and jam.latest >= 0
		and not jam.message and jam.orbit_enabled)


func day(d):
	var at = d.stand.jam.minute if club_live(d) else local_minute()
	return posmod(floori(at / 1440.), 365)


# While visiting a different sky, the public shifts still belong to today.
# An earlier private table keeps its shared elapsed-time schedule.
func civil(d):
	if club_live(d):
		return d.stand.jam.minute
	if d.stand.jam.net or d.table.mode > d.SessionTable.SOLO:
		return -1.
	return local_minute()


static func month_for(index):
	var ordinal = posmod(index + OPENING, 365)
	var month = 1
	while ordinal >= MONTH_START[month]:
		month += 1
	return month


func start(d):
	_started = true
	_expected = local_minute()
	d.preview_clock.seek(_expected)
	d.refresh_weather()


func resume(d):
	d.booked_show = ""
	d.manager.forced_phenomena.clear()
	d._sky_index = -1
	d._sky_flash_left = 0.
	d._sky_picker.select(0)
	d._sky_picker.ensure_current_is_visible()
	d._sky_speed = 1.
	d._speed_picker.select(d.SPEEDS.find(1.))
	d._published_position = INF
	_posted = 0
	_expected = INF
	if not d.skywatch.session:
		start(d)


func advance(d, dt):
	if not _started or d._closing or d.get_tree().paused:
		return
	if d.skywatch.session or d.skywatch.current(d):
		_expected = INF
		return
	if (d.skywatch.personal or not d.borrowed_sky.is_empty() or d.bill_elapsed >= 0.
		or d._roof_panel.visible or d._touring or d._travel_waiting or d._travel_age >= 0.):
		return
	var at = d.preview_clock.position_minutes
	# Preserve direct PreviewClock seeks as well as visits via Vantry.
	if (d._sky_index >= 0 or d._sky_speed != 1. or d.booked_show
		or (is_finite(_expected) and absf(wrapf(at - _expected, -262800., 262800.)) > .002)):
		d.skywatch.take_back(d)
		return
	_expected = local_minute()
	if absf(at - _expected) > .1:
		d.tick_left = 0.
	# Roof._process integrates the selected speed once per frame. After
	# landing it no longer drives the weather, so keep the same cadence here.
	if d.roof_active:
		d.preview_clock.seek(_expected - dt / 60.)
		return
	d.preview_clock.seek(_expected)
	d.tick_left -= dt
	if d.tick_left <= 0.:
		d.tick_left = .15
		d.refresh_weather()
	else:
		d.manager.present_sky_motion(_expected * 60.)


func update_bill(d):
	if (not _started or d.booked_show or not d.borrowed_sky.is_empty()
		or not d.skywatch.borrowed_bill.is_empty()):
		return
	var month = month_for(day(d))
	if _posted == month:
		return
	var venue = d.skywatch._venue_for(d)
	if not is_instance_valid(venue) or venue.act != venue.Act.BEFORE_SHOW:
		return
	var show = Calendar.ORDER[month - 1]
	if d.programme.performance != show:
		var next = Calendar.calendar(d.programme, {"year": _year, "month": month})
		for key in ["month", "edition", "performance", "records"]:
			d.programme[key] = next[key]
		if is_instance_valid(venue.post):
			if is_instance_valid(venue.post.jukebox):
				venue.post.jukebox.restock(next.records)
			if is_instance_valid(venue.post.resident_hall):
				venue.post.resident_hall.counter.restock(next.records)
	if venue.show_id != show:
		d.skywatch._print_bill(d, show, "")
	_posted = month
