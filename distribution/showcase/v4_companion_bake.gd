extends "v4_walk.gd"

func story_scope():
	return ["v4_companion_bake", "Compare packaged companion data to the original validated templates and pose atlas"]

func run():
	var assets = load("res://scripts/dream/critters/dream_critter_blender_assets.gd")
	var source = assets.acquire(true)
	verify(source.ready and source.templates.size()==2, "original companion and lunch loaded")
	if failures:
		_save_checks()
		quit(3)
		return
	var pixels = source.texture.get_image().get_data()
	var raw = var_to_bytes([source.templates,source.atlas_vertices,source.atlas_height,pixels])
	var encoded = raw.compress(FileAccess.COMPRESSION_ZSTD)
	var file = FileAccess.open(folder + "/companion.bin",FileAccess.WRITE)
	file.store_buffer(encoded)
	file.close()
	var report = {"setup_us":source.load_usec, "texture_bytes":pixels.size(), "input_bytes":raw.size(), "packed_bytes":encoded.size(),
		"sha256": FileAccess.get_sha256(folder+"/companion.bin"), "trials":[]}
	for i in 3:
		var start = Time.get_ticks_usec()
		var read_back = FileAccess.get_file_as_bytes(folder + "/companion.bin")
		var data = bytes_to_var(read_back.decompress(raw.size(),FileAccess.COMPRESSION_ZSTD))
		var tex = ImageTexture.create_from_image(Image.create_from_data(source.width,data[2],false,Image.FORMAT_RGBAF,data[3]))
		report.trials.append(Time.get_ticks_usec()-start)
		verify(data[0] == source.templates and data[1]==source.atlas_vertices and data[2]==source.atlas_height,"all templates")
		verify(tex.get_image().get_data()==pixels,"atlas pixels")
		await process_frame
	print("COMPANION ",report)
	file = FileAccess.open(folder + "/companion.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	_save_checks()
	quit(failures)
