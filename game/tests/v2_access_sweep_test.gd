extends Node
## The access sweep: every lead in tree order, in the V2 world, at its hour.
## For each lead the real loop jumps the calendar, the clock is run to the
## lead's hour, and the test asks the installed world what a player would meet:
## is the flat's own entry door passable (unlocked, the player's key, or a
## tenant of the flat at home to answer the knock), does each object the lead
## names answer the hand from inside the flat, and does the evidence come to
## rest within standing reach. The evidence is then taken, carried home,
## pinned and strung, so the next lead opens as it does in play.
##
## The player stands at each lead's objects rather than walking there: the
## stair and corridor walks are the route suites' work. Writes access.json to
## SHOT_DIR when set. Diagnostic only; it certifies no art or pacing.
const State := preload("res://scripts/game/prologue_state.gd")
const Loop := preload("res://scripts/game/temporal_loop.gd")
const ORDER: Array[String] = ["tea", "friday", "stairs", "notebook", "button", "drain",
		"drama", "bench", "duplicate", "plate", "box"]
## Standing reach: an object or a card the hand can take from the floor of its room.
const REACH_LOW := -0.05
const REACH_HIGH := 2.0
const STOREY := 3.2
const SETTLE_FRAMES := 90

var _fails := 0
var _checks := 0
var world: Node3D
var loop: Node
var stage: Node3D
var clock: CampaignClock
var _feet := Vector3.ZERO
var _look := Vector3.ZERO
var _pinned := false
var report := {"leads": []}


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_fails += 1
		print("  [FAIL] ", label)
	return ok


func _frames(count: int) -> void:
	for index in count:
		await get_tree().process_frame


func _settle(node: Node) -> void:
	var began := Time.get_ticks_msec()
	var quiet := 0
	while (quiet < 60 or not node.can_process()) and Time.get_ticks_msec() - began < 90000:
		var before := Time.get_ticks_msec()
		await get_tree().process_frame
		quiet = quiet + 1 if Time.get_ticks_msec() - before < 250 else 0


func _process(_delta: float) -> void:
	if not _pinned or world == null or not is_instance_valid(world.player):
		return
	world.player.global_position = _feet
	if _look.distance_to(_feet + Vector3.UP * 1.6) > 0.05:
		world.player.camera.look_at(_look)


## Work a grip as the hand does: take hold, carry it the whole way, let go.
func _carry(grip: Node) -> bool:
	var hold: Dictionary = grip.grip()
	if hold.is_empty() or not bool(hold.begin.call()):
		return false
	var steps := 8
	for index in steps:
		hold.write.call(float(hold.maximum) * float(index + 1) / float(steps))
	hold.end.call()
	return true


## Height of a point over the floor of its storey.
func _height(point: Vector3) -> float:
	return point.y - floorf((point.y + 0.05) / STOREY) * STOREY


func _within_reach(point: Vector3) -> bool:
	var height := _height(point)
	return height >= REACH_LOW and height <= REACH_HIGH


## What stood in the way the last time no standing place was found.
var _blockers: Dictionary = {}

## A clear standing place inside `place` beside `target`, or null.
func _stand_beside(target: Vector3, place: String) -> Variant:
	_blockers.clear()
	var floor_y := floorf((target.y + 0.05) / STOREY) * STOREY
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.5
	for radius: float in [0.7, 0.9, 1.1, 1.4, 1.7, 2.0]:
		for turn in 12:
			var angle := TAU * float(turn) / 12.0
			var feet := Vector3(target.x + cos(angle) * radius, floor_y, target.z + sin(angle) * radius)
			if world.unit_at_world(feet + Vector3.UP * 0.1) != place:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.collision_mask = 1
			query.transform.origin = feet + Vector3.UP * 1.0
			query.exclude = [world.player.get_rid()]
			var hits := space.intersect_shape(query, 1)
			if hits.is_empty():
				return feet
			var collider: Variant = hits[0].get("collider")
			var name := str((collider as Node).get_path()) if collider is Node else str(collider)
			_blockers[name] = int(_blockers.get(name, 0)) + 1
	return null


## The flat's own entry doors: installed apartment entries whose unit is `place`.
func _entry_doors(place: String) -> Array:
	var doors: Array = []
	for door: Node in get_tree().get_nodes_in_group("apartment_doors"):
		if door is DoorProp and DoorKeyring.unit_for(door) == place:
			doors.append(door)
	return doors


## Tenants of `place` and where each one is standing now.
func _tenants(place: String) -> Dictionary:
	var found := {}
	var homes: Dictionary = DoorKeyring.residents()
	for resident: String in world.resident_routes:
		if str(homes.get(resident, "")) != place:
			continue
		var route: Node = world.resident_routes[resident]
		var actor: Variant = route.get("actor")
		found[resident] = world.unit_at_world((actor as Node3D).global_position + Vector3.UP * 0.1) \
				if actor is Node3D and is_instance_valid(actor) and (actor as Node3D).is_visible_in_tree() else "(absent)"
	return found


