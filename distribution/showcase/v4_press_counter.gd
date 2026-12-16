extends SceneTree
## Headless press controls. Use real Club commands on staged snapshots.
## No peer connection, purchases, disk saves or frame timing required.
var desk
var band
var jam
var bill = Bill.new()
var failed = 0
var checks = 0


class Bill:
	var demo
	var marquee
	var menu = false
	var consult = 0.

	func tucked():
		return false


class Cinema:
	func gameplay_binding(_event):
		return false


func _initialize():
	_probe.call_deferred()


func _check(ok, label):
	checks += 1
	if not ok:
		failed += 1
		print("PRESS COUNTER FAIL ", label)


func _key(k):
	var e = InputEventKey.new()
	e.keycode = k
	e.pressed = true
	return desk.handle(bill, e)


func _pad(button):
	var e = InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	return desk.handle(bill, e)


func _sent(op, target):
	var packet = jam.command
	jam.command = PackedByteArray()
	return packet.size() == 10 and packet[0] == op and packet.decode_u32(6) == target


func _row(x, y = 0., away = false, place = "street"):
	return [place, Vector3(x, y, 0), 0., false, [], 0, false, away, 0]


func _probe():
	desk = load("res://showcase/v4/press_call.gd").new()
	jam = load("res://showcase/v4/club.gd").new()
	bill.marquee = load("res://showcase/v4/open_marquee.gd").new()
	band = {"dedicated": true, "selected": 0, "jam": jam}
	bill.demo = {
		"stand": band, "cinema": Cinema.new(), "negative": {"visible": false},
		"press": {"focus": "speaker"}
	}
	jam.net = StreamPeerTCP.new()
	jam.seat = 1
	jam.open_house = true
	jam.social.resize(32)
	jam.where = "street"
	jam.here = _row(0.)
	jam.latest = 10
	jam.age = 20.
	jam.press_snapshot = 19.
	jam.roster = {
		9: _row(-2.), 1: jam.here, 2: _row(.5), 8: _row(1.), 3: _row(1., 0., true),
		5: _row(4.01), 7: _row(4.), 4: _row(.5, 0., false, "bar")
	}
	jam.muted[8] = true
	_check(desk.candidates(band) == [2, 7, 9], "sorted surface peers including exactly 4 m")
	_check("Ask seat" not in desk.line(bill, false, false), "no implied partner")
	_check(_key(KEY_J) and jam.command.is_empty() and not band.selected, "no ambiguous pitch")
	_check(_key(KEY_BRACKETLEFT) and band.selected == 2, "bracket selects first")
	_check(_pad(JOY_BUTTON_LEFT_SHOULDER) and band.selected == 7, "LB selects second at rack")
	_check(_key(KEY_BRACKETLEFT) and band.selected == 9, "bracket skips muted player")
	_check(_pad(JOY_BUTTON_LEFT_SHOULDER) and band.selected == 2, "LB wraps")
	_check("Ask seat 2" in desk.line(bill, false, true), "pad cue names selected seat")
	_check(_pad(JOY_BUTTON_DPAD_RIGHT) and _sent(jam.PITCH, 2), "pitch addresses seat 2")
	jam.roster.erase(2)
	jam.roster[9][7] = true
	_check(desk.candidates(band) == [7], "one remaining candidate")
	_check("Ask seat" not in desk.line(bill, false, true), "stale selection hides pitch")
	_check(_key(KEY_J) and jam.command.is_empty(), "never redirect a stale selection")
	band.selected = 0
	_check(_key(KEY_J) and _sent(jam.PITCH, 7), "one eligible reporter can be asked")
	_limits()
	_cancel()
	print("PRESS COUNTER ", checks, " checks, ", failed, " failed")
	quit(1 if failed else 0)


func _limits():
	jam.here = _row(0., -3.9)
	jam.roster = {2: _row(0., -4.01), 4: _row(0., -4.)}
	_check(desk.candidates(band) == [4], "below-grade peer excluded despite proximity")
	jam.here = _row(0., -4.01)
	_check(desk.candidates(band).is_empty() and not _key(KEY_J), "below-grade editor")
	jam.here = _row(0.)
	jam.roster = {4: _row(1.)}
	jam.age = jam.press_snapshot + 1.5
	_check(desk.candidates(band).is_empty() and desk.line(bill, false, false).is_empty(),
		"expired snapshot retires all candidates and cues")
	_check(not _key(KEY_J) and jam.command.is_empty(), "no order on stale data")
	jam.press_snapshot = jam.age
	bill.demo.press.focus = ""
	_check(not _pad(JOY_BUTTON_LEFT_SHOULDER) and not band.selected, "LB free away from rack")
	_check(not _pad(JOY_BUTTON_B), "B free without a job")


func _cancel():
	jam.kind = jam.PRESS
	jam.direction = 1
	jam.ticket = 37
	jam.partner = 4
	bill.marquee.showing = true
	_check(not _pad(JOY_BUTTON_B) and jam.command.is_empty(), "B belongs to open bill")
	bill.marquee.showing = false
	_check(_pad(JOY_BUTTON_B) and _sent(6, 37), "B cancels active job by ticket")
	jam.direction = 2
	jam.where = "bar"
	jam.gift_item = 6
	_check(not _pad(JOY_BUTTON_DPAD_RIGHT) and not _pad(JOY_BUTTON_DPAD_LEFT)
		and jam.command.is_empty(), "both arrows return to song choice after filing")
