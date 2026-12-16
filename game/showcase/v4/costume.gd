extends RefCounted
## Small sets of ink castings follow the existing animated head and torso.
const Closet = preload("res://showcase/v4/closet.gd")
const K = "Black"
const W = "Pearl"
const G = "Gold"
var stage
var head
var body
var trim_pivots = []


func b(x, y, z, w, h, d, shade = W, angle = 0.):
	var obj = stage.ball(head, x, y, z, w, h, d, shade)
	obj.rotation.z = angle
	return obj


func rect(x, y, z, w, h, d, shade = K, angle = 0.):
	var obj = stage.box(head, x, y, z, w, h, d, shade)
	obj.rotation.z = angle
	return obj


func stick(x, y, u, v, z, w = .02, shade = K):
	stage.bar(head, Vector3(x, y, z), Vector3(u, v, z), w, shade)


func ear(side, x, y, w, h, angle, inside = W):
	b(side * x, y, 0, w, h, .093, K, -angle * side)
	b(side * x, y, .037, w * .58, h * .76, .06, inside, -angle * side)


func eye(x, y, z, r):
	b(x, y, z, r, r, .047, K)
	b(x, y, z + .02, r * .86, r * .86, .045)
	b(x, y, z + .045, r * .51, r * .68, .032, K)
	b(x - r * .11, y + r * .14, z + .061, r * .16, r * .18, .012)


func disc(x, y, z, r, shade):
	b(x, y, z, r, r, .047, shade)


