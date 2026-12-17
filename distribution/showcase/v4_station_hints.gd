extends "v4_walk.gd"


func story_scope():
	return ["v4_station_hints", "Return from the Overlook without conflicting train directions"]


func run():
	var station = load("res://showcase/plaza_local.gd").new()
	var session = {"mode": 1, "SOLO": 1, "state": {"chapter": 4}}
	station.ward = {"v4_streets": true, "row": {"conductor": {"demo": {"table": session}}}}
	var foot = Vector3(29., 0., -4.2)
	var steps = Vector3(36.96, 3.225, 8.79)
	verify("Go up" in station._station_hint(foot), "outbound train invitation")
	verify("first stairs" in station._station_hint(steps), "outbound stairs")
	session.state.chapter = 6
	verify("down" in station._station_hint(steps) and "train" not in station._station_hint(steps), "return downstairs")
	verify("red lantern" in station._station_hint(foot) and "train" not in station._station_hint(foot), "return to Harukiya")
	verify(station._station_hint(Vector3.ZERO).is_empty(), "away from station")
	session.mode = 2
	verify("free train" in station._station_hint(foot), "free travel for shared sessions")
	session.mode = 1
	station.ward = {"v4_streets": false}
	verify("free train" in station._station_hint(foot), "legacy travel")
	station.free()
	_save_checks()
	quit(1 if failures else 0)
