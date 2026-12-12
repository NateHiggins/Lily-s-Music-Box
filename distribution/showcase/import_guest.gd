extends SceneTree
## Run with the showcase engine on the serial lane, before packaging.
## Input is the approved held original, never a modified copy of the glTF.
func _initialize() -> void:
	var source := OS.get_environment("ONI_SOURCE")
	var output := OS.get_environment("ONI_OUTPUT")
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	# Embed the image while decoding so a neighbouring editor .import
	# cannot redirect a standalone build to an unrelated cache.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("oni.gltf")))
	var pixels := FileAccess.get_file_as_bytes(source.path_join("texture_0.png"))
	data.images[0].uri = "data:image/png;base64," + Marshalls.raw_to_base64(pixels)
	if document.append_from_buffer(JSON.stringify(data).to_utf8_buffer(), source + "/", state) != OK:
		quit(1)
		return
	var model := document.generate_scene(state)
	var image := Image.new()
	if image.load_png_from_buffer(pixels) != OK:
		quit(4)
		return
	if not model or not image or image.generate_mipmaps() != OK:
		quit(2)
		return
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.metallic = 0.
	material.roughness = .8
	material.metallic_specular = .25
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in meshes:
		for i in mesh.mesh.get_surface_count():
			mesh.mesh.surface_set_material(i, material)
			mesh.set_surface_override_material(i, null)
	var scene := PackedScene.new()
	var ok := meshes.size() == 1 and scene.pack(model) == OK and ResourceSaver.save(scene, output, ResourceSaver.FLAG_COMPRESS) == OK
	model.free()
	print("GUEST IMPORT ",ok," ",image.get_size()," mip levels ",image.get_mipmap_count())
	quit(0 if ok else 3)
