extends RefCounted
## All three thresholds share the passage coordinate system. Each side
## mouth begins at the return of its actual shop wall, not a mirrored bay.
const WEST = 1.18
const EAST = 26.82
const NEWS = 57.40
const PAWN = 58.90
const REAR = 60.90
const FRONT = 27.94

# Joinery shares the six hardware batches with the skylight. In this local
# frame the glazed fascia faces +Z, toward the street on either side.
var stock
var frame: Transform3D
var tint: String


static func admits(p: Vector3) -> bool:
	if absf(p.y) > 1.4:
		return false
	if p.z >= FRONT and p.z < 38.6:
		return absf(p.x - 14.) < (1.65 if p.z < 28.55 else 3.12)
	# Pick up anyone already inside the shell as well as the lateral
	# entrances. The deep shop wings have solid outside walls.
	return p.z >= 38.6 and p.z < 67.9 and p.x > WEST + .04 and p.x < EAST - .04


static func outside(p: Vector3) -> bool:
	# Opposite sides of the reveal, so stopping on the brass strip
	# cannot repeatedly transfer the player between two controllers.
	if p.z < 27.72 and absf(p.x - 14.) < 1.85:
		return true
	if p.z > REAR + .05 or p.z < NEWS - .05:
		return false
	return p.x < WEST - .07 or (p.x > EAST + .07 and p.z > PAWN - .05)


static func nearby(p: Vector3) -> bool:
	if absf(p.y) > 2.8:
		return false
	return (
		(absf(p.x - 14.) < 7. and p.z > 18. and p.z < 39.)
		or (p.z > NEWS - 6. and p.z < REAR + 6. and p.x > WEST - 9. and p.x < EAST + 9.)
	)


func part(key: String, p: Vector3, span: Vector3, axes := Basis.IDENTITY) -> void:
	stock._part(key, frame * p, span, frame.basis * axes)


func rod(key: String, a: Vector3, b: Vector3, width: float) -> void:
	stock._rod(key, frame * a, frame * b, width)


func lettering(hall, words: String, point: Vector3, angle: float, size: float) -> void:
	var sign := Node3D.new()
	hall.add_child(sign)
	sign.transform = frame * Transform3D(Basis(Vector3.UP, angle), point)
	hall._caption(sign, words, Vector3.ZERO, size)
	var text := sign.get_child(0) as Label3D
	text.visibility_range_end = 36.
	text.shaded = false


func build(foundry, hall) -> void:
	stock = foundry
	for hand in [-1., 1.]:
		var west: bool = hand < 0.
		var edge := NEWS if west else PAWN
		var span := REAR - edge
		frame = Transform3D(
			Basis(Vector3.UP, hand * PI * .5), Vector3(WEST if west else EAST, 0., REAR - span * .5)
		)
		tint = "claret" if west else "peacock"
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color = Color("691f26" if west else "104449")
		enamel.roughness = .28
		enamel.emission_enabled = true
		enamel.emission = enamel.albedo_color
		enamel.emission_energy_multiplier = .28
		stock.finishes[tint] = enamel
		portal(hall, span, west)
		passage(hall, span, hand)
	stock = null


