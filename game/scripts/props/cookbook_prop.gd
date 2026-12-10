class_name CookbookProp
extends Node3D
## The house cookbook, lying shut on a kitchen work surface
## (design/ORISON_KITCHENS_2026-10-24.md). Cloth boards over a page block;
## every word is a Label3D, never painted into a texture. It is worked by hand
## (RUL-013): the front board swings open about the spine, a leaf lifted off
## the right page and carried across turns on, one lifted off the left page
## and carried back turns back. The larder owns every receipt. Flat 4B's
## kitchen cards are tucked in the back; the card lying open is the dish the
## player's kitchen makes (open_card).

## The spread now lying open became a kitchen card (its dish id), or left the
## cards ("").
signal card_opened(dish_id: String)

const SIZE := Vector3(0.19, 0.034, 0.25)
const BOARD := 0.003
const MetreUV := preload("res://scripts/building/v2_metre_box_uv.gd")
const Grip := preload("res://scripts/props/manipulation_area.gd")
const SERIF := preload("res://assets/fonts/eb_garamond/EBGaramond[wght].ttf")
const ITALIC := preload("res://assets/fonts/eb_garamond/EBGaramond-Italic[wght].ttf")
const INK := Color(0.11, 0.10, 0.09)
const INK_SOFT := Color(0.30, 0.28, 0.25)
const RED := Color(0.62, 0.11, 0.09)
## One printed page: SIZE less the boards' squares (x 0.19 - 0.012, z 0.25 - 0.012).
const PAGE_W := 0.178
const PAGE_D := 0.238
const MARGIN := 0.012
## The gutter edge of the right page (-SIZE.x / 2 + two boards).
const SPINE_X := -0.089
## The cover is open enough to read past this, as the library's books are.
const READ_OPENING := 0.6
## A leaf carried past upright and let go falls the other way.
const TURN_AT := PI * 0.5
## With no page left to turn, a leaf only lifts at the corner.
const LIFT_ONLY := 0.3
const COVER_PIXELS := 360.0
const LEAF_PIXELS := 300.0
## Radians a second a let-go cover or leaf falls.
const SETTLE := 5.0
## Metres of em per point of the reading panel's type: its 15 is 3 mm.
const EM := 0.0002
const FONT_SIZE := 40
const GAP := 0.45

var larder: KitchenLarder
## Which spread lies open: 0 the title and foreword, then one per house dish,
## then flat 4B's kitchen cards.
var spread_index := 0
## The front board's angle about the spine: 0 shut, PI lying open.
var opening := 0.0
var _turn := 0.0
var _back := 0.0
var _turn_done := false
var _back_done := false
var _held := ""
var _inspecting := false
var _spreads: Array[Dictionary] = []
var _printed := -1
var _card := ""
var _bold: FontVariation
var _cover_pivot: Node3D
var _left_block: MeshInstance3D
var _left_page: Node3D
var _right_page: Node3D
var _forward_leaf: Node3D
var _back_leaf: Node3D
var _forward_area: Area3D
var _back_area: Area3D


func setup(source: KitchenLarder) -> void:
	larder = source
	_spreads.clear()
	_printed = -1
	if is_inside_tree():
		_pose_cover()


