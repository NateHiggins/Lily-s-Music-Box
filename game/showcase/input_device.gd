extends RefCounted
## One last-used input device for every showcase prompt and the one button map.
##
## The value is the campaign's own `GameBoot.input_context.family`. GameBoot is
## an autoload, so the device survives the rooftop reload (reload_current_scene).
## Showcase handlers call `observe` first: they run before InputContext and often
## consume the event, which would otherwise leave the family stale.
##
## Button map, everywhere in the showcase:
##   A = use (X is a silent alias)   B = back / close   Start = pause menu
##   Keyboard: E or click = use      Esc = back, or the pause menu when nothing is open

const PAD := "pad"
const KBM := "kbm"
## The same stick threshold InputContext uses; one value for every scene.
const STICK := 0.5
## Mouse motion switches to keyboard and mouse only past this squared distance.
const MOUSE_MOTION_SQ := 16.0


## A shoulder view can own the picture while the original eye still aims.
## A venue's cutaway camera never has this relationship.
static func player_view(eye: Camera3D) -> bool:
	if eye.current:
		return true
	var view := eye.get_viewport().get_camera_3d()
	return view != null and view.get_meta(&"aim_eye", 0) == eye.get_instance_id()


static func is_pad() -> bool:
	var context: Node = GameBoot.input_context
	return is_instance_valid(context) and String(context.get("family")) == PAD


## Records the device that sent this event. Returns true when it changed.
static func observe(event: InputEvent) -> bool:
	var context: Node = GameBoot.input_context
	if not is_instance_valid(context):
		return false
	var before := String(context.get("family"))
	var family := before
	if event is InputEventJoypadButton and event.is_pressed() \
			or event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) >= STICK:
		family = PAD
	elif event is InputEventKey and event.is_pressed() or event is InputEventMouseButton and event.is_pressed() \
			or event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length_squared() >= MOUSE_MOTION_SQ:
		family = KBM
	if family == before:
		return false
	context.set("family", family)
	return true


## The keyboard words, or the controller words when the player is on a pad.
static func pick(keyboard: String, pad: String) -> String:
	return pad if is_pad() else keyboard


static func is_use(event: InputEvent) -> bool:
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]


static func is_pad_back(event: InputEvent) -> bool:
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B


static func is_pause(event: InputEvent) -> bool:
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START


static func is_escape(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE


## Before any input, a controller connected at launch decides the prompts, so a
## pad player's first instruction names a button. Once per process: a rooftop
## reload keeps whatever device the player has used since.
static func seed_from_joypads(joypads: Array) -> bool:
	var context: Node = GameBoot.input_context
	if not is_instance_valid(context) or context.has_meta("showcase_device_seeded"):
		return false
	context.set_meta("showcase_device_seeded", true)
	if joypads.is_empty():
		return false
	context.set("family", PAD)
	return true
