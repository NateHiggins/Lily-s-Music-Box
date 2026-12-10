class_name AudioCaptionLayer
extends CanvasLayer
## Accessibility parity for the bounded semantic cue catalog. Raw ambience,
## music and dialogue are not pretended to be captioned by this layer. Sung
## records with lyrics on record speak through it from SongCaptions, each line
## held for its own cue (access_song_captions_20261201).

const SETTING_KEY := "gameplay_sound_captions"
const HOLD_S := 2.6
const FADE_S := 0.45
const MAX_LINES := 3
## The nearest any subtitle comes to a screen edge, and the gap between stacked strips.
const EDGE := 8.0
const GAP := 8.0

var enabled := false
var _rows: VBoxContainer
var _margin: MarginContainer
var _style_stamp := ""
var _live: Array[Dictionary] = []


func _ready() -> void:
	layer = 59
	refresh_setting()
	var margin := MarginContainer.new()
	_margin = margin
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	_rows = VBoxContainer.new()
	# Empty caption rows still cover the bottom of the viewport.
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override("separation", 6)
	margin.add_child(_rows)
	_restyle()


## SUBTITLE POSITION and BACKGROUND (G8): the strip sits 54-190 px in from the
## bottom or the top edge and grows away from it (larger subtitle sizes never
## leave the screen); each row carries the background band.
func _restyle() -> void:
	_style_stamp = SubtitleStyle.stamp()
	_place()
	_rows.alignment = BoxContainer.ALIGNMENT_BEGIN if SubtitleStyle.at_top() else BoxContainer.ALIGNMENT_END
	for row in _live:
		SubtitleStyle.style_label(row.label)


## The strip's place, clear of an open call desk (Lily,
## g8_desk_room_200_20261205). The whole stack (these rows, Vantry's line and,
## at the top, the call line) keeps off the desk when it fits; when it does
## not, it may cover the desk's title bar and waveform but never its controls,
## and never leaves the screen: the oldest rows give way first.
func _place() -> void:
	SubtitleStyle.place_strip(_margin, 54.0, 190.0)
	_keep_to_lane()
	var limits := _obstacle_limits()
	if limits.y == INF:
		return
	var view := get_viewport().get_visible_rect().size.y
	var peers := _peer_height()
	var need := _rows_height() + peers
	if SubtitleStyle.at_top():
		var start := 54.0
		var floor_y := limits.x if start + need + GAP <= limits.x else limits.y
		if start + need + GAP > floor_y:
			start = EDGE
		SubtitleStyle.place_strip(_margin, start, start + 136.0)
		_fit_rows(floor_y - GAP - start - peers)
		return
	var line := limits.x if limits.x - need - GAP >= EDGE else limits.y
	if line < view - 54.0:
		_margin.offset_bottom = -(view - line + GAP)
		_margin.offset_top = _margin.offset_bottom - 136.0
	_fit_rows(line - GAP - EDGE - peers)


## A shown member of "caption_lanes" (the title, whose menu card stands beside
## its cover) gives the strip a column to keep to, caption_lane() ->
## Vector2(left, right) in viewport pixels; rows wider than the column wrap.
## With no lane the strip is full width and rows never wrap.
func _keep_to_lane() -> void:
	var lane := Vector2(-1.0, -1.0)
	for node: Node in get_tree().get_nodes_in_group("caption_lanes"):
		if node is CanvasItem and (node as CanvasItem).is_visible_in_tree() and node.has_method("caption_lane"):
			lane = node.call("caption_lane")
			break
	var width := get_viewport().get_visible_rect().size.x
	var wanted := lane.x >= 0.0 and lane.y - lane.x >= 160.0
	_margin.offset_left = lane.x if wanted else 0.0
	_margin.offset_right = lane.y - width if wanted else 0.0
	for row in _live:
		var label: Label = row.label
		if not is_instance_valid(label):
			continue
		var room := lane.y - lane.x
		var box := label.get_theme_stylebox("normal")
		var need := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				label.get_theme_font_size("font_size")).x + box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
		var wrap := wanted and need > room
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
		label.custom_minimum_size.x = room if wrap else 0.0


