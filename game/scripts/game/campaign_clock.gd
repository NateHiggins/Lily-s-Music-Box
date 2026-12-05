class_name CampaignClock
extends RefCounted
## Authored civil date; local hour/minute sampled once, elapsed simulation saved.

const CALENDAR_PATH := "res://data/campaign_calendar.json"
const SCHEMA_VERSION := 2
const MINUTES_PER_DAY := 1440
const DAY_NAMES := ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const LAST_ORDINAL := 3652058 # 9999-12-31; 0001-01-01 = 0.
const PrologueState := preload("res://scripts/game/prologue_state.gd")

## Deterministic creation seam. Date fields have no authority; reload never calls it.
var creation_time_provider: Callable
var validation_error := ""
var _state: Dictionary = {}


func bind_state() -> bool:
	if RealityState.save_write_blocked:
		validation_error = "The saved campaign is protected; no new clock was created."
		return false
	if not validate_saved_state():
		return false
	_state = RealityState.data.get("campaign_clock", {})
	if _state.is_empty():
		return _initialize_authored_epoch()
	if not _state.has("schema_version"):
		return _migrate_legacy()
	return true


## No sampling or mutation; load validates before older save-version migration.
func validate_saved_state() -> bool:
	validation_error = ""
	var checked := validate_snapshot(RealityState.data.get("campaign_clock", {}))
	return true if checked.ok else _invalid(str(checked.error))


## Every read binds and so re-validates the saved record (about 11 microseconds); the routes, wardrobe and
## schedule read the clock many times a frame (order w836d04dd9eb9, 2026-11-30). The verdict is a pure function
## of the record, so the last one is kept on the main thread while the record is unchanged: the same hash and an equal
## copy. A changed value or a changed number type changes the hash, and it is checked afresh.
static var _checked_hash := 0
static var _checked_record: Dictionary = {}
static var _checked_verdict: Dictionary = {}

## Pure inspection of a detached candidate; no sampling, mutation or notices.
static func validate_snapshot(saved: Variant) -> Dictionary:
	# Background save verification uses detached snapshots. It must never read
	# or replace the memoized live clock record while the main thread uses it.
	if not Thread.is_main_thread():
		return _validate_snapshot(saved)
	if saved is Dictionary and not _checked_verdict.is_empty():
		var key := (saved as Dictionary).hash()
		if key == _checked_hash and saved == _checked_record:
			return _checked_verdict.duplicate()
	var verdict := _validate_snapshot(saved)
	if saved is Dictionary:
		_checked_hash = (saved as Dictionary).hash()
		_checked_record = (saved as Dictionary).duplicate(true)
		_checked_verdict = verdict.duplicate()
	return verdict


static func _validate_snapshot(saved: Variant) -> Dictionary:
	if saved is not Dictionary:
		return {"ok":false,"error":"The saved campaign clock is not a record."}
	var value: Dictionary = saved
	if value.is_empty():
		return {"ok":true}
	if not _integer_between(value.get("start_minute_of_day"), 0, 1439) \
			or not _finite_number(value.get("elapsed_minutes")) \
			or float(value.elapsed_minutes) < 0.0:
		return {"ok":false,"error":"The saved start time or elapsed duration is invalid."}
	if not value.has("schema_version"):
		var last_key := 365 if str(value.get("epoch_date", "")) == "TEST_INJECTED" else 366
		if str(value.get("start_weekday", "")) not in DAY_NAMES \
				or not _integer_between(value.get("start_doy"), 1, last_key) \
				or float(value.elapsed_minutes) > 4000000000.0:
			return {"ok":false,"error":"The legacy campaign clock is incomplete or outside the calendar range."}
		return {"ok":true}
	if not _integer_between(value.get("schema_version"), SCHEMA_VERSION, SCHEMA_VERSION):
		return {"ok":false,"error":"This campaign clock version is not supported."}
	var mode := str(value.get("calendar_mode", ""))
	if mode == "test_schedule_365":
		if str(value.get("start_weekday", "")) not in DAY_NAMES \
				or not _integer_between(value.get("start_doy"), 1, 365) \
				or float(value.elapsed_minutes) > 4000000000.0:
			return {"ok":false,"error":"The injected schedule clock is invalid."}
		return {"ok":true}
	if mode != "gregorian" or not _valid_date_values(value):
		return {"ok":false,"error":"The saved campaign date is invalid."}
	if str(value.get("timezone", "")) != "America/New_York" \
			or not _integer_between(value.get("utc_offset_minutes"), -300, -300):
		return {"ok":false,"error":"The saved campaign time zone is invalid."}
	if value.has("blackout_snap_elapsed"):
		var snap: Variant = value.blackout_snap_elapsed
		if not _finite_number(snap) or float(snap) < 0.0 or float(snap) > float(value.elapsed_minutes):
			return {"ok":false,"error":"The saved blackout crossing is invalid."}
	var ordinal := _ordinal(int(value.year), int(value.month), int(value.day_of_month))
	if float(value.elapsed_minutes) >= float(LAST_ORDINAL - ordinal + 1) * MINUTES_PER_DAY \
			- float(value.start_minute_of_day):
		return {"ok":false,"error":"The saved campaign duration exceeds the calendar range."}
	if str(value.get("epoch_date", "")) != _date_string(value) \
			or str(value.get("start_weekday", "")) != DAY_NAMES[ordinal % 7] \
			or not _integer_between(value.get("start_doy"), _schedule_doy(value), _schedule_doy(value)):
		return {"ok":false,"error":"The saved campaign date fields disagree."}
	return {"ok":true}


