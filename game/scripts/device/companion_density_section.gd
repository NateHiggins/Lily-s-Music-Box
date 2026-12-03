extends RefCounted
## Two measured echoes per direction. Scrubbing the section reuses the sweep.
const GRID := Vector2i(40, 24)
const HALF_WIDTH_M := 0.38
var depth_m := 2.5
var image := Image.create(44, 28, false, Image.FORMAT_RGB8)
var texture: ImageTexture
var _ranges := PackedFloat32Array()
var _strengths := PackedFloat32Array()
var _dirty := true

func _init() -> void:
	_ranges.resize(2 * GRID.x * GRID.y)
	_strengths.resize(_ranges.size())
	clear()
	publish()

func clear() -> void:
	_strengths.fill(0.0)
	image.fill(Color("242522"))
	_dirty = true

func set_depth(metres: float) -> void:
	if not is_finite(metres):
		return
	var selected := clampf(metres, 0.5, 5.0)
	if is_equal_approx(selected, depth_m):
		return
	depth_m = selected
	for y in GRID.y:
		for x in GRID.x:
			_develop(x, y)

func set_sample(x: int, y: int, returns: Array[Dictionary]) -> void:
	if x < 0 or x >= GRID.x or y < 0 or y >= GRID.y:
		return
	var index := 2 * (y * GRID.x + x)
	for channel in 2:
		_strengths[index + channel] = 0.0
		if channel >= returns.size():
			continue
		var hit := returns[channel]
		var depth := float(hit.get("depth", -1.0))
		var strength := float(hit.get("strength", 0.0))
		if is_finite(depth) and is_finite(strength) and depth >= 0.0 and depth <= 5.0:
			_ranges[index + channel] = depth
			_strengths[index + channel] = clampf(strength, 0.0, 1.0)
	_develop(x, y)

func _develop(x: int, y: int) -> void:
	var index := 2 * (y * GRID.x + x)
	var response := 0.0
	for channel in 2:
		var delta := absf(_ranges[index + channel] - depth_m)
		response += _strengths[index + channel] * (1.0 - smoothstep(0.0, HALF_WIDTH_M, delta))
	var value := sqrt(clampf(response, 0.0, 1.0))
	image.set_pixel(x + 2, y + 2, Color("101312").lerp(Color("ecebdb"), value))
	_dirty = true

func publish() -> void:
	if not _dirty:
		return
	if texture == null:
		texture = ImageTexture.create_from_image(image)
	else:
		texture.update(image)
	_dirty = false
