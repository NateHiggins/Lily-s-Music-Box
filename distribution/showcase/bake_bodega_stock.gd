extends SceneTree
## Run with the Windows release engine. Output stays in the supplied QA folder.
func _initialize():
	var folder := OS.get_environment("ORISON_SHOWCASE_QA")
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder.trim_suffix("/") + "/"):
		quit(9)
		return
	if FileAccess.file_exists(folder + "/media.zip"):
		ProjectSettings.load_resource_pack(folder + "/media.zip")
	bake.call_deferred()


func bake():
	var path := "res://showcase/bodega_provisions.gd"
	var stock = load(path).new()
	root.add_child(stock)
	stock.setup(false)
	var library := MeshLibrary.new()
	library.set_meta("recipe", FileAccess.get_file_as_string(path).replace("\r\n", "\n").sha256_text())
	for part in stock.get_children():
		var id := library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_name(id, str(part.name).trim_prefix("Provisions_"))
		library.set_item_mesh(id, part.mesh)
		print("STOCK ", id, " ", part.name, " ", part.mesh.surface_get_array_len(0))
	stock.free()
	var dest := OS.get_environment("ORISON_SHOWCASE_QA").path_join("bodega_stock.res")
	if library.get_item_list().size() != 6 or FileAccess.file_exists(dest):
		quit(2)
		return
	quit(ResourceSaver.save(library, dest, ResourceSaver.FLAG_COMPRESS))
