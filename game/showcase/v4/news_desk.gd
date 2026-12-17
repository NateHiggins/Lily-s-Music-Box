extends Node
## Editions use the visitor's public calendar, never the campaign shelf.
## The wallet checkpoint owns both the charge and the dated receipt.
const Device = preload("res://showcase/input_device.gd")
const COST = {"record": 2, "speaker": 1}
const TITLES = {"record": "Borough Record", "speaker": "Loud Speaker"}
const SLOT = 3
const START = "1928-11-10"
const LAST = "1929-11-09"
const EXTRA = "Extra edition, "
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
var demo
var wallet
var reader = preload("res://showcase/v4/news_reader.gd").new()
var stands = preload("res://showcase/v4/news_stands.gd").new()
var archives = []
var focus = ""
var _stock = {"record": "", "speaker": ""}
var _cache = {}
var _last_minute = -1
var _bookmark = ""
var _bag_open = false
var _area = ""
var _night_club
var _legacy = false
var _glove_mode = Node.PROCESS_MODE_INHERIT
var _gloves_visible = true
var _wallet_visible = true


func mount(city):
	demo = city
	wallet = demo.errands
	wallet.news = self
	process_mode = PROCESS_MODE_ALWAYS
	add_child(stands)
	stands.setup(demo)
	add_child(reader)
	reader.layer = 221
	reader.closed.connect(_resume)
	reader.browse.connect(_browse)
	archives = wallet.memory.papers
	_legacy = wallet.owned.has(SLOT) and latest("speaker").is_empty()
	_refresh()


func active():
	return reader.is_open()


func _edition(day):
	if (day.length() != 10 or day < START or day > LAST or day[4] != "-" or day[7] != "-"
		or not day.replace("-", "").is_valid_int()):
		return {}
	var leaf = day.left(7) + ("a" if int(day.right(2)) <= 15 else "b")
	if not _cache.has(leaf):
		var path = "res://data/newspapers/" + leaf + ".json"
		if not FileAccess.file_exists(path):
			return {}
		var file = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not file is Dictionary or not file.get("issues") is Array:
			return {}
		var rows = {}
		for row in file.issues:
			rows[row.date] = row
		if _cache.size() >= 4:
			_cache.erase(_cache.keys()[0])
		_cache[leaf] = rows
	return _cache[leaf].get(day, {})


func issue_at(paper, day, minute):
	if not COST.has(paper) or day < START:
		return ""
	if day > LAST:
		return LAST
	var sheet = _edition(day).get(paper, {})
	if sheet.is_empty():
		return ""
	var release_at = 360 if paper == "record" else 1020
	var ear = sheet.get("ear", "")
	if ear.begins_with(EXTRA):
		var when = ear.trim_prefix(EXTRA)
		var stamp = when.get_slice(" ", 0)
		release_at = (int(stamp.get_slice(":", 0)) % 12) * 60 + int(stamp.get_slice(":", 1))
		if when.get_slice(" ", 1).begins_with("p"):
			release_at += 720
	if minute >= release_at:
		return day
	if day == START:
		return ""
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(day) - 86400)


func latest(paper: String) -> String:
	for i in range(archives.size() - 1, -1, -1):
		if archives[i].begins_with(paper + ":"):
			return archives[i].get_slice(":", 1)
	return ""


func owns(paper, day):
	return paper + ":" + day in archives


func _short(day):
	if day.is_empty():
		return ""
	return "%d %s %s" % [int(day.right(2)), MONTHS[int(day.substr(5, 2)) - 1], day.left(4)]