func _invalid(reason: String) -> bool:
	validation_error = reason
	RealityState.block_invalid_campaign_clock(reason)
	return false


func _authored_date() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CALENDAR_PATH))
	if parsed is not Dictionary:
		return {}
	var calendar: Dictionary = parsed
	var date := {"year": calendar.get("year"), "month": calendar.get("month"),
			"day_of_month": calendar.get("day")}
	if not _integer_between(calendar.get("schema_version"), 1, 1) \
			or not _valid_date_values(date) \
			or str(calendar.get("timezone", "")) != "America/New_York" \
			or not _integer_between(calendar.get("utc_offset_minutes"), -300, -300):
		return {}
	return date


func _initialize_authored_epoch() -> bool:
	var date := _authored_date()
	if date.is_empty():
		return _invalid("The authored campaign calendar is invalid.")
	var sample: Variant = creation_time_provider.call() if creation_time_provider.is_valid() \
			else _sample_local_minute_of_day()
	if sample is not Dictionary:
		return _invalid("The campaign creation time could not be sampled.")
	if not _integer_between(sample.get("hour"), 0, 23) \
			or not _integer_between(sample.get("minute"), 0, 59):
		return _invalid("The campaign creation time could not be sampled.")
	_state = _civil_record(date, int(sample.hour) * 60 + int(sample.minute))
	RealityState.data.campaign_clock = _state
	RealityState.commit()
	return true


## Sole world-calendar host read; no host date, seconds, zone or DST authority.
func _sample_local_minute_of_day() -> Dictionary:
	var time := Time.get_time_dict_from_system()
	return {"hour": int(time.hour), "minute": int(time.minute)}


func _migrate_legacy() -> bool:
	var old := _state.duplicate(true)
	if str(old.get("epoch_date", "")) == "TEST_INJECTED":
		_state.schema_version = SCHEMA_VERSION
		_state.calendar_mode = "test_schedule_365"
	else:
		var date := _authored_date()
		if date.is_empty():
			return _invalid("The authored campaign calendar is invalid.")
		_state = _civil_record(date, int(old.start_minute_of_day))
		_state.elapsed_minutes = float(old.elapsed_minutes)
		_state.migration = "host_date_rebased_to_authored_date; start_time_and_elapsed_preserved"
	RealityState.data.campaign_clock = _state
	RealityState.commit()
	return true


static func _civil_record(date: Dictionary, minute: int) -> Dictionary:
	var ordinal := _ordinal(int(date.year), int(date.month), int(date.day_of_month))
	return {"schema_version": SCHEMA_VERSION, "calendar_mode": "gregorian",
			"year": int(date.year), "month": int(date.month), "day_of_month": int(date.day_of_month),
			"timezone": "America/New_York", "utc_offset_minutes": -300,
			"epoch_date": _date_string(date), "start_weekday": DAY_NAMES[ordinal % 7],
			"start_doy": _schedule_doy(date), "start_minute_of_day": minute,
			"elapsed_minutes": 0.0}


