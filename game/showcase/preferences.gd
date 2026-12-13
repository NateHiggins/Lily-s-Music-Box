extends RefCounted
## Separate from campaign saves. Only the walking cameras use the look gain.
const FILE := "user://showcase_controls.cfg"
static var volume := 100
static var sensitivity := 100
static var loaded := false
static var home_db := 0.

static func restore() -> void:
	if not loaded:
		home_db = AudioServer.get_bus_volume_db(0)
		var config := ConfigFile.new()
		if config.load(FILE) == OK:
			volume = clampi(int(config.get_value("controls", "volume", 100)), 0, 100)
			sensitivity = clampi(int(config.get_value("controls", "look", 100)), 25, 200)
		loaded = true
	apply_volume()

static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, -80. if volume == 0 else home_db + linear_to_db(volume / 100.))

static func gain() -> float:
	return sensitivity / 100.

static func save() -> void:
	var config := ConfigFile.new()
	config.set_value("controls", "volume", volume)
	config.set_value("controls", "look", sensitivity)
	if config.save(FILE) != OK:
		push_warning("Could not save showcase controls")
