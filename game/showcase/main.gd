extends "res://showcase/roof.gd"

const Frontage := preload("res://showcase/frontage.gd")
const Street := preload("res://showcase/street.gd")
const Bar := preload("res://showcase/bar.gd")

var street_scene: Node
var bar_scene: Node
var loading_caption: Label
var loading_started := 0
var next_present := 0


func _ready() -> void:
	GameBoot.settings.quality = 1
	get_viewport().msaa_3d = Viewport.MSAA_2X
	GameBoot.apply_render_profile()
	child_entered_tree.connect(_watch_showcase_world)
	drop_requested.connect(_start_street, CONNECT_ONE_SHOT)
	super()
	loading_started = Time.get_ticks_msec()
	# Rebuild the preview's temporary full-screen message as the marquee's own
	# two-line title block. Both labels share the dark backing's local origin.
	loading.get_child(0).free()
	var still := TextureRect.new()
	var picture := Image.new()
	if picture.load_jpg_from_buffer(FileAccess.get_file_as_bytes("res://showcase/exhibits/presentation/curtain.jpg")) == OK:
		still.texture = ImageTexture.create_from_image(picture)
	still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	loading.add_child(still)
	still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lower := ColorRect.new()
	lower.color = Color("#100c18e8")
	loading.add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.offset_top = -159
	var caption := Label.new()
	caption.name = "MarqueeTitle"
	caption.text = "Please Stay on the Line"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", preload("res://assets/fonts/limelight/Limelight-Regular.ttf"))
	caption.add_theme_font_size_override("font_size", 44)
	caption.add_theme_color_override("font_color", Color("#ffced2"))
	# Explicit rectangles keep the very first presented frame independent of
	# the inherited preview message's previous text and deferred layout.
	lower.add_child(caption)
	caption.position = Vector2(42, 13)
	caption.size = Vector2(1170, 86)
	loading_caption = Label.new()
	loading_caption.name = "MarqueeStatus"
	loading_caption.add_theme_color_override("font_color", Color("#a5e0d6"))
	loading_caption.add_theme_font_size_override("font_size", 20)
	loading_caption.text = "Roof to Harukiya    /    Loading the city"
	lower.add_child(loading_caption)
	loading_caption.position = Vector2(44, 96)
	loading_caption.size = Vector2(1166, 38)

func _build() -> void:
	# Present the marquee before composition starts doing synchronous engine work.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if _closing:
			return
	await super()

func _refresh_loading(_node: Node) -> void:
	var now := Time.get_ticks_msec()
	if now < next_present or not is_instance_valid(loading_caption):
		return
	next_present = now + 2200
	if not world._loading_3d_held or not world._loading_draws:
		return
	var milestones := world.startup_milestones.size()
	var subject := "Loading the city"
	if milestones >= 3:
		subject = "Lighting the street"
	if milestones >= 6:
		subject = "Opening Harukiya"
	var seconds := int((now - loading_started) / 1000)
	loading_caption.text = "Roof to Harukiya    /    %s    %d:%02d" % [subject, int(seconds / 60), seconds % 60]
	world._draw_veil_only()

func _preview_ready() -> void:
	if get_tree().node_added.is_connected(_refresh_loading):
		get_tree().node_added.disconnect(_refresh_loading)
	super()
	Frontage.new().install(world.bar_region)

# The playable route stays within 38 m of StreetBoundaries. Change only the
# existing horizon collision owner's reach before it builds its native shapes.
func _watch_showcase_world(node: Node) -> void:
	if node != world:
		return
	child_entered_tree.disconnect(_watch_showcase_world)
	node.child_entered_tree.connect(_watch_city_shells)
	get_tree().node_added.connect(_refresh_loading)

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
