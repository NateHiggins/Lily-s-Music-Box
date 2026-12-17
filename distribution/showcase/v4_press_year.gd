extends SceneTree
## Full packed year, not a campaign or city session. Read each date through
## the stand and shape both editions through the same hand-held reader.
const WEEK = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const EXTRA = "1929-10-24"
const EXPECTED = {
	"dates": 365, "releases": 730, "issues": 730, "leaves": 1512, "editorials": 53,
	"backs_with_copy": 60, "supplements": 52, "sunday_images": 208, "extras": 1,
	"strips": 52, "puzzles": 12, "fronts": 87, "prints": 11, "cards": 22, "serials": 49
}
var folder = OS.get_environment("ORISON_SHOWCASE_QA").replace("\\", "/").trim_suffix("/")
var counts = {}
var checks = []
var errors = []
var pictures = []
var desk
var reader
var tag = ""


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	if FileAccess.file_exists(folder + "/media.zip"):
		if not ProjectSettings.load_resource_pack(folder + "/media.zip"):
			quit(8)
			return
	run.call_deferred()


func run():
	var started = Time.get_ticks_msec()
	desk = load("res://showcase/v4/news_desk.gd").new()
	reader = desk.reader
	# Leave the world-bound desk out of tree. Its two lookup methods need
	# only the shipped data. Its existing reader uses the actual root size.
	root.add_child(reader)
	await process_frame
	for key in EXPECTED:
		counts[key] = 0
	var first = Time.get_unix_time_from_datetime_string("1928-11-10")
	var yesterday = ""
	for i in 365:
		var stamp = first + 86400 * i
		var day = Time.get_date_string_from_unix_time(stamp)
		var weekday = WEEK[Time.get_date_dict_from_unix_time(stamp).weekday]
		var row = desk._edition(day)
		tag = day
		if row.get("date") != day or row.get("weekday") != weekday:
			_problem("missing date or wrong weekday")
			continue
		counts.dates += 1
		for paper in ["record", "speaker"]:
			tag = day + " " + paper
			_release(paper, day, yesterday)
			if not row.get(paper) or not reader.open_issue(paper, day, row):
				_problem("issue unavailable")
				continue
			counts.issues += 1
			var pages = 3 if weekday == "Sunday" and paper == "speaker" else 2
			if reader.page_count() != pages or reader.paper_id != paper or reader.date != day:
				_problem("identity or page count")
			for leaf in pages:
				if leaf > 0:
					reader._flip(1)
				_leaf(paper, row, leaf)
				if leaf == 1 and (reader._extras.get("features", {}).get("image", "").begins_with("res://data/newspapers/plates/") or paper == "speaker" and day in ["1928-11-15","1929-01-08","1929-03-15","1929-03-26","1929-09-19","1928-11-10","1928-12-01","1928-12-25"]):
					await _proof("press-"+paper+"-"+day)
				if leaf == 1 and paper == "speaker" and day in ["1928-11-11","1928-12-01","1928-12-24"]:
					for run_item in reader._runs:
						if run_item[0] is Dictionary:
							reader._scroll(run_item[1].position.y-80.)
							await _proof("insert-"+day)
							break
				if paper == "record" and day == EXTRA and leaf == 0:
					await _proof("record-extra")
				if paper == "speaker" and day == "1928-12-23" and leaf == 2:
					await _proof("speaker-sunday")
				if paper == "speaker" and day == "1928-11-10" and leaf == 0:
					reader._scroll(reader.max_scroll)
					await _proof("speaker-editorial")
				if paper == "record" and day == "1929-05-24" and leaf == 1:
					await _proof("record-fremont")
			reader.close_issue()
		yesterday = day
		if i % 28 == 27:
			# Let the renderer release discarded image and shaped text resources.
			await process_frame
			print("PRESS YEAR ", day, " issues ", counts.issues, " errors ", errors.size())
		if errors.size() >= 16:
			break
	for key in EXPECTED:
		_check("%s = %d" % [key, EXPECTED[key]], counts[key] == EXPECTED[key])
	_check("before first and after final publication",
		desk.issue_at("record", "1928-11-09", 1439) == ""
		and desk.issue_at("speaker", "1929-11-10", 0) == "1929-11-09")
	_check("all release boundaries, headers, text and Sunday plates", errors.is_empty())
	reader.free()
	desk.stands.free()
	desk.free()
	_finish(Time.get_ticks_msec() - started)


func _release(paper, day, yesterday):
	var minute = 360 if paper == "record" else 1020
	if paper == "record" and day == EXTRA:
		minute = 13 * 60 + 45
		counts.extras += 1
	if desk.issue_at(paper, day, minute - 1) != yesterday:
		_problem("wrong edition before publication")
	elif desk.issue_at(paper, day, minute) != day or desk.issue_at(paper, day, 1439) != day:
		_problem("missing on release or at end of day")
	else:
		counts.releases += 1


