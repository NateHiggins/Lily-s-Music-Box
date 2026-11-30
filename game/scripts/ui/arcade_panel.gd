class_name ArcadePanel
extends CanvasLayer
## Standing at the cabinet.
##
## The picture is the same SubViewport the screen in the world is showing - one
## board, two displays - blown up to something you can actually play on and left
## deliberately chunky. A 480x360 image scaled to a modern screen is what an
## arcade cabinet looks like from two feet away, and softening it would be
## flattering a machine this whole row exists to be rude about.
##
## Input goes to the cabinet and nowhere else: the outer player is locked while
## the panel is up, and the machine's own player reads a control struct this file
## writes rather than the global Input singleton. Walking past a cabinet has
## never moved anything inside one.

const _LOOK_SENSITIVITY := 1.0
## Right-stick look at full tilt, in mouse pixels per second (step M4).
const _STICK_LOOK_PIXELS := 900.0

var _player: Node
var _prop: Node
var _machine: ArcadeMachine
var _picture: TextureRect
var _hint: Label
var _look := Vector2.ZERO
var _was_captured := false


func open(player: Node, prop: Node) -> void:
	_player = player
	_prop = prop
	_machine = prop.machine
	layer = 12
	if _player and "call_locked" in _player:
		_player.call_locked = true

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.02, 0.03, 0.94)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var frame := MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		frame.add_theme_constant_override("margin_" + edge, 24)
	add_child(frame)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	frame.add_child(column)

	var marquee := Label.new()
	marquee.text = String(_prop.cabinet.get("title", ""))
	marquee.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marquee.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	marquee.add_theme_font_size_override("font_size", 26)
	marquee.add_theme_color_override("font_color", _accent())
	column.add_child(marquee)

	_picture = TextureRect.new()
	_picture.texture = _machine.get_texture()
	# Keep the board's coarse pixels and aspect ratio. The title and controls
	# reserve their height first; the live picture fills the space between them.
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(_picture)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(0.62, 0.64, 0.68))
	_hint.text = arcade_hint(GameBoot.input_context.family if is_instance_valid(GameBoot.input_context) else "kbm")
	column.add_child(_hint)

	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_machine.set_live(true)
	_machine.begin_play()
	set_process(true)
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		# Accumulated rather than applied: the machine runs on its own physics
		# tick and should see one look delta per frame, not one per event.
		_look += (event as InputEventMouseMotion).relative
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"arcade_use"):
		_machine.try_interact()
		get_viewport().set_input_as_handled()
		return


func _process(_delta: float) -> void:
	if _machine == null:
		return
	# The cabinet's own actions (step M4): Orison's walking bindings belong to
	# the player standing in the arcade, and a cabinet does not inherit them.
	var move := Input.get_vector(&"arcade_left", &"arcade_right", &"arcade_forward", &"arcade_back")
	# The right stick looks as the mouse does, at a mouse-like pixel rate.
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.18)
	_machine.drive(
		move,
		(_look + stick * _STICK_LOOK_PIXELS * _delta) * _LOOK_SENSITIVITY,
		Input.is_action_pressed(&"arcade_fire"),
		Input.is_action_pressed(&"arcade_jump"),
		Input.is_action_pressed(&"arcade_run")
	)
	_look = Vector2.ZERO


func close() -> void:
	if _machine != null:
		_machine.end_play()
	if _player and "call_locked" in _player:
		_player.call_locked = false
	Input.mouse_mode = (
		Input.MOUSE_MODE_CAPTURED if _was_captured else Input.MOUSE_MODE_VISIBLE
	)
	if _prop and _prop.has_method("panel_closed"):
		_prop.panel_closed()
	queue_free()


func _accent() -> Color:
	var text := String(_prop.cabinet.get("marquee_color", ""))
	return Color(text) if text.begins_with("#") else Color(0.91, 0.78, 0.29)


## The cabinet's controls in the family the player is using (step M6).
static func arcade_hint(family: String) -> String:
	if family == "pad":
		return "left stick move · right stick look · %s fire · %s jump · %s interact · %s step away" % [
			InputContext.words(&"arcade_fire", "pad"), InputContext.words(&"arcade_jump", "pad"),
			InputContext.words(&"arcade_use", "pad"), InputContext.words(&"ui_cancel", "pad")]
	var walk := "".join(PackedStringArray([InputContext.words(&"arcade_forward", "kbm"),
			InputContext.words(&"arcade_left", "kbm"), InputContext.words(&"arcade_back", "kbm"),
			InputContext.words(&"arcade_right", "kbm")]))
	var fire := InputContext.words(&"arcade_fire", "kbm")
	return "%s move · mouse look · %s fire · %s interact · %s step away" % [
		walk if walk.length() == 4 else "/".join(PackedStringArray([InputContext.words(&"arcade_forward", "kbm"),
			InputContext.words(&"arcade_left", "kbm"), InputContext.words(&"arcade_back", "kbm"),
			InputContext.words(&"arcade_right", "kbm")])),
		"click" if fire == "LEFT CLICK" else fire, InputContext.words(&"arcade_use", "kbm"),
		InputContext.words(&"ui_cancel", "kbm")]
