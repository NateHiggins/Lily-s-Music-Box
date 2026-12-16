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
		["Signal after dark", "Ride to the Overlook and trace a call at the WORN tower."],
		["Brass Orbit", "Opposite Shoes, aim for the star. Closest ring breaks the tie."],
		["A little light", "On the Orison roof, get Vantry to find the aurora."],
		["House of glass", "Visit the Municipal Baths. Find the cake of soap in a crown."],
		["Late delivery", "At the Night Market, look for the brass Songpost."],
		["The fourth wall", "Stop in Photo Supplies to watch Negative 215."],
		["Last orders", "Pocket a ball in Harukiya. Leave your guest a tricky angle."],
		["Silver lining", "Play a record on the jukebox and follow the bar lights."]
	],
	[
		["First edition", "Look for the Borough Record at a stand. A copy costs 2¢."],
		["Three beds", "Work the Conservatory. Tend every variety before you leave."],
		["Loose change", "Take a neighbour’s errand and spend the penny in the arcade."],
		["Under the tracks", "Sort the luggage, then ask the keeper for the return letter."],
		["Overlook gardens", "Pick three notes in the flower boxes and tie a bouquet."],
		["Breakfast score", "Ask the till at Half Baked for a game of WYRM-STACK."],
		["Footwork", "Walk the five courtyard bells and play them backwards."],
		["Long lens", "Find the skyline through the telescope. Give Vantry a listen."]
	],
	[
		["The Enamel Works", "Make a badge with the press inside Hardware & Paint."],
		["On the run", "At ¡Relevo! bring the payroll home with up to four players."],
		["Two staplers", "Take the Paper Jam controls and beat the rush."],
		["Lily’s Midway", "Try alternating feet on the belt. Let a friend take the jump."],
		["Out of tune", "Find the five piano keys at the Overlook. Play a reply."],
		["Blue chalk", "Find Akane. See how much of the pool table she leaves you."],
		["Open air", "Ride up from Eastern Plaza and look for the last bench."],
		["The green machine", "Look for WYRM-STACK near Keys Cut. Try for the gold dot."]
	],
	[
		["At the stage", "Pick a spot at Harukiya before the first downbeat."],
		["On the record", "Play a number from this month’s jukebox before the show."],
		["Second edition", "Look for the Loud Speaker at the stand. Bring a penny."],
		["Night train", "At the elevated station, ride out and listen for the canary."],
		["Something sharp", "Ask Akane about darts and play a round at the bar."],
		["Front row", "Read the playbill at the door, then head down to Harukiya."],
		["Light opera", "Walk the organ pedals. Watch the windows across the court."],
		["On the house", "Visit Half Baked and catch the bottles talking to each other."]
	]
]
const CLUB = [
	["Street Chorus", "Home opens the bill. Join the next sixteen-arrow race."],
	["Night Edition", "Meet by the EXTRA stand. Press J and write an issue together."],
	["First freight", "Meet at the luggage hall. Offer a joint shift with J."],
	["Two parts", "Take opposite ends of the Bower. Walk bells against pedals."],
	["Skywatch", "On the roof press L for the club’s shared sky tour."],
	["A garden chorus", "Split the three Conservatory beds and tend them in 18 seconds."],
	["In the round", "Look for an open machine on the Home bill. F9 joins at the glass."],
	["A night together", "Check the live music timetable outside Harukiya."]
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
	var label = "Venue" if d._live else "Local"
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
	d._line(c, Vector2(0, 111), "YOUR MONTH    /    Gold for a duet, green for a solo visit",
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
	var back = "RB   Duet     ·     B   Fold" if d._pad else "Tab   Duet     ·     End   Fold"
	d._line(c, Vector2(0, 164), back, INK, 16, 550)
	var next = preload("res://showcase/v4/outing_score.gd").page(d.day + 1)
	d._line(c, Vector2(0, 189), "Tomorrow    /    " + d.STOPS[next.place] + "    ·    " + next.spot,
		JADE, 15, 552)
