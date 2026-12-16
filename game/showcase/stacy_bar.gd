extends Node3D
## After the set Stacy changes out of her stage look into her bar clothes and
## works the Harukiya counter (Lily, 2026-12-13: "after the performance have
## her change into her bar outfit and work the bar"). The visitor can rap the
## counter top for her ("Yes, when she's behind the bar"): the rap always
## sounds, and she answers only while she actually stands in the working aisle
## behind the counter. Her answer is her own authored tree (stacy.json), read
## here without the campaign: no trust, flags, visits or save are written.
## The outfit is her existing "work" look from the wardrobe rules, the same
## parts and the same at-ease standing pose the full game gives her there.

const CONTROL_LABEL := "Rap on the bar"
## Knuckles on wood: the door's knock cue, played at the bar top.
const CUE := &"interaction.door_knock"
## Source metres: the counter top between the two middle stools, on the
## patrons' edge, as the full game's rap control (cbc43cbff) placed it.
const RAP_AT := [-2.225, -30.16, -1.72]
const REACH := 2.2
const AIM_RADIUS := .24
## Where she works: the aisle between the counter top and the back shelves,
## across the counter from the rap.
const WORK_AT := [-2.225, -29.28]

var world: OrisonV2RuntimeRoot
var player: PlayerController
var room: OrisonV2BarRegion
var stacy: Node3D
var cast: Node3D
var session: Node
var at_counter := false
## Whether the last rap reached the audio policy (a test reads it).
var last_rap_sounded := false
var rap_age := 1.
var _pending := false
var _talking := false
var _knocking := false
const KNOCK_TIME := .36
## The showcase world starts with its own canvas layers hidden (the roof
## preview build); the panel is shown only while she answers.
var _panel_was_visible := true
var _aisle := AABB()


func setup(runtime: OrisonV2RuntimeRoot, viewer: PlayerController) -> void:
	world = runtime
	player = viewer
	room = world.bar_region
	_aisle = _working_aisle()
	if is_instance_valid(world.conversations) and world.conversations.dialogue != null:
		world.conversations.dialogue.node_shown.connect(_node_shown)
		world.conversations.dialogue.tree_ended.connect(_ended)


## The working side of the counter, from the installed layout: between the
## counter top's staff edge and the back shelves, the counter's full length,
## standing height above the bar floor. Room-local metres.
func _working_aisle() -> AABB:
	var top := {}
	var shelf := {}
	var floor_y := NAN
	for storey: Dictionary in room.source_layout.floors:
		if str(storey.id) != "F01":
			continue
		for row: Dictionary in storey.furniture:
			match str(row.id):
				"retail_bar_counter_top": top = row
				"retail_bar_bshelf0": shelf = row
				"retail_bar_floor": floor_y = float(row.z0) + float(row.h)
	if top.is_empty() or shelf.is_empty() or is_nan(floor_y):
		push_warning("SHOWCASE STACY: counter aisle not in the layout; she will not answer")
		return AABB()
	var t: Array = top.rect
	var s: Array = shelf.rect
	# Source y runs north to the back shelves; room-local z is its negative.
	var near := -float(t[3])
	var far := -float(s[1])
	return AABB(Vector3(float(t[0]), floor_y - .3, far), Vector3(float(t[2]) - float(t[0]), 1.0, near - far))


## A real place test: her feet stand inside the aisle behind the counter.
func behind_counter() -> bool:
	if not at_counter or not is_instance_valid(stacy) or not stacy.is_visible_in_tree() or _aisle.size == Vector3.ZERO:
		return false
	return _aisle.has_point(room.to_local(stacy.global_position))


## Off camera (the credits or the curtain are up when the bar calls this):
## take her from the kit to the counter in her bar clothes. While the band's
## session is still easing the trio off their instruments she stays out of
## sight, then appears at the counter.
func change_for_the_bar(actor: Node3D, venue_cast: Node3D, show_session: Node) -> void:
	if at_counter or _pending or not is_instance_valid(actor) or not is_instance_valid(venue_cast):
		return
	stacy = actor
	cast = venue_cast
	session = show_session
	_pending = true
	stacy.set_active(false)
	_try_settle()


func _physics_process(delta: float) -> void:
	rap_age = minf(1., rap_age + delta)
	if _knocking and rap_age >= KNOCK_TIME:
		_knocking = false
		_answer_knock()
	if _pending:
		_try_settle()


