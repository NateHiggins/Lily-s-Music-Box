extends RefCounted
## The house during a set. Residents seated in the Harukiya watch the band:
## mostly whoever is singing, now and then another player, now and then the
## person beside them. Some nod on the beat, some sway, some only listen.
## Each listener's habits come from a seed on their id, so the same evening
## plays the same way; nothing here changes a schedule, memory or seat.
const Groove := preload("res://scripts/characters/harukiya_listener_groove.gd")

var feel: RefCounted
var motion: RefCounted
var listeners := {}


## Residents sitting in a Harukiya seat now, by id.
static func collect(world: Node) -> Dictionary:
	var found := {}
	var routes: Variant = world.get("resident_routes") if world != null else null
	if routes is not Dictionary:
		return found
	for id: String in routes:
		var owner: Object = routes[id]
		if not is_instance_valid(owner):
			continue
		var route: Object = owner.get("_bar_route")
		var visit: Object = route.get("visit") if route != null else null
		if visit == null or str(visit.call("phase")) != "occupied" or not str(route.get("_transition")).is_empty():
			continue
		var actor := owner.get("actor") as Node3D
		if is_instance_valid(actor) and actor.is_visible_in_tree():
			found[id] = actor
	return found


func prepare(feel_map: RefCounted, performance: RefCounted) -> void:
	feel = feel_map
	motion = performance


## Take on who is in the house now; let go of anyone who has left.
func refresh(found: Dictionary) -> void:
	for id: String in listeners.keys():
		if not found.has(id) or not is_instance_valid(listeners[id].actor):
			_let_go(id)
	for id: String in found:
		if listeners.has(id):
			continue
		var actor: Node3D = found[id]
		var attention: Node = actor.get("attention")
		if not is_instance_valid(attention) or not is_instance_valid(attention.pipeline):
			continue
		var pipeline: SkeletonModifier3D = attention.pipeline
		var groove := Groove.new()
		groove.name = "ShowGroove"
		if not groove.fit(pipeline.profile):
			continue
		pipeline.get_parent().add_child(groove)
		var random := RandomNumberGenerator.new()
		random.seed = hash("harukiya_listener:" + id)
		listeners[id] = {
			"actor": actor, "attention": attention, "groove": groove, "face": actor.get("cast_body"),
			"window": random.randf_range(3.2, 6.5), "offset": random.randf_range(0.0, 6.0),
			"nod": random.randf_range(0.0, 4.5) if random.randf() < .6 else 0.0,
			"sway": random.randf_range(.8, 2.6) if random.randf() < .55 else random.randf_range(0.0, .5),
			"phase": random.randf_range(-.2, .2), "warmth": random.randf_range(.35, .8),
			"expression": "",
		}


func release() -> void:
	for id: String in listeners.keys():
		_let_go(id)


func _let_go(id: String) -> void:
	var row: Dictionary = listeners[id]
	if is_instance_valid(row.attention):
		row.attention.ensemble_target = null
	if is_instance_valid(row.groove):
		row.groove.queue_free()
	if not str(row.expression).is_empty() and is_instance_valid(row.face) and row.face.has_method("express"):
		row.face.express("neutral", 0.0)
	listeners.erase(id)


## `heads` holds the trio's heads by performer id.
func sample(seconds: float, heads: Dictionary) -> void:
	var level: float = feel.level(seconds)
	var lead := "adela_voss"
	if not motion.phrase("lily", seconds).is_empty() and motion.phrase("adela_voss", seconds).is_empty():
		lead = "lily"
	var ids: Array = listeners.keys()
	ids.sort()
	for id: String in ids:
		var row: Dictionary = listeners[id]
		var actor: Node3D = row.actor
		if not is_instance_valid(actor) or not is_instance_valid(row.attention):
			continue
		var head := _head(row)
		var turn := floori((seconds + float(row.offset)) / float(row.window))
		var roll := float(hash(id + ":" + str(turn)) % 1000) / 1000.0
		var target: Vector3 = heads.get(lead, head + actor.global_basis.z * 3.0)
		var feeling := ["interest", .45]
		if roll >= .64 and roll < .80:
			target = heads.get(["stacy", "lily", "adela_voss"][int(roll * 100.0) % 3], target)
		elif roll >= .80 and roll < .92:
			var other: Variant = _neighbour(id, head)
			if other is Vector3:
				target = other
				feeling = ["amusement", .75]
		elif roll >= .92:
			# A look down at the drink or the table, then back.
			target = head + Vector3(actor.global_basis.z.x, 0.0, actor.global_basis.z.z).normalized() * .6 + Vector3.DOWN * .55
		if feeling[0] == "interest" and level > .55:
			feeling = ["amusement", float(row.warmth) * (.6 + .5 * level)]
		var nod: float = float(row.nod) * (.3 + .7 * level) * (feel.pulse(seconds + float(row.phase) * .3, 4.0) - .35)
		target -= Vector3.UP * maxf(head.distance_to(target), .5) * tan(deg_to_rad(nod))
		row.attention.ensemble_target = target
		var groove: Node = row.groove
		if is_instance_valid(groove):
			groove.sway = float(row.sway) * (.4 + .6 * level) * feel.sway(seconds, float(row.phase))
			groove.rock = float(row.sway) * .6 * (feel.pulse(seconds + float(row.phase) * .3, 3.0) - .3)
		var key := "%s:%.1f" % [feeling[0], float(feeling[1])]
		if key != str(row.expression) and is_instance_valid(row.face) and row.face.has_method("express"):
			row.face.express(str(feeling[0]), float(feeling[1]))
			row.expression = key


func _head(row: Dictionary) -> Vector3:
	var pipeline: Node = row.attention.pipeline if is_instance_valid(row.attention) else null
	if is_instance_valid(pipeline) and int(pipeline.frames) > 0:
		return pipeline.eye_world()
	return (row.actor as Node3D).global_position + Vector3.UP * 1.15


## Listeners' heads in a stable order, for the band to look out at.
func heads() -> Array:
	var ids: Array = listeners.keys()
	ids.sort()
	var result: Array = []
	for id: String in ids:
		if is_instance_valid(listeners[id].actor) and is_instance_valid(listeners[id].attention):
			result.append(_head(listeners[id]))
	return result


func _neighbour(id: String, head: Vector3) -> Variant:
	var best: Variant = null
	var nearest := 1.6
	for other: String in listeners:
		if other == id or not is_instance_valid(listeners[other].actor):
			continue
		if not is_instance_valid(listeners[other].attention):
			continue
		var at: Vector3 = _head(listeners[other])
		var apart := at.distance_to(head)
		if apart < nearest:
			nearest = apart
			best = at
	return best