## Explicit civil fixture seam. Production creates from CALENDAR_PATH.
func configure_date(year: int, month: int, day_of_month: int, minute := 0) -> bool:
	var date := {"year": year, "month": month, "day_of_month": day_of_month}
	if not _valid_date_values(date) or minute < 0 or minute >= MINUTES_PER_DAY:
		return false
	_state = _civil_record(date, minute)
	RealityState.data.campaign_clock = _state
	RealityState.commit()
	return true


## The prologue's final handoff only. Intermediate sky frames never call this.
## Adopt clock and acknowledgement in one snapshot; retries cannot rewind time.
func apply_prologue_destination() -> bool:
	if RealityState.save_write_blocked:return false
	var opening:=PrologueState.restore(RealityState.data.get("prologue",{}))
	if opening.is_empty() or opening.phase not in ["temporal_synchronization","title_reveal","prologue_complete"]:return false
	if opening.target.is_empty() or not validate_saved_state():return false
	var saved:Dictionary=RealityState.data.get("campaign_clock",{})
	if saved.is_empty() or saved.get("calendar_mode","")!="gregorian":return false
	if opening.effects.clock_applied:return true
	if opening.phase!="temporal_synchronization" or (not opening.skipped and "destination_accepted" not in opening.events):return false
	# Match the user's civil month/day/time inside the historical annual loop.
	# Keep the sampled host anchor immutable and Queens' fixed -05:00 reference.
	var destination:=PrologueState.annual_destination(opening.target)
	if destination.is_empty():return false
	var local_seconds:int=int(destination.utc_unix_seconds)-18000
	if local_seconds<PrologueState.MIN_UNIX or local_seconds>PrologueState.MAX_UNIX:return false
	var local:=Time.get_datetime_dict_from_unix_time(local_seconds)
	# Keep elapsed gameplay cursors monotonic while changing the civil epoch.
	# The saved epoch is minute-granular: preserve elapsed to within one forward
	# minute and align its fractional part with the exact destination second.
	var previous_elapsed:=float(saved.elapsed_minutes)
	var retained_elapsed:=floorf(previous_elapsed)+float(local.second)/60.0
	if retained_elapsed<previous_elapsed:retained_elapsed+=1.0
	var epoch_seconds:=PrologueState.wrap_loop_utc(float(local_seconds)+18000.0-roundf(retained_elapsed*60.0))-18000.0
	var epoch:=Time.get_datetime_dict_from_unix_time(int(round(epoch_seconds)))
	if int(epoch.second)!=0:return false
	var candidate:=_civil_record({"year":epoch.year,"month":epoch.month,"day_of_month":epoch.day},int(epoch.hour)*60+int(epoch.minute))
	candidate.elapsed_minutes=retained_elapsed
	if not validate_snapshot(candidate).ok:return false
	var acknowledged:=PrologueState.applied(opening,"clock_applied")
	if acknowledged.is_empty():return false
	_state=candidate
	RealityState.data.campaign_clock=candidate
	RealityState.data.prologue=acknowledged
	RealityState.commit()
	return true


## Legacy fixtures combine arbitrary weekdays and 365-key dates. Their abstract
## calendar remains explicit and cannot claim a Gregorian civil date.
func configure_start(day: String, doy := 1, minute_of_day := 0) -> bool:
	if day not in DAY_NAMES or doy < 1 or doy > 365 \
			or minute_of_day < 0 or minute_of_day >= MINUTES_PER_DAY:
		return false
	_state = {"schema_version": SCHEMA_VERSION, "calendar_mode": "test_schedule_365",
			"start_weekday": day, "start_doy": doy, "start_minute_of_day": minute_of_day,
			"elapsed_minutes": 0.0, "epoch_date": "TEST_INJECTED"}
	RealityState.data.campaign_clock = _state
	RealityState.commit()
	return true


func elapsed_minutes() -> float:
	return float(_state.elapsed_minutes) if bind_state() else 0.0


func absolute_minutes() -> float:
	if not bind_state():
		return NAN
	var ordinal := _ordinal(int(_state.year), int(_state.month), int(_state.day_of_month)) \
			if str(_state.calendar_mode) == "gregorian" else int(_state.start_doy) - 1
	return float(ordinal) * MINUTES_PER_DAY + float(_state.start_minute_of_day) \
			+ float(_state.elapsed_minutes)

