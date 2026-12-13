extends RefCounted
## Glass pixels, measured up from the belt. The draw and contact passes
## sample the same cam, including the target's rise before Lily reaches it.
const STEP := 1. / 120.
const RUNNER := 148.
const FLIGHT := .84
const APEX := 141.
const DRUM := 0
const JACK := 1
const PAIR := 2
const WIDTHS := [28.,22.,51.]
var distance := 0.
var speed := 244.
var height := 0.
var airtime := 0.
var buffer := 0.
var tickets: int
var notes := 0
var cleared := 0
var obstacles: Array[Dictionary] = []
var next := 620.
var rng := RandomNumberGenerator.new()

func _init(credit: int, course: int) -> void:
	tickets = credit
	rng.seed = course
	_feed()

func score() -> int:
	return floori(distance / 12.) + notes * 50 + cleared * 10

func _feed() -> void:
	while next - distance < 800.:
		# Wide pairs take longer to pass underfoot on the slow opening lap.
		var kind := DRUM if next == 620. else rng.randi_range(0, JACK if next<4200. else PAIR)
		obstacles.append({"x":next-distance,"kind":kind,"hit":false,"taken":false,"passed":false,"compression":0.})
		# Leave a full jump plus recovery at even the fastest belt speed.
		next += rng.randf_range(1.14,1.48) * minf(420.,speed+24.)

static func top(item: Dictionary) -> float:
	match int(item.kind):
		DRUM: return 56.
		JACK: return 16. + 62.*smoothstep(0.,1.,(500.-item.x)/150.)
	return 48.

func jump() -> void:
	buffer = .105

func step() -> void:
	if tickets == 0: return
	if buffer > 0. and airtime == 0.:
		airtime = FLIGHT
		buffer = 0.
	buffer = maxf(0.,buffer-STEP)
	airtime = maxf(0.,airtime-STEP)
	var t := airtime / FLIGHT
	height = 4.*APEX*t*(1.-t)
	speed = minf(420.,244.+distance*.009)
	distance += speed * STEP
	for item in obstacles:
		item.x -= speed * STEP
		if item.hit:
			item.compression = minf(1.,item.compression+STEP/.15)
			continue
		if item.passed: continue
		var dx: float = item.x-RUNNER
		if absf(dx)<24. and height>126. and not item.taken:
			item.taken = true
			notes += 1
		var extent: float = WIDTHS[item.kind]+16.
		if dx < -extent:
			item.passed = true
			cleared += 1
		elif dx < extent and height < top(item)-3.:
			item.hit = true
			tickets -= 1
			if tickets == 0: return
	if obstacles[0].x < -80.: obstacles.pop_front()
	_feed()
