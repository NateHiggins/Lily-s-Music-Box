extends RefCounted
## Presentation-only pulse/echo rangegram for Vantry's existing32x12 flip tiles.
## No raycasts, material guesses, viewport, clock, input, face or date ownership.
## One column is a beam, increasing depth runs downward; returns stay within5m.
const WIDTH := 32
const HEIGHT := 12
const COLUMN_COUNT := 15
const MAX_DEPTH := 5.0
const FIRST_DEPTH_ROW := 1
const DEPTH_ROWS := 10
const LAST_DEPTH_ROW := FIRST_DEPTH_ROW+DEPTH_ROWS-1
const STRONG_RETURN := .65

var _columns: Array[Dictionary] = []
var _pixels := PackedByteArray()
var _last_column := -1

func _init() -> void:
	clear_sweep()

## Caller supplies normalized echo energy, not a material/density verdict.
## Invalid data clears ONLY that column, including its received-sample marker.
## An empty valid array means sampled/no reported echo; it differs from unscanned.
func set_column(column: int, returns: Array[Dictionary]) -> bool:
	if column < 0 or column >= COLUMN_COUNT: return false
	var admitted: Array[Dictionary] = []
	for echo: Dictionary in returns:
		if not _valid_echo(echo):
			_columns[column] = {"sampled": false, "returns": []}
			if _last_column == column: _last_column = -1
			_rasterize()
			return false
		admitted.append({"depth": float(echo.depth), "strength": float(echo.strength), "kind": str(echo.kind)})
	_columns[column] = {"sampled": true, "returns": admitted}
	_last_column = column
	_rasterize()
	return true

## Wipe before changing target/origin/orientation: no returns survive retarget.
func clear_sweep() -> void:
	_columns.clear()
	for _column in COLUMN_COUNT:
		_columns.append({"sampled": false, "returns": []})
	_last_column = -1
	_pixels.resize(WIDTH*HEIGHT)
	_pixels.fill(0)

## Copy, never a writable alias to live presentation state.
func get_pixels() -> PackedByteArray:
	return _pixels.duplicate()

func column_state(column: int) -> Dictionary:
	if column < 0 or column >= COLUMN_COUNT: return {}
	return _columns[column].duplicate(true)

func last_column() -> int:
	return _last_column

func _valid_echo(echo: Dictionary) -> bool:
	if not echo.has_all(["depth", "strength", "kind"]): return false
	if typeof(echo.depth) not in [TYPE_INT, TYPE_FLOAT] or typeof(echo.strength) not in [TYPE_INT, TYPE_FLOAT]: return false
	if typeof(echo.kind) not in [TYPE_STRING, TYPE_STRING_NAME]: return false
	var depth := float(echo.depth)
	var strength := float(echo.strength)
	return is_finite(depth) and is_finite(strength) and depth >= 0.0 and depth <= MAX_DEPTH and strength >= 0.0 and strength <= 1.0

func _rasterize() -> void:
	_pixels.fill(0)
	if _last_column >= 0:
		# Top marker: the beam whose latest packet was accepted. No timer/blink.
		_pixel(1+2*_last_column, 0)
		_pixel(2+2*_last_column, 0)
	var any_sample := false
	for column in COLUMN_COUNT:
		var state: Dictionary = _columns[column]
		if not state.sampled: continue
		any_sample = true
		var x := 1+2*column
		# Bottom witness tick marks a received sample, even when no echo returned.
		_pixel(x, HEIGHT-1)
		var energy := PackedFloat32Array()
		energy.resize(DEPTH_ROWS)
		energy.fill(0.0)
		for echo: Dictionary in state.returns:
			var bin := clampi(roundi(float(echo.depth)/MAX_DEPTH*float(DEPTH_ROWS-1)), 0, DEPTH_ROWS-1)
			energy[bin] = maxf(energy[bin], float(echo.strength))
		for bin in DEPTH_ROWS:
			if energy[bin] <= 0.0: continue
			var y := FIRST_DEPTH_ROW+bin
			if energy[bin] >= STRONG_RETURN:
				_pixel(x, y); _pixel(x+1, y)
			else:
				# Fixed spatial half-cell, not temporal dithering of mechanical tiles.
				_pixel(x+((column+bin)%2), y)
	if any_sample:
		# Edge ticks are near/mid/far, not letters or a fictitious material legend.
		for y: int in [FIRST_DEPTH_ROW, FIRST_DEPTH_ROW+roundi(float(DEPTH_ROWS-1)*.5), LAST_DEPTH_ROW]:
			_pixel(0, y); _pixel(WIDTH-1, y)

func _pixel(x: int, y: int) -> void:
	_pixels[y*WIDTH+x] = 1
