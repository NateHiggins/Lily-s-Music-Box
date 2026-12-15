extends RefCounted
## Plate glass from the city builder. Retain its recess and awning, fit the
## board above the fabric and let the trade choose the contents of both panes.
const TRADES = [
	["SECOND LEAF BOOKS", "THE QUARTO", "NIGHT OWL BOOKS", "BINDERY NO. 9", "BOOKS BY THE POUND", "POCKET LIBRARY"],
	["BLUE BOTTLE DRUGS", "SALT & SENNA", "DUSK DISPENSARY", "VIOLET PHARMACY", "WITCH HAZEL & CO.", "THE APOTHECARY"],
	["LITTLE CITY MODELS", "TINY TOWERS", "MODEL WORKS", "SMALL HOURS", "GILT MINIATURES", "CITY IN A BOX"],
	["GO LIGHTLY LUGGAGE", "GRIP & GLADSTONE", "THE TRUNK ROOM", "OVERNIGHT CASES", "THE HAT BOX", "BRASS & HIDE"]
]
const INK = 0
const BRASS = 1
const MAHOGANY = 2
const LIGHT = 4
const IVORY = 5
const GREEN = 6
const BACK = [MAHOGANY, GREEN, INK, IVORY]
var shops = []
var letters = []
var panes = {}


func assign(left, right, frame):
	# Stable across different walking orders and on different machines.
	var nearest = [INF, INF, INF, INF]
	var names = {}
	for shop in shops:
		var d = frame.origin.distance_squared_to(shop.frame.origin)
		nearest[shop.trade] = minf(nearest[shop.trade], d)
		if d < 88. * 88.:
			names[shop.title] = true
	var seed_id = left[2]
	var trade = posmod(seed_id, 4)
	if nearest[trade] < 34. * 34.:
		trade = nearest.find(nearest.max())
	var stock = TRADES[trade]
	var title = stock[posmod(seed_id, stock.size())]
	for i in stock.size():
		if not names.has(title):
			break
		title = stock[posmod(seed_id + i + 1, stock.size())]
	var sign = {
		"frame": frame, "trade": trade, "title": title,
		"left": -left[1] - 1.04, "right": right[1] + 1.04
	}
	shops.append(sign)
	panes[left[0].origin] = trade
	panes[right[0].origin] = trade
	return sign


func write(w, shop, occupied, skipped):
	var frame = shop.frame
	var a = shop.left
	var b = shop.right
	# Neighbouring working doors sometimes overlap one end of this sign.
	for door in occupied:
		if skipped.has(door):
			continue
		var local = frame.affine_inverse() * door
		if absf(local.z) >= .9:
			continue
		if local.x < 0.:
			a = maxf(a, local.x + 1.7)
		else:
			b = minf(b, local.x - 1.7)
	var width = b - a
	if width < 3.1:
		return
	var trade = shop.trade
	var dark = trade == 3
	var trim = INK if dark else BRASS
	var f = frame.translated_local(Vector3((a + b) * .5, 1.965, .247))
	w.mark(f, 0, 0, 0, width, .657, .061, BACK[trade])
	for side in [-1., 1.]:
		w.mark(f, 0, side * .302, .039, width, .034, .033, trim)
		w.mark(f, 0, side * .261, .039, width - .17, .012, .018, trim)
		var end = (width * .5 - .319) * side
		w.mark(f, side * (width * .5 - .078), 0, .039, .023, .52, .02, trim)
		# Draw a trade device at either end. Brass pinstripes meet the device
		# instead of running behind the lettering.
		var crest = f.translated_local(Vector3(end, 0., .049))
		match trade:
			0:
				for s in [-1., 1.]:
					var leaf = crest * Transform3D(Basis(Vector3.BACK, .19*s), Vector3(.079*s, 0., 0.))
					w.mark(leaf, 0, 0, 0, .143, .215, .019, IVORY)
					for j in 3:
						w.mark(leaf, 0, .046 - j*.044, .013, .096, .012, .011, INK)
			1:
				w.mark(crest, 0, 0, 0, .31, .101, .024, IVORY)
				w.mark(crest, 0, 0, .01, .101, .31, .024, IVORY)
			2:
				for j in 5:
					var h = .31 - absf(j - 2.) * .083
					w.mark(crest, (j - 2) * .058, h * .5 - .15, 0, .045, h, .026, BRASS)
				w.mark(crest, 0, .18, 0, .028, .04, .023, LIGHT)
			3:
				w.mark(crest, 0, -.025, 0, .303, .198, .018, MAHOGANY)
				w.mark(crest, 0, .102, 0, .118, .066, .018, INK)
				for s in [-1., 1.]:
					w.mark(crest, s * .094, -.025, .019, .024, .199, .02, BRASS)
	var label = w.row.title(w, shop.title, f * Vector3(0, 0, .072), width - 1.24)
	label.basis = f.basis
	label.pixel_size = minf(.0083, label.pixel_size)
	label.modulate = Color("35201c" if dark else "ffe3a5")
	label.outline_modulate = Color("f2d39a" if dark else "171114")
	label.outline_size = 3
	label.visibility_range_end = 44.
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	letters.append({"label": label, "shop": shop, "width": width})


func apothecary(w, f):
	# Opal glass panes and a leaded diamond above the brass letter slot.
	for y in [-.304, .844]:
		w.mark(f, 0, y, -.084, .824, .183, .025, GREEN)
		for i in 6:
			w.mark(f, (i - 2.5) * .132, y, -.059, .018, .183, .027, BRASS)
	var jewel = f * Transform3D(Basis(Vector3.BACK, PI*.25), Vector3(0, .27, -.083))
	w.mark(jewel, 0, 0, 0, .591, .591, .036, BRASS)
	w.mark(jewel, 0, 0, .032, .525, .525, .035, GREEN)
	w.mark(f, 0, .27, -.018, .44, .131, .025, LIGHT)
	w.mark(f, 0, .27, -.010, .131, .44, .025, LIGHT)


func skyline(w, f):
	for i in 9:
		var height = .21 + .18 * posmod(i * 7, 5)
		var x = (i - 4) * .086
		w.mark(f, x, -.393 + height * .5, -.081, .082, height, .022, GREEN if i%2 else MAHOGANY)
		for j in floori(height / .09):
			if (i + j) % 3:
				w.mark(f, x, -.349 + j*.09, -.057, .041, .043, .019, LIGHT if j%3 else IVORY)
	for i in 3:
		w.mark(f, 0, .696 + i * .081, -.076, .72 - i * .158, .031, .025, BRASS)
