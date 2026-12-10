extends Node3D
## WYRM-STACK: the board rules, then a game played through the action layer
## (real key events into Input) on the native companion's flip face, with a
## production PlayerController holding the panel lock.
const Board := preload("res://scripts/device/wyrm_stack_board.gd")
const Play := preload("res://scripts/device/wyrm_stack_play.gd")
const Mechanism := preload("res://scripts/device/companion_mechanism.gd")
const Offer := preload("res://scripts/device/wyrm_stack_offer.gd")

class FakeDirector extends Node:
	var state := {"phase": "first_contact"}

class FakeWorld extends Node:
	var prologue_director := FakeDirector.new()
	var unit := "4B"
	func unit_at_world(_point: Vector3) -> String: return unit

class FakeCarrier extends Node:
	var rig: Node
var checks: Array[Dictionary] = []
var failures: Array[String] = []
var _done := false
## A coroutine that dies on a script error returns early; the run only passes if every section reached its end.
var _reached: Array[String] = []

func check(ok: bool, label: String) -> void:
	checks.append({"name":label, "passed":ok})
	if not ok: failures.append(label); push_error(label)

func _ready() -> void:
	get_tree().create_timer(300.0).timeout.connect(func():
		if not _done: check(false, "wyrm-stack test deadline"); _finish())
	_run.call_deferred()

func _run() -> void:
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	_rules()
	await _played()
	check(_reached == ["offer", "played"], "every section ran to its end %s" % [_reached])
	_finish()

func _count(board: Board) -> int:
	var total := 0
	for value in board.stack: total += value
	return total

func _rules() -> void:
	var board := Board.new()
	board.reset(7)
	check(board.wyrm.size() == 3 and board.over.is_empty() and board.inside(board.pellet) and board.pellet.x > Board.WELL_LAST, "a game starts with a short wyrm and a pellet in the arena")
	board.steer(Vector2i.LEFT)
	board.step()
	check(board.heading == Vector2i.RIGHT, "the wyrm cannot fold back on itself")
	# Eating a pellet grows the wyrm and sends a piece drifting in from the right.
	board.pellet = board.wyrm[0] + Vector2i.RIGHT
	board.step()
	check(board.wyrm.size() == 4 and "eat" in board.events and board.piece.size() >= 3, "eating a pellet grows the wyrm and spawns a piece")
	var right := 0
	for cell in board.piece: right = maxi(right, cell.x)
	check(right >= Board.COLS - 2, "the piece arrives at the right edge")
	var before := board.piece.duplicate()
	board.drift()
	var moved := true
	for index in before.size(): moved = moved and board.piece[index] == before[index] + Vector2i.LEFT
	check(moved, "a drifting piece moves one column left")
	check(board.levels(false)[board.piece[0].y * Board.COLS + board.piece[0].x] == Board.DRIFT, "a drifting piece shows at its grey detent")
	check(board.levels(false)[board.wyrm[0].y * Board.COLS + board.wyrm[0].x] == Board.LIGHT, "the wyrm shows at full light")
	check(board.levels(true)[board.pellet.y * Board.COLS + board.pellet.x] != board.levels(false)[board.pellet.y * Board.COLS + board.pellet.x], "the pellet shimmers between two detents")
	# Carving: steering through a drifting piece eats that tile.
	board.events.clear()
	var piece_tiles := board.piece.size()
	board.piece.append(board.wyrm[0] + board.heading)
	var length := board.wyrm.size()
	board.step()
	check(board.piece.size() == piece_tiles and "carve" in board.events and board.wyrm.size() == length + 1, "the wyrm carves a drifting tile and grows")
	# Pulse: the piece turns, slams left and locks against the well's wall.
	board.events.clear()
	board.piece = [Vector2i(25, 2), Vector2i(25, 3), Vector2i(25, 4), Vector2i(26, 3)]
	check(board.pulse() and board.piece.is_empty() and _count(board) == 4 and "slam" in board.events and "lock" in board.events, "a pulse slams and locks the piece")
	var leftmost := Board.COLS
	for index in board.stack.size():
		if board.stack[index] != 0: leftmost = mini(leftmost, index % Board.COLS)
	check(leftmost == 0, "the slammed piece lands flush with the well's left wall")
	check(board.levels(false)[3 * Board.COLS] == Board.LIGHT or board.levels(false)[2 * Board.COLS] == Board.LIGHT, "locked blocks show at full light")
	# A full column clears, closes up and trims the wyrm's tail.
	board.reset(11)
	board.wyrm = [Vector2i(20, 8), Vector2i(19, 8), Vector2i(18, 8), Vector2i(17, 8), Vector2i(16, 8), Vector2i(15, 8)]
	for row in Board.ROWS:
		if row != 5: board.stack[row * Board.COLS] = 1
	board.stack[6 * Board.COLS + 1] = 1
	board.piece = [Vector2i(14, 5)]
	board.pulse()
	check(board.clears == 1 and "clear" in board.events, "filling a column clears it")
	check(board.stack[6 * Board.COLS] == 1 and board.stack[6 * Board.COLS + 1] == 0 and board.stack[0] == 0, "the blocks to its right close up one column")
	check(board.wyrm.size() == 4, "a clear trims two segments off the wyrm")
	# Crashing into the bezel ends the game.
	board.reset(3)
	board.wyrm = [Vector2i(16, 0), Vector2i(16, 1), Vector2i(16, 2)]
	board.heading = Vector2i.UP; board.steer(Vector2i.UP)
	check(not board.step() and board.over == "crash", "steering into the edge is a crash")
	board.reset(3)
	board.stack[6 * Board.COLS + 17] = 1
	check(not board.step() and board.over == "crash", "steering into a locked block is a crash")
	# Overflow: a block that locks beyond the well ends the game.
	board.reset(5)
	for column in Board.WELL_LAST + 1: board.stack[9 * Board.COLS + column] = 1
	board.piece = [Vector2i(24, 9)]
	board.pulse()
	check(board.over == "overflow", "a block locked past the well overflows")
	var again := Board.new(); again.reset(42)
	var other := Board.new(); other.reset(42)
	check(again.pellet == other.pellet and again.levels(false) == other.levels(false), "the same seed deals the same game")