func _calendar_projection(minutes:float) -> float:
	# Preserve monotonic elapsed/deadline time. Only the acknowledged new
	# prologue campaign repeats its civil calendar; detached clocks and V1
	# fixtures retain their own projection. No second clock or saved mode.
	if _state.get("calendar_mode","")!="gregorian" or not is_same(_state,RealityState.data.get("campaign_clock",{})):return minutes
	var opening:Variant=RealityState.data.get("prologue",{})
	if opening is not Dictionary or opening.get("effects") is not Dictionary or opening.effects.get("clock_applied",false)!=true:return minutes
	var beginning:=float(_ordinal(1970,1,1))*MINUTES_PER_DAY+float(PrologueState.LOOP_START_UTC-18000)/60.0
	var year:=1928 if int(_state.month)*100+int(_state.day_of_month)>=1110 else 1929
	var day:=mini(int(_state.day_of_month),_days_in_month(year,int(_state.month)))
	# Older unshipped century-preview saves keep their raw epoch/elapsed bytes;
	# rebase their civil view by month/day, not by accumulated leap-year drift.
	var shift:=float(_ordinal(year,int(_state.month),day)-_ordinal(int(_state.year),int(_state.month),int(_state.day_of_month)))*MINUTES_PER_DAY
	return beginning+fposmod(minutes+shift-beginning,float(PrologueState.LOOP_SECONDS)/60.0)

func calendar_minutes() -> float:
	return _calendar_projection(absolute_minutes())


func advance_to(target_minute: float) -> bool:
	if not is_finite(target_minute) or not bind_state() \
			or target_minute < float(_state.elapsed_minutes) or not _within_range(target_minute):
		return false
	_state.elapsed_minutes = target_minute
	_leave_blackout()
	RealityState.commit()
	return true


