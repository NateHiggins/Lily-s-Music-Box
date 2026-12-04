extends Node3D
## The guide-bell critters by the 4B wake bed (slice E3 of the 4B prologue work, order w0457191f3831; Lily's ruling
## p4b_bells: "the inverted bell shaped critters i mean"). Three of the same sessile cells the maintenance guide
## bells use, grown on the 4B floor beside the bed and left standing. They are not a route: the guide-bell director
## never sees them and its behaviour is unchanged.
##
## Touching one rings it. Direct manipulation (RUL-013): a click takes the bell, moving the mouse swings it about its base
## within a bounded swing, and the next click lets go; a bell let go from a real tip springs back through a wobble,
## chimes, and announces `rung`. Presentation only: it saves nothing and owns no game state.

signal rung(index: int, at: Vector3)

const Bell = preload("res://scripts/dream/critters/guide_bell.gd")
## Offsets along the bed's length from the wake side, metres.
const ALONG := [-0.38, 0.02, 0.42]
const OUT_FROM_BED := 1.0
## A tip under this is a nudge, not a ring.
const RING_TIP := 0.15
## The cell bends its stalk toward a heading, so a push swings that heading about the upright.
const MAX_TIP := 1.2
const STIFFNESS := 60.0
const DAMPING := 2.2
## A minor triad, one note per bell.
const PITCHES := [880.0, 1046.5, 1318.5]

var bells: Array[Node3D] = []
var rings := 0
var last_rung := -1
var _bed: Node3D
var _placed := false
var _state: Array[Dictionary] = []
var _held := -1


func setup(world: Node) -> void:
	_bed = world.find_child("4B_wake_bed", true, false) as Node3D


func _physics_process(_delta: float) -> void:
	# Placement needs the floor's colliders, so it waits for the first physics frame with a bed.
	if _placed or not is_instance_valid(_bed):
		return
	_placed = true
	_grow()
	set_physics_process(false)


func _grow() -> void:
	var space := get_world_3d().direct_space_state
	var side := _bed.global_basis.x
	side.y = 0.0
	side = side.normalized()
	var along := _bed.global_basis.z
	along.y = 0.0
	along = along.normalized()
	var floor_y := INF
	var spots: Array[Vector3] = []
	for offset: float in ALONG:
		var probe := _bed.global_position + side * OUT_FROM_BED + along * offset + Vector3.UP * 1.2
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * 3.0))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.8:
			continue
		spots.append(hit.position)
		floor_y = minf(floor_y, float(hit.position.y))
	for i in spots.size():
		# Only the floor: a probe that lands on the bed or a rug edge above it is skipped.
		if spots[i].y > floor_y + 0.03:
			continue
		var bell := Bell.new()
		bell.name = "P4BBell%d" % i
		add_child(bell)
		var toward_bed := _bed.global_position + Vector3.UP * 0.45
		if not bell.start({"owner": self, "position": spots[i], "coordinate": spots[i]}, 0.0, toward_bed, 4100 + i, 1.0):
			bell.queue_free()
			continue
		var target := Area3D.new()
		target.name = "TouchTarget"
		target.collision_layer = 1 << 18
		target.collision_mask = 0
		target.monitoring = false
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.13
		shape.shape = sphere
		shape.position = Vector3.UP * 0.5
		target.add_child(shape)
		bell.add_child(target)
		var chime := AudioStreamPlayer3D.new()
		chime.name = "Chime"
		chime.stream = _chime(float(PITCHES[bells.size() % PITCHES.size()]))
		chime.bus = "World"
		chime.volume_db = -14.0
		chime.max_distance = 9.0
		chime.position = Vector3.UP * 0.5
		bell.add_child(chime)
		var rest := (toward_bed - spots[i]).normalized()
		_state.append({"tip": 0.0, "velocity": 0.0, "axis": Vector3.UP, "rest": rest})
		bells.append(bell)


func _process(delta: float) -> void:
	for i in bells.size():
		var bell := bells[i]
		if not is_instance_valid(bell) or bell.state == Bell.State.CLEARED:
			continue
		var s := _state[i]
		if i != _held:
			s.velocity = float(s.velocity) + (-STIFFNESS * float(s.tip) - DAMPING * float(s.velocity)) * delta
			s.tip = float(s.tip) + float(s.velocity) * delta
		var bent: Vector3 = (s.rest as Vector3).rotated(s.axis, float(s.tip))
		bell.direction_target = bell.global_position + bent
		bell._display_direction = bent


## The grab descriptor for a bell's touch target: a bounded hinge about its base.
func manipulation_target(hit: Dictionary) -> Dictionary:
	for i in bells.size():
		var bell := bells[i]
		if not is_instance_valid(bell) or bell.state == Bell.State.CLEARED or not bell.is_ancestor_of(hit.collider):
			continue
		var s := _state[i]
		return {"owner": self, "part": bell, "frame": bell, "kind": "hinge",
			"axis": func() -> Vector3: return bell.global_basis.inverse() * (s.axis as Vector3),
			"minimum": -MAX_TIP, "maximum": MAX_TIP, "minimum_lever": 0.12,
			"read": func() -> float: return float(s.tip),
			"write": func(value: float) -> void:
				if _held != i: return
				s.tip = clampf(value, -MAX_TIP, MAX_TIP),
			"owns": func() -> bool: return _held == i,
			"begin": func() -> bool:
				if _held >= 0 or RealityState.save_write_blocked: return false
				_held = i
				s.velocity = 0.0
				return true,
			"end": func() -> void:
				_held = -1
				if absf(float(s.tip)) >= RING_TIP: ring(i)}
	return {}


## Ring bell `index`: the chime sounds and `rung` tells whoever is listening (Tardi, in E2). The wobble is the
## stalk springing back from wherever the hand left it.
func ring(index: int) -> void:
	if index < 0 or index >= bells.size() or not is_instance_valid(bells[index]):
		return
	var chime := bells[index].get_node_or_null("Chime") as AudioStreamPlayer3D
	if chime != null:
		chime.play()
	rings += 1
	last_rung = index
	rung.emit(index, bells[index].global_position)


## A small glassy bell: the usual inharmonic bell partials, each with its own decay.
static func _chime(pitch: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 1.8)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var partials := [[1.0, 1.0, 2.4], [2.756, 0.45, 4.0], [5.404, 0.22, 6.5], [8.933, 0.1, 9.0]]
	for n in count:
		var t := float(n) / rate
		var attack := minf(1.0, t / 0.004)
		var v := 0.0
		for p: Array in partials:
			v += float(p[1]) * exp(-t * float(p[2])) * sin(TAU * pitch * float(p[0]) * t)
		bytes.encode_s16(n * 2, roundi(clampf(v * attack * 0.42, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	return wav


func census() -> Dictionary:
	return {"bells": bells.size(), "rings": rings, "last_rung": last_rung,
		"states": bells.map(func(b: Node3D) -> String: return Bell.State.keys()[b.state] if is_instance_valid(b) else "FREED")}
