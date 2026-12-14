extends Control
## The telephone dream is a short interruption. A choice follows it in waking life.
const PEOPLE = ["Mina Vale", "Peter Wren", "Juno Kells", "Cal Dwyer", "Omar Bell", "Mae Kessler"]
const UNIT = ["2A", "4A", "2C", "5B", "3B", "6C"]
const VOICE = [
	"Four seconds missing from the court record. I still type in my sleep.",
	"I know what I want to say. There must be a form for it.",
	"They took my recording. Now even my friends get a busy signal.",
	"I've worn the groove thin trying to keep that Sunday afternoon.",
	"Every broken thing finds its way to my bench. Even her cup.",
	"In one picture he stayed. In the other he left. I remember both."
]
const PROMPT = [
	"Keep me company without filling the gap?",
	"Will you come along even if I can't be sure?",
	"Can I decide who gets to listen?",
	"Would you sit with me while the record ends?",
	"May I put down my tools?",
	"Can we keep both photographs?"
]
const OPTIONS = [
	["I'll sit here quietly.", "I'll supply the words."],
	["Let's check every box again.", "I'll walk with you."],
	["You hold the switch.", "Leave the line open to everyone."],
	["I'll start it over.", "Let's hear the street together."],
	["One more repair.", "Tell me about the cup."],
	["There's room for both.", "Let's pick the true one."]
]
const YES = [0, 1, 0, 1, 1, 0]
const AFTER = [
	"Listen. The clock kept going.",
	"I posted it. No carbon copy.",
	"Hello? It's me. I wanted to call.",
	"It's raining now. Isn't that lovely?",
	"She used to drink tea out of the saucer.",
	"Different days. Same window."
]
const TITLES = [
	"LET IT REST",
	"JUMP THE FORMS",
	"OPEN A CHANNEL",
	"LET IT FADE",
	"CATCH THE PIECES",
	"KEEP BOTH"
]
const RULES = [
	"Erase three stray marks. Leave the blank alone.",
	"Leap over two stacks of forms.",
	"Hold to tune up. Release to tune down. Stay in gold.",
	"Stop the record inside the gold arc.",
	"Move the tray under three falling fragments.",
	"Follow each gold arrow, from left to right."
]
const PAPER = Color("f8e6be")
const GOLD = Color("ffb951")
const INK = Color("20192b")
const JADE = Color("65e8d4")
var id = 0
var stage = ""
var age = 0.
var time = 0.
var score = 0
var choice = 0
var reconsider = false
var jump = 0.
var held = false
var dial = 0.
var progress = 0.
var tray = 1
var last = -1
var practice = false
var result = false
var response = ""
var tone = AudioStreamPlayer.new()
signal returned(won)


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(tone)
	tone.stream = preload("res://assets/audio/freesound/processed/objects/toaster_pop.ogg")
	tone.volume_db = -15.
	hide()


func sound(note):
	tone.pitch_scale = .75 * pow(2., note / 12.)
	tone.play()


func begin(which, preview = false):
	id = which
	practice = preview
	result = false
	choice = 0
	reconsider = false
	held = false
	stage = "listen"
	age = 0.
	show()
	sound(0)


func start():
	stage = "play"
	time = 0.
	age = 0.
	score = 0
	jump = 0.
	dial = 0.
	progress = 0.
	last = -1
	tray = 1
	held = false
	sound(4)


func end_game(ok):
	age = 0.
	sound(12 if ok else -5)
	if ok and not practice:
		stage = "reply"
		return
	stage = "end"
	response = (
		"Rehearsal    •    " + UNIT[id] + "    /    " + PEOPLE[id]
		if ok
		else "Another breath. Try again whenever you're ready."
	)


func leave():
	hide()
	stage = ""
	returned.emit(result)