func _ready() -> void:
	process_priority = 1000
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	world = (load("res://scenes/building/orison_v2_runtime.tscn") as PackedScene).instantiate()
	add_child(world)
	while not world.startup_failed and world.startup_ms <= 0.0:
		await get_tree().process_frame
	_check(not world.startup_failed, "the V2 world starts")
	loop = world.get("temporal_loop")
	stage = world.get("loop_stage")
	if not _check(loop != null and stage != null, "V2 composes the loop and its stage"):
		_finish()
		return
	await _settle(stage)
	_check(stage.errors.is_empty(), "every lead could be staged (%s)" % str(stage.errors))

	# The campaign's historical year, as the prologue hands it over.
	clock = world.campaign_clock
	var opening := State.request_skip(State.initial())
	for index in State.PHASES.size() - 1:
		var phase: String = State.PHASES[index]
		if phase == "companion_crossing":
			opening = State.applied(opening, "companion_materialized")
		if phase == "temporal_command":
			opening = State.with_target(opening, {"utc_unix_seconds": 1856345696, "local_bias_minutes": -300, "local_zone": "Test"})
		if phase == "temporal_synchronization":
			break
		opening = State.advance(opening, State.PHASES[index + 1])
	RealityState.data.prologue = opening
	_check(clock.bind_state() and clock.apply_prologue_destination(), "the prologue hands over the year")
	world.player.set_physics_process(false)
	var companion: Variant = world.get("service_set_carrier")
	if companion is Node3D:
		(companion as Node3D).visible = false
	# Fares are proved by the loop suites; here the bank simply covers them.
	loop.ledger().bank_cents = 50000

	for anchor_id: String in ORDER:
		if not await _sweep(anchor_id):
			break
	_check(loop.unlocked().has("box") and loop.on_wall().size() >= ORDER.size(),
			"the tree was walked to the end (%d on the wall)" % loop.on_wall().size())
	_finish()