func portal(hall, span: float, west: bool) -> void:
	var half := span * .5
	# Stone plinth, reeded iron pilaster, flared capital and caged opal
	# lamp. All projections are on the masonry side of the clear opening.
	for side in [-1., 1.]:
		var x: float = side * (half + .124)
		part("iron", Vector3(x, 1.56, .086), Vector3(.29, 3.12, .21))
		for strip in [-1, 0, 1]:
			part("gold", Vector3(x + strip * .075, 1.22, .203), Vector3(.018, 1.74, .026))
		for row in [[.19, .37, .35], [.41, .068, .36], [2.57, .15, .35], [2.68, .08, .398]]:
			part("stone", Vector3(x, row[0], .131), Vector3(row[2], row[1], .29))
		for y in [.395, .483, 2.45, 2.641]:
			part("gold", Vector3(x, y, .147), Vector3(.352, .038, .307))
		part("lamp", Vector3(x, 2.24, .25), Vector3(.157, .36, .174))
		for y in [2.045, 2.435]:
			part("iron", Vector3(x, y, .267), Vector3(.234, .064, .237))
		for rib in [-1, 0, 1]:
			part("gold", Vector3(x + rib * .079, 2.24, .341), Vector3(.014, .348, .015))
		rod("iron", Vector3(x, 2.51, .187), Vector3(x, 3.065, .89), .055)
		rod("gold", Vector3(x, 2.77, .196), Vector3(x, 3.065, .64), .033)
		# Paired quadrant spandrels and a brass rising sun at each spring.
		for i in 8:
			var angle := i * PI / 16.
			var start := Vector3(half * side, 2.572, .023)
			var ray := Vector3(-side * cos(angle), -sin(angle), 0.)
			var tip := Vector3(-side * cos(angle + PI / 16.), -sin(angle + PI / 16.), 0.)
			var centre := start + Vector3(-.391 * side, -.391, 0)
			var a := centre - ray * .392
			var b := centre - tip * .392
			rod("gold", a, b, .032)
			rod("iron", start, a, .014)
	var width := span + .64
	part("iron", Vector3(0, 2.835, .036), Vector3(width, .54, .266))
	part(tint, Vector3(0, 2.835, .186), Vector3(width - .12, .414, .067))
	for y in [2.638, 3.032]:
		part("gold", Vector3(0, y, .224), Vector3(width - .113, .024, .028))
	lettering(hall, "VANTRY   ARCADE", Vector3(0, 2.85, .232), 0., .005 if west else .00365)
	# The luncheonette blade hangs on the right of the narrower exit.
	# Keep the wayfinding on the clear part of the lintel.
	var offset := 0. if west else .394
	var length := 2.62 if west else 1.04
	part("gold", Vector3(offset, 2.83, -.112), Vector3(length, .391, .043))
	part(tint, Vector3(offset, 2.83, -.14), Vector3(length - .05, .34, .024))
	lettering(
		hall,
		"WEST   •   WAY OUT" if west else "WAY OUT",
		Vector3(offset, 2.834, -.164),
		PI,
		.00354 if west else .00285
	)
	# Backlit marquee. Boxed perimeter, pitched roof, soffit glazing,
	# hanging brass fringe and a row of individually spaced footlights.
	part("stone", Vector3(0, 3.338, .19), Vector3(width + .105, .246, .49))
	part("iron", Vector3(0, 3.488, .244), Vector3(width + .177, .094, .6))
	part(
		"iron",
		Vector3(0, 3.191, .546),
		Vector3(width + .185, .133, 1.284),
		Basis(Vector3.RIGHT, .092)
	)
	part("lamp", Vector3(0, 3.095, .634), Vector3(width - .1, .045, .857))
	part("iron", Vector3(0, 3.09, 1.137), Vector3(width + .21, .19, .136))
	for y in [3.005, 3.179]:
		part("gold", Vector3(0, y, 1.211), Vector3(width + .22, .027, .035))
	var lights := 21 if west else 13
	for i in lights:
		var x := width * (float(i) / (lights - 1) - .5)
		part(
			"lamp",
			Vector3(x, 3.09, 1.218),
			Vector3(.081, .081, .066),
			Basis(Vector3.BACK, PI * .25)
		)
		if i % 2 == 0:
			part("gold", Vector3(x, 3.054, .643), Vector3(.033, .044, .948))
	part("tile", Vector3(0, .003, .24), Vector3(span, .018, .694))
	for z in [-.09, .046, .536]:
		part("gold", Vector3(0, .015, z), Vector3(span, .006, .028))
	for i in 25:
		part("iron", Vector3(span * .471 * (i / 12. - 1.), .015, .301), Vector3(.034, .006, .356))
	var glow := OmniLight3D.new()
	hall.add_child(glow)
	glow.position = frame * Vector3(0, 2.67, .88)
	glow.light_color = Color("ffdb99")
	glow.light_energy = 1.13
	glow.omni_range = 3.22
	glow.light_specular = .3
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 16.
	glow.distance_fade_length = 5.


func passage(hall, span: float, hand: float) -> void:
	# The flanks of the pawnshop and the newsstand have no windows.
	# Keep the opposite glass, door swings and tiled path clear.
	var wall := hand * span * .5
	var width := 9.64
	part("tile", Vector3(wall - hand * .025, .514, -width * .5), Vector3(.068, 1.027, width))
	for y in [.167, .911, 1.03, 2.61, 2.76, 3.14]:
		part(
			"gold" if y == .911 or y == 2.61 else "iron",
			Vector3(wall - hand * .052, y, -width * .5),
			Vector3(.115, .062, width)
		)
	for i in 13:
		part("gold", Vector3(wall - hand * .067, .54, -.146 - .778 * i), Vector3(.04, .66, .029))
	for i in 5:
		var z := -.45 - i * 2.15
		part("iron", Vector3(wall - hand * .064, 1.609, z), Vector3(.156, 3.216, .151))
		part("gold", Vector3(wall - hand * .15, 1.6, z), Vector3(.028, 2.831, .044))
		part("iron", Vector3(0, 3.16, z), Vector3(span, .172, .162))
		part("gold", Vector3(0, 3.073, z), Vector3(span, .022, .046))
		if i == 4:
			continue
		var at := z - 1.075
		part("iron", Vector3(0, 3.198, at), Vector3(.47, .135, 1.05))
		part("lamp", Vector3(0, 3.112, at), Vector3(.372, .052, .946))
		for j in [-1, 0, 1]:
			part("gold", Vector3(0, 3.076, at + j * .398), Vector3(.434, .027, .018))
		part("gold", Vector3(wall - hand * .034, 1.84, at), Vector3(.063, 1.287, 1.656))
		part(tint, Vector3(wall - hand * .077, 1.84, at), Vector3(.028, 1.226, 1.589))
		var label = (
			["PRESS", "SHOES", "KEYS", "ARCADE"]
			if hand < 0.
			else ["SODA", "RADIO", "PHOTO", "ARCADE"]
		)[i]
		lettering(hall, label, Vector3(wall - hand * .104, 1.79, at), -hand * PI * .5, .00425)
		for y in [1.423, 2.22]:
			part("gold", Vector3(wall - hand * .106, y, at), Vector3(.016, .015, 1.22))
		for side in [-1., 1.]:
			part(
				"lamp",
				Vector3(wall - hand * .11, 2.22, at + side * .641),
				Vector3(.016, .084, .084),
				Basis(Vector3.RIGHT, PI * .25)
			)