func fit(s, a, look):
	stage = s
	head = a.head
	body = a.torso
	var name = Closet.FORMS[look[0]][0]
	var breadth = [.68, .84, 1., 1.14, 1.31, 1.53, 1.72][look[2]]
	s.troupe.scale = Vector3.ONE * [.76, .93, 1.06, 1.18, 1.31, 1.44, 1.58, 1.72][look[1]]
	body.scale = Vector3(breadth, 1., sqrt(breadth))
	head.scale = Vector3(1. / breadth, 1., 1. / sqrt(breadth))
	tailor(look[3], look[4])
	silhouette(name)
	if name == "inkwell":
		inkwell()
		return
	if name == "news":
		newspaper()
		return
	if name == "eight":
		# Enamel reflection, ivory number inlay on both sides and a crooked grin.
		b(0, 0, 0, .51, .51, .51, K)
		b(-.134, .146, .149, .106, .039, .044, W, .72)
		b(-.178, .089, .154, .031, .03, .03, W)
		for d in [-1, 1]:
			eye(d * .081, -.023, .239, .143)
			disc(0, .128, .226 * d, .151, W)
			for j in 2:
				var y = .104 + .049 * j
				disc(0, y, .248 * d, .064 - .007 * j, K)
				disc(0, y, .267 * d, .026, W)
		b(0, -.125, .216, .173, .079, .034, W, .13)
		b(.006, -.107, .227, .159, .057, .028, K, .13)
		return
	var standard = not name in ["projector", "radio", "die", "camera", "clock", "record", "cup"]
	if standard:
		b(0, 0, 0, .437, .418, .333, K)
		b(
			0,
			-.008,
			.026,
			.394,
			.372,
			.323,
			G if name in ["bee", "saturn", "sphinx", "sun", "bulb"] else W
		)
	else:
		if name in ["clock", "record"]:
			b(0, 0, 0, .49, .49, .232, K)
			disc(0, 0, .116, .406 if name == "clock" else .273, W if name == "clock" else G)
		else:
			rect(0, 0, 0, .44, .365, .3)
			rect(0, 0, .015, .406, .327, .301, G if name == "radio" else W)
	for d in [-1, 1]:
		match name:
			"moth":
				stick(.06 * d, .145, .162 * d, .321, 0, .017)
				for j in 5:
					stick(
						(.10 + .014 * j) * d,
						.213 + .024 * j,
						(.166 + .009 * j) * d,
						.235 + .024 * j,
						0,
						.012,
						G
					)
				for j in 2:
					var y = .092 - .195 * j
					b(.263 * d, y, -.063, .35 - .102 * j, .215, .075, K, d * (.55 - j))
					b(.263 * d, y, -.025, .286 - .103 * j, .158, .047, G, d * (.55 - j))
					disc(.31 * d, y, .005, .106, K)
					disc(.31 * d, y, .032, .057, W)
			"pigeon":
				b(.146 * d, -.039, .121, .103, .084, .055, G)
				b(.228 * d, -.051, -.04, .097, .226, .143, K, d * .27)
				if d < 0:
					b(0, -.035, .237, .133, .084, .157, G)
					b(0, .202, 0, .382, .077, .33, K)
					b(0, .242, 0, .351, .095, .27, W)
					rect(0, .225, .135, .122, .079, .034)
					rect(0, .225, .156, .097, .056, .014, W)
					for side in [-1, 1]:
						stick(side * .046, .25, 0, .218, .166, .008)
			"magnet":
				rect(d * .185, .186, 0, .103, .294, .158)
				rect(d * .185, .306, 0, .104, .09, .159, G)
				for j in 3:
					stick(
						d * (.254 + .046 * j),
						.128 - .041 * j,
						d * (.273 + .046 * j),
						.201 - .026 * j,
						0,
						.018,
						G
					)
				if d < 0:
					eye(0, .018, .178, .231)
			"cloud":
				for j in 3:
					var x = d * (.047 + .108 * j)
					var y = .181 - .037 * j
					b(x, y, 0, .244, .207, .201, K)
					b(x, y, .03, .233, .191, .202, W)
					b(x + d * .064, -.028 - j * .073, .015, .028, .072, .032, G, -.24)
			"kitsune":
				ear(d, .142, .196, .144, .284, .38, G)
				for j in 3:
					b(
						d * (.196 + .068 * j),
						-.106 + j * .068,
						-.121,
						.116,
						.326,
						.108,
						G,
						-d * (.24 + .245 * j)
					)
					b(
						d * (.196 + .068 * j),
						-.136 + j * .068,
						-.093,
						.103,
						.263,
						.095,
						K,
						-d * (.24 + .245 * j)
					)
					stick(d * .097, -.027 - j * .026, d * .181, -.002 - j * .036, .187, .013, G)
				b(.045 * d, -.052, .193, .112, .075, .095)
				if d < 0:
					rect(0, .123, .178, .055, .055, .027, G, PI * .25)
					b(0, -.035, .245, .056, .031, .041, K)
			"projector":
				var x = d * .134
				disc(x, .259, 0, .268, K)
				disc(x, .259, .023, .228, G)
				for j in 5:
					var theta = TAU * j / 5.
					disc(x + .071 * sin(theta), .259 + .071 * cos(theta), .046, .058, K)
				if d < 0:
					b(0, .019, .196, .249, .249, .181, K)
					eye(0, .019, .271, .184)
				for j in 4:
					rect(d * .169, .071 - .039 * j, .172, .056, .016, .014)
			"moon":
				if d < 0:
					b(-.055, .012, .051, .317, .345, .273, K)
					b(.031, .002, .075, .317, .339, .258)
					b(0, .19, 0, .41, .033, .28, K, .1)
					rect(-.022, .258, 0, .227, .134, .216, K, .1)
					rect(-.022, .223, 0, .232, .042, .225, G, .1)
			"sun":
				if d < 0:
					for j in 14:
						var r = j * TAU / 14.
						rect(.226 * cos(r), .226 * sin(r), 0, .083, .083, .06, G, r + PI * .25)
			"human", "human2":
				b(d * .2, -.014, .012, .076, .098, .057, K)
				b(d * .2, -.014, .033, .054, .069, .037)
				b(d * .07, .154, .084, .261, .112, .138, K, d * .3)
				if name == "human":
					for j in 5:
						b(d * .171, .107 - j * .058, .069, .118, .126, .108, K)
				else:
					b(.056, .196, .084, .285, .109, .111, K, -.19)
					b(d * .05, -.058, .22, .13, .041, .045, K, -d * .21)
			"cat", "fox", "sphinx":
				rect(.146 * d, .159, 0, .162, .162, .097, K, .47 * d)
				rect(.146 * d, .154, .049, .103, .102, .018, G, .47 * d)
				for j in 3:
					stick(.098 * d, -.069, .291 * d, -.041 - .038 * j, .196, .009)
				if name == "sphinx":
					for j in 7:
						rect(
							d * (.206 + j * .005),
							.077 - .041 * j,
							-.03,
							.102,
							.041,
							.099,
							G if j % 2 == 0 else K
						)
				if name == "fox":
					b(d * .105, -.071, .117, .275, .116, .124, W, .49 * d)
			"hare":
				ear(d, .097, .293, .118, .366, .16)
			"bear", "panda":
				b(.161 * d, .154, 0, .171, .185, .094, K)
				b(.161 * d, .154, .042, .099, .106, .04, G)
				if name == "panda":
					b(d * .088, .019, .151, .151, .159, .064, K, .5 * d)
			"frog":
				b(d * .119, .135, .049, .19, .197, .138, K)
				eye(d * .119, .136, .106, .159)
				b(d * .115, -.05, .074, .282, .167, .202)
			"bat", "dragon":
				ear(d, .159, .17, .12, .24, .46, G)
				for j in 4:
					b(
						d * (.206 + .046 * j),
						.066 + .031 * j,
						-.051,
						.106,
						.237 - j * .031,
						.041,
						K,
						-d * .5
					)
				if name == "dragon":
					stick(.079 * d, .164, .113 * d, .314, .032, .031, G)
					b(.059 * d, -.056, .217, .144, .104, .106, G)
			"owl":
				eye(.092 * d, .038, .159, .203)
				rect(0, -.045, .203, .061, .061, .045, G, PI * .25)
				b(.112 * d, .15, .108, .216, .046, .06, K, .33 * d)
			"stag", "faun":
				ear(d, .2, .094, .127, .173, .96)
				if name == "stag":
					stick(.101 * d, .147, .24 * d, .275, 0, .038, G)
					for j in 3:
						stick(
							(.14 + j * .045) * d,
							.18 + j * .04,
							(.13 + j * .055) * d,
							.295 + j * .045,
							0,
							.026,
							G
						)
				else:
					disc(.165 * d, .164, .027, .194, K)
					disc(.165 * d, .164, .057, .133, G)
					disc(.165 * d, .164, .092, .065, K)
			"seal":
				for j in 3:
					stick(.04 * d, -.062, .25 * d, -.108 + j * .035, .214, .009)
			"bee", "antenna", "trio":
				stick(.062 * d, .132, .16 * d, .291, .015, .025)
				b(.16 * d, .297, .015, .087, .087, .087, G)
				if name == "bee":
					b(.174 * d, .021, -.131, .264, .32, .057, W, -.48 * d)
				if name == "trio":
					eye(.16 * d, .297, .033, .106)
			"elephant":
				b(.21 * d, 0, -.032, .302, .352, .097, K)
				b(.21 * d, 0, .012, .237, .283, .07)
				if d < 0:
					for i in 8:
						b(
							.109 * pow(i / 7., 3.),
							-.05 - .217 * sin(i * .266),
							.213 + i * .009,
							.105 - i * .005,
							.098,
							.088,
							K
						)
			"cyclops":
				if d < 0:
					eye(0, .045, .156, .219)
			"saucer", "saturn":
				b(
					0,
					.121 if name == "saucer" else -.074,
					-.03,
					.69,
					.064,
					.35,
					K,
					.323 if name == "saturn" else 0.
				)
				b(
					.284 * d,
					.121 if name == "saucer" else -.074 + .097 * d,
					.072,
					.052,
					.052,
					.04,
					G
				)
				if name == "saucer":
					b(0, .174, 0, .251, .219, .215, G)
			"comet":
				for j in 3:
					b(-.185, .13 - .079 * j, -.035, .426 - j * .045, .068, .064, G, .42)
			"imp", "unicorn":
				ear(d, .19, .095, .093, .193, 1.)
				if name == "imp":
					for j in 5:
						b(
							d * (.128 + .018 * j),
							.137 + .035 * j,
							.015,
							.104 - j * .019,
							.099 - j * .014,
							.091 - j * .014,
							K
						)
				elif d < 0:
					for j in 7:
						b(
							0,
							.166 + .032 * j,
							.084,
							.103 - j * .014,
							.073,
							.084 - j * .01,
							G if j % 2 else K
						)
			"seraph":
				b(0, .282, 0, .46, .058, .235, G)
				for j in 3:
					b(.207 * d, .04 + j * .05, -.038, .23, .058, .058, W, d * (.33 + .31 * j))
			"bulb":
				for j in 3:
					rect(0, .169 + j * .037, 0, .198 - j * .017, .035, .18, K)
				for j in 3:
					stick(d * .245, .13 - j * .1, d * .316, .168 - j * .123, 0, .021, G)
			"bottle":
				rect(0, .217, 0, .207, .211, .172)
				rect(0, .217, .022, .17, .197, .17, W)
				b(0, .319, 0, .256, .059, .208, G)
			"die":
				for y in [-.114, .114]:
					disc(.152 * d, y, .165, .048, K)
			"clock":
				b(.163 * d, .195, 0, .184, .099, .119, K, -.54 * d)
				b(.163 * d, .195, .028, .152, .072, .116, G, -.54 * d)
				for j in 6:
					rect(
						.173 * sin(j * PI / 6.) * d,
						.173 * cos(j * PI / 6.) * d,
						.14,
						.012,
						.036,
						.012,
						K,
						-j * PI / 6.
					)
			"radio":
				b(.158 * d, -.109, .166, .083, .083, .056, K)
				stick(d * .121, .15, d * .216, .322, 0, .013)
				for j in 4:
					rect(.14 * d, .04 + j * .027, .168, .099, .013, .011)
			"record":
				for j in 4:
					rect(d * (.161 + j * .018), .024, .106, .006, .067, .009, W, -.23)
			"cup":
				b(0, .16, 0, .479, .088, .34, K)
				b(0, .177, 0, .446, .079, .338)
				b(0, .188, 0, .389, .067, .32, K)
				if d > 0:
					for j in 11:
						b(
							.215 + .109 * sin(j * PI / 10.),
							.099 * cos(j * PI / 10.),
							0,
							.053,
							.052,
							.053,
							W
						)
			"camera":
				rect(-.119, .192, 0, .106, .073, .126)
				rect(.114, .186, 0, .09, .031, .112, G)
				eye(0, .012, .191, .225)
				disc(-.148, .1, .171, .058, G)
	if name not in ["frog", "owl", "cyclops", "camera", "magnet", "projector"]:
		# Keep the original blink phase after omitting the stock face.
		stage.face(head, 0, .017, .211, 2.1, 1)
	if name not in ["owl", "camera", "elephant", "dragon", "projector", "pigeon", "magnet"]:
		b(0, -.088, .205, .115 if name != "frog" else .279, .049, .025, K)
		b(0, -.095, .218, .061, .014, .008, G)
	if name in ["cat", "hare", "fox", "bear", "seal", "panda", "stag", "faun", "sphinx", "unicorn"]:
		for d in [-1, 1]:
			b(.039 * d, -.045, .196, .11, .079, .095)
		b(0, -.028, .247, .064, .041, .043, K)