func _ready() -> void:
	add_to_group("cookbooks")
	_bold = FontVariation.new()
	_bold.base_font = SERIF
	_bold.variation_opentype = {"wght": 600.0}
	_box(self, "BackBoard", Vector3(SIZE.x, BOARD, SIZE.z), Vector3(0, BOARD * 0.5, 0), "book_burgundy")
	_box(self, "Spine", Vector3(BOARD * 2.0, SIZE.y, SIZE.z), Vector3(-SIZE.x * 0.5 + BOARD, SIZE.y * 0.5, 0), "book_burgundy")
	_box(self, "Leaves", Vector3(SIZE.x - 0.008, SIZE.y - BOARD * 2.0, SIZE.z - 0.008),
			Vector3(0.002, SIZE.y * 0.5, 0), "paper")
	# The front board hangs from the spine edge. Opening, it carries half the
	# page block with it, so the spread lies level and the board on the table.
	_cover_pivot = Node3D.new()
	_cover_pivot.name = "CoverPivot"
	_cover_pivot.position = Vector3(-SIZE.x * 0.5, SIZE.y, 0)
	add_child(_cover_pivot)
	var board := _box(_cover_pivot, "FrontBoard", Vector3(SIZE.x, BOARD, SIZE.z), Vector3(SIZE.x * 0.5, -BOARD * 0.5, 0), "book_burgundy")
	_left_block = _box(_cover_pivot, "LeftLeaves", Vector3(SIZE.x - 0.009, SIZE.y - BOARD * 2.0 - 0.0005, SIZE.z - 0.009),
			Vector3(SIZE.x * 0.5 + 0.002, -SIZE.y * 0.5, 0), "paper")
	_cover_label("CoverTitle", "THE ORISON TABLE", 30, Vector3(0.006 + SIZE.x * 0.5, 0.0006, -0.035))
	_cover_label("CoverImprint", "Receipts of the House", 18, Vector3(0.006 + SIZE.x * 0.5, 0.0006, 0.0))
	# The left page faces up once the board has turned over (PI about Z).
	_left_page = _page("LeftPage", _cover_pivot,
			Transform3D(Basis(Vector3.BACK, PI), Vector3(PAGE_W * 0.5 + 0.001, -(SIZE.y - BOARD) - 0.0004, 0)))
	_right_page = _page("RightPage", self,
			Transform3D(Basis.IDENTITY, Vector3(SPINE_X + PAGE_W * 0.5, SIZE.y - BOARD + 0.0004, 0)))
	_forward_leaf = _leaf("TurningLeaf")
	_back_leaf = _leaf("ReturnLeaf")
	Grip.install(board, cover_grip)
	_forward_area = Grip.install(_forward_leaf, func(): return leaf_grip(true))
	_back_area = Grip.install(_back_leaf, func(): return leaf_grip(false))
	_pose_cover()
	_pose_leaves()


func _cover_label(id: String, text: String, size: int, at: Vector3) -> void:
	var label := Label3D.new()
	label.name = id
	label.text = text
	label.font_size = size
	label.pixel_size = 0.0004
	label.modulate = Color(0.83, 0.70, 0.40)
	label.outline_size = 0
	label.rotation_degrees = Vector3(-90, 0, 0)
	label.position = at
	_cover_pivot.add_child(label)


func _page(id: String, parent: Node3D, pose: Transform3D) -> Node3D:
	var page := Node3D.new()
	page.name = id
	page.transform = pose
	page.visible = false
	parent.add_child(page)
	_box(page, "Sheet", Vector3(PAGE_W, 0.0004, PAGE_D), Vector3(0, -0.0002, 0), "paper")
	return page


## A leaf hinged in the gutter, lying on the right page at 0. It is drawn only
## while a hand or its fall has lifted it.
func _leaf(id: String) -> Node3D:
	var leaf := Node3D.new()
	leaf.name = id
	leaf.position = Vector3(SPINE_X, SIZE.y - BOARD + 0.0009, 0)
	leaf.visible = false
	add_child(leaf)
	_box(leaf, "Leaf", Vector3(PAGE_W, 0.0003, PAGE_D), Vector3(PAGE_W * 0.5, 0, 0), "paper")
	return leaf


func _box(parent: Node3D, id: String, size: Vector3, at: Vector3, material: String) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	# Catalogue PBR at its metre scale on metre-charted UVs (RUL-012).
	var finish := MatLib.get_mat(material).duplicate() as StandardMaterial3D
	finish.uv1_triplanar = false
	finish.uv1_scale = Vector3.ONE / float(MatLib.SETS[material][3])
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	box.material = finish
	var draw := MeshInstance3D.new()
	draw.name = id
	draw.mesh = MetreUV.chart(box)
	draw.position = at
	parent.add_child(draw)
	return draw


## ---- the hand ---------------------------------------------------------

## The front board, swung about the spine. Drag left to open, right to shut.
func cover_grip() -> Dictionary:
	return {"owner": self, "part": _cover_pivot, "frame": self, "kind": "hinge", "axis": Vector3.BACK,
		"minimum": 0.0, "maximum": PI, "minimum_lever": 0.025,
		"gesture_travel_px": COVER_PIXELS, "gesture_screen_axis": Vector2.LEFT,
		"read": func(): return opening,
		"write": func(value: float):
			if _held == "cover":
				opening = clampf(value, 0.0, PI)
				_pose_cover(),
		"owns": func(): return _held == "cover",
		"begin": func():
			if _held != "":
				return false
			_finish_turns()
			_held = "cover"
			return true,
		"end": func():
			_held = ""}


