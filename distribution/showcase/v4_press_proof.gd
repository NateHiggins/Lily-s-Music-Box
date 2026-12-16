extends "v4_walk.gd"
## Internal picture desk only. No replacement pack, saved issue or release asset.
const ISSUE = "1928-11-15"
const PROOF = "res://assets/ui/newspaper/pictures/internal_desk_proof.png"


func run():
	var photo = Image.load_from_file(folder + "/print.png")
	var caption = FileAccess.get_file_as_string(folder + "/caption.txt").strip_edges()
	if not photo or not caption:
		quit(2)
		return
	photo.generate_mipmaps()
	var plate = ImageTexture.create_from_image(photo)
	plate.take_over_path(PROOF)
	var desk = load("res://showcase/v4/news_desk.gd").new()
	var reader = desk.reader
	var page = desk._edition(ISSUE)
	var viewport = SubViewport.new()
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(reader)
	reader._load_stock()
	var row = {
		"paper": "speaker", "date": ISSUE, "image": PROOF,
		"caption": caption, "treatment": "halftone"
	}
	reader._stock.pictures.features.append(row)
	for size in [Vector2i(1280, 720), Vector2i(800, 640)]:
		var tag = str(size.x)
		viewport.size = size
		await process_frame
		verify(reader.open_issue("speaker", ISSUE, page), tag + " issue opens")
		verify(reader._desk.size == Vector2(size), tag + " page size")
		reader._flip(1)
		verify(reader.page_index == 1 and caption in reader.page_text, tag + " caption")
		var printed = false
		for line in reader._runs:
			if line[0] == plate:
				printed = Rect2(Vector2.ZERO, reader._clip.size).encloses(line[1])
		verify(printed, tag + " entire negative on back")
		await _print_proof(viewport, reader, tag)
		reader._resize_text(1.5)
		verify(caption in reader.page_text, tag + " caption after zoom")
		reader._flip(-1)
		verify(reader.page_index == 0 and caption not in reader.page_text, tag + " front intact")
		reader._flip(1)
		verify(caption in reader.page_text, tag + " back after turn")
		reader.close_issue()
	row.image = ""
	verify(reader.open_issue("speaker", ISSUE, page), "fallback edition")
	reader._flip(1)
	verify(caption not in reader.page_text and "Advertisements" in reader.page_text,
		"unavailable plate leaves no orphaned caption")
	reader.close_issue()
	viewport.free()
	desk.stands.free()
	desk.free()
	var report = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	report.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"suite": "v4_press_proof", "production_runtime": false,
		"scope": "In-memory plate and proposed caption in the shipped reader",
		"checks": checks, "status": "FAIL" if failures else "PASS",
		"caption": caption, "sha256": FileAccess.get_sha256(folder + "/print.png")
	}, "  "))
	report.close()
	quit(1 if failures else 0)


func _print_proof(viewport, reader, tag):
	await create_timer(.36).timeout
	reader._scroll(0.)
	await RenderingServer.frame_post_draw
	var proof = viewport.get_texture().get_image()
	verify(proof.save_png(folder + "/proof-" + tag + ".png") == OK, tag + " saved")