func silhouette(kind):
	if (
		kind
		in ["cat", "fox", "imp", "dragon", "stag", "unicorn", "sphinx", "hare", "bear", "panda"]
	):
		var tail = Node3D.new()
		trim_pivots.append(tail)
		body.add_child(tail)
		tail.position = Vector3(0, .058, -.076)
		if kind in ["hare", "bear", "panda"]:
			stage.ball(tail, 0, 0, -.103, .143, .148, .143, W if kind == "hare" else K)
		elif kind in ["fox", "unicorn", "stag"]:
			stage.ball(tail, .158, .013, -.12, .405, .119, .121, K).rotation.z = .37
			stage.ball(tail, .311, .096, -.128, .162, .098, .107, W).rotation.z = .58
		else:
			var last = Vector3.ZERO
			for j in 10:
				var angle = (j + 1) * .26
				var at = Vector3(
					.192 * sin(angle) + .016 * j, .127 * (1. - cos(angle)) - .055, -.138
				)
				var width = .039 if kind != "dragon" else .092 - j * .007
				stage.bar(tail, last, at, width, K)
				stage.ball(tail, at.x, at.y, at.z, width, width, width, K)
				last = at
			if kind == "imp":
				stage.box(tail, last.x, last.y, last.z, .076, .076, .041, K).rotation.z = PI * .25
		var puppet = stage
		stage.cues.append(func(): tail.rotation.y = .31 * sin(puppet.age * 3.2))
	if kind in ["bee", "bat", "seraph", "dragon", "owl"]:
		for d in [-1, 1]:
			var wing = Node3D.new()
			trim_pivots.append(wing)
			body.add_child(wing)
			wing.position = Vector3(.071 * d, .211, -.111)
			for i in 3:
				var length = .324 - i * .045
				var tone = K if kind in ["dragon", "bat"] else W
				stage.ball(wing, d * length * .51, .063 - i * .062, 0, length, .081, .049, tone).rotation.z = (
					d * (.58 - i * .51)
				)
			var puppet = stage
			stage.cues.append(
				func():
					wing.rotation.y = (
						d * (.33 + .28 * sin(puppet.age * (11. if kind == "bee" else 3.)))
					)
			)
	if kind == "bee":
		for i in 3:
			stage.ball(body, 0, .023 + i * .072, 0, .276, .041, .242, G)
	if kind == "radio":
		for i in 4:
			stage.box(body, 0, .059 + i * .038, .144, .139, .018, .016, W)
	if kind == "bottle":
		stage.ball(body, 0, .106, .137, .173, .147, .026, W)
		stage.box(body, 0, .117, .157, .083, .083, .016, K).rotation.z = PI * .25