func _key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event

func _tap(code: Key) -> void:
	Input.parse_input_event(_key(code, true))
	await get_tree().process_frame
	await get_tree().process_frame
	Input.parse_input_event(_key(code, false))
	await get_tree().process_frame

func _until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return condition.call()

## The board's cell lists are typed; a literal reached through an untyped node must be typed first.
func _cells(cells: Array) -> Array[Vector2i]:
	var typed: Array[Vector2i] = []
	typed.assign(cells)
	return typed

func _band_light(rig: Node) -> bool:
	for row in Board.ROWS:
		for column in Play.RIPPLE_COLUMNS:
			if rig.display.target[row * Board.COLS + column] != Board.LIGHT: return false
	return true

## Puts the wyrm back in open arena heading right, so a phase cannot crash by accident.
func _park(play: Node) -> void:
	play.board.wyrm = _cells([Vector2i(14, 6), Vector2i(13, 6), Vector2i(12, 6)])
	play.board.heading = Vector2i.RIGHT
	play.board.steer(Vector2i.RIGHT)
	play.board.grow = 0

func _played() -> void:
	var player := PlayerController.new()
	add_child(player)
	player.position = Vector3(0, 0, 2)
	player.camera.current = true
	player.set_beam_mask_enabled(false)
	player.set_lamp_enabled(false)
	GameBoot.input_context.bind_player(player)
	var rig: Node3D = Mechanism.new()
	add_child(rig)
	check(rig.build(), "the native companion binds")
	if not rig.device.radio_powered: rig.device.set_radio_powered(true)
	await get_tree().process_frame
	var play: Node = Play.new()
	add_child(play)
	check(play.open(rig, player), "a game opens on Vantry's face")
	check(player.call_locked and GameBoot.input_context.top() == InputContext.PANEL, "the toy holds the panel layer")
	check(not play.open(rig, player), "a second open is refused")
	await get_tree().process_frame
	# Steering through the action layer.
	await _tap(KEY_UP)
	check(await _until(func(): return play.board.heading == Vector2i.UP, 1.0), "ui_up steers the wyrm up")
	await _tap(KEY_RIGHT)
	check(await _until(func(): return play.board.heading == Vector2i.RIGHT, 1.0), "ui_right steers it right")
	# Walking does not act while the toy is open.
	var standing := player.global_position
	Input.parse_input_event(_key(KEY_W, true))
	for frame in 20: await get_tree().physics_frame
	Input.parse_input_event(_key(KEY_W, false))
	var walked := Vector2(player.global_position.x - standing.x, player.global_position.z - standing.z).length()
	check(walked < .001, "the player does not walk while the toy is open (%.4f m)" % walked)
	# Pellet: put it in the wyrm's path and let it be eaten.
	_park(play)
	play.board.pellet = play.board.wyrm[0] + play.board.heading * 2
	check(await _until(func(): return play.board.wyrm.size() >= 4, 2.0), "the wyrm eats a pellet in play")
	check(await _until(func(): return not play.board.piece.is_empty(), 1.0), "a piece drifts in after the pellet")
	# The face shows the board, the drifting piece at its grey detent.
	var shown := await _until(func():
		if play.board.piece.is_empty() or not rig.display.settled(): return false
		var cell: Vector2i = play.board.piece[0]
		return rig.display.target[cell.y * 32 + cell.x] == Board.DRIFT, 4.0)
	check(shown, "the drifting piece stands at its grey detent on the face")
	# Carve, then slam with the pulse key.
	_park(play)
	var tiles: int = play.board.piece.size()
	play.board.piece.append(play.board.wyrm[0] + play.board.heading)
	check(await _until(func(): return play.board.piece.size() <= tiles, 1.5), "the wyrm carves the piece in play")
	var locked := _count(play.board)
	await _tap(KEY_SPACE)
	check(await _until(func(): return _count(play.board) > locked or play.board.piece.is_empty(), 1.0) and play.board.piece.is_empty(), "the pulse key slams and locks the piece")
	# Clear a column in play.
	_park(play)
	for row in Board.ROWS:
		if play.board.stack[row * Board.COLS] == 0 and row != 2: play.board.stack[row * Board.COLS] = 1
	play.board.stack[2 * Board.COLS] = 0
	play.board.piece = _cells([Vector2i(20, 2)])
	await _tap(KEY_SPACE)
	check(await _until(func(): return play.board.clears >= 1, 1.0), "a full column clears in play")
	check(await _until(func(): return _band_light(rig) and rig.display.settled(), 1.0), "the clear ripples the well's band to full light")
	# Crash, dizzy face, reset.
	var games: int = play.games
	play.board.wyrm = _cells([Vector2i(31, 10), Vector2i(30, 10), Vector2i(29, 10)])
	play.board.heading = Vector2i.RIGHT; play.board.steer(Vector2i.RIGHT)
	check(await _until(func(): return play._dizzy > 0.0, 1.0), "running into the bezel shows the dizzy face")
	var dizzy_seen := await _until(func(): return rig.display.target == rig.reaction_player.clips.spiral_dizzy.frames[1].pixels or play.games > games, 2.0)
	check(dizzy_seen, "the dizzy spiral plays on the face")
	check(await _until(func(): return play.games == games + 1 and play.board.over.is_empty(), 4.0), "the board resets after the dizzy face")
	# Leave: one press.
	await _tap(KEY_ESCAPE)
	check(not play.is_open() and not player.call_locked and GameBoot.input_context.top() != InputContext.PANEL, "Escape leaves at once and returns the player")
	await _offer(rig, player)
	play.open(rig, player)
	await get_tree().process_frame
	await _tap(KEY_ESCAPE)
	check(not play.is_open() and not player.call_locked and GameBoot.input_context.top() != InputContext.PANEL, "Escape leaves a reopened game too")
	check(not play.is_processing(), "nothing runs once the toy is closed")
	await _until(func(): return rig.display.settled(), 4.0)
	await get_tree().process_frame
	check(not rig.display.illustration_active, "the face returns to Vantry's own expressions")
	for frame in 30: await get_tree().process_frame
	check(rig.display.target != play.board.levels(false) and rig.display.target != play.board.levels(true), "the face no longer shows the board once the toy is closed")
	_reached.append("played")

