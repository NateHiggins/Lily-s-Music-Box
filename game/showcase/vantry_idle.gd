extends RefCounted
## A little attract-mode game on the actual 32×12 mechanical tile face.
const WyrmBoard := preload("res://scripts/device/wyrm_stack_board.gd")
var rig: Node
var board := WyrmBoard.new()
var wait := 0.0
var beat := 0
var playing := false

func bind(mechanism: Node) -> void:
	rig = mechanism
	board.reset(1929)

func rest_face() -> void:
	wait = 0.0
	if playing and is_instance_valid(rig) and is_instance_valid(rig.display):
		playing = false
		rig.display.illustration_active = false
		rig.display.set_expression("content")

func tick(delta: float, idle: bool) -> void:
	if rig == null:
		return
	if rig.reaction_player and not rig.reaction_player.current.is_empty():
		# The reaction player already owns the tile targets for this pose.
		playing = false
		wait = 0.0
		return
	if not idle or not rig.device.radio_powered or rig.keyboard_requested:
		rest_face()
		return
	wait += delta
	if wait < (.28 if playing else 2.5):
		return
	wait = 0.0
	playing = true
	advance_board()
	rig.display.set_levels(board.levels(beat % 2 == 0))

# Cabinet and face each have a private board and clock.
func advance_board() -> void:
	beat += 1
	if not board.over.is_empty():
		board.reset(1929 + beat)
	if board.piece.is_empty():
		board.spawn_piece()
	var head: Vector2i = board.wyrm[0]
	var best := Vector2i.ZERO
	var distance := INF
	for direction: Vector2i in [board.heading, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var next := head + direction
		if direction == -board.heading or not board.inside(next) or board.solid(next) or next in board.wyrm:
			continue
		var score := next.distance_squared_to(board.pellet)
		if score < distance:
			distance = score
			best = direction
	board.steer(best)
	board.step()
	if beat % 11 == 0:
		board.pulse()
	elif beat % 2 == 0:
		board.drift()
	board.events.clear()
