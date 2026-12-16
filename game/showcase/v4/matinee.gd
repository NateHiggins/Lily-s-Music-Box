extends RefCounted
## A public bill is predictable from club uptime. A ticket discloses
## neither presence nor a seat count until the listener opts in.
const Calendar = preload("res://showcase/programme.gd")
const FLAG = 1 << 31
const CYCLE = 1230
const DECEMBER = 240
const MONTH = 90
const LEAD = 45
const CLOSING = 8.
const DURATION = [
	30.8, 30.8, 28.4, 30.8, 30.8, 30.8, 30.8, 30.8, 30.8, 30.8, 29.4, 182.13733333333334
]
static var device
var ticket = 0
var song = -1
var start = 0.
var end = 0.
var next_start = 0.
var title = ""
var following = ""
var stamp = -1
var prior_live = false
var prior_open = false
var status = ""
var live = false
var open = false


static func public_number(n):
	return (n & FLAG) != 0


static func index(n):
	return ((n & (FLAG - 1)) + 10) % 12


static func opening(n):
	var ordinal = (n & (FLAG - 1)) - 1
	var month = ordinal % 12
	var within = 0 if not month else DECEMBER + MONTH * (month - 1)
	return floori(ordinal / 12.) * CYCLE + within + LEAD


static func label(seconds):
	var whole = maxi(0, ceili(seconds))
	return "%d:%02d" % [floori(whole / 60.), whole % 60]


func follow(clock):
	var lap = floori(clock / CYCLE)
	var within = clock - lap * CYCLE
	var set_no = 0 if within < DECEMBER else 1 + floori((within - DECEMBER) / MONTH)
	var now = FLAG | (12 * lap + set_no + 1)
	if now != ticket:
		ticket = now
		song = index(now)
		start = opening(now)
		end = start + DURATION[song]
		title = Calendar.arrangement(Calendar.ORDER[song]).title
		following = Calendar.arrangement(Calendar.ORDER[(song + 1) % 12]).title
		next_start = opening(now + 1)
	live = clock >= start and clock < end
	open = clock < end - CLOSING
	var second = floori(clock)
	if second == stamp and open == prior_open and live == prior_live:
		return
	stamp = second
	prior_live = live
	prior_open = open
	if clock < start:
		status = "SEATS OPEN   " + label(start - clock)
	elif open:
		status = "ON STAGE   " + label(end - clock)
	elif live:
		status = "FINAL BOW"
	else:
		status = "NEXT SET   " + label(next_start - clock)


# Scripted club listeners load the wire format before GameBoot exists.
# Only a local prompt needs the player's last input device.
static func button(key, pad):
	if device == null:
		device = load("res://showcase/input_device.gd")
	return device.pick(key, pad)


func line(clock, mine = false):
	var k = button("M", "RB")
	if mine:
		return title + "   ·   " + label(start - clock) + "   ·   " + k + "   Release seat"
	if not open:
		return following + "   ·   Next in " + label(next_start - clock)
	var verb = "Join now" if live else "Take a seat"
	var time = "Live" if live else label(start - clock)
	return "%s   ·   %s   ·   %s   %s" % [title, time, k, verb]
