class_name TextScale
extends RefCounted
## The one authority for 2D text size (design/ACCESSIBILITY_TEXT_SCALE_PLAN_2026-12-02.md,
## stage 2; Lily's rulings text_scale_small_labels_20261202 and
## text_scale_subtitle_size_20261202).
##
## Every 2D label is sized in logical pixels at the 1280x720 canvas; the
## canvas_items stretch (stage 1) carries that to the window. On top of it the
## player picks a TEXT SIZE (settings.text_scale, 1.0 to 2.0) for the interface
## and, separately, a SUBTITLE SIZE (settings.subtitle_scale) for dialogue, the
## call subtitle, sound captions, Vantry's lines and overheard talk. Nothing is
## drawn below FLOOR_PX, so the old 10-11 px menu sizes read at 13 px.
##
## `size(control, base)` sets a control's font size and remembers its base, so
## `refresh()` can re-apply every remembered control when the setting changes.
## World text (Label3D) is out of scope: it is read by bringing it close.

const TEXT := &"text"
const SUBTITLE := &"subtitle"
const MINIMUM := 1.0
const MAXIMUM := 2.0
const STEP := 0.1
## The smallest size any scaled 2D text is drawn at, in logical pixels.
const FLOOR_PX := 13
## The engine's size for a label that sets none.
const DEFAULT_PX := 16
const GROUP := &"text_scaled"
const BASE_META := &"text_scale_base"
const KIND_META := &"text_scale_kind"
const KEYS := {TEXT: "text_scale", SUBTITLE: "subtitle_scale"}


## The player's factor for `kind` (1.0 when no settings are loaded).
static func factor(kind: StringName = TEXT) -> float:
	var boot := _boot()
	var value := 1.0
	if boot != null:
		value = float((boot.get("settings") as Dictionary).get(KEYS.get(kind, "text_scale"), 1.0))
	return clampf(value, MINIMUM, MAXIMUM)


## `base` logical pixels at the player's size, never below FLOOR_PX.
static func px(base: int, kind: StringName = TEXT) -> int:
	return maxi(roundi(float(base) * factor(kind)), FLOOR_PX)


## Sizes `control` from `base` and remembers it for refresh(). Returns it.
static func size(control: Control, base: int, kind: StringName = TEXT) -> Control:
	if control == null:
		return control
	control.set_meta(BASE_META, base)
	control.set_meta(KIND_META, kind)
	if not control.is_in_group(GROUP):
		control.add_to_group(GROUP)
	_write(control, px(base, kind))
	return control


## Scales a control that draws at the default size (captions, overheard lines).
static func apply(control: Control, kind: StringName = TEXT) -> Control:
	return size(control, DEFAULT_PX, kind)


## Re-applies every remembered control in `tree`; returns how many changed.
static func refresh(tree: SceneTree = null) -> int:
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0
	apply_default(tree)
	var changed := 0
	for node: Node in tree.get_nodes_in_group(GROUP):
		var control := node as Control
		if control == null or not control.has_meta(BASE_META):
			continue
		var want := px(int(control.get_meta(BASE_META)), StringName(control.get_meta(KIND_META, TEXT)))
		if control.get_theme_font_size("font_size") != want:
			_write(control, want)
			changed += 1
	return changed


## Every control that sets no size draws at the default theme's size:
## buttons, checkboxes, list rows. A theme set on the root window would not
## reach most of them (a control under a CanvasLayer or a plain Node has no
## theme owner), so this sets the engine default theme's size and tells every
## control in the tree to drop its cached size.
static func apply_default(tree: SceneTree = null) -> void:
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var theme := ThemeDB.get_default_theme()
	var want := px(DEFAULT_PX)
	if theme == null or theme.default_font_size == want:
		return
	theme.default_font_size = want
	tree.root.propagate_notification(Control.NOTIFICATION_THEME_CHANGED)


static func _write(control: Control, pixels: int) -> void:
	control.add_theme_font_size_override("font_size", pixels)
	if control is RichTextLabel:
		for key in ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"]:
			control.add_theme_font_size_override(key, pixels)


static func _boot() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameBoot")
