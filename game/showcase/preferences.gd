extends RefCounted
## Separate from campaign saves. Only the walking cameras use the look gain.
const FILE := "user://showcase_controls.cfg"
static var volume := 100
static var sensitivity := 100
static var fullscreen := true
static var loaded := false
static var home_db := 0.

static func restore() -> void:
	if not loaded:
		home_db = AudioServer.get_bus_volume_db(0)
		var config := ConfigFile.new()
		if config.load(FILE) == OK:
			volume = clampi(int(config.get_value("controls", "volume", 100)), 0, 100)
			sensitivity = clampi(int(config.get_value("controls", "look", 100)), 25, 200)
			fullscreen = bool(config.get_value("display", "fullscreen", true))
		loaded = true
		var args := OS.get_cmdline_args()
		if "--windowed" in args or "-w" in args:
			fullscreen = false
		elif "--fullscreen" in args or "-f" in args:
			fullscreen = true
		apply_display(fullscreen)
	apply_volume()

static func apply_display(enabled: bool) -> void:
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)
	fullscreen = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, -80. if volume == 0 else home_db + linear_to_db(volume / 100.))

static func gain() -> float:
	return sensitivity / 100.

static func save() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("controls", "volume", volume)
	config.set_value("controls", "look", sensitivity)
	if config.save(FILE) != OK:
		push_warning("Could not save showcase controls")
