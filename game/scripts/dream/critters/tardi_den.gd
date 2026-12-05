extends RefCounted
## Tardi under the 4B bed (slice E2 of the 4B prologue work, order w0457191f3831; Lily's ruling p4b_tardi_behaviour:
## "Peeks out after you wake, ducks back when you look, then comes out to the bells when you ring one").
##
## Only while the prologue is open and only when the 4B bell patch is mounted: Tardi is born under the bed instead of
## beside the player. Once you are awake it creeps to the bed's edge and peeks at you; when you look straight at it, it
## startles and scuttles back under; a while later it tries again. Ringing one of the patch's bells brings it out to
## that bell. It reacts there, and then it is the ordinary companion again. The den also lets go when the prologue
## ends. Presentation only: it steers the private percept the companion already owns and saves nothing. No other
## creature, route or dream behaviour is touched; without the patch or outside the prologue it is never armed.

const PATCH := "P4BBellPatch"
const State := preload("res://scripts/game/prologue_state.gd")
## Seconds under the bed before each peek. The countdown runs only while you are awake, nearby and not looking at the
## spot where it would come out.
const PEEK_DELAYS := [2.5, 4.0, 5.5]
## "Looking" is the centre of the view: about 18 degrees, within this range, with nothing in between.
const LOOK_CONE := 0.95
const LOOK_RANGE := 6.0
const NEAR_PLAYER := 5.0
## Into the bed from its edge, so the front half of the body is out: a peek, not a stroll.
const PEEK_DEPTH := 0.06
## Room it needs under the bed, metres.
const CLEARANCE := 0.12
const STOP_SHORT := 0.3
const AT_BELL_SECONDS := 4.0
const CREEP_SPEED := 0.7
const DUCK_SPEED := 2.6
const BELL_SPEED := 1.6

## "" unbound, "armed" (waiting for the birth), then hidden, creep, peek, duck, to_bell, at_bell; "done" when it lets go.
var state := ""
## The acting state handed to tardi_takes: retreat startles, peek leans in.
var toon_state := ""
var toon: RefCounted
var home := Vector3.INF
var lip := Vector3.INF
var side := Vector3.ZERO
## Along the bed: how it lies while hidden.
var along := Vector3.ZERO
var bell_at := Vector3.INF
var peeks := 0
var ducks := 0
var bells_answered := 0
var failure := ""
var _patch: Node
var _bed: Node3D
var _player: Node3D
var _space: PhysicsDirectSpaceState3D
var _wait := 0.0
var _timer := 0.0


func active() -> bool:
	return state != "" and state != "armed" and state != "done"


## Called until Tardi is born. Arms the den when the patch and its bed are mounted and the prologue is open.
func try_bind(building: Node, player: Node3D) -> void:
	if state != "" or not is_instance_valid(building):
		return
	_patch = building.get_node_or_null(PATCH)
	if _patch == null or not _prologue_open():
		return
	_bed = _patch.get("_bed") as Node3D
	if not is_instance_valid(_bed):
		return
	_player = player
	_patch.rung.connect(_on_rung)
	state = "armed"


## The ray Tardi's birth is seated with: under the bed when armed and there is room, otherwise the usual one.
func spawn_ray(space: PhysicsDirectSpaceState3D, default_at: Vector3) -> Array:
	var usual := [default_at + Vector3.UP, default_at - Vector3.UP * 2.0]
	if state != "armed":
		return usual
	_space = space
	if not _measure():
		state = "done"
		push_warning("Tardi's den: %s; born beside the player instead" % failure)
		return usual
	state = "hidden"
	_wait = PEEK_DELAYS[0]
	return [home + Vector3.UP * 0.08, home - Vector3.UP * 0.4]


func _measure() -> bool:
	side = _bed.global_basis.x
	side.y = 0.0
	side = side.normalized()
	along = side.cross(Vector3.UP).normalized()
	var base := _bed.global_position
	var down := _space.intersect_ray(PhysicsRayQueryParameters3D.create(base + Vector3.UP * 0.05, base - Vector3.UP))
	if down.is_empty():
		failure = "no floor under the bed"
		return false
	# Under the middle of the bed, lying along it: the body is longer than the bed is wide.
	home = Vector3(base.x, float(down.position.y), base.z)
	if _overhead(home) < CLEARANCE:
		failure = "no room under the bed (%.3f m)" % _overhead(home)
		return false
	for step in 40:
		var p := home + side * (0.05 * step)
		if _overhead(p) > 0.9:
			lip = p - side * PEEK_DEPTH
			return true
	failure = "no edge to the bed"
	return false