func tailor(cut, trim):
	for d in [-1, 1]:
		match cut:
			2:
				stage.box(body, .064 * d, .213, .127, .046, .183, .018, W).rotation.z = -.74 * d
				stage.box(body, 0, .094, .119, .047, .136, .021, G)
			3:
				for j in 3:
					stage.ball(body, d * .057, .103 + .052 * j, .121, .034, .034, .032, G)
				stage.box(body, .104 * d, .256, 0, .107, .034, .187, G)
			4:
				stage.ball(body, .157 * d, .094, -.057, .245, .488, .14, K).rotation.z = .46 * d
				stage.ball(body, .114 * d, .22, .083, .12, .145, .077, G).rotation.z = .38 * d
			5:
				stage.box(body, .067 * d, .189, .112, .043, .187, .03, W)
				stage.box(body, 0, .092, .124, .186, .142, .037, W)
				stage.box(body, 0, .094, .153, .106, .057, .013, K)
		if trim == 1:
			stage.ball(body, d * .064, .252, .173, .141, .101, .052, G).rotation.z = d * .28
		if trim == 4:
			stage.box(body, d * .051, .154, .151, .067, .254, .025, G).rotation.z = d * .22
	if trim in [2, 3]:
		for j in 11:
			var size = .068 if trim == 2 else .034
			stage.ball(
				body, (j - 5) * .031, .222 + .002 * (j - 5) * (j - 5), .157, size, size, size, W
			)
	if trim == 5:
		for d in [-1, 1]:
			stage.bar(body, Vector3(d * .127, .267, .126), Vector3(0, .153, .159), .012, G)
		stage.ball(body, 0, .143, .17, .09, .09, .024, G)


