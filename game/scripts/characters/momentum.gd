extends RefCounted
## Momentum for anything a person moves: a head coming round to a sound, a
## body turning to a doorway, a walk setting off and drawing up. Each channel
## keeps its own velocity, so a movement gathers speed from rest, carries it,
## and eases onto its mark the way a person settles their attention. Nothing
## jumps to a speed or stops dead, and a new target met mid-turn bends the
## movement rather than restarting it.
##
## Every function is one step of a critically damped spring (it never
## overshoots). `settle` is about half the time a movement from rest takes to
## arrive: 91% of the way at twice `settle`. `top` caps the speed (0: none).
## A delta of zero changes nothing, so absolute stage poses stay absolute.


## A number. Returns Vector2(value, velocity).
static func glide(value: float, target: float, velocity: float, settle: float, delta: float, top := 0.0) -> Vector2:
	if delta <= 0.0:
		return Vector2(value, velocity)
	var omega := 2.0 / maxf(settle, 0.0001)
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := value - target
	if top > 0.0:
		var most := top / omega * 2.0
		change = clampf(change, -most, most)
	var goal := value - change
	var carried := (velocity + omega * change) * delta
	var next_velocity := (velocity - omega * carried) * decay
	var next := goal + (change + carried) * decay
	# Arrived: never past the mark.
	if (target - value > 0.0) == (next > target):
		next = target
		next_velocity = 0.0
	if top > 0.0:
		next_velocity = clampf(next_velocity, -top, top)
	return Vector2(next, next_velocity)


## An angle in radians, the short way round. Returns Vector2(angle, velocity).
static func glide_angle(value: float, target: float, velocity: float, settle: float, delta: float, top := 0.0) -> Vector2:
	return glide(value, value + angle_difference(value, target), velocity, settle, delta, top)


## A point or a direction's components. Returns [Vector3 value, Vector3 velocity].
static func glide_vector(value: Vector3, target: Vector3, velocity: Vector3, settle: float, delta: float, top := 0.0) -> Array:
	if delta <= 0.0:
		return [value, velocity]
	var omega := 2.0 / maxf(settle, 0.0001)
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := value - target
	if top > 0.0:
		change = change.limit_length(top / omega * 2.0)
	var goal := value - change
	var carried := (velocity + omega * change) * delta
	var next_velocity := (velocity - omega * carried) * decay
	var next := goal + (change + carried) * decay
	if (target - value).dot(next - target) > 0.0:
		next = target
		next_velocity = Vector3.ZERO
	if top > 0.0:
		next_velocity = next_velocity.limit_length(top)
	return [next, next_velocity]


## A unit direction, turned with angular momentum. `top` is in radians a
## second. Returns [Vector3 direction, Vector3 velocity].
static func glide_direction(value: Vector3, target: Vector3, velocity: Vector3, settle: float, delta: float, top := 0.0) -> Array:
	if value.length_squared() < 0.000001:
		return [target.normalized(), Vector3.ZERO]
	var moved: Array = glide_vector(value, target.normalized(), velocity, settle, delta, top)
	var next: Vector3 = moved[0]
	if next.length_squared() < 0.000001:
		return [value, Vector3.ZERO]
	next = next.normalized()
	# Keep the velocity on the sphere so it carries a turn, not a stretch.
	var spin: Vector3 = moved[1]
	return [next, spin - next * spin.dot(next)]


## Minimum-jerk easing for authored timelines: 0 to 1 with zero speed and
## zero acceleration at both ends, as a deliberate human movement measures.
static func settle_curve(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return u * u * u * (10.0 + u * (-15.0 + 6.0 * u))


## How long a deliberate turn of so many radians takes: a quarter turn in a
## little under a second, a glance in a third of one.
static func turn_seconds(radians: float, quick := 0.32, quarter := 0.85) -> float:
	return quick + (quarter - quick) * clampf(absf(radians) / (PI * 0.5), 0.0, 1.6)


## Turn a standing body about its own vertical toward a heading, with
## momentum kept on the body itself between frames. True once it has settled
## there (it is then set exactly and its momentum cleared).
static func turn_body(body: Node3D, yaw: float, delta: float, settle := 0.2, top := 2.618) -> bool:
	var velocity := float(body.get_meta(&"momentum_turn", 0.0))
	var turned := glide_angle(body.global_rotation.y, yaw, velocity, settle, delta, top)
	if absf(angle_difference(turned.x, yaw)) < 0.004 and absf(turned.y) < 0.05:
		body.global_rotation.y = yaw
		body.remove_meta(&"momentum_turn")
		return true
	body.global_rotation.y = turned.x
	body.set_meta(&"momentum_turn", turned.y)
	return false