## The topmost open obstacle's (desk top, controls top), or INF for none.
func _obstacle_limits() -> Vector2:
	var limits := Vector2(INF, INF)
	for node: Node in get_tree().get_nodes_in_group("caption_obstacles"):
		if node.has_method("caption_limits"):
			var edge: Vector2 = node.call("caption_limits")
			limits = Vector2(minf(limits.x, edge.x), minf(limits.y, edge.y))
		elif node is Control and (node as Control).is_visible_in_tree():
			var top := (node as Control).get_global_rect().position.y
			limits = Vector2(minf(limits.x, top), minf(limits.y, top))
	return limits


## The room the other strips in the stack take, each with its gap.
func _peer_height() -> float:
	var total := 0.0
	for node: Node in get_tree().get_nodes_in_group("caption_stack_peers"):
		if node != self and node.has_method("stack_height"):
			var height := float(node.call("stack_height"))
			if height > 0.0:
				total += height + GAP
	return total


func _rows_height() -> float:
	var total := 0.0
	for row in _live:
		var label: Label = row.label
		if is_instance_valid(label) and label.visible:
			total += label.size.y + float(_rows.get_theme_constant("separation"))
	return total


## Retires the oldest rows until the rest fit in `room` pixels; the newest stays.
func _fit_rows(room: float) -> void:
	while _live.size() > 1 and _rows_height() > room:
		_retire(_live.pop_front().label)


## The bottom edge of the rows when they sit at the top: the lowest row still
## showing, or the strip's top edge when none is. Vantry's line sits below it.
func occupied_bottom() -> float:
	var bottom := -INF
	for row in _live:
		var label: Label = row.label
		if is_instance_valid(label) and label.visible and label.modulate.a > 0.01:
			bottom = maxf(bottom, label.get_global_rect().end.y)
	if bottom == -INF and _margin != null:
		bottom = _margin.get_global_rect().position.y
	return bottom


## The top edge, in viewport pixels, of the band the caption rows occupy: the
## topmost row still showing, or the stack's bottom edge when none is. Text that
## shares the bottom of the screen (Vantry's subtitle) sits above this.
func occupied_top() -> float:
	var top := INF
	for row in _live:
		var label: Label = row.label
		if is_instance_valid(label) and label.visible and label.modulate.a > 0.01:
			top = minf(top, label.get_global_rect().position.y)
	if top == INF and _margin != null:
		top = _margin.get_global_rect().end.y
	return top


## Takes every row down at once (the title, when a sheet opens over its record).
func clear() -> void:
	for row in _live:
		_retire(row.label)
	_live.clear()


func refresh_setting() -> void:
	enabled = bool(GameBoot.settings.get(SETTING_KEY, false))


func listen_to(policy: Node) -> void:
	if policy != null and not policy.cue_presented.is_connected(_on_cue):
		policy.cue_presented.connect(_on_cue)


func _on_cue(_cue_id: StringName, record: Dictionary) -> void:
	if not enabled:
		return
	var words := str(record.get("caption", "")).strip_edges()
	var sector := str(record.get("sector", "")).strip_edges()
	if words.is_empty():
		return
	speak("%s%s" % [words, " — " + sector if not sector.is_empty() else ""])


func speak(text: String, hold := HOLD_S) -> void:
	# A repeating physical source sustains one fact. Reset its hold instead of
	# printing the same clock beat or machinery state into every available row.
	for row in _live:
		var existing: Label = row.label
		if is_instance_valid(existing) and existing.text == text:
			row.age = 0.0
			row.hold = maxf(float(row.get("hold", HOLD_S)), hold)
			existing.modulate.a = 1.0
			return
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TextScale.apply(label, TextScale.SUBTITLE)
	label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.88))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The row is as wide as its words, so a background band hugs them.
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	SubtitleStyle.style_label(label)
	_rows.add_child(label)
	_live.append({"label":label, "age":0.0, "hold":hold})
	while _live.size() > MAX_LINES:
		_retire(_live.pop_front().label)


func _process(delta: float) -> void:
	if SubtitleStyle.stamp() != _style_stamp:
		_restyle()
	else:
		_place()
	var keep: Array[Dictionary] = []
	for row in _live:
		var label: Label = row.label
		if not is_instance_valid(label):
			continue
		row.age = float(row.age) + delta
		var hold := float(row.get("hold", HOLD_S))
		if float(row.age) >= hold + FADE_S:
			_retire(label)
			continue
		if float(row.age) > hold:
			label.modulate.a = 1.0 - (float(row.age) - hold) / FADE_S
		keep.append(row)
	_live = keep


func _retire(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()