func _leaf(paper, row, leaf):
	if not reader.is_open() or reader.page_index != leaf or reader._runs.is_empty():
		_problem("empty layout on leaf " + str(leaf))
		return
	var text = reader.page_text
	var title = "The Borough Record" if paper == "record" else "THE LOUD SPEAKER"
	var edition = "Morning" if paper == "record" else "Evening"
	if not text.begins_with(title + "\n") or (edition.to_upper() + " EDITION") not in text:
		_problem("masthead missing on leaf " + str(leaf))
	if row.weekday not in text or row.date.left(4) not in text or reader._stamp not in text:
		_problem("printed date missing")
	var issue = row[paper]
	if leaf == 0:
		if reader._extras.has("fronts"):
			counts.fronts += 1
			_require(reader._extras.fronts, ["caption"])
		_require(issue, ["ear", "wire"])
		_require(issue.get("lead", {}), ["headline", "deck", "body"])
		_columns(issue, 3)
		if paper == "speaker" and row.weekday == "Saturday":
			_require(issue.get("editorial", {}), ["headline", "body"])
			if "The Editor's Chair" not in text or "Barnaby Grail, Editor" not in text:
				_problem("missing editorial heading")
			counts.editorials += 1
	elif leaf == 1:
		for field in ["inkwell","inkaffairs","serial","serialnote","recipe","interview","tuckin","letter","tradeslip","map"]:
			if issue.has(field):
				_require(issue[field], ["body"])
		if issue.has("serial"):
			counts.serials += 1
		if issue.has("card"):
			_require(issue.card, ["title"])
			counts.cards += 1
		if issue.has("strip"):
			counts.strips += 1
			if reader._runs.filter(func(r):return r[0] is Dictionary and r[0].has("marks")).size() != 3:
				_problem("strip layout")
		if issue.has("crossword"):
			counts.puzzles += 1
			_require(issue.crossword, ["solution"])
			if not reader._runs.any(func(r):return r[0] is Dictionary and r[0].has("grid")):
				_problem("puzzle layout")
		var photo = reader._extras.get("features", {})
		if photo.get("image","").begins_with("res://data/newspapers/plates/"):
			counts.prints += 1
			_require(photo, ["caption"])
			if not reader._runs.any(func(r):return r[0] is ImageTexture):
				_problem("missing print")
		if issue.has("back"):
			_columns(issue.back, 4)
			_require(issue.back, ["foot"])
			counts.backs_with_copy += 1
		if "Advertisements" not in text or text.length() < 500:
			_problem("no advertising copy")
	else:
		_sunday(text)
	counts.leaves += 1


func _require(article, fields):
	for key in fields:
		var value = article.get(key)
		if not value is String or value.is_empty() or value not in reader.page_text:
			_problem("unprinted " + key)


func _columns(article, expected):
	var stories = article.get("columns", [])
	if stories.size() != expected:
		_problem("column count")
	for story in stories:
		_require(story, ["headline", "body"])


func _sunday(text):
	var art = reader._extras.get("sections", {}).get("pictures", [])
	if "Sunday Picture Section" not in text or art.size() != 4:
		_problem("Sunday picture count")
	var textures = []
	for run in reader._runs:
		if run[0] is Texture2D and run[0].get_width() > 0 and run[1].has_area():
			textures.append(run[0].resource_path)
	for card in art:
		_require(card, ["caption"])
		if card.image not in textures:
			_problem("missing Sunday plate " + card.image)
		else:
			counts.sunday_images += 1
	counts.supplements += 1


func _proof(label):
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var shot = root.get_texture().get_image()
	if not shot or shot.is_empty() or shot.save_jpg(folder + "/" + label + ".jpg", .96) != OK:
		_problem("draw " + label)
	else:
		pictures.append(label)


func _problem(message):
	if errors.size() < 16:
		errors.append(tag + " " + message)
		print("PRESS YEAR ERROR ", errors.back())


func _check(claim, result):
	checks.append({"claim": claim, "passed": result})
	print("SHOWCASE CHECK ", claim, " ", result)


func _finish(elapsed):
	var ok = checks.all(func(item): return item.passed)
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	if not receipt:
		quit(1)
		return
	var pack = OS.get_executable_path().get_base_dir() + "/Orison.pck"
	receipt.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_press_year",
		"scope": "Packaged date lookup and page layout. Only named examples read back from GPU.",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path),
			"pack": FileAccess.get_sha256(pack)},
		"counts": counts, "pictures": pictures, "errors": errors, "checks": checks,
		"elapsed_ms": elapsed, "status": "PASS" if ok else "FAIL"
	}, "  "))
	receipt.close()
	quit(0 if ok else 1)
