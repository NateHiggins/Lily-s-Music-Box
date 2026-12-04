extends Node
## A game of WYRM-STACK on Vantry's flip face. The toy holds the player's
## protected lock (the panel layer) while it runs, so walking, looking and
## world actions stop. Steering is ui_up/down/left/right, Pulse is wyrm_pulse,
## and ui_cancel leaves at once. It owns no draw calls and keeps no save: the
## face's own tiles are the whole picture, and freeing this node ends the game.
const Board := preload("res://scripts/device/wyrm_stack_board.gd")
## Seconds per wyrm step, per piece drift, per pellet shimmer, for the dizzy
## face after a crash, and for the clear ripple. The ripple lights the well's
## first RIPPLE_COLUMNS columns, where clears happen. The face moves at most 32
## tiles at once and each settles in about 0.21 s, so the band's 48 tiles are
## all light by about 0.53 s and hold a moment before the board returns. A
## whole-face flash would take well over a second at that budget.
const STEP := .24
const DRIFT := .65
const SHIMMER := .25
const DIZZY := 1.2
const RIPPLE := .8
const RIPPLE_COLUMNS := 4
const STEERING := {&"ui_up": Vector2i.UP, &"ui_down": Vector2i.DOWN, &"ui_left": Vector2i.LEFT, &"ui_right": Vector2i.RIGHT}
signal closed
var board := Board.new()
var games := 0
var _rig: Node
var _player: Node
var _seed := 0
var _step := 0.0
var _drift := 0.0
var _shimmer := 0.0
var _dizzy := 0.0
var _dizzy_frame := 0
var _ripple := 0.0
var _lit := false

## Starts a game on the rig's face. Refuses when the face or the player is busy.
func open(rig: Node, player: Node, seed_value := 1929) -> bool:
	if _rig != null or rig == null or rig.display == null or player == null: return false
	if not ("call_locked" in player) or player.call_locked: return false
	_rig = rig
	_player = player
	_seed = seed_value
	_player.call_locked = true
	if rig.reaction_player != null: rig.reaction_player.cancel(false)
	_new_game()
	set_process(true)
	return true

func is_open() -> bool:
	return _rig != null

func close() -> void:
	if _rig == null: return
	if is_instance_valid(_player): _player.call_locked = false
	if is_instance_valid(_rig) and _rig.display != null:
		# The face returns to the companion's own expressions on its next tick.
		_rig.display.illustration_active = false
		_rig.display.set_expression("content")
	_rig = null
	_player = null
	set_process(false)
	closed.emit()

func _new_game() -> void:
	board.reset(_seed + games)
	games += 1
	_step = 0.0; _drift = 0.0; _dizzy = 0.0; _ripple = 0.0
	_show()

func _pressed(action: StringName) -> bool:
	var context: Variant = GameBoot.input_context if GameBoot != null else null
	return context.fresh(action) if context != null else Input.is_action_just_pressed(action)

func _process(delta: float) -> void:
	if _rig == null: set_process(false); return
	if not is_instance_valid(_rig) or not is_instance_valid(_player) or not _rig.device.radio_powered:
		close(); return
	if _pressed(&"ui_cancel"):
		close(); return
	delta = maxf(0.0, delta)
	if _rig.reaction_player != null and not _rig.reaction_player.current.is_empty():
		_rig.reaction_player.cancel(false)
	if _dizzy > 0.0:
		_dizzy -= delta
		var frames: Array = _rig.reaction_player.clips.get("spiral_dizzy", {"frames": []}).frames
		if frames.size() > 2 and _rig.display.settled():
			_dizzy_frame = 1 + (_dizzy_frame % (frames.size() - 2))
			_rig.display.set_levels(frames[_dizzy_frame].pixels)
		if _dizzy <= 0.0: _new_game()
		return
	for action: StringName in STEERING:
		if _pressed(action): board.steer(STEERING[action])
	var changed := false
	if _pressed(&"wyrm_pulse"): changed = board.pulse() or changed
	_step += delta
	_drift += delta
	_shimmer += delta
	if _step >= STEP:
		_step = fmod(_step, STEP); board.step(); changed = true
	if _drift >= DRIFT:
		_drift = fmod(_drift, DRIFT); board.drift(); changed = true
	if _shimmer >= SHIMMER:
		_shimmer = fmod(_shimmer, SHIMMER); _lit = not _lit; changed = true
	if "clear" in board.events:
		# The clear sweeps the well's band light from the left, then the board returns.
		_ripple = RIPPLE
		var flash := board.levels(_lit)
		for row in Board.ROWS:
			for column in RIPPLE_COLUMNS: flash[row * Board.COLS + column] = Board.LIGHT
		_rig.display.set_levels(flash)
	board.events.clear()
	if not board.over.is_empty():
		_dizzy = DIZZY; _dizzy_frame = 0
		return
	if _ripple > 0.0:
		_ripple -= delta
		if _ripple > 0.0: return
		changed = true
	if changed: _show()

func _show() -> void:
	_rig.display.set_levels(board.levels(_lit))
