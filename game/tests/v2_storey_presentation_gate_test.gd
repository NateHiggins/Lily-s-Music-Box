extends Node
## Cast bodies wholly off the player's storey hold their presentation and
## take it back on return without a pop, a restart or a desync (30 fps order
## "F03 walking margin", 2026-12-01; scripts/building/
## orison_v2_storey_presentation_gate.gd). The player stands in the lobby,
## goes up to the third-floor crossing for three seconds, and comes back.
const Selector := preload("res://scripts/building/building_root_selector.gd")
const LOBBY := Vector3(1.925, 0.02, -3.5)
const F03 := Vector3(8.85, 6.42, -2.65)
const AWAY_S := 3.0
var checks := 0
var failures: Array[String] = []
var world: Node
var player: Node3D
var band: Node
var gate: Node


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("STOREY GATE: " + label)


func _ready() -> void:
	call_deferred("run")


func _stand_at(local: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = (world.adapter.root as Node3D).to_global(local)
	await get_tree().physics_frame
	band.apply_now()
	gate.apply_now()
	await get_tree().process_frame


func _bodies() -> Array:
	var out: Array = []
	for node: Node in get_tree().get_nodes_in_group(&"cast_presentation"):
		if bool(node.get("ready_ok")):
			out.append(node)
	return out


func run() -> void:
	# The matrix's evening (20:00, 10 Nov 1928): the bar is staffed.
	RealityState.persistence_enabled = false
	RealityState.reset_campaign_for_tests()
	CampaignClock.new().configure_date(1928, 11, 10, 20 * 60)
	CampaignTime.set_frozen_for_tests(true)
	GameBoot.settings.weather_network_enabled = false
	world = (load(Selector.scene_path()) as PackedScene).instantiate()
	add_child(world)
	while world.startup_ms <= 0.0 and not world.startup_failed:
		await get_tree().process_frame
	check(not world.startup_failed, "world starts")
	if world.startup_failed:
		_finish(); return
	player = world.player
	player.set_physics_process(false)
	band = world.get_node_or_null("V2StoreyShadowBand")
	gate = world.get_node_or_null("V2StoreyPresentationGate")
	check(band != null and gate != null, "the band and the gate are mounted")
	if band == null or gate == null:
		_finish(); return
	gate.set_process(false)
	for i in 60: await get_tree().process_frame
	var bodies := _bodies()
	check(bodies.size() >= 10, "the cast bodies joined the gate's group (%d)" % bodies.size())

	await _stand_at(LOBBY)
	var lobby_held: Array = bodies.filter(func(b): return b.storey_held)
	print("STOREY GATE: lobby, %d of %d bodies held" % [lobby_held.size(), bodies.size()])
	for b in bodies:
		if b.storey_held: continue
		check(b.face.is_processing() == b._active, "an unheld body's face runs as its presence says: " + b.person_id)

	# One body speaks before the player leaves; a speaking body is never held.
	var speaker = null
	for b in bodies:
		if b._active and b.visible and absf(b.global_position.y - player.global_position.y) > 4.0:
			speaker = b; break
	if speaker != null:
		speaker.speak_untimed(AWAY_S + 2.0)

	var clocks := {}
	for b in bodies: clocks[b] = b._clock
	await _stand_at(F03)
	var held: Array = bodies.filter(func(b): return b.storey_held)
	print("STOREY GATE: third floor, %d of %d bodies held" % [held.size(), bodies.size()])
	for b in bodies:
		print("STOREY GATE:   %-18s y %6.2f active %s held %s" % [b.person_id, b.global_position.y, b._active, b.storey_held])
	check(held.size() >= 3, "bodies off the third floor are held there")
	if speaker != null:
		print("STOREY GATE: %s speaks while the player is away" % speaker.person_id)
		check(not speaker.storey_held, "a speaking body is never held: " + speaker.person_id)
	for b in held:
		if not b._active: continue
		check(not b.face.is_processing() and not b.attention.is_processing() and not b._skirt.active,
				"a held body stops its face, attention and skirt: " + b.person_id)
	var start := Time.get_ticks_usec()
	var elapsed := 0.0
	while elapsed < AWAY_S:
		await get_tree().process_frame
		elapsed = (Time.get_ticks_usec() - start) / 1000000.0
	# A body that was never held is the reference for how much time passed.
	# Every active body's clock runs, held or not: any one is the reference.
	var reference = null
	for b in bodies:
		if b._active and not b.storey_held: reference = b; break
	if reference == null:
		for b in bodies:
			if b._active: reference = b; break
	check(reference != null, "an active body to compare clocks with")
	var passed: float = reference._clock - float(clocks[reference]) if reference != null else 0.0
	for b in held:
		if not b._active or lobby_held.has(b): continue
		var ran: float = b._clock - float(clocks[b])
		check(absf(ran - passed) < 0.05, "a held body's pose clock keeps time: %s %.3f of %.3f s" % [b.person_id, ran, passed])
		check(absf(float(b._held_face_time) - ran) < 0.25, "a held face banks its time: %s %.2f of %.2f s" % [b.person_id, b._held_face_time, ran])
	# The bar's presence still answers the clock while its people are held.
	var cast: Node = world.get_node_or_null("HarukiyaCast")
	if cast == null:
		for n: Node in world.find_children("*", "", true, false):
			if n.get_script() != null and n.get_script().resource_path.ends_with("harukiya_cast.gd"):
				cast = n; break
	if cast != null:
		var before := {}
		for b in bodies: before[b] = b.visible
		cast.refresh_presence()
		var settled := true
		for b in bodies:
			if b.visible != before[b]: settled = false
		check(settled, "Harukiya presence was already current while held")

	# Outside the footprint the view decides: looking at a held body releases
	# it in the same frame, before its pose is written.
	var outside = null
	for b in bodies:
		if b._active and not band.in_footprint(gate.body_box(b)): outside = b; break
	if outside != null:
		gate.set_process(true)
		var camera: Camera3D = player.camera
		camera.look_at(outside.global_position + Vector3.UP * 1.2)
		await get_tree().process_frame
		check(not outside.storey_held, "a body outside the footprint in view is not held: " + outside.person_id)
		camera.look_at(outside.global_position + Vector3.UP * 1.2 + (player.global_position - outside.global_position).slide(Vector3.UP).normalized() * -1.0 + Vector3.UP * 40.0)
		camera.rotation = Vector3(deg_to_rad(80.0), camera.rotation.y, 0.0)
		await get_tree().process_frame
		await get_tree().process_frame
		print("STOREY GATE: %s outside the footprint, camera turned up: held %s" % [outside.person_id, outside.storey_held])
		var was: bool = outside.storey_held
		camera.look_at(outside.global_position + Vector3.UP * 1.2)
		await get_tree().process_frame
		check(not outside.storey_held, "turning to look releases it in one frame: " + outside.person_id)
		camera.rotation = Vector3.ZERO
		gate.set_process(false)
	else:
		print("STOREY GATE: no active body outside the footprint at this hour")
	var held_clocks := {}
	for b in held: held_clocks[b] = b._clock
	await _stand_at(LOBBY)
	for b in held:
		if lobby_held.has(b): continue
		check(not b.storey_held, "back on the storey, the hold is released: " + b.person_id)
		if not b._active: continue
		check(b.face.is_processing() and b.attention.is_processing() and b._skirt.active,
				"released, the face, attention and skirt run again: " + b.person_id)
		check(float(b._held_face_time) == 0.0, "released, the face took its banked time: " + b.person_id)
		check(b._clock >= float(held_clocks[b]), "released, the pose clock carries on: " + b.person_id)
	# Inside the footprint the band alone decides; outside it, the view does.
	for b in bodies:
		if not band.in_footprint(gate.body_box(b)) or b == speaker: continue
		check(b.storey_held == lobby_held.has(b), "the lobby holds the same bodies as before: " + b.person_id)
	gate.set_enabled(false)
	check(_bodies().all(func(b): return not b.storey_held), "a disabled gate hands every body back")
	_finish()


func _finish() -> void:
	print("STOREY GATE: %d checks, %d failed" % [checks, failures.size()])
	for f in failures: print("  FAIL ", f)
	if failures.is_empty(): print("STOREY GATE TEST PASS")
	get_tree().quit(0 if failures.is_empty() else 1)