## A leaf over the right page (forward) carried left turns on; one over the
## left page carried right turns back. On the first spread the left page is
## the front board itself, so carrying it right shuts the book.
func leaf_grip(forward: bool) -> Dictionary:
	if opening < READ_OPENING:
		return {}
	if not forward and spread_index == 0:
		return cover_grip()
	var key := "forward" if forward else "back"
	var further: bool = (spread_index < _spreads.size() - 1) if forward else (spread_index > 0)
	return {"owner": self, "part": _forward_leaf if forward else _back_leaf, "frame": self, "kind": "hinge",
		"axis": Vector3.BACK if forward else Vector3.FORWARD,
		"minimum": 0.0, "maximum": PI if further else LIFT_ONLY, "minimum_lever": 0.025,
		"gesture_travel_px": LEAF_PIXELS, "gesture_screen_axis": Vector2.LEFT if forward else Vector2.RIGHT,
		"read": func(): return _turn if forward else _back,
		"write": func(value: float):
			if _held == key:
				if forward:
					_turn = clampf(value, 0.0, PI)
				else:
					_back = clampf(value, 0.0, PI)
				_pose_leaves(),
		"owns": func(): return _held == key,
		"begin": func():
			if _held != "" or opening < READ_OPENING:
				return false
			_finish_turns()
			_held = key
			return true,
		"end": func():
			_held = ""
			_let_go(forward)}


func _let_go(forward: bool) -> void:
	if forward and _turn >= TURN_AT and spread_index < _spreads.size() - 1:
		_turn_done = true
		_show(spread_index + 1)
	elif not forward and _back >= TURN_AT and spread_index > 0:
		_back_done = true
		_show(spread_index - 1)


## A leaf still falling from the last turn lies down at once for the next.
func _finish_turns() -> void:
	if _turn_done:
		_turn = 0.0
		_turn_done = false
	if _back_done:
		_back = 0.0
		_back_done = false
	_pose_leaves()


func _process(delta: float) -> void:
	var step := SETTLE * delta
	if _held != "cover" and opening > 0.0 and opening < PI:
		opening = move_toward(opening, PI if opening >= TURN_AT else 0.0, step)
		_pose_cover()
	if _held != "forward" and _turn > 0.0:
		_turn = move_toward(_turn, PI if _turn_done else 0.0, step)
		if _turn >= PI:
			_turn = 0.0
			_turn_done = false
		_pose_leaves()
	if _held != "back" and _back > 0.0:
		_back = move_toward(_back, PI if _back_done else 0.0, step)
		if _back >= PI:
			_back = 0.0
			_back_done = false
		_pose_leaves()


func _pose_cover() -> void:
	if _cover_pivot == null:
		return
	# The hinge rolls off the spine and down to the table as the board turns,
	# so half the block clears the other half and lands level with it.
	_cover_pivot.position = Vector3(-SIZE.x * 0.5 - (SIZE.y - BOARD) * sin(opening),
			SIZE.y * 0.5 * (1.0 + cos(opening)), 0)
	_cover_pivot.basis = Basis(Vector3.BACK, opening)
	_left_block.visible = opening > 0.001
	var reading := opening >= READ_OPENING
	_left_page.visible = reading
	_right_page.visible = reading
	_forward_area.collision_layer = 1 if reading else 0
	_back_area.collision_layer = 1 if opening >= PI * 0.75 else 0
	if reading:
		if _spreads.is_empty():
			_build_spreads()
		if _printed != spread_index:
			_print_spread()
	else:
		# Shut, the book opens again at its title.
		spread_index = 0
		_spreads.clear()
		_printed = -1
		_turn = 0.0
		_back = 0.0
		_turn_done = false
		_back_done = false
		_pose_leaves()
	_sync_card()


func _pose_leaves() -> void:
	if _forward_leaf == null:
		return
	_forward_leaf.basis = Basis(Vector3.BACK, _turn)
	_forward_leaf.visible = _turn > 0.0
	_back_leaf.basis = Basis(Vector3.BACK, PI - _back)
	_back_leaf.visible = _back > 0.0


## ---- the kitchen and the close look -----------------------------------

## The player's dish on the open kitchen card, or "" (shut, or a house page).
func open_card() -> String:
	if opening < READ_OPENING or spread_index < 0 or spread_index >= _spreads.size():
		return ""
	var spread: Dictionary = _spreads[spread_index]
	return str(spread.id) if str(spread.kind) == "card" else ""


func spread_count() -> int:
	return _spreads.size()


