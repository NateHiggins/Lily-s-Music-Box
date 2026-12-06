extends Node
## The loading veil's field slip (Lily, demo_loading_state_20261201): while the
## world is built, the field-slip printer types one short line per stage, the
## earlier lines feeding up above the new one. 2D only: it draws on the veil's
## own canvas, never through a world view.
##
## The world is built inside one engine frame, before any deferred 2D redraw can
## run, so the slip draws its canvas item directly through the RenderingServer:
## the veil's black, the paper and the lines are there the moment the build asks
## for a draw. In ordinary frames it looks the same.
##
## The words are hers (loading_slip_lines_20261201) and live in
## res://data/loading_slip_lines.json, keyed by the startup milestone after
## which each line prints ("start" prints as composition begins). A stage with
## no line, or an absent or malformed file, prints nothing.

const LINES_PATH := "res://data/loading_slip_lines.json"
const SCHEMA := "orison.loading-slip.v1"
const SHOWN := 4
const FONT_SIZE := 20
const PAPER_WIDTH := 420.0
const PADDING := Vector2(26, 18)
const LINE_GAP := 6.0

var printed: Array[String] = []
var _lines_by_stage := {}
var _item := RID()
var _paper: StyleBox


func _ready() -> void:
	name = "LoadingSlip"
	_lines_by_stage = load_lines()
	_paper = TelegramStyle.paper_panel()
	var layer := get_parent() as CanvasLayer
	if layer == null:
		return
	_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_item, layer.get_canvas())
	get_viewport().size_changed.connect(_redraw)
	_redraw()


func _exit_tree() -> void:
	if _item.is_valid():
		RenderingServer.free_rid(_item)
		_item = RID()


## Her accepted lines, by milestone. An absent, malformed or empty file prints nothing.
static func load_lines() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	if parsed is not Dictionary or parsed.get("schema") != SCHEMA or parsed.get("lines") is not Array:
		return {}
	var out := {}
	for row: Variant in parsed.lines:
		if row is Dictionary and row.get("after") is String and row.get("text") is String \
				and not str(row.text).strip_edges().is_empty():
			out[str(row.after)] = str(row.text).strip_edges()
	return out


## Called by the world as each startup milestone is recorded.
func reached(stage: String) -> bool:
	var text: String = _lines_by_stage.get(stage, "")
	if text.is_empty():
		return false
	printed.append(text)
	_redraw()
	return true


## The lines on the paper now, oldest first.
func shown_lines() -> Array[String]:
	return printed.slice(maxi(0, printed.size() - SHOWN))


func _redraw() -> void:
	if not _item.is_valid() or not is_inside_tree():
		return
	var area := get_viewport().get_visible_rect().size
	RenderingServer.canvas_item_clear(_item)
	RenderingServer.canvas_item_add_rect(_item, Rect2(Vector2.ZERO, area), Color.BLACK)
	var lines := shown_lines()
	if lines.is_empty():
		return
	# The slip follows TEXT SIZE: the type, and the paper around it.
	var font_size := TextScale.px(FONT_SIZE)
	var grow := float(font_size) / float(FONT_SIZE)
	var padding := PADDING * grow
	var gap := LINE_GAP * grow
	var font: Font = TelegramStyle.BODY_FONT
	var height := font.get_height(font_size)
	var widest := PAPER_WIDTH * grow - padding.x * 2.0
	for line: String in lines:
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var paper_size := Vector2(widest + padding.x * 2.0, padding.y * 2.0 + lines.size() * height + (lines.size() - 1) * gap)
	var paper := Rect2(Vector2((area.x - paper_size.x) * 0.5, area.y * 0.72 - paper_size.y), paper_size)
	_paper.draw(_item, paper)
	for index in lines.size():
		# Older lines have fed up the slip and fade with the paper.
		var age := lines.size() - 1 - index
		var ink := TelegramStyle.CARBON
		ink.a = 1.0 - 0.2 * age
		var baseline := paper.position + Vector2(padding.x, padding.y + index * (height + gap) + font.get_ascent(font_size))
		font.draw_string(_item, baseline, lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
