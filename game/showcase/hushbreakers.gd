extends TextureRect
## Only the showcase ships this separate, versioned game pack. Keep its shell
## alive for one promenade so stepping away can hold a match.
signal returned

const CANVAS := Vector2i(768,448)
const SHA256 := "60447dc2cdd97fa989056ea472b980fb0c2f7aa4dcb7e9eff82449fc53f6b0b4"
const SETTINGS := "user://hushbreakers/settings.cfg"
const SHIFT := 25.
static var mounted := false
var view: SubViewport
var shell: Node
var controls: Node
var generation := 0

# A seat is local to one organ and one shared pack session. No guest seat,
# settings edit or second copy of the match. Use its native pause to pass.
var relay_enabled := false
var seats := 1
var seat := 0
var seconds := SHIFT
var passing := false

func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor_bottom = .942
	hide()

static func mount() -> bool:
	if not mounted:
		var path := OS.get_executable_path().get_base_dir().path_join("Hushbreakers.pck")
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != SHA256:
			return false
		mounted = ProjectSettings.load_resource_pack(path,false)
		# The guest pack has its own UID table. The host keeps its table
		# when mounting, so resolve this verified pack's entry explicitly.
		if mounted:
			_register_script("uid://cp8poth4e20py", "res://main.gd")
			_register_script("uid://diydlq4ijdgdy", "res://shell.gd")
	return mounted

static func _register_script(uid: String, path: String) -> void:
	var entry := ResourceUID.text_to_id(uid)
	if not ResourceUID.has_id(entry):
		ResourceUID.add_id(entry, path)

static func make_view() -> SubViewport:
	var canvas := SubViewport.new()
	canvas.size = CANVAS
	canvas.disable_3d = true
	canvas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	canvas.snap_2d_transforms_to_pixel = true
	canvas.snap_2d_vertices_to_pixel = true
	return canvas

func _boot() -> bool:
	if not mount(): return false
	var input := load("res://input/controls.gd") as GDScript
	var scene := load("res://shell.tscn") as PackedScene
	if not input or not scene or get_tree().root.has_node("Controls"): return false
	# The game's API requires /root/Controls. Feed it explicitly only while
	# seated, so bar input cannot queue an action for the next visit.
	controls = input.new()
	controls.name = "Controls"
	get_tree().root.add_child(controls)
	controls.set_process_unhandled_input(false)
	view = make_view()
	add_child(view)
	texture = view.get_texture()
	DirAccess.make_dir_recursive_absolute(SETTINGS.get_base_dir())
	shell = scene.instantiate()
	shell.standalone = false
	shell.settings_path = SETTINGS
	shell.process_mode = Node.PROCESS_MODE_DISABLED
	shell.returned.connect(func(): returned.emit())
	view.add_child(shell)
	return true

func play() -> bool:
	if shell == null and not _boot(): return false
	generation += 1
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()
	_wake(generation)
	return true

func _wake(ticket: int) -> void:
	# The cabinet's A press must not also accept the flashing warning.
	await get_tree().process_frame
	await get_tree().process_frame
	if ticket == generation:
		shell.process_mode = Node.PROCESS_MODE_INHERIT

func hold() -> void:
	generation += 1
	hide()
	if not shell: return
	shell.pause()
	shell.process_mode = Node.PROCESS_MODE_DISABLED
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	controls.take_buttons()

func handle(event: InputEvent) -> void:
	if not shell:
		var escape: bool = event is InputEventKey and (
			event.physical_keycode in [KEY_E, KEY_ESCAPE] or event.keycode in [KEY_E, KEY_ESCAPE])
		var leave: bool = event is InputEventJoypadButton and (
			event.button_index in [JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START])
		if (escape or leave) and event.is_pressed() and not event.is_echo():
			returned.emit()
		return
	if _roster(event):
		return
	if event.is_pressed() and not event.is_echo():
		if (event is InputEventKey and event.physical_keycode == KEY_E) or (
			event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK):
			returned.emit()
			return
	if shell and shell.process_mode != Node.PROCESS_MODE_DISABLED:
		controls.feed(event)

func _roster(event: InputEvent) -> bool:
	if not relay_enabled or shell.state not in ["title", "pause", "paused"]:
		return false
	var tab: bool = event is InputEventKey and (
		event.physical_keycode == KEY_TAB or event.keycode == KEY_TAB)
	var shoulder: bool = event is InputEventJoypadButton and (
		event.button_index == JOY_BUTTON_LEFT_SHOULDER)
	if not tab and not shoulder:
		return false
	if event.is_pressed() and not event.is_echo():
		seats = seats % 4 + 1
		_reset_shift()
	return true


func _reset_shift() -> void:
	seat = 0
	seconds = SHIFT
	passing = false


func advance(delta: float) -> void:
	if seats == 1 or not shell or shell.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if shell.state in ["title", "ended"]:
		_reset_shift()
		return
	if shell.state != "playing":
		return
	passing = false
	var game = shell.game
	if not is_instance_valid(game) or game.held:
		return
	if game.end_screen and not game.end_screen.shown().is_empty():
		return
	seconds = maxf(0., seconds - delta)
	if seconds > 0.:
		return
	controls.take_buttons()
	shell.pause()
	if shell.state in ["pause", "paused"]:
		passing = true
		seat = (seat + 1) % seats
		seconds = SHIFT


func guide_for(state: String, pad: bool) -> String:
	var leave := "Back  Leave" if pad else "E  Leave"
	var accept := "A" if pad else "Enter"
	if state == "":
		return leave
	if state == "notice":
		return accept + "  Continue     •     " + leave
	if state in ["title", "pause", "paused"]:
		return _menu(pad, accept, leave)
	if state == "ended":
		return accept + "  Replay     •     " + leave
	if state == "playing" and seats > 1:
		var moves := "Stick Move  B Swing  X Swap  Y Tool  A Use  Start Menu" if pad else (
			"WASD Move  Space Swing  J Swap  K Tool  L Use  Esc Menu")
		return "P%d/%d   %02ds  →  P%d   •   %s   •   %s" % [
			seat + 1, seats, ceili(seconds), (seat + 1) % seats + 1, moves, leave]
	var solo := "Stick  Move   B  Swing   X  Swap   Y  Tool   A  Use   Start  Menu" if pad else (
		"WASD  Move   Space  Swing   J  Swap   K  Tool   L  Use   Esc  Menu")
	return solo + "   •   " + leave


func _menu(pad: bool, accept: String, leave: String) -> String:
	var choose := "D-pad  Move" if pad else "↑ ↓  Move"
	var menu := choose + "   " + accept + "  Select   •   " + leave
	if not relay_enabled:
		return menu
	var size_hint := "LB" if pad else "Tab"
	var roster := "Solo" if seats == 1 else "%dP   25s each" % seats
	if passing:
		return "Pass to P%d/%d    •    %s    •    %s  Players" % [seat + 1, seats, menu, size_hint]
	return "%s   %s  Players    •    %s" % [roster, size_hint, menu]


func _exit_tree() -> void:
	if is_instance_valid(controls): controls.queue_free()
