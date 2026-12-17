extends SceneTree
## Check save recovery through the same local table that owns the campaign.
var folder := OS.get_environment("ORISON_SHOWCASE_QA")
var checks := []
var failed := false

func check(ok, label):
	checks.append({"claim":label, "passed":ok})
	print("RECOVERY ", label, " ", ok)
	if not ok:
		failed = true

func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder.trim_suffix("/") + "/"):
		quit(9)
		return
	if FileAccess.file_exists(folder + "/media.zip") and not ProjectSettings.load_resource_pack(folder + "/media.zip"):
		quit(8)
		return
	run.call_deferred()

func fixture(path, content):
	var stream = FileAccess.open(path, FileAccess.WRITE)
	stream.store_string(content)
	stream.close()

func run():
	var table = load("res://showcase/v4/evening.gd")
	var valid = "[party]\nchapter=8\npurse=13\ncases=6\ntour=0\nstock=6\nvisits=63\n"
	var broken = ["", "[party]\nchapter=3\n", "[party]\nchapter=4\npurse=\"lost\"\n", "[other]\nchapter=1\n", "[party]\nfull_checkpoint=true\nchapter=8\npurse=13\n"]
	for i in broken.size():
		var path = "user://broken-%d.cfg" % i
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			quit(9)
			return
		fixture(path, broken[i])
		fixture(path + ".bak", valid)
		var bad = FileAccess.get_sha256(path)
		var good = FileAccess.get_sha256(path + ".bak")
		var t = table.new()
		t.save_path = path
		var preview = t.preview_home()
		check(preview != null and preview.get_value("party", "stock", 0) == 6 and FileAccess.get_sha256(path) == bad, "preview uses backup without writing " + str(i))
		t.start(table.SOLO)
		check(t.state.chapter == 8 and t.state.purse == 13 and t.state.cases == 6 and t.state.stock == 6 and t.state.visits == 63, "restore household " + str(i))
		check(FileAccess.get_sha256(path + ".bak") == good, "backup intact " + str(i))
		check(FileAccess.file_exists(path + ".damaged-" + bad) and FileAccess.get_sha256(path + ".damaged-" + bad) == bad, "damaged bytes saved " + str(i))
		t.remember()
		t.stop()
		check(FileAccess.get_file_as_string(path).contains("full_checkpoint=true"), "write full household marker " + str(i))
		check(FileAccess.get_file_as_string(path + ".bak").contains("purse=13"), "next save keeps valid backup " + str(i))
		t.start(table.SOLO)
		check(t.state.stock == 6 and t.state.purse == 13, "reopen " + str(i))
		t.stop()
	var path = "user://both-bad.cfg"
	fixture(path, broken[1])
	fixture(path + ".bak", broken[3])
	var t = table.new()
	t.save_path = path
	t.start(table.SOLO)
	t.change(3)
	check(t.message == table.SAVE_WARNING, "warn if neither copy works")
	t.stop()
	check(FileAccess.get_file_as_string(path) == broken[1] and FileAccess.get_file_as_string(path + ".bak") == broken[3], "protect both unreadable files")
	var report = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	report.store_string(JSON.stringify({"suite":"v4_damaged_home", "status":"FAIL" if failed else "PASS", "checks":checks}, "  "))
	report.close()
	quit(int(failed))