func inkwell():
	# Squat glass with a bright lip and a feather which writes in the air.
	b(0, -.018, 0, .538, .398, .433, K)
	b(0, -.165, 0, .43, .088, .352, K)
	b(0, -.164, .015, .415, .033, .36, G)
	rect(0, .143, 0, .26, .098, .216)
	b(0, .192, 0, .352, .085, .308, K)
	b(0, .199, .005, .329, .05, .31, G)
	b(0, .218, .003, .292, .036, .258, K)
	b(-.179, .065, .129, .091, .034, .026, W, .81)
	b(-.209, .021, .128, .034, .029, .024)
	for d in [-1, 1]:
		eye(.073 * d, .005, .207, .151)
	b(0, -.088, .204, .136, .051, .017, W, .14)
	b(-.009, -.074, .21, .143, .032, .012, K, .14)
	var pen = Node3D.new()
	trim_pivots.append(pen)
	head.add_child(pen)
	pen.position = Vector3(.014, .204, 0)
	stage.bar(pen, Vector3.ZERO, Vector3(0, .341, 0), .016, G)
	for d in [-1, 1]:
		for j in 4:
			var y = .11 + j * .052
			var x = d * (.042 - j * .005)
			stage.ball(pen, x, y, 0, .074 - j * .009, .145, .043, K).rotation.z = -d * .51
			stage.ball(pen, x, y, .003, .06 - j * .009, .125, .047, W).rotation.z = -d * .51
	var puppet = stage
	stage.cues.append(
		func(): pen.rotation.z = -.53 + .125 * sin(puppet.age * 3.7) + .035 * sin(puppet.age * 9.)
	)


