extends RefCounted
## The same five plates appear on the printed offer and in the flat.
const Art = preload("res://showcase/v4/midway_card_art.gd")
const SIZE = Vector2(702, 458)
const GOLD = Color("d6a861")
const INSET = Color("241f34")
const SHADE = Color("0b0916d9")
const PINS = [
	["WYRM-STACK", "Help stack the blocks and win!"],
	["Paper Jam", "Play the ball and win!"],
	["Lily’s Midway", "Clear a jump and win!"],
	["¡Relevo!", "Finish a run with your team!"],
	["Brass Orbit", "Score a ring and finish the game!"],
]


static func failure(status):
	match status:
		3: return "Finish your other trade first."
		4: return "Find a card pal close by."
		5: return "That stack is full!"
		7: return "Only the host can hang a card."
		8: return "Pick a different trade."
	return "Check your cards and try again."


static func control(jam, key, selected):
	if key == KEY_TAB:
		jam.cards_open = not jam.cards_open
		jam.notice = ""
		return true
	if not jam.cards_open:
		return false
	match key:
		KEY_COMMA, KEY_PERIOD:
			jam.card_item = posmod(jam.card_item + (1 if key == KEY_PERIOD else -1), 5)
			jam.card_request = -1
			jam.notice = ""
		KEY_ENTER, KEY_KP_ENTER:
			if jam.layout_identity() == 0 and jam.card_counts[jam.card_item]:
				jam.ask(jam.CARD_SHOW)
		KEY_F2:
			if not jam.direction:
				jam.card_request = (jam.card_request + 2) % 6 - 1
				if jam.card_request == jam.card_item:
					jam.card_request = (jam.card_request + 2) % 6 - 1
				jam.notice = ""
		KEY_F3:
			if (not jam.direction and selected and not jam.muted.has(selected)
					and spare(jam)):
				jam.ask(jam.CARD_SWAP + jam.card_request, selected)
		KEY_ESCAPE:
			jam.shelf = false
			jam.cards_open = false
		_:
			return false
	return true


static func spare(jam):
	return jam.card_counts[jam.card_item] > int(jam.card_display == jam.card_item + 1)


static func terms(jam):
	var give = Art.TITLES[jam.gift_item]
	var want = jam.kind - jam.CARD_SWAP
	var incoming = jam.direction == 2
	if want < 0:
		return ("Get " if incoming else "Give ") + give + "   •   A free gift"
	if incoming:
		return "Give %s   •   Get %s" % [Art.TITLES[want], give]
	return "Give %s   •   Get %s" % [give, Art.TITLES[want]]


static func _sheet(c, center, width, index):
	var box = Rect2(center - Vector2(.5, .75) * width, Vector2(width, width * 1.5))
	c.draw_rect(Rect2(box.position + Vector2(4, 5), box.size), SHADE)
	Art.paint(c, box, index)


static func _offer(c, jam):
	var incoming = jam.direction == 2
	var want = jam.kind - jam.CARD_SWAP
	var title = "Gift" if want < 0 else "Trade"
	c.heading(Vector2(0, -180), "%s   •   Player %d" % [title, jam.partner])
	if want < 0:
		_sheet(c, Vector2(0, -31), 172, jam.gift_item)
	else:
		_sheet(c, Vector2(-135, -31), 172, want if incoming else jam.gift_item)
		_sheet(c, Vector2(135, -31), 172, jam.gift_item if incoming else want)
		for side in [-1, 1]:
			var x = 26 * side
			var y = -31 + 10 * side
			c.draw_line(Vector2(-x, y), Vector2(x, y), GOLD, 3., true)
			for tip in [-1, 1]:
				c.draw_line(Vector2(x, y), Vector2(x - 9 * side, y + 8 * tip), GOLD, 3., true)
	c.line(Vector2(0, 136), terms(jam), c.CREAM, 19)
	c.line(Vector2(0, 174), "Y   Yes       N   No" if incoming else "Waiting…     N   Cancel",
		c.JADE, 19)
	c.line(Vector2(0, 203), "One card each" if want >= 0 else "One card", GOLD, 14)


static func _album(c, jam, selected):
	var index = jam.card_item
	var count = jam.card_counts[index]
	var showing = jam.card_display == index + 1
	c.heading(Vector2(0, -181), "Midway   •   My cards")
	c.draw_rect(Rect2(0, -158, 316, 155), INSET)
	_sheet(c, Vector2(-168, -8), 204, index)
	var k = 0
	for n in 5:
		if n == index:
			continue
		var x = 47 + k * 74
		_sheet(c, Vector2(x, -94), 63, n)
		if not jam.card_counts[n]:
			c.draw_rect(Rect2(x - 32, -142, 64, 96), Color("1814269c"))
		c.line(Vector2(x, -18), "× %d" % jam.card_counts[n], c.CREAM, 15, 70)
		k += 1
	var stack = "× %d" % count if count else "Try this game!"
	c.line(Vector2(156, 31), "%s    %s" % [Art.TITLES[index], stack], c.CREAM, 18, 340)
	c.line(Vector2(156, 61), PINS[index][1], GOLD, 16, 337)
	var home = "Visit 4B to hang a card."
	if not count:
		home = "Win a card at the club!"
	elif jam.layout_identity() == 0:
		home = "Enter   Take down" if showing else "Enter   Hang in 4B"
	elif showing:
		home = "On your wall in 4B"
	c.line(Vector2(156, 94), home, c.JADE, 17, 335)
	var option = "Play again to win more cards."
	var button = ""
	if jam.open_house:
		option = "Trade in a private club."
	elif jam.direction:
		option = "Finish your visit or trade first."
	elif count and not spare(jam):
		option = "Take it down to trade it."
	elif count:
		if selected and not jam.muted.has(selected):
			option = "Free gift" if jam.card_request < 0 else "For " + Art.TITLES[jam.card_request]
			button = "F2   Pick     F3   Ask player %d" % selected
		else:
			option = "[   Pick a pal to trade"
	if jam.notice and jam.age < jam.until_time:
		option = jam.notice
		button = ""
	c.line(Vector2(156, 126), option, c.CORAL, 16, 336)
	c.line(Vector2(156, 151), button, c.CREAM, 16, 336)
	c.draw_line(Vector2(-313, 171), Vector2(313, 171), GOLD, 1.)
	c.line(Vector2(0, 201), ",   Back      .   Next          Tab   Furniture          F8   Close",
		c.CREAM, 17)


static func paint(c, jam, selected):
	var scale = minf(1., minf((c.size.x - 14.) / SIZE.x, (c.size.y - 14.) / SIZE.y))
	c.draw_set_transform(c.size * .5, 0., Vector2.ONE * scale)
	c.plate(Rect2(-SIZE * .5, SIZE))
	if jam.card_offer():
		_offer(c, jam)
	else:
		_album(c, jam, selected)
	c.draw_set_transform(Vector2.ZERO)
