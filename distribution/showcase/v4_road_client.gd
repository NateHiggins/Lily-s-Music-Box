extends SceneTree
## The same packaged club client can join the current or the previous club.
## With radio_fixture.py mark build 73 as "legacy" and 74 as "outer_only".
const Link = preload("res://showcase/v4/club.gd")
const LOOK = [1, 1, 1, 1, 1]
var folder = OS.get_environment("ORISON_SHOWCASE_QA")
var link = Link.new()
var checks = []
var failures = 0


func _initialize():
	if folder.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(folder + "/"):
		quit(9)
		return
	run.call_deferred()


func check(ok, label):
	checks.append({"claim": label, "passed": ok})
	print("ROAD CLIENT ", label, " ", ok)
	if not ok:
		failures += 1


func pump(place, paused, count):
	# Travel while there may still be an outstanding reply from the last place.
	var start = link.latest
	var deadline = Time.get_ticks_msec() + 6000
	while link.net and not link.message and Time.get_ticks_msec() < deadline:
		await process_frame
		var pose = [place, Vector3(-4.2, .08, -179.), 0., false]
		link.step(root.get_process_delta_time(), pose, LOOK, 0., paused)
		if link.latest >= start + count:
			return true
	print("ROAD CLIENT stopped at ", place, " ", link.message)
	return false


func run():
	var legacy = FileAccess.file_exists(folder + "/legacy")
	var main = not legacy and not FileAccess.file_exists(folder + "/outer_only")
	var invite = FileAccess.get_file_as_string(folder + "/invite").strip_edges()
	check(link.connect_club("127.0.0.1", invite) == OK, "private loopback")
	check(await pump("street", false, 8), "steady street replies")
	check(link.seat > 0 and link.orbit_enabled and link.outing.size() == 12, "daily duet intact")
	check(link.traffic.size() == (0 if legacy else 64), "traffic only on current server")
	check(link.avenue_data.size() == (292 if main else 0), "negotiate main avenue")
	var cards = main and not FileAccess.file_exists(folder + "/no_cards")
	check(link.cards_ready == cards, "negotiate card album")
	var moth = cards and not FileAccess.file_exists(folder + "/no_memory")
	check(link.memory_enabled == moth, "negotiate shared Memory")
	var groups = moth and not FileAccess.file_exists(folder + "/no_parlour")
	check(link.parlour_enabled == groups, "negotiate group visits")
	var mail = groups and not FileAccess.file_exists(folder + "/no_post")
	check(link.post_enabled == mail, "negotiate the Postmaster")
	var car = mail and not FileAccess.file_exists(folder + "/no_lift")
	check(link.lift_enabled == car, "negotiate Run the Car")
	var seat = link.seat
	for visit in [["street", true], ["arcade", false], ["street", false],
			["flat", false], ["street", false]]:
		if failures:
			break
		var street = visit[0] == "street" and not visit[1] and not legacy
		var name_tag = visit[0] + (" paused" if visit[1] else "")
		check(await pump(visit[0], visit[1], 5), name_tag + " keeps receiving")
		check(link.traffic.size() == (64 if street else 0) and (link.traffic_at >= 0.) == street,
			name_tag + " has the right road state")
		check(link.avenue_data.size() == (292 if main and street else 0),
			name_tag + " has the right avenue state")
		check(link.seat == seat and link.outing.size() == 12, name_tag + " keeps its seat and card")
	link.stop()
	check(not link.memory_enabled and not link.memory_opening, "leave clears Memory")
	check(not link.parlour_enabled, "leave clears group visits")
	check(not link.post_enabled and not link.post_opening, "leave clears the mail counter")
	check(not link.lift_enabled and not link.lift_opening, "leave clears the lift")
	check(not link.cards_ready and link.card_counts.is_empty(), "leave clears private cards")
	check(link.avenue_data.is_empty(), "leave clears main avenue")
	check(link.traffic.is_empty() and link.traffic_at < 0., "leave clears road state")
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"schema_version": 2, "kind": "runtime_contract", "selector": "v4",
		"production_runtime": false, "suite": "v4_road_client",
		"scope": "Real club connection. Scripted poses. No city rendered.",
		"legacy": legacy, "checks": checks, "status": "FAIL" if failures else "PASS",
		"source": {"probe": FileAccess.get_sha256(get_script().resource_path)}
	}, "  "))
	file.close()
	quit(1 if failures else 0)
