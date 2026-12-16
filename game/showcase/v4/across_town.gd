extends RefCounted
## The reverse side is an invitation, not a lock. Keep late visitors' favourite
## activities open and use the venue clock to suggest a different starting point.
const Programme = preload("res://showcase/programme.gd")
const HOURS = ["00–06", "06–12", "12–18", "18–24"]
const INK = Color("241f37")
const RED = Color("963a32")
const JADE = Color("115851")
const CREAM = Color("f9e4b7")
const CALLS = [
	[
		["Signal after dark", "Go to WORN. Copy the four bells."],
		["Brass Orbit", "Toss a ring at the star by the shoe shop."],
		["A little light", "Ask Vantry for the sky lights."],
		["House of glass", "Find the soap with a crown at the baths."],
		["Late delivery", "Find the music box at the Night Market."],
		["The fourth wall", "Watch the film at Photo Supplies."],
		["Last orders", "Sink a ball at Harukiya."],
		["Silver lining", "Play a song. Watch the bar lights."]
	],
	[
		["First edition", "Buy the Borough Record for 2¢."],
		["Three beds", "Help grow three kinds of plants."],
		["Loose change", "Help a pal. Earn 1¢ for a game."],
		["Under the tracks", "Sort the bags. Ask for a note."],
		["Overlook gardens", "Pick three flowers at the Overlook."],
		["Breakfast score", "Play Wyrm Stack at the cash desk."],
		["Footwork", "Walk on the bells. Play them in reverse."],
		["Long lens", "Look through the big lens on the roof."]
	],
	[
		["The Enamel Works", "Make a sign at Hardware & Paint."],
		["On the run", "Get the pay back. Bring up to 3 pals."],
		["Two staplers", "Use both arms. Keep the ball in play."],
		["Lily’s Midway", "Jump when your number hits the mark."],
		["Out of tune", "Find the five floor keys. Play a tune."],
		["Blue chalk", "Ask Akane to play pool."],
		["Open air", "Ride the train. Find the last bench."],
		["The green machine", "Eat the gold dots by the key shop."]
	],
	[
		["At the stage", "Find a spot to watch the band."],
		["On the record", "Pick a song on the jukebox."],
		["Second edition", "Buy the Loud Speaker for 1¢."],
		["Night train", "Ride the train. Listen for the bird."],
		["Something sharp", "Play darts with Akane."],
		["Front row", "Pick a show on the poster by the bar."],
		["Light opera", "Step on the pedals. Watch the lights."],
		["On the house", "Listen to the milk at Half Baked."]
	]
]
const CLUB = [
	["Street Chorus", "Press Home. Try the arrow race."],
	["Night Edition", "Meet at EXTRA. Tap J to ask a pal."],
	["First freight", "Meet by the bags. Tap J to ask a pal."],
	["Two parts", "Play the bells. Let a pal play the keys."],
	["Skywatch", "Tap L on the roof to join the tour."],
	["A garden chorus", "Tend three beds in 18 seconds."],
	["In the round", "Press Home. Find a game. Join with F9."],
	["A night together", "Check the show times by the bar."]
]


static func listing(day, slot, live, public_house):
	var index = (day * 5 + floori(day / 8.)) % 8
	if live and day % 4 == slot and (public_house or index not in [0, 6]):
		return CLUB[index]
	return CALLS[slot][(day + slot * 3) % 8]


static func paint(d, c, at):
	var minute = posmod(floori(at), 1440)
	var active = floori(minute / 360.)
	var time = "%02d:%02d" % [floori(minute / 60.), minute % 60]
	var show = Programme.arrangement(Programme.ORDER[d.page.month - 1]).title
	var label = "Club" if d._live else "Now"
	d._line(c, Vector2(0, -124), label + "   " + time + "     /     Harukiya   •   " + show,
		RED, 18, 555)
	var public_house = d._live and c.demo.stand.jam.open_house
	for i in 4:
		var call = listing(d.day, i, d._live, public_house)
		var y = -92. + i * 50.
		if i == active:
			c.draw_rect(Rect2(-286, y - 19, 572, 47), JADE)
		d._line(c, Vector2(-215, y + 10.), HOURS[i], CREAM if i == active else RED, 17, 110)
		d._line(c, Vector2(64, y), call[0], CREAM if i == active else JADE, 16, 407)
		d._line(c, Vector2(64, y + 20.), call[1], CREAM if i == active else INK, 15, 420)
	d._line(c, Vector2(0, 111), "My stamps     •     Gold with a pal     •     Green on my own",
		INK, 14, 540)
	var first = d.day - d.page.date + 1
	var ends = preload("res://showcase/v4/daybook.gd").MONTH_START
	var count = ends[d.page.month] - ends[d.page.month-1]
	for n in count:
		var spot = Vector2((n - (count-1) * .5)*17., 131)
		var mark = d._album.get_value("marks", str(posmod(first+n, 365)), 0)
		var ink = [INK, JADE, Color("b1751b")][clampi(int(mark), 0, 2)]
		c.draw_circle(spot, 5., ink, mark != 0, -1. if mark else 1., true)
		if n == d.page.date - 1:
			c.draw_arc(spot, 8., 0., TAU, 26, RED, 1.5, true)
	d._line(c, Vector2(0, 159), d.page.story, INK, 15, 560)
	var next = preload("res://showcase/v4/outing_score.gd").page(d.day + 1)
	d._line(c, Vector2(0, 189), ("RB" if d._pad else "Tab") + "  Flip     •     Tomorrow    "
		+ d.STOPS[next.place] + "   ·   " + next.spot,
		JADE, 15, 552)
