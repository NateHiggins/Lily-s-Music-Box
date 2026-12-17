extends "v4_walk.gd"

func story_scope():
	return ["v4_guest_mount", "Installed Hushbreakers entry, repeat load and UID lookup"]

func run():
	var host = load("res://showcase/hushbreakers.gd")
	verify(host.mount(), "mount verified guest pack")
	verify(host.mount(), "remount is idempotent")
	var entry = ResourceUID.text_to_id("uid://cp8poth4e20py")
	verify(ResourceUID.has_id(entry) and ResourceUID.get_id_path(entry) == "res://main.gd", "guest entry resolved")
	var shell = ResourceUID.text_to_id("uid://diydlq4ijdgdy")
	verify(ResourceUID.has_id(shell) and ResourceUID.get_id_path(shell) == "res://shell.gd", "playable shell resolved")
	var scene = load("res://main.tscn")
	var script = load("res://main.gd")
	for n in 2:
		var instance = scene.instantiate()
		verify(script != null and instance.get_script() == script, "guest script attached " + str(n))
		instance.free()
	_save_checks()
	quit(failures)