## The offer: off in shipped data, then in 4B only in its listed phases.
func _offer(rig: Node, player: Node) -> void:
	var world := FakeWorld.new(); add_child(world); world.add_child(world.prologue_director)
	var carrier := FakeCarrier.new(); carrier.rig = rig; add_child(carrier)
	var offer: Node = Offer.new(); add_child(offer)
	check(offer.bind(world, player, carrier), "the offer reads its data")
	check(offer.enabled and offer.lines.has("offer") and offer.lines.has("how_to") and offer.lines.size() == 2,
		"the shipped data carries the two approved slips and no reaction lines")
	offer.enabled = false
	check(not offer.on_offer() and not offer.accept(), "a switched-off offer cannot be taken")
	offer.enabled = true
	check(not offer.on_offer(), "the toy is not offered during the story beats")
	world.prologue_director.state.phase = "prologue_complete"
	world.unit = "4A"
	check(not offer.on_offer(), "the toy is not offered outside 4B")
	world.unit = "4B"
	check(offer.on_offer(), "the toy is offered in 4B after the prologue's story beats")
	RealityState.data.erase(Offer.OFFERED)
	var deadline := Time.get_ticks_msec() + 20000
	while rig.device.teletype.printing and Time.get_ticks_msec() < deadline: await get_tree().process_frame
	offer.reading_raised()
	check(rig.device.teletype.printing and RealityState.data.get(Offer.OFFERED) == true, "raising Vantry prints the offer once")
	while rig.device.teletype.printing and Time.get_ticks_msec() < deadline + 20000: await get_tree().process_frame
	offer.reading_raised()
	check(not rig.device.teletype.printing, "the offer never prints a second time")
	check(offer.accept() and offer.is_playing() and player.call_locked, "taking the offer opens a game")
	check(not offer.on_offer(), "it is not offered again while playing")
	await _tap(KEY_ESCAPE)
	await get_tree().process_frame
	check(not offer.is_playing() and not player.call_locked and not is_instance_valid(offer.play), "leaving frees the game")
	offer.queue_free(); carrier.queue_free(); world.queue_free()
	_reached.append("offer")

func _finish() -> void:
	if _done: return
	_done = true
	var out := OS.get_environment("SHOT_DIR")
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		FileAccess.open(out.path_join("wyrm_stack_test.json"), FileAccess.WRITE).store_string(JSON.stringify({"evidence_class":"INERT", "checks":checks, "failures":failures}, "\t"))
	print("WYRM STACK: ", checks.size(), " checks; ", failures.size(), " failures")
	for failure in failures: print("FAIL: ", failure)
	get_tree().quit(0 if failures.is_empty() else 1)