func handle(e):
	if e.is_echo():
		return
	var key = e.physical_keycode if e is InputEventKey else -1
	var pad = e.button_index if e is InputEventJoypadButton else -1
	var mouse = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
	var act = (
		mouse
		or key in [KEY_E, KEY_SPACE, KEY_ENTER]
		or pad == JOY_BUTTON_A
		or e.is_action("interact")
	)
	if act:
		held = e.is_pressed()
	if not e.is_pressed():
		return
	if (
		key == KEY_ESCAPE
		or pad == JOY_BUTTON_B
		or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT)
	):
		leave()
		return
	var side = (
		int(key in [KEY_RIGHT, KEY_D] or pad == JOY_BUTTON_DPAD_RIGHT)
		- int(key in [KEY_LEFT, KEY_A] or pad == JOY_BUTTON_DPAD_LEFT)
	)
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			side = -1
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			side = 1
	if stage == "listen" and act and age > .24:
		start()
	elif stage == "reply":
		if side:
			choice = 1 - choice
			reconsider = false
		if act and age > .25:
			if choice == YES[id]:
				result = true
				response = AFTER[id]
				sound(16)
				stage = "end"
				age = 0.
			else:
				stage = "reply"
				reconsider = true
				age = 0.
				sound(-4)
	elif stage == "play":
		match id:
			0:
				if act and time >= .25 + score * .84 and score < 3:
					score += 1
					sound(score * 3)
					if score == 3:
						end_game(true)
			1:
				if act and jump <= 0.:
					jump = .83
					sound(5)
			3:
				if act:
					end_game(dial >= .37 and dial <= .68)
			4:
				if side:
					tray = clampi(tray + side, 0, 2)
					sound(tray * 2)
			5:
				if side:
					if side == [-1, 1, 1, -1][score]:
						score += 1
						sound(score * 3)
						if score == 4:
							end_game(true)
					else:
						score = maxi(0, score - 1)
						sound(-3)


func advance(dt):
	age += dt
	queue_redraw()
	if stage == "end":
		if age > 1.85:
			leave()
		return
	if stage == "listen" and practice and age > 2.5:
		start()
	if stage != "play":
		return
	var old = time
	time += dt
	jump = maxf(0., jump - dt)
	match id:
		0:
			if time >= 3.5 and score == 3:
				end_game(true)
		1:
			for beat in [1.64, 3.52]:
				if old < beat and time >= beat:
					if jump < .08 or jump > .76:
						end_game(false)
						return
					score += 1
			if time > 4.:
				end_game(true)
		2:
			dial = clampf(dial + dt * (.47 if held else -.32), 0., 1.)
			if absf(dial - .5) < .16:
				progress += dt
			if progress > 1.1:
				end_game(true)
		3:
			dial = .5 - .5 * cos(time * 2.4)
		4:
			var beat = int(time / 1.42)
			if beat > last + 1 and beat <= 3:
				last = beat - 1
				if tray == [0, 2, 1][last]:
					score += 1
					sound(4 + score * 2)
			if time >= 4.32:
				end_game(score == 3)
	if stage == "play" and time > 6.:
		end_game(false)


func words(s, y, h, c = PAPER, x = 0., w = 960.):
	draw_string(ThemeDB.fallback_font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, h, c)


func tile(x, y, w, h, c):
	draw_rect(Rect2(x, y, w, h), c)


func _glove(at):
	for layer in [3., 0.]:
		var c = INK if layer else PAPER
		draw_circle(at + Vector2(0, -4), 12 + layer, c)
		draw_line(at + Vector2(-6, 0), at + Vector2(-6, 12), c, 7 + layer * 2)
		draw_line(at + Vector2(-12, -5), at + Vector2(-17, -10), c, 7 + layer * 2)
		draw_line(at + Vector2(-9, -17), at + Vector2(9, -17), c, 6 + layer * 2)
	for j in [-1, 0, 1]:
		draw_line(at + Vector2(j * 4, -9), at + Vector2(j * 5, -3), INK, 1.5)