func _refresh():
	var minute = floori(demo.preview_clock.position_minutes)
	var jam = demo.stand.jam
	var table = demo.table
	if jam.net:
		var waiting = not jam.seat or jam.message or (not jam.hosting and jam.latest < 0)
		if demo.stand.dedicated and not waiting:
			waiting = not jam.current_paper()
		if waiting:
			_clear_rack()
			return
		minute = floori(jam.minute)
	elif table.connected and table.mode != table.SOLO:
		if not table.packet_count or table.age - table.last_frame >= 1.5:
			_clear_rack()
			return
		minute = floori(table.state.minute)
	if _last_minute == minute:
		return
	_last_minute = minute
	var day = Time.get_date_string_from_unix_time(
		Time.get_unix_time_from_datetime_string(START) + minute * 60
	)
	for paper in COST:
		_stock[paper] = issue_at(paper, day, posmod(minute, 1440))
	stands.update_stock(_short(_stock.record), _short(_stock.speaker))
	if _legacy and _stock.speaker != "":
		# An older V4 save has a paid evening paper with no date attached.
		archives.append("speaker:" + _stock.speaker)
		_legacy = false


func _clear_rack():
	_last_minute = -1
	_stock.record = ""
	_stock.speaker = ""
	stands.update_stock("", "")


func _process(_delta):
	if _night_club and (
		demo.stand.jam != _night_club or not _night_club.net
		or _night_club.message or _night_club.direction
	):
		reader.close_issue()
	if active() or not is_instance_valid(demo.player) or demo._closing:
		return
	var zone = demo.district()
	if _area != zone:
		_area = zone
		# The street puts the carpetbag last in the input order at landing.
		# Give its reader first refusal over a page turn or the close button.
		demo.move_child(self, -1)
	focus = ""
	if zone not in ["street", "arcade"] or get_tree().paused:
		stands.tag("")
		return
	_refresh()
	var aimed = stands.target(demo.player.camera, zone)
	if aimed and _free():
		focus = aimed
	var cue = ""
	if focus and zone == "street" and demo.stand.dedicated and demo.stand.jam.net:
		cue = demo.bill.newsroom.line(demo.bill, false, Device.is_pad())
	stands.tag(_tag(focus) if focus else "", cue)


func _tag(paper):
	var key = Device.pick("E", "A") + "  "
	if _collecting(paper):
		return key + "Collect"
	if owns(paper, _stock[paper]):
		return key + "Read"
	if wallet.pennies < COST[paper]:
		return "Need %d¢ more" % (COST[paper] - wallet.pennies)
	return key + "Buy %d¢" % COST[paper]


# The bill and the shop are added in different orders on street and arcade
# entry. A modal owns the whole gesture, even if it ignores that mouse button.
func _covered():
	var bill = demo.bill
	if bill.menu or bill.marquee.showing or demo.negative.visible or demo.atelier.visible:
		return true
	if not demo.stand.dedicated:
		return false
	var club = demo.stand.jam
	return club.desk.state != 0 or club.shelf or club.phone.reviewing != 0 or club.at_cabinet()


func _free():
	return not get_tree().paused and not _covered() and wallet.area() in [0, 2]


func hint(paper):
	if _covered():
		return ""
	var day = _stock[paper]
	if not day:
		return "Waiting for the next paper"
	var action = "Read" if owns(paper, day) else "Buy %d¢" % COST[paper]
	if _collecting(paper):
		action = "Collect paid copy"
	return "%s    %s   ·   %s" % [action, TITLES[paper], _short(day)]


func _collecting(paper):
	return paper == "speaker" and wallet.order == SLOT and not wallet.fetched


func _show_copy(key):
	var paper = key.get_slice(":", 0)
	var day = key.get_slice(":", 1)
	var turning = active()
	if not reader.open_issue(paper, day, _edition(day)):
		return false
	_bookmark = key
	reader.issue_count = archives.size()
	if not turning:
		_hold()
	return true


func open_club(jam):
	# A joint print belongs to this club identity. Never append a personal
	# receipt, charge the errand purse or change the dated paper bookmark.
	if (active() or _covered() or get_tree().paused or jam != demo.stand.jam
		or not jam.current_paper() or jam.direction or not jam.edition):
		return false
	if not reader.open_night(jam.edition, jam.archive):
		return false
	_night_club = jam
	jam.reading = jam.edition
	jam.paper_until = INF
	_hold()
	return true


