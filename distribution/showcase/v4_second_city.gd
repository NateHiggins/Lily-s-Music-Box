extends "res://showcase/v4/world.gd"
## Loaded by v4_city_pair only after autoloads and the main campaign exist.
## Own no campaign lifecycle. A second viewport can use the detached QA clock
## context, but cannot open, restore or close a second campaign.
var host_city

func _build() -> void:
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("ORISON_SHOWCASE_QA")
	if (
		folder.is_empty()
		or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder.trim_suffix("/") + "/")
		or not is_instance_valid(host_city)
		or not host_city._owns_context
		or not host_city.ready_for_input
		or _owns_context
		or get_viewport().find_world_3d() == host_city.get_viewport().find_world_3d()
	):
		get_tree().quit(4)
		return
	await _compose_preview()