func _show(index: int) -> void:
	spread_index = clampi(index, 0, maxi(_spreads.size() - 1, 0))
	_print_spread()
	_sync_card()


func _sync_card() -> void:
	var card := open_card()
	if card != _card:
		_card = card
		card_opened.emit(card)


## Looking down on the open spread from about 0.35 m; {} while shut.
func inspection_view() -> Dictionary:
	if opening < READ_OPENING:
		return {}
	var gutter := Vector3(-SIZE.x * 0.5, SIZE.y, 0)
	return {"from": to_global(gutter + Vector3(0, 0.33, 0.12)), "at": to_global(gutter), "fov": 42.0}


## The player's close look needs a view even with the book shut in the hand:
## then it looks down on the cover from the same height.
func inspection_view_for(_part: Node3D) -> Dictionary:
	var view := inspection_view()
	if not view.is_empty():
		return view
	var cover := Vector3(0, SIZE.y, 0)
	return {"from": to_global(cover + Vector3(0, 0.33, 0.12)), "at": to_global(cover), "fov": 42.0}


func inspection_started() -> void:
	_inspecting = true


func inspection_ended() -> void:
	_inspecting = false


## ---- the print ---------------------------------------------------------

func _build_spreads() -> void:
	_spreads.clear()
	if larder == null:
		return
	_spreads.append({"kind": "front", "id": ""})
	for dish: Dictionary in larder.cookbook.get("dishes", []):
		_spreads.append({"kind": "dish", "id": str(dish.id)})
	if larder.player_unit != "":
		for id: String in larder.player_dish_ids():
			_spreads.append({"kind": "card", "id": id})


func _print_spread() -> void:
	for page: Node3D in [_left_page, _right_page]:
		for child: Node in page.get_children():
			if child is Label3D:
				page.remove_child(child)
				child.queue_free()
	_printed = spread_index
	if spread_index >= _spreads.size():
		return
	var spread: Dictionary = _spreads[spread_index]
	var left: Array[Dictionary] = []
	var right: Array[Dictionary] = []
	match str(spread.kind):
		"front":
			_front_matter(left, right)
		"dish":
			_dish_pages(str(spread.id), left, right)
		"card":
			_card_pages(str(spread.id), left, right)
	_lay(_left_page, left)
	_lay(_right_page, right)


## The reading panel's foreword, set across the opening spread.
func _front_matter(left: Array[Dictionary], right: Array[Dictionary]) -> void:
	var book: Dictionary = larder.cookbook
	_line(left, str(book.title).to_upper(), 40, INK, _bold, HORIZONTAL_ALIGNMENT_CENTER)
	_line(left, str(book.subtitle), 19, INK_SOFT, ITALIC, HORIZONTAL_ALIGNMENT_CENTER)
	_line(left, "Compiled by %s" % book.compiled_by, 15, INK_SOFT, SERIF, HORIZONTAL_ALIGNMENT_CENTER)
	_line(right, str(book.foreword), 18, INK, SERIF)
	_line(right, "%d receipts, one from every household." % book.dishes.size(), 15, INK_SOFT, ITALIC)


## The reading panel's receipt page: whose and what to buy on the left, how
## to make it and what the compiler thought on the right.
func _dish_pages(id: String, left: Array[Dictionary], right: Array[Dictionary]) -> void:
	var dish: Dictionary = {}
	for candidate: Dictionary in larder.cookbook.dishes:
		if str(candidate.id) == id:
			dish = candidate
	if dish.is_empty():
		return
	_line(left, str(dish.name), 32, INK, _bold)
	_line(left, "From %s · %s" % [_flat(str(dish.resident)), dish.origin], 16, INK_SOFT, ITALIC)
	_line(left, "Serves %d · about %d minutes" % [int(dish.serves), int(dish.minutes)], 15, INK_SOFT, SERIF)
	_line(left, str(dish.twist), 17, INK, ITALIC)
	_line(left, "WHAT TO BUY", 15, INK, _bold)
	for row: Array in dish.ingredients:
		var item: Dictionary = larder.groceries.ingredients[str(row[0])]
		_line(left, "    %s, from %s" % [CookbookPanel._measure(float(row[1]), str(item.unit), str(item.name)),
				larder.groceries.shops[str(item.shop)].name], 16, INK, SERIF)
	_line(right, "METHOD", 15, INK, _bold)
	var n := 1
	for step: String in dish.method:
		_line(right, "%d.  %s" % [n, step], 17, INK, SERIF)
		n += 1
	if int(dish.washing_up) > 0:
		_line(right, "Leaves %d pieces to wash up." % int(dish.washing_up), 15, INK_SOFT, ITALIC)
	else:
		_line(right, "Leaves nothing to wash up. Nothing is ever unwrapped at the table.", 15, INK_SOFT, ITALIC)
	_line(right, str(dish.note), 17, INK_SOFT, ITALIC)
	if dish.get("red_pencil") != null:
		_line(right, str(dish.red_pencil), 19, RED, ITALIC, HORIZONTAL_ALIGNMENT_RIGHT)