func advance_seconds(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or not bind_state():
		return
	var target := float(_state.elapsed_minutes) + delta / 60.0
	if _within_range(target):
		_state.elapsed_minutes = target
		_leave_blackout()


## The murder hours (Bible VIII.5.o): from 9:01 p.m. on 19 July 1929 to
## 3:02 a.m. on the 20th nothing is in the record and no visit may enter.
## Every path that moves campaign time passes one of the guards below.
const BLACKOUT_START := {"year": 1929, "month": 7, "day_of_month": 19, "minute": 21 * 60 + 1}
const BLACKOUT_END := {"year": 1929, "month": 7, "day_of_month": 20, "minute": 3 * 60 + 2}


static func calendar_minute_of(year: int, month: int, day_of_month: int, minute: float) -> float:
	return float(_ordinal(year, month, day_of_month)) * MINUTES_PER_DAY + minute


static func blackout_start_minute() -> float:
	return calendar_minute_of(BLACKOUT_START.year, BLACKOUT_START.month,
			BLACKOUT_START.day_of_month, BLACKOUT_START.minute)


static func blackout_end_minute() -> float:
	return calendar_minute_of(BLACKOUT_END.year, BLACKOUT_END.month,
			BLACKOUT_END.day_of_month, BLACKOUT_END.minute)


static func in_blackout(calendar_minute: float) -> bool:
	return calendar_minute >= blackout_start_minute() and calendar_minute < blackout_end_minute()


## Time that would run into the murder hours comes out at 3:02 instead. Only
## elapsed moves, and only forward, so deadlines stay monotonic.
func _leave_blackout(record_crossing := true) -> void:
	if str(_state.get("calendar_mode", "")) != "gregorian":
		return
	var now := calendar_minutes()
	if in_blackout(now):
		_state.elapsed_minutes = float(_state.elapsed_minutes) + blackout_end_minute() - now
		if record_crossing:
			_state.blackout_snap_elapsed = _state.elapsed_minutes


## The latest recorded snap caused by advancing the clock, if any.
func blackout_snap_elapsed() -> float:
	return float(_state.get("blackout_snap_elapsed", -1.0)) if bind_state() else -1.0


## True once the prologue has adopted the repeating historical year.
func loop_calendar_active() -> bool:
	if not bind_state() or str(_state.get("calendar_mode", "")) != "gregorian":
		return false
	var opening: Variant = RealityState.data.get("prologue", {})
	return opening is Dictionary and opening.get("effects") is Dictionary 			and opening.effects.get("clock_applied", false) == true


static func loop_beginning_minute() -> float:
	return float(_ordinal(1970, 1, 1)) * MINUTES_PER_DAY + float(PrologueState.LOOP_START_UTC - 18000) / 60.0


static func loop_length_minutes() -> float:
	return float(PrologueState.LOOP_SECONDS) / 60.0


## A dated visit, and the return from one. Moves the civil calendar to
## `target` (calendar minutes inside the historical year) and nothing else:
## elapsed time, and so rent, deliveries and errands, is untouched. The epoch
## is minute-granular, so the calendar lands on or less than a minute after
## the target. Refuses the murder hours. Does not commit; the caller commits
## the clock with whatever else the move changes.
func rebase_calendar(target: float) -> bool:
	if RealityState.save_write_blocked or not is_finite(target) or not loop_calendar_active():
		return false
	var beginning := loop_beginning_minute()
	var span := loop_length_minutes()
	if target < beginning or target >= beginning + span or in_blackout(target):
		return false
	var elapsed := float(_state.elapsed_minutes)
	var epoch := beginning + fposmod(ceilf(target - elapsed) - beginning, span)
	var date := _date_from_ordinal(int(floor(epoch / MINUTES_PER_DAY)))
	var candidate := _civil_record(date, int(fposmod(epoch, float(MINUTES_PER_DAY))))
	candidate.elapsed_minutes = elapsed
	if _state.has("blackout_snap_elapsed"):
		candidate.blackout_snap_elapsed = _state.blackout_snap_elapsed
	if not validate_snapshot(candidate).ok:
		return false
	_state = candidate
	RealityState.data.campaign_clock = candidate
	_leave_blackout(false)
	return true


func _within_range(elapsed: float) -> bool:
	if str(_state.calendar_mode) == "test_schedule_365":
		return elapsed <= 4000000000.0
	var ordinal := _ordinal(int(_state.year), int(_state.month), int(_state.day_of_month))
	return elapsed < float(LAST_ORDINAL - ordinal + 1) * MINUTES_PER_DAY \
			- float(_state.start_minute_of_day)


func minute_of_day() -> float:
	return fposmod(float(_state.start_minute_of_day) + float(_state.elapsed_minutes),
			float(MINUTES_PER_DAY)) if bind_state() else 0.0


func start_weekday() -> String:
	return str(_state.get("start_weekday", ""))


func day_info() -> Dictionary:
	return day_info_at(elapsed_minutes())


func day_info_at(elapsed_minute: float) -> Dictionary:
	if not bind_state() or not is_finite(elapsed_minute) or elapsed_minute < 0.0 \
			or not _within_range(elapsed_minute):
		return {"valid": false, "reason": validation_error if not validation_error.is_empty()
				else "campaign time is outside the supported range"}
	var total := float(_state.start_minute_of_day) + elapsed_minute
	var offset := int(total / MINUTES_PER_DAY)
	var info: Dictionary
	if str(_state.calendar_mode) == "test_schedule_365":
		var doy := ((int(_state.start_doy) - 1 + offset) % 365) + 1
		var date := _date_from_schedule_doy(doy)
		info = {"day": DAY_NAMES[(DAY_NAMES.find(start_weekday()) + offset) % 7],
				"doy": doy, "month": date.month, "day_of_month": date.day_of_month,
				"civil_date_valid": false}
	else:
		var ordinal := _ordinal(int(_state.year), int(_state.month), int(_state.day_of_month)) + offset
		ordinal=int(floor(_calendar_projection(float(ordinal)*MINUTES_PER_DAY)/MINUTES_PER_DAY))
		info = _date_from_ordinal(ordinal)
		info.day = DAY_NAMES[ordinal % 7]
		info.doy = _schedule_doy(info)
		info.civil_doy = _doy_of(int(info.year), int(info.month), int(info.day_of_month))
		info.civil_date_valid = true
		info.timezone = _state.timezone
		info.utc_offset_minutes = _state.utc_offset_minutes
	info.valid = true
	info.first_sat = info.day == "sat" and int(info.day_of_month) <= 7
	info.minute_of_day = fposmod(total, float(MINUTES_PER_DAY))
	return info


func local_datetime() -> Dictionary:
	var info := day_info()
	if not bool(info.get("valid", false)) or not bool(info.get("civil_date_valid", false)):
		return {}
	return _datetime_from_minutes(calendar_minutes())


func utc_datetime() -> Dictionary:
	if not bind_state() or str(_state.calendar_mode) != "gregorian":
		return {}
	return _datetime_from_minutes(calendar_minutes() - float(_state.utc_offset_minutes))


func datetime_string() -> String:
	var date := local_datetime()
	if date.is_empty():
		return "TIME UNAVAILABLE"
	return "%04d-%02d-%02dT%02d:%02d:%02d" % [date.year, date.month, date.day,
			date.hour, date.minute, date.second]


static func _datetime_from_minutes(total: float) -> Dictionary:
	var ordinal := int(floor(total / MINUTES_PER_DAY))
	if ordinal < 0 or ordinal > LAST_ORDINAL:
		return {}
	var date := _date_from_ordinal(ordinal)
	var seconds := mini(86399,
			int(floor(fposmod(total, float(MINUTES_PER_DAY)) * 60.0 + 0.00001)))
	return {"year": date.year, "month": date.month, "day": date.day_of_month,
			"weekday": (ordinal + 1) % 7, "hour": seconds / 3600,
			"minute": (seconds / 60) % 60, "second": seconds % 60, "dst": false}


static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _integer_between(value: Variant, low: int, high: int) -> bool:
	return _finite_number(value) and float(value) == floor(float(value)) \
			and float(value) >= low and float(value) <= high


static func _valid_date_values(date: Dictionary) -> bool:
	if not _integer_between(date.get("year"), 1, 9999) \
			or not _integer_between(date.get("month"), 1, 12):
		return false
	return _integer_between(date.get("day_of_month"), 1,
			_days_in_month(int(date.year), int(date.month)))


static func _days_in_month(year: int, month: int) -> int:
	return 29 if month == 2 and _is_leap(year) else MONTH_DAYS[month - 1]


static func _is_leap(year: int) -> bool:
	return year % 400 == 0 or (year % 4 == 0 and year % 100 != 0)


static func _doy_of(year: int, month: int, day: int) -> int:
	var total := day
	for index in range(1, month):
		total += _days_in_month(year, index)
	return total


static func _schedule_doy(date: Dictionary) -> int:
	if int(date.month) == 2 and int(date.day_of_month) == 29:
		return 0 # No recurring anniversary in the authored 365-key table.
	return _doy_of(1927, int(date.month), int(date.day_of_month))


static func _ordinal(year: int, month: int, day: int) -> int:
	var previous := year - 1
	return 365 * previous + previous / 4 - previous / 100 + previous / 400 \
			+ _doy_of(year, month, day) - 1


## A day's date from its ordinal, by a search over the years (about 7 microseconds); the clock asks for the same
## day over and over, so the last few answers are kept. A pure function: callers get their own copy.
static var _dates: Dictionary = {}

static func _date_from_ordinal(ordinal: int) -> Dictionary:
	if _dates.has(ordinal):
		return (_dates[ordinal] as Dictionary).duplicate()
	var date := _search_date(ordinal)
	if _dates.size() >= 16:
		_dates.clear()
	_dates[ordinal] = date.duplicate()
	return date


static func _search_date(ordinal: int) -> Dictionary:
	var low := 1
	var high := 9999
	while low < high:
		var middle := (low + high + 1) / 2
		if _ordinal(middle, 1, 1) <= ordinal:
			low = middle
		else:
			high = middle - 1
	var remaining := ordinal - _ordinal(low, 1, 1) + 1
	var month := 1
	while remaining > _days_in_month(low, month):
		remaining -= _days_in_month(low, month)
		month += 1
	return {"year": low, "month": month, "day_of_month": remaining}


static func _date_from_schedule_doy(doy: int) -> Dictionary:
	var month := 1
	while doy > int(MONTH_DAYS[month - 1]):
		doy -= int(MONTH_DAYS[month - 1])
		month += 1
	return {"month": month, "day_of_month": doy}


static func _date_string(date: Dictionary) -> String:
	return "%04d-%02d-%02d" % [date.year, date.month, date.day_of_month]
