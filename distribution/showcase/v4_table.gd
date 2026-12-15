extends SceneTree
const Table = preload("res://showcase/v4/evening.gd")
var a = Table.new()
var b = Table.new()
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var checks = []
var failures = 0
var pose = ["street", Vector3.ZERO, 0., false, false, 0]
var other = pose.duplicate()
var port = 32415


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	start.call_deferred()


func check(ok, label):
	checks.append({"claim": label, "passed": ok})
	print("V4 ", label, " ", ok)
	if not ok:
		failures += 1


func pump(n = 30):
	for i in n:
		a.step(.018, pose)
		b.step(.018, other)
		OS.delay_msec(2)


func tap(player):
	player.action = true
	pump()


func spot(zone):
	pose[0] = zone
	other[0] = zone
	pump()


func chapter(index):
	check(a.state == b.state and a.state.chapter == index, "replicated chapter " + str(index))


func start():
	check(load("res://showcase/v4/world.gd").can_instantiate(), "v4 scene script")
	a.anchors = {"bottle": Vector3.ZERO, "till": Vector3.ONE}
	check(a.start(Table.HOST, "", port, "127.0.0.1") == OK, "private server")
	check(b.start(Table.GUEST, "127.0.0.1", port) == OK, "guest")
	pump(70)
	check(
		a.connected and b.connected and a.packet_count > 0 and b.packet_count > 0,
		"two ENet endpoints"
	)
	pose[3] = true
	pump()
	check(b.players[0] == pose, "wave and pose")
	tap(b)
	chapter(0)
	spot("shop")
	tap(b)
	chapter(1)
	pose[1] = Vector3(5, 0, 0)
	tap(b)
	chapter(1)
	pose[1] = Vector3.ZERO
	pump()
	tap(b)
	check(a.state.owner == 0, "pass quart to host")
	tap(b)
	chapter(2)
	tap(a)
	chapter(3)
	check(b.state.purse == 5, "nickel paid once")
	spot("arcade")
	tap(b)
	check(a.state.beat == 0, "reject wrong turn")
	for i in 6:
		tap(a if i % 2 == 0 else b)
	chapter(4)
	check(b.state.purse == 4, "shared arcade fare")
	b.stop()
	pump(65)
	check(not a.connected, "lost guest")
	b.start(Table.GUEST, "127.0.0.1", port)
	pump(75)
	check(a.connected and b.connected and a.state == b.state, "guest returns")
	spot("overlook")
	tap(b)
	chapter(5)
	tap(a)
	chapter(5)
	other[4] = true
	tap(b)
	chapter(6)
	spot("bar")
	tap(a)
	chapter(6)
	tap(b)
	check(b.state.chapter == 7, "mutual dance invitation")
	pump(920)
	for id in Table.DREAM:
		tap(a if id == 0 else b)
	chapter(8)
	pose[5] = 6
	other[5] = 2
	pump()
	check(b.state.cases == 2, "both players must resolve cases")
	other[5] = 6
	pump()
	check(a.state.purse == 25 and b.state.cases == 6, "six cases")
	a.anchors.box = Vector3.ZERO
	spot("orison")
	tap(b)
	check(b.state.stock == 0, "guest cannot spend host funds")
	for i in 7:
		tap(a)
	check(a.state.purse == 13 and b.state.stock == 6, "furnishings capped and synchronised")
	a.stop()
	b.stop()
	a.start(Table.SOLO)
	check(
		a.state.chapter == 8 and a.state.purse == 13 and a.state.stock == 6,
		"private profile recovery"
	)
	spot("street")
	tap(a)
	check(a.state.chapter == 0, "repeatable")
	spot("shop")
	tap(a)
	tap(a)
	check(a.state.chapter == 3, "solo delivery")
	a.stop()
	var out = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	out.store_string(
		JSON.stringify(
			{
				"schema_version": 2,
				"kind": "runtime_contract",
				"selector": "v4",
				"production_runtime": false,
				"suite": "v4_table",
				"scope": "Local ENet peers, scripted positions",
				"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
				"checks": checks,
				"status": "FAIL" if failures else "PASS"
			},
			"  "
		)
	)
	out.close()
	quit(failures)