func _try_settle() -> void:
	if is_instance_valid(session) and int(session.get("_transition")) != 0:
		return
	_pending = false
	var rules: RefCounted = cast.get("_rules")
	var parts: Array = rules.parts_for("stacy", "work", {}, "1929-06-14").parts if rules != null else []
	if parts.is_empty() or not stacy.wear(parts) or not stacy.set_makeup(""):
		push_warning("SHOWCASE STACY kept her stage look: %s" % stacy.get("last_refusal"))
		stacy.set_active(true)
		return
	preload("res://showcase/stage_couture.gd").retire(stacy)
	stacy._show_drapes(false)
	var spot := room.to_global(GameBoot.b2g([WORK_AT[0], WORK_AT[1], 0.0]))
	stacy.global_position = Vector3(spot.x, float(cast.get("_floor_y")), spot.z)
	# Facing the patrons across the counter.
	stacy.global_rotation = Vector3(0.0, room.global_rotation.y, 0.0)
	cast._ground_rest_shoes(stacy)
	stacy.attention.ensemble_target = null
	stacy.express("neutral", 0.0)
	stacy.set_active(true)
	at_counter = true
	print("SHOWCASE STACY AT COUNTER ", room.to_local(stacy.global_position), " parts ", stacy.worn_parts(), " behind ", behind_counter())


func rap_point() -> Vector3:
	return room.to_global(GameBoot.b2g(RAP_AT) + Vector3.UP * .02)


func aim_target() -> String:
	if is_open() or not is_instance_valid(player):
		return ""
	var eye := player.camera.global_position
	var point := rap_point()
	var toward := point - eye
	var reach := toward.length()
	if reach > REACH:
		return ""
	var ahead := -player.camera.global_basis.z
	var along := toward.dot(ahead)
	if along <= 0.0 or (toward - ahead * along).length() > AIM_RADIUS:
		return ""
	var query := PhysicsRayQueryParameters3D.create(eye, point, 1, [player.get_rid()])
	if not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return ""
	return CONTROL_LABEL


func interact() -> void:
	if aim_target().is_empty():
		return
	rap_age = 0.
	last_rap_sounded = AudioPolicy.present_3d(CUE, rap_point(), 1.0, &"BAR_COUNTER_RAP")
	print("SHOWCASE STACY RAP behind ", behind_counter())
	if not behind_counter():
		return
	# Reserve input for the short mime. Reveal the reply only once the
	# glove has withdrawn. Esc or B can still cancel before the answer.
	_knocking = true
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)


func _answer_knock() -> void:
	if not behind_counter():
		return
	var talk: ResidentConversations = world.conversations
	if talk == null or talk.dialogue == null or talk.dialogue.attention_active() or not talk.trees.has("stacy"):
		return
	var tree: Dictionary = _demo_tree(talk.trees.stacy)
	var entry := str(tree.get("entries", {}).get("first_stable", ""))
	if not tree.get("nodes", {}).has(entry):
		return
	_talking = true
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	stacy.attention.ensemble_target = player.camera.global_position
	stacy.express("interest", .5)
	_panel_was_visible = talk.dialogue.visible
	talk.dialogue.show()
	talk.dialogue.run_tree(tree, entry, Callable())


func is_open() -> bool:
	return _knocking or (_talking and is_instance_valid(world) and world.conversations.dialogue.attention_active())


## The panel owns its replies (click, number keys, pad focus). Esc or B leaves.
func handle_overlay_input(event: InputEvent) -> bool:
	if not is_open() or not event.is_pressed() or event.is_echo():
		return false
	var leave: bool = (event is InputEventKey and event.physical_keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B)
	if not leave:
		return false
	if _knocking:
		_knocking = false
		rap_age = 1.
		return true
	world.conversations.dialogue.close()
	_ended()
	return true


func _node_shown(_node: String) -> void:
	if not _talking or not is_instance_valid(stacy):
		return
	var line: Dictionary = world.conversations.dialogue.displayed_line()
	var words := str(line.get("text", ""))
	if str(line.get("speaker", "")).strip_edges().to_lower() != "stacy" or words.begins_with("("):
		stacy.stop_speaking()
		return
	stacy.speak_untimed(clampf(float(words.length()) / 18.0, 1.0, 12.0))


func _ended() -> void:
	if not _talking:
		return
	_talking = false
	if is_instance_valid(world) and world.conversations.dialogue != null:
		world.conversations.dialogue.visible = _panel_was_visible
	if is_instance_valid(stacy):
		stacy.stop_speaking()
		stacy.express("neutral", 0.0)
		stacy.attention.ensemble_target = null


## Lily's ruling stacy_demo_line_20261213: in the demo her opening keeps only
## its first sentence and the near-beer/tea part; the player is not the night
## man. The cut is taken from her authored line, so the words stay hers, and
## the campaign tree itself is never changed.
func _demo_tree(source: Dictionary) -> Dictionary:
	var tree: Dictionary = source.duplicate(true)
	var entry := str(tree.get("entries", {}).get("first_stable", ""))
	var node: Dictionary = tree.get("nodes", {}).get(entry, {})
	var words := str(node.get("line", ""))
	var cut := words.find(" You're the night man")
	var resume := words.find("Near beer's on the board.")
	if cut > 0 and resume > cut:
		node["line"] = words.substr(0, cut) + " " + words.substr(resume)
	return tree