## Clear height above a floor point, up to a metre.
func _overhead(p: Vector3) -> float:
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.02, p + Vector3.UP))
	return 1.0 if hit.is_empty() else float(hit.position.y) - p.y


## Steer the companion while the den holds it. False when it does not, and the ordinary companion steers.
func steer(c: Dictionary, controller, delta: float) -> bool:
	if not active():
		return false
	if not _prologue_open() or not is_instance_valid(_player):
		state = "done"
		return false
	c.tun = move_toward(float(c.get("tun", 0.0)), 0.0, delta)
	match state:
		"hidden":
			c.moving = false
			toon_state = "hidden"
			controller._turn_toward(c, along, delta * 3.0)
			if _awake() and _player.global_position.distance_to(home) < NEAR_PLAYER and not _looked_at(lip):
				_wait -= delta
			if _wait <= 0.0:
				state = "creep"
		"creep":
			toon_state = "creep"
			if _looked_at(c.pos):
				_duck()
			elif _walk(c, controller, lip, CREEP_SPEED, delta):
				state = "peek"
				peeks += 1
		"peek":
			c.moving = false
			toon_state = "peek"
			controller._turn_toward(c, _player.global_position - (c.pos as Vector3), delta * 2.0)
			if _looked_at(c.pos):
				_duck()
		"duck":
			toon_state = "retreat"
			if _walk(c, controller, home, DUCK_SPEED, delta, 9.0):
				state = "hidden"
				toon_state = "hidden"
				_wait = PEEK_DELAYS[mini(ducks, PEEK_DELAYS.size() - 1)]
		"to_bell":
			toon_state = "return"
			var away: Vector3 = (c.pos as Vector3) - bell_at
			away.y = 0.0
			var goal := bell_at + (away.normalized() if away.length() > 0.01 else side) * STOP_SHORT
			if _walk(c, controller, goal, BELL_SPEED, delta):
				state = "at_bell"
				_timer = AT_BELL_SECONDS
				bells_answered += 1
				if toon != null:
					toon.take("bell", 0.7, 5.0, 0.18)
		"at_bell":
			c.moving = false
			toon_state = "peek"
			controller._turn_toward(c, bell_at - (c.pos as Vector3), delta * 3.0)
			_timer -= delta
			if _timer <= 0.0:
				state = "done"
	return true


func _duck() -> void:
	state = "duck"
	ducks += 1


## Walk toward a floor point. True on arrival. It turns first and steps only once it roughly faces the goal.
func _walk(c: Dictionary, controller, goal: Vector3, speed: float, delta: float, turn := 3.0) -> bool:
	var up: Vector3 = c.up
	var to: Vector3 = goal - (c.pos as Vector3)
	to -= up * to.dot(up)
	if to.length() < 0.04:
		c.moving = false
		return true
	controller._turn_toward(c, to, delta * turn)
	c.moving = (c.fwd as Vector3).dot(to.normalized()) > 0.6
	c.lunch_speed = speed
	return false


func _on_rung(_index: int, at: Vector3) -> void:
	if not active() or not _prologue_open():
		return
	bell_at = at
	state = "to_bell"


## True when the player is looking straight at `point`, near enough, with nothing in between.
func _looked_at(point: Vector3) -> bool:
	var camera := _player.get("camera") as Camera3D
	if camera == null or not is_instance_valid(camera) or _space == null:
		return false
	var eye := camera.global_position
	var to := point - eye
	var distance := to.length()
	if distance > LOOK_RANGE or distance < 0.01:
		return false
	if (-camera.global_basis.z).dot(to / distance) < LOOK_CONE:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, point + Vector3.UP * 0.03)
	if _player is CollisionObject3D:
		query.exclude = [(_player as CollisionObject3D).get_rid()]
	var hit := _space.intersect_ray(query)
	return hit.is_empty() or eye.distance_to(hit.position) > distance - 0.12


func _phase() -> String:
	return str(RealityState.data.get("prologue", {}).get("phase", "prologue_complete"))


func _prologue_open() -> bool:
	return _phase() != "prologue_complete"


## Awake: the prologue is at or past the bedroom after the dream.
func _awake() -> bool:
	return State.PHASES.find(_phase()) >= State.PHASES.find("bedroom_exploration")