func newspaper():
	# Folded broadsheet, a masthead, columns on the reverse and fluttering leaves.
	rect(0, 0, 0, .45, .418, .157)
	rect(0, 0, .005, .43, .399, .161, W)
	rect(0, 0, -.016, .428, .398, .143, W)
	rect(0, .141, .091, .375, .066, .014)
	for d in [-1, 1]:
		rect(.108 * d, .141, .101, .102, .013, .01, G)
		rect(.106 * d, 0, -.095, .181, .023, .012)
		for j in 8:
			rect(.106 * d, .161 - j * .045, -.098, .135 if j % 3 else .163, .011, .012)
		eye(d * .073, .011, .094, .148)
		for j in 3:
			rect(d * .154, -.082 - .024 * j, .09, .085, .009, .01)
		var leaf = Node3D.new()
		trim_pivots.append(leaf)
		head.add_child(leaf)
		leaf.position = Vector3(d * .21, .042, -.026)
		for j in 3:
			var x = (.104 - .02 * j) * d
			var y = .076 - .075 * j
			stage.box(leaf, x, y, 0, .248 - .04 * j, .088, .034, K).rotation.z = d * .37
			stage.box(leaf, x, y, 0, .23 - .04 * j, .068, .04, W).rotation.z = d * .37
			stage.box(leaf, x, y, .023, .143 - .03 * j, .01, .01, K).rotation.z = d * .37
		var puppet = stage
		stage.cues.append(
			func(): leaf.rotation.z = d * (.15 + .31 * sin(puppet.age * 5. + .12 * d))
		)
	rect(0, .141, .105, .039, .039, .012, G, PI * .25)
	b(0, -.093, .096, .163, .108, .022, K)
	b(0, -.064, .112, .142, .036, .014, W)
	b(0, -.121, .108, .079, .033, .015, G)
