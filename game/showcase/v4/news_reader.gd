extends CanvasLayer
## A purchased sheet borrows the pointer only. The buyer owns the receipt,
## publication date, movement lock and any shared-world input arbitration.
signal closed
signal browse(direction: int)

var _ink = preload("res://showcase/v4/press_ink.gd").new()
const Night = preload("res://showcase/v4/night_edition.gd")
const BASE = "res://data/newspapers/"
const FACE = preload("res://assets/fonts/eb_garamond/EBGaramond[wght].ttf")
const SLANT = preload("res://assets/fonts/eb_garamond/EBGaramond-Italic[wght].ttf")
const FAT = preload("res://assets/fonts/abrilfatface/AbrilFatface-Regular.ttf")
const GOTHIC = preload("res://assets/fonts/unifrakturcook/UnifrakturCook-Bold.ttf")
const INK = Color("261e19")
const SECOND = Color("544637")
const RED = Color("8e211b")
const PAPER = Color("f2e3c1")
const LINE = Color("917853")
const MONTHS = [
	"January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December"
]
const SIDES = ["Front", "Back", "Pictures"]
# Keep placement in step with NewspaperCatalog.ads_for without initializing
# campaign purchases, inventory or the campaign calendar.
const PLANS = ["TSSWWS", "WSTSSW", "SSSWSB"]

var issue_count = 0
var paper_id = ""
var date = ""
var page_index = 0
var page_text = ""
var zoom = 1.
var scroll_y = 0.
var max_scroll = 0.
var _night = Night.new()
var _desk = Control.new()
var _clip = Control.new()
var _print = Control.new()
var _edge = Control.new()
var _copy = {}
var _stock = {}
var _meta = {}
var _extras = {}
var _runs = []
var _bar = []
var _stamp = ""
var _accent = INK
var _unit = 1.
var _font_px = 22.
var _margin = 0.
var _width = 0.
var _drag = false
var _axis = 0.
var _pad = false
var _turn = 0.
var _side = 1.
var _mouse_before = Input.MOUSE_MODE_VISIBLE


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 185
	hide()
	set_process(false)
	add_child(_desk)
	_desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_desk.add_child(_clip)
	_clip.clip_contents = true
	_clip.add_child(_print)
	_desk.add_child(_edge)
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for node in [_desk, _clip, _print, _edge]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.draw.connect(_backdrop)
	_print.draw.connect(_impression)
	_edge.draw.connect(_edges)
	_desk.resized.connect(_layout)


func _load_stock():
	for file in ["papers", "pictures", "cartoons", "advertisements"]:
		var path = BASE + file + ".json"
		var book = {}
		if FileAccess.file_exists(path):
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary:
				book = data
		_stock[file] = book


func open_issue(paper: String, issue_date: String, data: Dictionary) -> bool:
	if paper not in ["record", "speaker"] or data.get("date", "") != issue_date:
		return false
	var parts = issue_date.split("-")
	if parts.size() != 3 or int(parts[1]) not in range(1, 13) or not data.get(paper):
		return false
	if not _stock:
		_load_stock()
	_meta = _stock.papers.get("papers", {}).get(paper, {})
	if not _meta:
		return false
	if not is_open():
		_mouse_before = Input.mouse_mode
	paper_id = paper
	date = issue_date
	_stamp = "%s, %s %d, %s" % [data.weekday, MONTHS[int(parts[1]) - 1], int(parts[2]), parts[0]]
	_copy = data[paper]
	_extras = {}
	for group in ["fronts", "features", "dramas", "sections", "cartoons"]:
		var table = _stock.cartoons if group == "cartoons" else _stock.pictures
		for entry in table.get(group, []):
			if entry.date == date and entry.get("paper", "speaker") == paper:
				_extras[group] = entry
				break
	_accent = RED if paper == "speaker" else INK
	return _unfold()


