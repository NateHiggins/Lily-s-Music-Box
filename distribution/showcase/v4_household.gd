extends SceneTree
## Local files under an isolated QA profile, two ENet endpoints and scripted poses.
const Table = preload("res://showcase/v4/evening.gd")
const HOME = "user://owner.cfg"
const NEXT = "user://neighbour.cfg"
const GAP = "user://interrupted.cfg"
const PORT = 32453
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failed = false
var owner = Table.new()
var other = Table.new()
var pose = ["street", Vector3.ZERO, 0., false, false, 2]


func _initialize():
	var root_path = OS.get_user_data_dir().replace("\\", "/")
	if folder.is_empty() or not root_path.begins_with(folder.trim_suffix("/") + "/"):
		quit(9)
		return
	for path in [HOME, NEXT, GAP]:
		for suffix in ["", ".tmp", ".bak"]:
			var file = path + suffix
			if FileAccess.file_exists(file) or DirAccess.dir_exists_absolute(file):
				quit(9)
				return
	run.call_deferred()


func check(ok, label):
	print("V4 HOUSEHOLD ", label, " ", ok)
	checks.append({"claim": label, "passed": ok})
	if not ok:
		failed = true


func write_fixture(path, chapter, purse):
	var old = ConfigFile.new()
	old.set_value("party", "chapter", chapter)
	old.set_value("party", "purse", purse)
	check(old.save(path) == OK, "legacy fixture " + path)


func disk(path, chapter, purse):
	var cfg = ConfigFile.new()
	return (
		cfg.load(path) == OK
		and cfg.get_value("party", "chapter", -1) == chapter
		and cfg.get_value("party", "purse", -1) == purse
	)


func retry():
	owner.save_path = HOME
	write_fixture(HOME, 8, 7)
	var before = FileAccess.get_sha256(HOME)
	write_fixture(HOME + ".tmp", 3, 40)
	check(owner.start(Table.SOLO) == OK and owner.state.purse == 7, "ignore abandoned staging file")
	check(owner.state.cases == 0 and owner.state.stock == 0, "defaults for older saves")
	check(DirAccess.make_dir_absolute(HOME + ".bak") == OK, "block backup after staging")
	owner.step(.02, pose)
	check(owner.message == Table.SAVE_WARNING and owner.state.purse == 13, "save warning")
	check(disk(HOME + ".tmp", 8, 13), "new generation staged")
	check(DirAccess.remove_absolute(HOME + ".bak") == OK, "release backup path")
	owner.step(2.95, pose)
	check(FileAccess.get_sha256(HOME) == before, "prior file intact during retry delay")
	owner.step(.1, pose)
	check(owner.message == "" and disk(HOME, 8, 13), "retry commits exactly once")
	check(FileAccess.get_sha256(HOME + ".bak") == before, "previous bytes preserved")
	check(not FileAccess.file_exists(HOME + ".tmp"), "no staging file after promotion")


func visit():
	var before = FileAccess.get_sha256(HOME)
	check(DirAccess.make_dir_absolute(HOME + ".tmp") == OK, "block staging")
	for total in [3, 4]:
		pose[5] = total
		owner.step(.02, pose)
	check(owner.state.purse == 19 and owner.state.cases == 4, "two newer case awards")
	other.save_path = NEXT
	check(other.start(Table.HOST, "", PORT, "127.0.0.1") == OK, "open local host")
	other.state.purse = 25
	other.change(4)
	check(disk(NEXT, 4, 25), "host writes its own file")
	var status = owner.start(Table.GUEST, "127.0.0.1", PORT, "*", other.invite)
	check(status == OK, "switch to guest during write failure")
	check(DirAccess.remove_absolute(HOME + ".tmp") == OK, "release staging path")
	for i in 215:
		owner.step(.02, pose)
		other.step(.02, pose)
		OS.delay_msec(2)
	check(owner.connected and owner.state.purse == 25, "borrowed host checkpoint over ENet")
	owner.remember()
	check(FileAccess.get_sha256(HOME) == before, "guest cannot overwrite own home")
	owner.start(Table.SOLO)
	check(owner.state.purse == 19 and owner.state.chapter == 8, "latest local progress retained")
	owner.step(.05, pose)
	check(disk(HOME, 8, 19) and disk(NEXT, 4, 25), "separate local and host homes")
	owner.stop()
	other.stop()
	var restored = Table.new()
	restored.save_path = HOME
	restored.start(Table.SOLO)
	restored.step(.01, pose)
	check(restored.state.cases == 4 and restored.state.purse == 19, "no duplicate after restart")
	restored.stop()


func recovery():
	write_fixture(GAP + ".bak", 4, 6)
	write_fixture(GAP + ".tmp", 5, 30)
	var table = Table.new()
	table.save_path = GAP
	table.start(Table.SOLO)
	check(table.state.chapter == 4 and table.state.purse == 6, "recover committed backup")
	check(disk(GAP, 4, 6) and disk(GAP + ".bak", 4, 6), "repair primary without losing backup")
	table.stop()


func run():
	retry()
	if not failed:
		visit()
	if not failed:
		recovery()
	var report = {
		"schema_version": 2,
		"kind": "runtime_contract",
		"selector": "v4",
		"production_runtime": false,
		"suite": "v4_household",
		"scope": "Isolated profile, local ENet, blocked paths and staged interrupted files",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
		"checks": checks,
		"status": "FAIL" if failed else "PASS"
	}
	var receipt = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	receipt.store_string(JSON.stringify(report, "  "))
	receipt.close()
	quit(int(failed))
