extends RefCounted
## WYRM-STACK rules on Vantry's 32 x 12 flip face (Lily's ruling
## vantry_wyrm_stack_20261204). Pure board state, seeded: no nodes, no clock,
## no input. Pieces drift right to left toward the well at columns 0-10.
## The wyrm can carve a drifting piece; a pulse turns it, slams it home and
## locks it. A full column clears, ripples the face and trims the wyrm's tail.
const COLS := 32
const ROWS := 12
const WELL_LAST := 10
## Face levels: drifting pieces hold a grey detent; solid things are full light.
const LIGHT := 4
const DRIFT := 2
const PELLET_DIM := 2
const SHAPES: Array = [
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, -1), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0)],
	[Vector2i(0, -1), Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)],
	[Vector2i(0, -1), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)],
]
var stack := PackedByteArray()
var wyrm: Array[Vector2i] = []
var heading := Vector2i.RIGHT
var _turn := Vector2i.RIGHT
var grow := 0
var pellet := Vector2i(-1, -1)
var piece: Array[Vector2i] = []
var clears := 0
var over := ""
var events: Array[String] = []
var _random := RandomNumberGenerator.new()

func reset(seed_value: int) -> void:
	_random.seed = seed_value
	stack.resize(COLS * ROWS)
	stack.fill(0)
	wyrm = [Vector2i(16, 6), Vector2i(15, 6), Vector2i(14, 6)]
	heading = Vector2i.RIGHT
	_turn = heading
	grow = 0
	piece.clear()
	clears = 0
	over = ""
	events.clear()
	place_pellet()

func solid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS and stack[cell.y * COLS + cell.x] != 0

func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS

## A new heading takes effect on the next step; the wyrm cannot fold back on itself.
func steer(direction: Vector2i) -> void:
	if direction != Vector2i.ZERO and direction != -heading: _turn = direction

func place_pellet() -> void:
	for attempt in 64:
		var cell := Vector2i(_random.randi_range(WELL_LAST + 2, COLS - 3), _random.randi_range(1, ROWS - 2))
		if not solid(cell) and cell not in wyrm and cell not in piece:
			pellet = cell
			return
	pellet = Vector2i(-1, -1)

func spawn_piece() -> void:
	var shape: Array = SHAPES[_random.randi() % SHAPES.size()]
	var pivot := Vector2i(COLS - 2, _random.randi_range(2, ROWS - 3))
	piece.clear()
	for offset: Vector2i in shape:
		var cell := pivot + offset
		if inside(cell) and cell not in wyrm: piece.append(cell)

## One wyrm step. Returns false once the game is over.
func step() -> bool:
	if not over.is_empty(): return false
	heading = _turn
	var head := wyrm[0] + heading
	var leaving := wyrm[wyrm.size() - 1] if grow == 0 else Vector2i(-1, -1)
	if not inside(head) or solid(head) or (head in wyrm and head != leaving):
		over = "crash"; events.append("crash")
		return false
	if head in piece:
		piece.erase(head); grow += 1; events.append("carve")
	if head == pellet:
		grow += 1; events.append("eat")
		if piece.is_empty(): spawn_piece()
		place_pellet()
	wyrm.push_front(head)
	if grow > 0: grow -= 1
	else: wyrm.pop_back()
	return true

## The drifting piece moves one column left, locking where it meets the well.
func drift() -> bool:
	if not over.is_empty() or piece.is_empty(): return over.is_empty()
	for cell in piece:
		var next := cell + Vector2i.LEFT
		if next.x < 0 or solid(next):
			_lock()
			return over.is_empty()
	var moved: Array[Vector2i] = []
	for cell in piece:
		var next := cell + Vector2i.LEFT
		if next in wyrm: grow += 1; events.append("carve")
		else: moved.append(next)
	piece = moved
	return true

## Pulse: the piece turns a quarter clockwise where it can, then slams left and locks.
func pulse() -> bool:
	if not over.is_empty() or piece.is_empty(): return false
	var pivot := piece[mini(1, piece.size() - 1)]
	var turned: Array[Vector2i] = []
	for cell in piece:
		var offset := cell - pivot
		turned.append(pivot + Vector2i(-offset.y, offset.x))
	var fits := true
	for cell in turned:
		if not inside(cell) or solid(cell) or cell in wyrm: fits = false
	if fits: piece = turned
	events.append("slam")
	while true:
		var blocked := false
		for cell in piece:
			var next := cell + Vector2i.LEFT
			if next.x < 0 or solid(next): blocked = true
		if blocked: break
		for index in piece.size(): piece[index] += Vector2i.LEFT
	_lock()
	return true

func _lock() -> void:
	for cell in piece: stack[cell.y * COLS + cell.x] = 1
	var overflow := false
	for cell in piece: overflow = overflow or cell.x > WELL_LAST
	piece.clear()
	events.append("lock")
	var column := 0
	while column < COLS:
		var full := true
		for row in ROWS: full = full and stack[row * COLS + column] != 0
		if not full: column += 1; continue
		# The column clears and everything to its right closes up one place.
		for x in range(column, COLS):
			for row in ROWS: stack[row * COLS + x] = stack[row * COLS + x + 1] if x + 1 < COLS else 0
		clears += 1
		events.append("clear")
		for trim in 2:
			if wyrm.size() > 2: wyrm.pop_back()
	if overflow:
		over = "overflow"; events.append("overflow")

## The face image for this board. `shimmer` flips the pellet between two detents.
func levels(shimmer: bool) -> PackedByteArray:
	var image := PackedByteArray()
	image.resize(COLS * ROWS)
	for index in stack.size(): image[index] = LIGHT if stack[index] != 0 else 0
	for cell in piece: image[cell.y * COLS + cell.x] = DRIFT
	for cell in wyrm: image[cell.y * COLS + cell.x] = LIGHT
	if inside(pellet): image[pellet.y * COLS + pellet.x] = PELLET_DIM if shimmer else LIGHT
	return image