func _hold():
	_bag_open = wallet.bag.visible
	_wallet_visible = wallet.layer.visible
	_glove_mode = demo.gloves.process_mode
	_gloves_visible = demo.gloves.visible
	# The sheet has its own turning fingers. Retire the walking or bag pair.
	demo.gloves.process_mode = Node.PROCESS_MODE_DISABLED
	demo.gloves.hide()
	stands.tag("")
	wallet.layer.hide()
	get_tree().paused = true


func _resume():
	if _night_club:
		_night_club.paper_until = -1.
		_night_club = null
	wallet.layer.visible = _wallet_visible
	demo.gloves.process_mode = _glove_mode
	demo.gloves.visible = _gloves_visible
	if not _bag_open:
		get_tree().paused = false
	_bag_open = false


func _browse(direction):
	if _night_club:
		_night_club.leaf(direction)
		_night_club.paper_until = INF
		reader.open_night(_night_club.reading, _night_club.archive)
		return
	if archives.size() < 2:
		return
	_open_kept(archives.find(_bookmark) + direction, direction, archives.size() - 1)


# Keep receipts intact if an edition is missing from this installation.
func _open_kept(start, direction, count):
	for offset in range(count):
		if _show_copy(archives[posmod(start + offset * direction, archives.size())]):
			return
	wallet.tell("No other pages found." if active() else "Pages are missing. Your papers are saved.")


func buy(paper):
	# G / D-pad down at the merchant also arrives here through errands.visit().
	if not _free():
		return
	_refresh()
	var day = _stock[paper]
	if not day:
		wallet.tell("Next delivery pending.")
		return
	if _collecting(paper):
		if wallet.collect_order():
			wallet.tell("Paid by " + wallet.client + "   ·   Paper in your bag")
		return
	var key = paper + ":" + day
	if key in archives:
		if not _show_copy(key):
			wallet.tell("Pages are missing. No charge.")
		return
	if wallet.pennies < COST[paper]:
		wallet.tell("%s costs %d¢   ·   Earn 3¢ on an errand" % [TITLES[paper], COST[paper]])
		return
	if not wallet.memory.writable:
		wallet.tell("Can’t save this paper. No charge.")
		return
	if not _show_copy(key):
		wallet.tell("Pages are missing. No charge.")
	else:
		_keep(key, paper)


func _keep(key, paper):
	var had_good = wallet.owned.has(SLOT)
	wallet.pennies -= COST[paper]
	archives.append(key)
	reader.issue_count = archives.size()
	if paper == "speaker":
		wallet.owned[SLOT] = true
	wallet.memory.checkpoint(wallet)
	if wallet.memory.previous != wallet.memory.snapshot(wallet):
		archives.pop_back()
		wallet.pennies += COST[paper]
		if paper == "speaker" and not had_good:
			wallet.owned.erase(SLOT)
		reader.close_issue()
		wallet.tell("Can’t save this paper. No charge.")
		return
	wallet.tell("%s   ·   −%d¢   ·   Carpetbag" % [TITLES[paper], COST[paper]])


func _input(event):
	if active() or not event.is_pressed() or event.is_echo():
		return
	var key = -1
	if event is InputEventKey:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	var pad = event.button_index if event is InputEventJoypadButton else -1
	var use = key == KEY_E or pad == JOY_BUTTON_A or event.is_action_pressed("interact")
	var bag = wallet.bag
	if bag.visible:
		if (_covered() or bag.focus != SLOT or bag.closing or bag.grab >= 0. or bag.elapsed < 1.35
			or archives.is_empty()):
			return
		if key == KEY_F or pad == JOY_BUTTON_X or (
			not wallet.has_good(SLOT) and (use or key in [KEY_ENTER, KEY_SPACE])
		):
			get_viewport().set_input_as_handled()
			_open_kept(archives.find(_bookmark), -1, archives.size())
		return
	var click = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	var shop = key == KEY_G or pad == JOY_BUTTON_DPAD_DOWN
	if not (use or click or shop) or not _free():
		return
	var aimed = stands.target(demo.player.camera, demo.district())
	if aimed:
		get_viewport().set_input_as_handled()
		Device.observe(event)
		buy(aimed)