func open_night(issue: int, archive: int) -> bool:
	var index = Night.ISSUES.find(issue)
	if index < 0 or archive < 1 or archive > 15 or not (archive & (1 << index)):
		return false
	if not is_open():
		_mouse_before = Input.mouse_mode
	paper_id = "night"
	date = ""
	_stamp = ""
	_meta = {}
	_copy = {}
	_extras = {}
	_accent = RED
	issue_count = _night.set_issue(index, archive)
	return _unfold()


func _unfold() -> bool:
	_drag = false
	page_index = 0
	zoom = 1.
	scroll_y = 0.
	_turn = 1.
	_side = 0.
	_axis = 0.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_layout()
	set_process(true)
	return true


func is_open() -> bool:
	return not paper_id.is_empty()


func close_issue():
	if not is_open():
		return
	hide()
	set_process(false)
	_drag = false
	paper_id = ""
	date = ""
	_copy = {}
	_extras.clear()
	_runs.clear()
	page_text = ""
	Input.mouse_mode = _mouse_before
	closed.emit()


func page_count() -> int:
	if not is_open():
		return 0
	return 3 if _extras.has("sections") else 2


func _layout():
	if not is_open() or _desk.size.x < 1. or _desk.size.y < 1.:
		return
	var progress = scroll_y / maxf(1., max_scroll)
	var screen = _desk.size
	_unit = clampf(minf(screen.y / 720., screen.x / 1140.), .65, 2.5)
	var w = minf(screen.x - 148. * _unit, 1040. * _unit)
	_clip.size = Vector2(w, screen.y - 76. * _unit).floor()
	_clip.position = Vector2((screen.x - w) * .5, 13. * _unit).floor()
	_margin = roundf(36. * _unit)
	_width = _clip.size.x - _margin * 2.
	_font_px = maxf(18., 22. * _unit) * zoom
	_runs.clear()
	page_text = ""
	var y = _night.typeset(self) if paper_id == "night" else _daily()
	_print.size = Vector2(_clip.size.x, y + _margin)
	max_scroll = maxf(0., _print.size.y - _clip.size.y)
	_scroll(progress * max_scroll)
	_print.queue_redraw()
	_desk.queue_redraw()


func _daily():
	var y = _masthead(18. * _unit)
	match page_index:
		0:
			y = _front(y)
		1:
			y = _back(y)
		2:
			y = _heading("Sunday Picture Section", y)
			for photo in _extras.sections.pictures:
				y = _plate(photo, y)
	y = _rule(y)
	return _text(_meta.name + "     •     " + _stamp, y, .82, SLANT, SECOND, true)


