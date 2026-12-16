extends RefCounted
## One credit, one hand per player. The original mechanisms still own every
## puzzle and contact. These scores last only until the group steps away.
const TURN = 60.
const GOLD = Color("ffcc72")
const MINT = Color("74f7db")
const PAPER = Color("fff1cf")
const INK = Color("211827")
var count = 1
var scores = []
var best_hand_tickets := 0
var seed_value = 0
var picture = ""
var paper = []
var remaining = 0.


func reset(players = 1):
	count = players
	scores.clear()
	best_hand_tickets = 0
	seed_value = 0
	picture = ""
	paper.clear()
	remaining = 0.


func complete():
	return scores.size() == count


func passing():
	return scores.size() > 0 and not complete()


func select_hand(m, event, dial):
	if m.phase not in [m.READY, m.BELL] or passing() or not event.is_pressed() or event.is_echo():
		return false
	var key = event is InputEventKey and (
		event.physical_keycode if event.physical_keycode else event.keycode
	) == KEY_TAB
	var pad = event is InputEventJoypadButton and (
		event.button_index == (JOY_BUTTON_Y if dial else JOY_BUTTON_LEFT_SHOULDER)
	)
	if not key and not pad:
		return false
	reset(1 + count % 4)
	m.reset(true)
	return true


func start():
	if count == 1:
		return
	if complete():
		reset(count)
	if not scores:
		seed_value = maxi(1, RandomNumberGenerator.new().randi())
	remaining = TURN


func layout(m):
	# Let the first player draw a print. Preserve its fragments and their
	# scatter. Memory gets a fresh shuffle so no one can learn the locations.
	if count == 1:
		return
	picture = m.last_print
	if m.choice == 1:
		if not scores:
			paper = m.game.shards.duplicate(true)
		else:
			m.game.shards = paper.duplicate(true)


func rule(choice):
	return [
		"Room +10. Finish for 1,000 plus 10 per second left.",
		"Piece +100. Finish fast for +10 per second left.",
		"Pair +1,000. Turn −10. Finish fast for +10 per second left.",
		"Ride +1,000. Miss −100.",
		"Right +1,000. Miss −100. Finish fast for +10 per second left."
	][choice]


func finish(m, done):
	var game = m.game
	var bonus = roundi(10. * m.left) if done else 0
	var points = 0
	match m.choice:
		0:
			points = 1000 + bonus if done else game.visit_count * 10
		1:
			points = game.locked_count() * 100 + bonus
		2:
			points = game.matched * 1000 + bonus - game.moves * 10
		3:
			points = game.delivered * 1000 - game.gave_up * 100
		4:
			points = game.filed * 1000 - game.missed * 100 + bonus
	scores.append(points)


func finish_guest(m, done):
	var bonus = roundi(10. * remaining) if done else 0
	scores.append(m.stage * 1000 - m.moves * 10 + bonus)
	m.notice = standings() + "    •    " + headline()


func standings():
	var parts = PackedStringArray()
	for i in scores.size():
		parts.append("P%d  %d" % [i + 1, scores[i]])
	return "   ·   ".join(parts)


func headline():
	if not complete():
		return "Pass to P%d" % (scores.size() + 1)
	var best = scores.max()
	if scores.count(best) == count:
		return "Tie!"
	var winners = PackedStringArray()
	for i in scores.size():
		if scores[i] == best:
			winners.append("P%d" % (i + 1))
	return " + ".join(winners) + (" wins" if winners.size() == 1 else " tie")


func guide(m, text, pad, dial, guest = false):
	if m.phase == m.PLAY:
		if count == 1:
			return text
		var time = "   %ds" % ceili(remaining) if guest else ""
		return "P%d / %d%s    ·    " % [scores.size() + 1, count, time] + text
	var select = ("Y" if dial else "LB") if pad else "Tab"
	var back = "B   Back" if pad else "Esc   Back"
	var start_key = "A" if pad else "Enter"
	if passing():
		return headline() + "    ·    " + start_key + "   Start turn    ·    " + back
	var label = "Solo" if count == 1 else "%d players" % count
	var options = "%s   %s" % [select, label]
	if count == 1:
		options = select + "   Pick 1–4 players"
		return options + "    ·    " + text
	var action = "Play again" if complete() else "Start"
	var where = headline() + "    ·    " if complete() else ""
	if guest and not complete():
		where = "Stop +1,000" if m.track else "Round +1,000"
		where += "   Move −10   ·   60s each    ·    "
	if dial and not complete():
		where = "LB/RB   Pick game    ·    " if pad else "Q/E   Pick game    ·    "
	return "%s%s    ·    %s   %s    ·    %s" % [where, options, start_key, action, back]


func draw(m):
	var lift = m.choice == 3
	var x = 360. if lift else 51.
	var w = 320. if lift else 618.
	m._line("THE PENNY CUP", 75, 34, GOLD, x, w, true)
	m._line(m.TITLES[m.choice], 115, 22, PAPER, x, w)
	for i in count:
		var row = (166 if m.choice == 4 else 146) + 53 * i
		var lead = i < scores.size() and scores[i] == scores.max()
		m.draw_rect(Rect2(x, row, w, 46), MINT if lead else Color("493248"))
		var tone = INK if lead else PAPER
		m._line("P%d" % (i + 1), row + 32, 24, tone, x, w * .3)
		var value = str(scores[i]) if i < scores.size() else "—"
		m._line(value, row + 32, 25, tone, x + w * .3, w * .7)
	m._line(headline(), 384 if lift else 412, 30, GOLD, x, w, true)
	m._line("Play again for free" if complete() else "Your turn is over",
		418 if lift else 453, 20, PAPER, x, w)
