extends RefCounted
## Tardi's cartoon acting (slice E of the 4B prologue work, order w0457191f3831; Lily's ruling
## p4b_tardi_animation: "Squash, stretch, anticipation and big expressive takes on today's Tardi, built on its
## current deformation"). Presentation only: it reads the companion's own moving flag and acting state and writes
## two numbers on its slot, `toon` (x squash/stretch, y lean), which the body shader applies on top of the posed,
## leg-planted body. It never moves the animal, changes its route or touches any other creature. A dream-field
## tardigrade never carries `toon`, so it draws exactly as before.

## Positive stretches the body up and thins it; negative squashes it down and widens it. Volume is kept.
## Round two (ruling p4b_tardi_takes_20261204: "Push it further: bigger, rubberier takes"): wider range, softer
## springs that overshoot and wobble on the settle.
const SQUASH_LIMIT := Vector2(-0.6, 1.0)
const STIFFNESS := 150.0
const DAMPING := 4.2
## Lean: positive tips the head forward toward what it watches, negative rears it back.
const LEAN_STIFFNESS := 110.0
const LEAN_DAMPING := 5.0

var squash := 0.0
var lean := 0.0
var _squash_v := 0.0
var _lean_v := 0.0
var _hold := 0.0
var _hold_squash := 0.0
var _was_moving := false
var _was_state := ""
var _pending := ""
## The last take, for tests and review captures.
var last_take := ""
var takes := 0


## A big take: the body is driven to `amount` and held there for `hold` seconds, then springs back through an
## overshoot. Used for the startle and for answering a bell.
func take(name: String, amount: float, lean_kick: float, hold := 0.12) -> void:
	_hold = hold
	_hold_squash = clampf(amount, SQUASH_LIMIT.x, SQUASH_LIMIT.y)
	_lean_v += lean_kick
	last_take = name
	takes += 1


func kick(squash_kick: float, lean_kick := 0.0) -> void:
	_squash_v += squash_kick
	_lean_v += lean_kick


func update(c: Dictionary, state: String, delta: float) -> void:
	var moving := bool(c.get("moving", false))
	# Anticipation: before it sets off it sinks, then the step launches it upward.
	if moving and not _was_moving:
		_pending = "launch"
		_hold = 0.22
		_hold_squash = -0.4
	elif _was_moving and not moving:
		# It stops by settling into its feet and rocking back.
		kick(-5.0, -3.0)
	if state != _was_state:
		match state:
			"retreat":
				# The startle: a crouch of anticipation, then up tall and rearing, held, then the duck.
				_pending = "startle"
				_hold = 0.16
				_hold_squash = -0.45
			"peek":
				kick(2.4, 3.6)
	_was_moving = moving
	_was_state = state

	var target := 0.0
	var lean_target := 0.0
	if moving:
		# A rubber-hose bounce in time with its own steps.
		target = 0.12 * sin(float(c.get("gait", 0.0)) * 2.0)
		lean_target = 0.25
	if state == "peek":
		lean_target = 0.45
	elif state == "retreat":
		target = -0.18
		lean_target = -0.3
	if _hold > 0.0:
		_hold -= delta
		squash = move_toward(squash, _hold_squash, delta * 9.0)
		_squash_v = 0.0
		if _hold <= 0.0 and _pending == "launch":
			_pending = ""
			kick(7.5, 2.5)
		elif _hold <= 0.0 and _pending == "startle":
			_pending = ""
			take("startle", 0.95, -9.0, 0.24)
	else:
		_squash_v += (STIFFNESS * (target - squash) - DAMPING * _squash_v) * delta
		squash += _squash_v * delta
	_lean_v += (LEAN_STIFFNESS * (lean_target - lean) - LEAN_DAMPING * _lean_v) * delta
	lean += _lean_v * delta
	squash = clampf(squash, SQUASH_LIMIT.x, SQUASH_LIMIT.y)
	lean = clampf(lean, -1.0, 1.0)
	c.toon = Vector2(squash, lean)
