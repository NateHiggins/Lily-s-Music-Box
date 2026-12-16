extends RefCounted
## Finish only the named, opaque surfaces of the eight cast partitions.
## The wardrobe keeps the original factors for its next outfit validation.
## Each world owns its materials. Only the control textures are shared.
const AREAS = ["head", "hands", "arms", "chest", "trunk", "hips", "legs", "feet"]
const QUALITY = "rendering/environment/subsurface_scattering/subsurface_scattering_quality"
const TAG = &"orison_dermis"
static var _response: Texture2D
static var _grain: Texture2D


static func _atlas(name: String) -> Texture2D:
	var pixels := Image.new()
	var path := "res://showcase/skin_%s.png" % name
	if pixels.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_error("Cannot read cast control texture " + name)
		return null
	pixels.generate_mipmaps(name == "grain")
	var tex := ImageTexture.create_from_image(pixels)
	tex.resource_name = "Cast " + name
	return tex


static func apply(cast: Node) -> void:
	if ProjectSettings.get_setting("application/run/main_scene") != "res://showcase/v4.tscn":
		return
	if not is_instance_valid(cast) or not cast.ready_ok:
		return
	if not _response:
		_response = _atlas("response")
		_grain = _atlas("grain")
	if not _response or not _grain:
		return
	for part: MeshInstance3D in cast.model.find_children("Skin_*", "MeshInstance3D", true, false):
		var area := str(part.name).trim_prefix("Skin_")
		if area not in AREAS or not part.mesh:
			continue
		for i in part.mesh.get_surface_count():
			var skin := part.get_active_material(i) as StandardMaterial3D
			if not skin or skin.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var key := skin.resource_name
			if not key.begins_with("cast_" + str(cast.person_id) + "_"):
				continue
			if not (key.ends_with("_human_body") or key.ends_with("_concept_skin_pbr")):
				continue
			if not skin.has_meta(TAG):
				part.set_surface_override_material(i, _finish(skin, area))
			if area == "head":
				_makeup(part)


static func _finish(source: StandardMaterial3D, area: String) -> StandardMaterial3D:
	var skin := source.duplicate() as StandardMaterial3D
	skin.resource_name = source.resource_name
	skin.set_meta(TAG, area)
	# The old 16px placeholder maps have one constant value on the entire body.
	# Keep the authored high frequency normals on Lily and Stacy.
	# Preserve the four 0.70 base recipes relative to the common 0.50 finish.
	var dry := source.resource_name in [
		"cast_juno_kells_human_body", "cast_jonah_price_human_body",
		"cast_noel_price_human_body", "cast_transient_guests_b_human_body"
	]
	skin.roughness_texture = _response
	skin.roughness_texture_channel = (BaseMaterial3D.TEXTURE_CHANNEL_BLUE if dry
		else BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
	if not source.normal_texture or source.normal_texture.get_width() <= 16:
		skin.normal_texture = _grain
		skin.normal_enabled = true
		skin.normal_scale = .37 if area == "head" else .24
	skin.metallic_specular = .27 if area == "head" else .235
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Use the native skin diffusion profile. The renderer evaluates thickness
	# from shadowed lights for thin rims. Don't add albedo glow in darkness.
	if (RenderingServer.get_current_rendering_method() == "forward_plus"
			and ProjectSettings.get_setting(QUALITY, 0) > 0):
		skin.subsurf_scatter_enabled = true
		skin.subsurf_scatter_skin_mode = true
		skin.subsurf_scatter_texture = _response
		skin.subsurf_scatter_strength = .28 if area == "head" else .21
		skin.subsurf_scatter_transmittance_enabled = true
		skin.subsurf_scatter_transmittance_depth = .016 if area == "head" else .012
		skin.subsurf_scatter_transmittance_boost = .025
	return skin


static func _makeup(head: MeshInstance3D) -> void:
	var paint := head.material_overlay as StandardMaterial3D
	if not paint or not paint.resource_name.begins_with("makeup_") or paint.has_meta(&"stage_paint"):
		return
	# Makeup is reissued on rebooking, sometimes by duplicating the fitted head.
	# Keep just one scattering pass and the original transparent makeup artwork.
	var local := paint.duplicate() as StandardMaterial3D
	local.resource_name = paint.resource_name
	local.set_meta(&"stage_paint", true)
	local.subsurf_scatter_enabled = false
	local.subsurf_scatter_transmittance_enabled = false
	local.subsurf_scatter_skin_mode = false
	local.metallic_specular = .205
	local.roughness_texture = _response
	local.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	local.roughness = .94
	head.material_overlay = local
