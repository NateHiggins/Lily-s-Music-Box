class_name SubtitleStyle
extends RefCounted
## Subtitle Options (Lily, access_subtitle_options_20261205; audit gap G8):
## SUBTITLE BACKGROUND, a 0-100% dark band behind dialogue, call lines,
## Vantry's line and captions (default 0%, today's look); and SUBTITLE
## POSITION, bottom or top, for captions, call lines and Vantry (the dialogue
## panel stays put). This is the one reader of both settings. Each surface
## compares stamp() each frame and restyles itself when it changes.

const BACKGROUND_KEY := "subtitle_background"
const POSITION_KEY := "subtitle_position"
const BOTTOM := "bottom"
const TOP := "top"
const POSITIONS := [BOTTOM, TOP]
## The band's ink: the same near-black as the dialogue scrim.
const INK := Color(0.02, 0.02, 0.025)


static func background() -> float:
	return clampf(float(GameBoot.settings.get(BACKGROUND_KEY, 0.0)), 0.0, 1.0)


static func at_top() -> bool:
	return str(GameBoot.settings.get(POSITION_KEY, BOTTOM)) == TOP


## Changes whenever either setting does.
static func stamp() -> String:
	return "%.3f|%s" % [background(), TOP if at_top() else BOTTOM]


## The band at the current strength, padded by `pad` pixels at the sides, or
## null at 0%.
static func band(pad := 10.0) -> StyleBoxFlat:
	var alpha := background()
	if alpha <= 0.001:
		return null
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, alpha)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = 2.0 if pad > 0.0 else 0.0
	box.content_margin_bottom = 2.0 if pad > 0.0 else 0.0
	box.corner_radius_top_left = 3
	box.corner_radius_top_right = 3
	box.corner_radius_bottom_left = 3
	box.corner_radius_bottom_right = 3
	return box


## Puts the band behind a label, or takes it away at 0%.
static func style_label(label: Label, pad := 10.0) -> void:
	if label == null or not is_instance_valid(label):
		return
	var box := band(pad)
	if box == null:
		label.remove_theme_stylebox_override("normal")
	else:
		label.add_theme_stylebox_override("normal", box)


## Places a full-width strip `near` to `far` pixels in from the bottom edge,
## or the same distances in from the top edge, growing away from that edge.
static func place_strip(control: Control, near: float, far: float) -> void:
	var left := control.offset_left
	var right := control.offset_right
	if at_top():
		control.set_anchors_preset(Control.PRESET_TOP_WIDE)
		control.offset_top = near
		control.offset_bottom = far
		control.grow_vertical = Control.GROW_DIRECTION_END
	else:
		control.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		control.offset_top = -far
		control.offset_bottom = -near
		control.grow_vertical = Control.GROW_DIRECTION_BEGIN
	control.offset_left = left
	control.offset_right = right
