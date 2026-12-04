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
	# The canvas-to-window transform: the stretch's own scale (1.0 for a
	# SubViewport or with no stretch).
	return maxf(0.01, absf(viewport.get_final_transform().get_scale().y))


## `size` in logical pixels, as whole rendered pixels (never below 2x2).
static func pixels(viewport: Viewport, size: Vector2) -> Vector2i:
	return Vector2i((size * of(viewport)).round()).max(Vector2i(2, 2))


## The viewport's real render size in pixels: the window size under the
## canvas_items stretch, the visible size for a SubViewport. Native-resolution
## captures and their records use this, never the logical canvas size.
static func render_size(viewport: Viewport) -> Vector2i:
	return pixels(viewport, viewport.get_visible_rect().size) if viewport != null else Vector2i.ZERO