## A kitchen card tucked in the back: the dish, then what it takes and where
## it is made. Nothing else is written on it.
func _card_pages(id: String, left: Array[Dictionary], right: Array[Dictionary]) -> void:
	var dish: Dictionary = larder.player_dish(id)
	if dish.is_empty():
		return
	_line(left, str(dish.name), 32, INK, _bold)
	for row: Array in dish.ingredients:
		var item: Dictionary = larder.groceries.ingredients[str(row[0])]
		_line(right, CookbookPanel._measure(float(row[1]), str(item.unit), str(item.name)), 17, INK, SERIF)
	_line(right, "On the stove." if str(dish.station) == "stove" else "At the table.", 15, INK_SOFT, ITALIC)


func _flat(resident: String) -> String:
	var unit := larder.unit_of(resident)
	var who := resident.capitalize()
	if resident == "transient_guests":
		who = "the guests"
	return "%s, %s" % [who, unit] if unit != "" else who


func _line(blocks: Array[Dictionary], text: String, size: int, colour: Color, font: Font,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	blocks.append({"text": text, "size": size, "colour": colour, "font": font, "align": align})


## Sets a page top down inside its margins, shrinking the type evenly when a
## long receipt would run off the foot.
func _lay(page: Node3D, blocks: Array[Dictionary]) -> void:
	if blocks.is_empty():
		return
	var measure := PAGE_W - MARGIN * 2.0
	var room := PAGE_D - MARGIN * 2.0
	var fit := 1.0
	for _attempt: int in 4:
		var total := 0.0
		for block: Dictionary in blocks:
			var em := float(block["size"]) * EM * fit
			total += _depth(block, em, measure) + em * GAP
		if total <= room:
			break
		fit *= room / total * 0.98
	var top := -PAGE_D * 0.5 + MARGIN
	for block: Dictionary in blocks:
		var em := float(block["size"]) * EM * fit
		var align: HorizontalAlignment = block.align
		var x := -measure * 0.5
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			x = 0.0
		elif align == HORIZONTAL_ALIGNMENT_RIGHT:
			x = measure * 0.5
		var colour: Color = block.colour
		_letter(page, str(block.text), Vector3(x, 0.0002, top), measure, em, block.font as Font, colour, align)
		top += _depth(block, em, measure) + em * GAP


func _depth(block: Dictionary, em: float, measure: float) -> float:
	var pixel := em / float(FONT_SIZE)
	var font := block.font as Font
	var align: HorizontalAlignment = block.align
	var size: Vector2 = font.get_multiline_string_size(str(block.text), align, measure / pixel, FONT_SIZE)
	return size.y * pixel


## Printed ink lying on the page, set as the library's readable books are.
func _letter(page: Node3D, text: String, at: Vector3, width: float, em: float, font: Font, colour: Color,
		align: HorizontalAlignment) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = FONT_SIZE
	label.pixel_size = em / float(FONT_SIZE)
	label.width = width / label.pixel_size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.outline_size = 0
	label.modulate = colour
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.shaded = true
	label.double_sided = false
	label.no_depth_test = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.alpha_scissor_threshold = 0.4
	label.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE_AND_TO_ONE
	label.alpha_antialiasing_edge = 0.15
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.visibility_range_end = 2.5
	label.rotation_degrees = Vector3(-90, 0, 0)
	label.position = at
	page.add_child(label)
	_matte_letter.call_deferred(label)
	return label


## Label3D's own glyph materials carry specular .5, which washes black ink out
## under a close lamp; keep the ink matte (v2_readable_book.gd).
func _matte_letter(label: Label3D) -> void:
	if not is_instance_valid(label):
		return
	var mesh_rid := label.get_base()
	for surface: int in RenderingServer.mesh_get_surface_count(mesh_rid):
		var glyph := RenderingServer.mesh_surface_get_material(mesh_rid, surface)
		RenderingServer.material_set_param(glyph, "specular", 0.0)