func _draw():
	if not visible:
		return
	draw_rect(
		Rect2(Vector2.ZERO, size),
		(
			Color(.02, .01, .04, .71)
			* Color(1, 1, 1, clampf(age * 6., 0., 1.) if stage == "listen" else 1.)
		)
	)
	var k = minf(size.x / 1000., size.y / 580.)
	draw_set_transform(size * .5 - Vector2(480, 270) * k, 0., Vector2.ONE * k)
	tile(0, 0, 960, 540, INK)
	draw_rect(Rect2(10, 10, 940, 520), GOLD, false, 2.)
	words("THE ORISON     /     " + UNIT[id] + "     •     " + PEOPLE[id].to_upper(), 58, 22, GOLD)
	words(TITLES[id] if stage != "end" else "ON THE LINE", 132, 48)
	var pad = preload("res://showcase/input_device.gd").is_pad()
	var action = "A" if pad else "Click / Space"
	var move = "D-pad" if pad else "← →   /   Wheel up = left, down = right"
	if stage == "listen":
		words(VOICE[id], 224, 22)
		words(RULES[id], 312, 25, JADE)
		var beat = clampf((age - .18) / .88, 0., 1.)
		var demo = sin(beat * PI)
		var sample = Vector2(480, 366)
		if id in [4, 5]:
			for sign_x in [-1, 1]:
				draw_circle(sample + Vector2(sign_x * 77, 0), 13, GOLD)
			sample.x += lerpf(77., -77., smoothstep(.15, .74, beat))
		else:
			tile(456, 373, 48, 7, GOLD)
			sample.y -= 16. * (1. - demo)
		_glove(sample)
		words(action + "   Begin", 429, 24)
	elif stage == "reply":
		words(PROMPT[id], 212, 29)
		if reconsider:
			words("The line is still open. Try the other reply.", 254, 20, JADE)
		for j in 2:
			words(OPTIONS[id][j], 310 + j * 48, 23, GOLD if j == choice else PAPER)
		words(
			("D-pad" if pad else "↑ ↓ wheel / ← →") + "   Choose        " + action + "   Answer",
			428,
			21,
			JADE
		)
	elif stage == "end":
		words(response, 283, 26, JADE)
	else:
		words(RULES[id], 186, 23, JADE)
		tile(100, 449, 760 * (1. - time / 6.), 5, GOLD)
		words(
			[
				action + "   Tap once per mark",
				action + "   Jump",
				action + "   Hold to tune",
				action + "   Stop",
				move + "   Move tray",
				move + "   Follow   " + str(score) + "/4"
			][id],
			418,
			23
		)
		match id:
			0:
				for j in 4:
					var left = 194 + j * 150
					tile(left, 242, 120, 104, PAPER)
					for row in 5:
						tile(left + 5, 259 + row * 17, 110, 1, Color("b9a88b"))
					tile(left + 14, 242, 1, 104, Color("b77469"))
					if j < score:
						words("✓", 316, 48, Color("15685a"), left, 120)
					if j < 3 and j >= score and time > .25 + j * .84:
						words("?", 318, 64, INK, 194 + j * 150, 120)
			1:
				tile(110, 359, 740, 4, GOLD)
				for beat in [1.64, 3.52]:
					var x = 260 + (beat - time) * 330
					if x > 90 and x < 810:
						for j in 4:
							tile(x - 25, 346 - j * 14, 55, 12, PAPER)
				var y = 335 - sin(jump / .83 * PI) * 106
				draw_circle(Vector2(260, y), 23, JADE)
				draw_circle(Vector2(270, y - 5), 6, INK)
			2:
				tile(368, 250, 224, 101, Color("684624"))
				words("Release  ←                      →  Hold", 232, 18, GOLD)
				for i in 156:
					tile(170 + 4 * i, 302 + sin(i * .32 + time * 9.) * 32, 3, 6, PAPER)
				tile(368, 351, 224, 10, GOLD)
				tile(127 + 700 * dial, 239, 7, 130, JADE)
				tile(368, 372, 224 * progress / 1.1, 4, JADE)
			3:
				draw_circle(Vector2(480, 293), 91, Color.BLACK)
				draw_arc(Vector2(480, 293), 79, -.52, .72, 30, GOLD, 13.)
				draw_line(
					Vector2(480, 293),
					Vector2(480, 293) + Vector2.RIGHT.rotated((dial - .5) * 4.) * 80.,
					JADE,
					6.
				)
				draw_circle(Vector2(480, 293), 24, PAPER)
			4:
				var n = mini(2, int(time / 1.42))
				for j in 3:
					tile(236 + j * 200, 365, 88, 11, JADE if tray == j else Color("695272"))
				var at = Vector2(280 + [0, 2, 1][n] * 200, 218 + fmod(time, 1.42) * 95.)
				draw_arc(at, 21, time * 3., time * 3. + 2.3, 18, PAPER, 9.)
			5:
				for j in 4:
					var x = 171 + 140 * j + 58 * floori(j / 2.)
					if j % 2 == 0:
						tile(x - 8, 225, 296, 153, PAPER)
						tile(x - 2, 231, 284, 125, Color("554253"))
					tile(
						x + 4, 239, 132, 109, JADE if j < score else (GOLD if j == score else PAPER)
					)
					words("✓" if j < score else ["←", "→", "→", "←"][j], 316, 59, INK, x + 4, 132)
	words(("B" if pad else "Right click / Esc") + "   Wake", 502, 18, GOLD)