# Typeset and draw from the same shaped lines. Narrow windows and large text
# reflow into one column rather than cutting words off at the sheet edge.
func _text(value, y, scale_by = 1., face = FACE, color = INK, centre = false, x = 0., width = 0.):
	if value == "":
		return y
	var para = TextParagraph.new()
	para.width = floorf(width if width > 0. else _width)
	para.alignment = HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT
	para.break_flags = (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	para.add_string(value, face, maxi(15, roundi(_font_px * scale_by)))
	page_text += value + "\n"
	_runs.append([para, Vector2(_margin + x, y).round(), color])
	return y + ceilf(para.get_size().y) + roundf(_font_px * .26)


func _rule(y, weight = 1., color = LINE):
	y = roundf(y + _font_px * .26)
	_runs.append([null, Rect2(_margin, y, _width, maxf(1., weight * _unit)), color])
	return y + _font_px * .48


func _masthead(y):
	var speak = paper_id == "speaker"
	var face = FAT if speak else GOTHIC
	var nameplate = _meta.name.to_upper() if speak else _meta.name
	var ratio = 2.86 if page_index == 0 else 1.58
	var base = face.get_string_size(nameplate, HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x
	ratio = minf(ratio, 78. * _width / (base * _font_px))
	y = _text(nameplate, y, ratio, face, _accent, true)
	if page_index == 0:
		y = _text(_meta.masthead_line, y, .86, SLANT, SECOND, true)
	y = _rule(y, 3., _accent)
	var row = "%s EDITION    •    %s    •    %s" % [
		_meta.edition.to_upper(), _stamp, _meta.price.to_upper()
	]
	return _rule(_text(row, y, .86, FACE, INK, true), 1., INK)


func _heading(label, y):
	return _text(label, y, 1.32, FAT, _accent, true)


func _front(y):
	y = _text(_copy.ear, y, .88, SLANT, SECOND, true)
	var lead = _copy.lead
	y = _text(lead.headline, y, 1.76, FAT, _accent, true)
	y = _text(lead.deck, y, 1.08, SLANT, INK, true)
	y = _rule(y, 1., INK)
	y = _plate(_extras.get("fronts", {}), y)
	y = _text(lead.body, y)
	y = _rule(y, 2., INK)
	if paper_id == "speaker":
		var corner = _copy.get("corner")
		if corner is Dictionary and corner.get("body"):
			y = _heading("Around the Corner", y)
			y = _text(corner.get("headline", ""), y, 1.38 if corner.get("large") else 1.12, FAT)
			y = _rule(_text(corner.body, y), 1., _accent)
		var riddle = _copy.get("riddle")
		if riddle is Dictionary and (riddle.get("ask") or riddle.get("answer")):
			if riddle.get("ask"):
				y = _heading("Tomorrow’s Answer", y)
				y = _text(riddle.ask, y, 1.05, FAT, INK, true)
			if riddle.get("answer"):
				y = _text("Yesterday’s answer — " + riddle.answer, y, .95, SLANT, SECOND, true)
			y = _rule(y, 2., _accent)
	elif _copy.get("notice") is Dictionary and _copy.notice.get("body"):
		y = _heading("Lost and Found", y)
		y = _rule(_text(_copy.notice.body, y), 2., INK)
	y = _columns(_copy.columns, y)
	if _copy.has("editorial"):
		y = _rule(y, 2., _accent)
		y = _heading(_meta.editorial.title, y)
		y = _text(_meta.editorial.byline, y, .90, SLANT, SECOND, true)
		y = _text(_copy.editorial.headline, y, 1.16, FAT)
		y = _text(_copy.editorial.body, y)
	y = _rule(y, 2., _accent)
	return _text(_copy.wire, y, .95, SLANT, _accent)


func _columns(items, y):
	var n = items.size()
	if n == 0:
		return y
	var gutter = _font_px * 1.26
	var multiple = _width / n >= 14. * _font_px
	var w = floorf((_width - (n - 1) * gutter) / n) if multiple else _width
	var bottom = y
	for i in n:
		var story = items[i]
		var x = i * (w + gutter) if multiple else 0.
		var top = y if multiple else bottom
		if story.has("kind"):
			var slug = story.kind.replace("_", " ").to_upper()
			top = _text(slug, top, .79, FACE, _accent, false, x, w)
		top = _text(story.headline, top, 1.1, FAT, INK, false, x, w)
		bottom = maxf(bottom, _text(story.body, top, 1., FACE, INK, false, x, w))
		if not multiple and i + 1 < n:
			bottom = _rule(bottom)
	if multiple:
		for i in range(1, n):
			var x = _margin + i * (w + gutter) - gutter * .5
			_runs.append([null, Rect2(roundf(x), y, 1., bottom - y), LINE])
	return bottom


func _plate(photo, y):
	if not photo:
		return y
	var path = photo.get("image", "")
	var art: Texture2D
	if path.begins_with(BASE + "plates/") and path.simplify_path() == path and FileAccess.file_exists(path):
		var image = Image.new()
		var bytes = FileAccess.get_file_as_bytes(path)
		var result = image.load_webp_from_buffer(bytes) if path.ends_with(".webp") else image.load_png_from_buffer(bytes)
		if result == OK:
			art = ImageTexture.create_from_image(image)
	elif path.begins_with("res://assets/ui/newspaper/") and ResourceLoader.exists(path):
		art = load(path) as Texture2D
	if not art:
		return y
	var scale_by = minf(_width / art.get_width(), .47 * _clip.size.y * zoom / art.get_height())
	var size = (art.get_size() * scale_by).round()
	var rect = Rect2(Vector2((_clip.size.x - size.x) * .5, y).round(), size)
	_runs.append([art, rect, Color("f4e6c9")])
	return _text(photo.caption, y + size.y + 6., .9, SLANT, INK, true)


func _souvenirs(y):
	var card = _copy.get("card", {})
	if card.has("checklist"):
		y = _heading(card.title, y)
		for entry in card.checklist:
			y = _text("%02d     %s    •    %s" % [int(entry.no), entry.name, entry.ran], y)
		y = _text(card.says, y, 1., SLANT)
	elif card.get("kind") == "ornament":
		y = _heading(card.title, y)
		y = _figure(card, y, .6)
		y = _text(card.back, y, 1., SLANT, INK, true)
		y = _text(card.cut, y, .9, FACE, SECOND, true)
	for key in ["strip", "inkwell", "inkaffairs", "serial", "serialnote", "interview",
			"recipe", "letter", "tradeslip", "tuckin", "advice", "advice2", "advice3",
			"stars", "map", "crossword"]:
		if not _copy.has(key):
			continue
		var item = _copy[key]
		y = _rule(y, 2., _accent)
		var title = item.get("headline", item.get("title", ""))
		if key == "strip":
			title += "    •    No. %d" % int(item.number)
		if key == "serial":
			title += "    •    Chapter %d" % int(item.chapter)
		y = _heading(title, y)
		y = _text(item.get("byline", ""), y, .92, SLANT, SECOND, true)
		y = _text(item.get("body", ""), y)
		y = _text(item.get("signed", ""), y, .94, FAT)
		y = _text(item.get("letter", ""), y, 1., SLANT)
		y = _text(item.get("answer", ""), y)
		for sign in item.get("signs", []):
			y = _text(sign, y)
		if key == "strip":
			y = _strip(item.panels, y)
		elif key == "crossword":
			y = _figure(item, y, 1.)
			for direction in ["across", "down"]:
				y = _text(direction.capitalize(), y, 1.08, FAT, _accent)
				for clue in item[direction]:
					y = _text("%d.  %s" % [int(clue.n), clue.clue], y)
			y = _text(item.solution, y, .92, SLANT, SECOND)
	return y


func _figure(item, y, aspect):
	var w = minf(_width - 4., _font_px * 13.)
	_runs.append([item, Rect2(_margin + (_width - w)*.5, y+4, w, w*aspect)])
	return y+w*aspect+12.


func _strip(panels, y):
	var stack = _width < 29.*_font_px
	var w = minf(_width-4., 16.*_font_px) if stack else floorf((_width-24.)/3.)
	var bottom = y
	for i in panels.size():
		var x = (_width-w)*.5 if stack else 2.+i*(w+10.)
		var top = (bottom if stack else y)+4.
		var panel = panels[i].duplicate()
		panel.beat = i
		_runs.append([panel, Rect2(_margin+x, top, w, w*.6)])
		bottom = maxf(bottom, _text(panel.lettering, top+w*.6+6., .95, SLANT, INK, true, x, w))
	return bottom + 6.


func _back(y):
	if _extras.has("dramas"):
		var drama = _extras.dramas
		y = _heading(drama.title, y)
		y = _text(drama.byline, y, .9, SLANT, INK, true)
		for photo in drama.stills:
			y = _plate(photo, y)
		y = _text(drama.next, y, .9, SLANT, INK, true)
	y = _plate(_extras.get("features", {}), y)
	var card = _copy.get("card")
	if paper_id == "speaker" and card is Dictionary and card.get("residents") is Array and card.residents:
		y = _rule(y, 2., _accent)
		y = _heading("Meet the Neighbours    •    No. %02d" % int(card.no), y)
		y = _text(card.title, y, 1.12, SLANT, INK, true)
		for resident in card.residents:
			y = _rule(y)
			y = _text(resident.name, y, 1.18, FAT, _accent)
			y = _text(resident.home + "   •   " + resident.hours, y, .95, FAT)
			y = _text(resident.greeting, y)
			y = _text(resident.says, y, 1., SLANT, SECOND)
		y = _rule(y, 2., _accent)
	y = _souvenirs(y)
	var back = _copy.get("back", {})
	y = _columns(back.get("columns", []), y)
	y = _plate(_extras.get("cartoons", {}), y)
	y = _rule(y, 2., _accent)
	y = _heading("Advertisements", y)
	var key = absi(hash(date + paper_id))
	var offsets = {}
	for shape in PLANS[key % PLANS.size()]:
		var choices = []
		for ad in _stock.advertisements.get("ads", []):
			if ad.paper in [paper_id, "both"] and ad.size == shape:
				choices.append(ad)
		if not choices:
			continue
		var index = offsets.get(shape, 0)
		offsets[shape] = index + 1
		var box = choices[(key + index) % choices.size()]
		y = _rule(y)
		y = _text(box.firm.to_upper(), y, .88, FACE, _accent, true)
		y = _text(box.headline, y, 1.2, FAT, INK, true)
		y = _text(box.body, y)
		for item in box.get("items", []):
			y = _text("   ·   ".join(item), y, .93, FACE, INK, true)
		for field in ["offer", "signed"]:
			y = _text(box.get(field, ""), y, .94, SLANT, _accent, true)
		var firm = _stock.advertisements.firms[box.firm]
		y = _text(firm.address + "    •    " + firm.telephone, y, .82, SLANT, SECOND, true)
	return _text(back.get("foot", ""), y, .88, SLANT, SECOND, true)


func _impression():
	for item in _runs:
		if item[0] == null:
			_print.draw_rect(item[1], item[2])
		elif item[0] is Dictionary:
			_ink.imprint(_print, item[0], item[1], FAT)
		elif item[0] is int:
			_night.imprint(_print, item[0], item[1], FAT)
		elif item[0] is Texture2D:
			_print.draw_texture_rect(item[0], item[1], false, item[2])
		else:
			item[0].draw(_print.get_canvas_item(), item[1], item[2])


func _backdrop():
	if not is_open():
		return
	var leaf = _clip.get_rect()
	_desk.draw_rect(Rect2(Vector2.ZERO, _desk.size), Color("140f18c8"))
	_desk.draw_rect(Rect2(leaf.position + Vector2(8., 7.), leaf.size), Color("10090994"))
	_hands(_desk, false)
	_desk.draw_rect(leaf, PAPER if page_index != 2 else Color("e6cfa2"))
	# Worn edges, a folded spine and mottled newsprint in the unprinted margins.
	for i in 9:
		_desk.draw_rect(leaf.grow(-float(i)), Color("9658220a"), false, 1.)
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(date + paper_id)
	for i in 430:
		var p = leaf.position + Vector2(rng.randf(), rng.randf()) * leaf.size
		_desk.draw_circle(p, rng.randf_range(.26, 1.3) * _unit, Color("77461812"))
	_desk.draw_line(leaf.get_center() - Vector2(0, leaf.size.y * .5),
		leaf.get_center() + Vector2(0, leaf.size.y * .5), Color("975f2910"), 2.)


func _edges():
	if not is_open():
		return
	var leaf = _clip.get_rect()
	var tab = leaf.end
	_edge.draw_colored_polygon(PackedVector2Array([
		tab, tab + Vector2.LEFT * 22. * _unit, tab + Vector2.UP * 22. * _unit
	]), Color("c4a57b"))
	if max_scroll > 0.:
		var h = maxf(22., leaf.size.y * leaf.size.y / _print.size.y)
		var y = leaf.position.y + (leaf.size.y - h) * scroll_y / max_scroll
		_edge.draw_rect(Rect2(leaf.end.x - 9. * _unit, y, 3. * _unit, h), _accent)
	_hands(_edge, true)
	_toolbar(leaf)


func _hands(ink, front):
	var sheet = _clip.get_rect()
	for side in [-1., 1.]:
		var pulse = sin(_turn * PI) if side == _side or _side == 0. else 0.
		var x = sheet.position.x if side < 0. else sheet.end.x
		var hold = Vector2(x, sheet.position.y + sheet.size.y * (.70 + .029 * side))
		hold.y -= 34. * _unit * pulse
		ink.draw_set_transform(hold, 0., Vector2(-side, 1.) * _unit)
		if front:
			_glove(ink, Vector2(-19, 6), Vector2(5. - pulse * 8., -15.), 10.)
			ink.draw_arc(Vector2(-11, 4), 7., 3.55, 5.22, 12, INK, 1.5, true)
		else:
			var sleeve = Curve2D.new()
			sleeve.add_point(Vector2(-26, 23), Vector2.ZERO, Vector2(-51, 82))
			sleeve.add_point(Vector2(-142, 408), Vector2(92, -183))
			ink.draw_polyline(sleeve.get_baked_points(), INK, 28., true)
			for n in 3:
				var y = n * 15. - 19.
				_glove(ink, Vector2(-23, y), Vector2(15, y - 6), 9.)
			_glove(ink, Vector2(-17, -7), Vector2(-23, 14), 19.)
			_glove(ink, Vector2(-49, 21), Vector2(-10, 36), 9.)
	ink.draw_set_transform(Vector2.ZERO)


func _glove(ink, a, b, radius):
	for tone in [Color("0b0b0e"), Color("f4efe6")]:
		var r = radius + (2.5 if tone.r < .5 else 0.)
		ink.draw_line(a, b, tone, 2. * r, true)
		ink.draw_circle(a, r, tone, true, -1., true)
		ink.draw_circle(b, r, tone, true, -1., true)


func _toolbar(leaf):
	var labels = ["‹ Prev", "%s   %d / %d" % [SIDES[page_index], page_index + 1, page_count()],
		"Next ›", "−", "%d%%" % roundi(zoom * 100.), "+", "Fold"]
	if _pad:
		labels = ["‹", labels[1], "›", "X −", labels[4], "A +", "B  Fold"]
	var tabs = issue_count > 1 and not _pad and _desk.size.x >= 685.
	if tabs:
		labels.append_array(["‹ Issue", "Issue ›"])
	var font_size = maxi(13, roundi(18. * _unit))
	var cols = labels.size() + 1.
	var w = minf(_desk.size.x / (cols + 1.), 96. * _unit)
	var p = Vector2((_desk.size.x - w * cols) * .5, leaf.end.y + 4. * _unit)
	_bar.clear()
	for i in labels.size():
		var rect = Rect2(p, Vector2(w * (2 if i == 1 else 1), 30. * _unit))
		_bar.append(rect)
		var active = i not in [1, 4] and rect.has_point(_desk.get_local_mouse_position())
		var color = Color("f8c37f") if active or i in [1, 4] else PAPER
		_edge.draw_string(FACE, p + Vector2.DOWN * font_size * 1.18, labels[i],
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)
		p.x += rect.size.x
	var tip = "Scroll or drag  ·  ← → Page  ·  , . Issue  ·  + − Size  ·  Esc Fold"
	if _pad:
		tip = "Stick   Scroll  ·  D-pad ← → Page  ·  LB RB Issue  ·  Y Reset size"
	elif _desk.size.x < 635:
		tip = "Scroll    ·    ← → Page    ·    , . Issue    ·    Esc Fold"
	if paper_id == "night" and not _pad:
		tip = tip.replace("Esc Fold", "K Fold")
	_edge.draw_string(FACE, Vector2(0, _desk.size.y - 8. * _unit), tip,
		HORIZONTAL_ALIGNMENT_CENTER, _desk.size.x, maxi(13, roundi(16. * _unit)), PAPER)


func _scroll(y):
	scroll_y = clampf(y, 0., max_scroll)
	_print.position.y = -roundf(scroll_y)
	_edge.queue_redraw()


func _resize_text(value):
	zoom = clampf(value, .85, 2.)
	_layout()


func _flip(step):
	var index = page_index + step
	if index < 0 or index >= page_count():
		return
	page_index = index
	_turn = 1.
	_side = signf(step)
	scroll_y = 0.
	_layout()


func _process(delta):
	if _turn > 0.:
		_turn = maxf(0., _turn - 4. * delta)
		_desk.queue_redraw()
		_edge.queue_redraw()
	if absf(_axis) > .20:
		_scroll(scroll_y + _axis * delta * _clip.size.y)


func _input(event):
	if not is_open():
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_Y:
			_axis = event.axis_value
			if absf(_axis) > .2:
				_pad = true
		return
	if event is InputEventMouseMotion:
		_pad = false
		if _drag:
			_scroll(scroll_y - event.relative.y)
		_edge.queue_redraw()
		return
	if event is InputEventMouseButton:
		_pad = false
		if event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed and _clip.get_rect().has_point(event.position)
		if event.pressed:
			_mouse(event)
		return
	if event is InputEventJoypadButton and event.pressed:
		_pad = true
		_edge.queue_redraw()
		match event.button_index:
			JOY_BUTTON_B: close_issue()
			JOY_BUTTON_DPAD_LEFT: _flip(-1)
			JOY_BUTTON_DPAD_RIGHT: _flip(1)
			JOY_BUTTON_DPAD_UP: _scroll(scroll_y - _clip.size.y * .66)
			JOY_BUTTON_DPAD_DOWN: _scroll(scroll_y + _clip.size.y * .66)
			JOY_BUTTON_LEFT_SHOULDER: browse.emit(-1)
			JOY_BUTTON_RIGHT_SHOULDER: browse.emit(1)
			JOY_BUTTON_X: _resize_text(zoom / 1.2)
			JOY_BUTTON_A: _resize_text(zoom * 1.2)
			JOY_BUTTON_Y: _resize_text(1.)
	if event is InputEventKey and event.pressed:
		_pad = false
		_edge.queue_redraw()
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_K:
				if paper_id == "night" and not event.echo:
					close_issue()
			KEY_ESCAPE, KEY_E:
				if not event.echo:
					close_issue()
			KEY_COMMA: browse.emit(-1)
			KEY_PERIOD: browse.emit(1)
			KEY_LEFT, KEY_PAGEUP: _flip(-1)
			KEY_RIGHT, KEY_PAGEDOWN: _flip(1)
			KEY_UP, KEY_W: _scroll(scroll_y - _font_px * 3.)
			KEY_DOWN, KEY_S: _scroll(scroll_y + _font_px * 3.)
			KEY_HOME: _scroll(0.)
			KEY_END: _scroll(max_scroll)
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: _resize_text(zoom * 1.2)
			KEY_MINUS, KEY_KP_SUBTRACT: _resize_text(zoom / 1.2)
			KEY_0: _resize_text(1.)


func _mouse(event):
	match event.button_index:
		MOUSE_BUTTON_RIGHT: close_issue()
		MOUSE_BUTTON_WHEEL_UP: _scroll(scroll_y - _font_px * 3.)
		MOUSE_BUTTON_WHEEL_DOWN: _scroll(scroll_y + _font_px * 3.)
		MOUSE_BUTTON_LEFT:
			for i in _bar.size():
				if not _bar[i].has_point(event.position):
					continue
				match i:
					0: _flip(-1)
					2: _flip(1)
					3: _resize_text(zoom / 1.2)
					4: _resize_text(1.)
					5: _resize_text(zoom * 1.2)
					6: close_issue()
					7: browse.emit(-1)
					8: browse.emit(1)
				return
