extends "res://showcase/roof.gd"

const Street := preload("res://showcase/street.gd")
const Bar := preload("res://showcase/bar.gd")

var street_scene: Node
var bar_scene: Node

func _ready() -> void:
	GameBoot.settings.quality = 1
	get_viewport().msaa_3d = Viewport.MSAA_2X
	GameBoot.apply_render_profile()
	child_entered_tree.connect(_watch_showcase_world)
	drop_requested.connect(_start_street, CONNECT_ONE_SHOT)
	super()
	var plate := ColorRect.new()
	plate.color = Color("#0d0d19")
	loading.add_child(plate)
	loading.move_child(plate, 0)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caption := loading.get_child(1) as Label
	caption.add_theme_font_override("font", preload("res://assets/fonts/limelight/Limelight-Regular.ttf"))
	caption.add_theme_color_override("font_color", Color("#ffced2"))
	caption.add_theme_font_size_override("font_size", 28)
	caption.text = "Roof to Harukiya"
	var cue := Label.new()
	loading.add_child(cue)
	cue.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue.position.y += 36
	cue.text = "Loading the Orison and the Queens skyline"
	cue.add_theme_color_override("font_color", Color("#93dbd3"))
	var pulse := cue.create_tween().set_loops()
	pulse.tween_property(cue, "modulate:a", .5, 1.0)
	pulse.tween_property(cue, "modulate:a", 1.0, 1.0)

# The playable route stays within 38 m of StreetBoundaries. Change only the
# existing horizon collision owner's reach before it builds its native shapes.
func _watch_showcase_world(node: Node) -> void:
	if node != world:
		return
	child_entered_tree.disconnect(_watch_showcase_world)
	node.child_entered_tree.connect(_watch_city_shells)

func _watch_city_shells(node: Node) -> void:
	if node.name != &"CityShells":
		return
	world.child_entered_tree.disconnect(_watch_city_shells)
	node.child_entered_tree.connect(_limit_horizon_collision)

func _limit_horizon_collision(node: Node) -> void:
	if node.name != &"CityHorizon":
		return
	node.get_parent().child_entered_tree.disconnect(_limit_horizon_collision)
	node.set("reach_radius_m", 38.0)

func _start_street() -> void:
	street_scene = Street.new()
	add_child(street_scene)
	street_scene.bar_entered.connect(_start_bar, CONNECT_ONE_SHOT)
	street_scene.start(world, player)

func _start_bar() -> void:
	street_scene.queue_free()
	bar_scene = Bar.new()
	add_child(bar_scene)
	bar_scene.replay_requested.connect(_replay, CONNECT_ONE_SHOT)
	bar_scene.start(world, player)

func _replay() -> void:
	await retire_preview()
	get_tree().reload_current_scene()


