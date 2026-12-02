class_name RenderScale
extends RefCounted
## Logical canvas pixels to rendered pixels. Under the project's canvas_items
## stretch the 2D layout works in logical units (a 1280x720-high canvas), but
## the window renders at its own resolution. An off-screen pass that is shown
## full size (a SubViewport behind a TextureRect, a depth mask) must be sized in
## rendered pixels, or it renders at the logical size and is drawn soft.


## Rendered pixels per logical pixel for `viewport` (1.0 at a 720p window).
static func of(viewport: Viewport) -> float:
	if viewport == null:
		return 1.0
	var logical := viewport.get_visible_rect().size
	var texture := viewport.get_texture()
	if texture == null or logical.y <= 0.0:
		return 1.0
	return maxf(0.01, float(texture.get_height()) / logical.y)


## `size` in logical pixels, as whole rendered pixels (never below 2x2).
static func pixels(viewport: Viewport, size: Vector2) -> Vector2i:
	return Vector2i((size * of(viewport)).round()).max(Vector2i(2, 2))