func _sweep(anchor_id: String) -> bool:
	var anchor: Dictionary = loop.table.anchors[anchor_id]
	var place := str(anchor.place)
	var row := {"anchor": anchor_id, "place": place, "date": str(anchor.date)}
	report.leads.append(row)
	if not _check(anchor_id in loop.unlocked(), "%s: opens from the wall in tree order" % anchor_id):
		return false
	if not _check(bool(loop.jump(anchor_id).ok), "%s: the jump" % anchor_id):
		return false
	await _frames(5)

	# Run the clock to the lead's hour: every leading wait is the lead's own.
	print("ACCESS SWEEP: ", anchor_id, " at ", clock.minute_of_day())
	for guard in 4:
		var step: Dictionary = loop.current_step()
		if step.is_empty() or str(step.kind) != "after":
			break
		var wait := _wait_for(anchor_id, str(step.time))
		var moved := true
		if wait > 0.0:
			moved = clock.advance_to(clock.elapsed_minutes() + wait + 0.5)
		loop.observe("")
		await _frames(2)
		_check(moved and loop.current_step() != step, "%s: the clock runs to %s (now %.1f, %.1f loop minutes)" % [anchor_id, str(step.time), clock.minute_of_day(), loop.loop_minutes()])
	row.hour = clock.minute_of_day()
	await _frames(SETTLE_FRAMES)

	# The flat's door at that hour.
	var is_flat: bool = place in DoorKeyring.residents().values()
	row.flat = is_flat
	if is_flat:
		var doors := _entry_doors(place)
		var tenants := _tenants(place)
		var home: bool = tenants.values().has(place)
		row.tenants = tenants
		row.doors = []
		_check(not doors.is_empty(), "%s: %s has an installed entry door" % [anchor_id, place])
		for door: DoorProp in doors:
			var key: bool = DoorKeyring.player_has_key(door)
			row.doors.append({"id": DoorKeyring.identity(door), "leaf": door.leaf_state, "key": key, "tenant_home": home})
			_check(door.leaf_state != "locked" or key or home,
					"%s: %s's door %s is passable at %s (leaf %s, key %s, tenants %s)"
					% [anchor_id, place, DoorKeyring.identity(door), str(row.hour), door.leaf_state, str(key), str(tenants)])

	# Each object the lead names, from inside the room.
	row.objects = []
	var first := true
	for guard in 16:
		var step: Dictionary = loop.current_step()
		if step.is_empty():
			break
		match str(step.kind):
			"at":
				loop.observe(str(step.unit))
			"after":
				var wait := _wait_for(anchor_id, str(step.time))
				if wait > 0.0:
					clock.advance_to(clock.elapsed_minutes() + wait + 0.5)
				loop.observe("")
			"flag":
				RealityState.grant_knowledge(str(step.flag))
				loop.observe("")
			"shift":
				var object_id := str(step.object)
				var grip: Node = stage.grips.get(object_id)
				var record := {"object": object_id}
				row.objects.append(record)
				if not _check(grip != null and is_instance_valid(grip.part), "%s: %s is installed" % [anchor_id, object_id]):
					loop.report_shift(object_id)
					continue
				var rest: Vector3 = grip.part.global_position
				record.height = snappedf(_height(rest), 0.01)
				_check(_within_reach(rest), "%s: %s is within standing reach (%.2f m)" % [anchor_id, object_id, _height(rest)])
				var feet: Variant = _stand_beside(rest, place)
				record.stand = feet != null
				if feet == null:
					record.blockers = _blockers.duplicate()
				if _check(feet != null, "%s: there is a clear place to stand in %s beside %s" % [anchor_id, place, object_id]):
					_feet = feet
					_look = rest
					_pinned = true
					await _frames(20 if first else 4)
					first = false
					if world.player_unit() == place and loop.current_step().get("kind") == "at":
						loop.observe(place)
				var answered: bool = not grip.grip().is_empty()
				record.answers = answered
				_check(answered, "%s: %s answers the hand at its step" % [anchor_id, object_id])
				if not (answered and _carry(grip)):
					loop.report_shift(object_id)
				await _frames(4)
	_pinned = false
	_check(loop.clue_ready(), "%s: every step is done and the evidence is ready" % anchor_id)

	# The evidence comes to rest within reach.
	var clue := str(loop.clue_of(anchor_id).id)
	var card: Variant = stage.cards.get(clue)
	if _check(card is Node3D and (card as Node3D).visible, "%s: the evidence %s lies in view" % [anchor_id, clue]):
		var at: Vector3 = (card as Node3D).global_position
		row.evidence_height = snappedf(_height(at), 0.01)
		_check(_within_reach(at), "%s: the evidence %s is within standing reach (%.2f m)" % [anchor_id, clue, _height(at)])

	# Take it home, pin it, file it and string the wall, as play does.
	var got: Dictionary = loop.take_clue()
	var home: Dictionary = loop.go_home()
	if not loop.wall_cleared():
		# The wall is an ordinary wall first: her household papers come down by hand.
		var face: Vector3 = stage._wall_frame.origin
		_feet = Vector3(face.x, face.y - 1.45, face.z) + stage._wall_frame.basis.z * 1.5
		_look = face
		_pinned = true
		await _frames(10)
		for cover_id: String in stage.covers:
			_carry((stage.covers[cover_id] as Node3D).get_meta("grip"))
		await _frames(4)
		_pinned = false
		_check(loop.wall_cleared(), "the household papers come down from the 4B wall by hand")
	var put: Dictionary = loop.pin_next()
	if not (bool(got.ok) and bool(home.ok) and bool(put.ok)):
		print("  %s: take %s, home %s, pin %s" % [anchor_id, str(got), str(home), str(put)])
	_file_all()
	_join_all()
	row.evidence = clue
	return _check(bool(got.ok) and bool(home.ok) and bool(put.ok), "%s: the evidence is taken, carried home and pinned" % anchor_id)


## Minutes still to run before an "after" step passes, counted as the loop counts
## them: from the anchor's own start to the hour, against the minutes this run has had.
func _wait_for(anchor_id: String, time: String) -> float:
	var began := float(Loop._minute_of(str(loop.table.anchors[anchor_id].start)))
	return fposmod(float(Loop._minute_of(time)) - began, float(CampaignClock.MINUTES_PER_DAY)) - loop.loop_minutes()


func _file_all() -> void:
	for item_id: String in loop.on_wall():
		loop.file_date(item_id, loop.item_day(item_id))
		loop.file_place(item_id, loop.item_where(item_id))


func _join_all() -> void:
	_file_all()
	for guard in 6:
		var loose: Dictionary = loop.open_deduction()
		if loose.is_empty():
			return
		for index in range(1, (loose.needs as Array).size()):
			loop.link(str(loose.needs[index - 1]), str(loose.needs[index]))


func _finish() -> void:
	report.checks = _checks
	report.failures = _fails
	var directory := OS.get_environment("SHOT_DIR")
	if not directory.is_empty():
		DirAccess.make_dir_recursive_absolute(directory)
		var file := FileAccess.open(directory.path_join("access.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "\t"))
			file.close()
	for row: Dictionary in report.leads:
		print("ACCESS ROW: ", JSON.stringify(row))
	print("ACCESS SWEEP RESULT: %d checks / %d failures" % [_checks, _fails])
	get_tree().quit(0 if _fails == 0 else 1)
