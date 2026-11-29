class_name InputContext
extends Node
## Which input layer is on top (design/INPUT_SYSTEM_2026-11-29.md, section 6;
## migration step M2). GameBoot owns one, `GameBoot.input_context`.
##
## The layers are read from the state that already owns them, so no flag can
## drift from its layer: the player's text lease (typing), its protected lock
## (panel: every modal reader, activity, call and seat sets it), the close look
## (inspecting), a latched part (grabbed) and the raised paper (reading). A
## menu holds its layer explicitly with `hold` and `release`, and a paused tree
## is a menu too. Any other owner may hold a layer the same way.
##
## A press belongs to the layer that was on top when it went down. An editor or
## a menu that takes a press and closes on it leaves Input reporting the press
## as just pressed for the rest of the frame, and the world beneath would act
## on it too. `fresh` refuses such a press because the top layer changed under
## it. That one rule replaces the hand-written retire-press calls (conflict C6).

const MENU := &"menu"
const TYPING := &"typing"
const PANEL := &"panel"
const INSPECTING := &"inspecting"
const GRABBED := &"grabbed"
const READING := &"reading"
const WORLD := &"world"
const SWITCH := &"switch"

## Highest first. `switch` is never on top: it is live beneath the others.
const ORDER: Array[StringName] = [MENU, TYPING, PANEL, INSPECTING, GRABBED, READING, WORLD]

var _player_ref: WeakRef
## Explicit holders: instance id -> {"layer": StringName, "owner": WeakRef}.
var _holders := {}
## The top layer when this frame's input arrived: taken after every node's
## _process, so it is the layer the next frame's presses went down in.
var _top_at_input := WORLD


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1 << 20
	_top_at_input = top()


func _process(_delta: float) -> void:
	_top_at_input = top()


## The player whose flags supply the typing, panel, inspecting, grabbed and
## reading layers. The newest player wins; a freed one counts as absent.
func bind_player(player: Node) -> void:
	_player_ref = weakref(player) if player else null
	_top_at_input = top()


func hold(layer: StringName, owner: Object) -> void:
	_holders[owner.get_instance_id()] = {"layer": layer, "owner": weakref(owner)}


func release(owner: Object) -> void:
	_holders.erase(owner.get_instance_id())


func is_active(layer: StringName) -> bool:
	for id: int in _holders.keys():
		var entry: Dictionary = _holders[id]
		if (entry.owner as WeakRef).get_ref() == null:
			_holders.erase(id)
		elif entry.layer == layer:
			return true
	if layer == WORLD:
		return true
	if layer == MENU:
		return is_inside_tree() and get_tree().paused
	var player := _player()
	if player == null:
		return false
	match layer:
		TYPING:
			return is_instance_valid(player.get("text_input_owner"))
		PANEL:
			return bool(player.call("protected_input_active"))
		INSPECTING:
			return bool(player.call("inspecting"))
		GRABBED:
			return bool(player.call("holding_part"))
		READING:
			var device: Variant = player.get("carried_device")
			return is_instance_valid(device) and bool((device as Object).get("reading"))
	return false


func top() -> StringName:
	for layer: StringName in ORDER:
		if is_active(layer):
			return layer
	return WORLD


## The layers whose actions may fire now: the top one and those live beneath
## it. Each answer is one of the registry's STACKS (InputBindingsTest holds it).
func live_layers() -> Array[StringName]:
	match top():
		MENU:
			return [MENU]
		TYPING:
			return [TYPING]
		PANEL:
			return [PANEL, SWITCH]
		INSPECTING:
			return [INSPECTING, GRABBED, SWITCH] if is_active(GRABBED) else [INSPECTING, SWITCH]
		GRABBED:
			return [GRABBED, READING, WORLD, SWITCH] if is_active(READING) else [GRABBED, WORLD, SWITCH]
		READING:
			return [READING, WORLD, SWITCH]
	return [WORLD, SWITCH]


func is_live(layer: StringName) -> bool:
	return layer in live_layers()


## The top layer the press of this frame went down in.
func top_at_input() -> StringName:
	return _top_at_input


## True when `action` went down this frame and no layer opened or closed under
## it before this poll: the press is still the current layer's to use.
func fresh(action: StringName) -> bool:
	return Input.is_action_just_pressed(action) and top() == _top_at_input


## A polled press for `layer`: fresh, and the layer is live.
func pressed(action: StringName, layer: StringName) -> bool:
	return fresh(action) and is_live(layer)


func _player() -> Node:
	if _player_ref == null:
		return null
	var player := _player_ref.get_ref() as Node
	return player if is_instance_valid(player) and player.is_inside_tree() else null
