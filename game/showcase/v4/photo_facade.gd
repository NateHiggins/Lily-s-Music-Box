extends RefCounted
## Painted relief on the blind north return of Photo Supplies. Local +Z points
## to 41st. The existing canopy column (ward x20.88) divides the two panels.
const INK = 0
const BRASS = 1
const AMBER = 4
const BONE = 5
const JADE = 6


func install(w):
	var f = Transform3D(Basis(Vector3.UP, PI), Vector3(21.995, 0, 28.805))
	w.mark(f, 0, 1.64, .012, 9.58, 3.28, .028, INK)
	for trim in [
		[.10, .18, .083],
		[.48, .07, .081],
		[2.54, .067, .081],
		[3.14, .05, .093],
		[3.225, .12, .108],
		[3.30, .045, .139]
	]:
		w.mark(f, 0, trim[0], trim[2] * .5, 9.61, trim[1], trim[2], BRASS)
	for x in [-4.66, 1.115, 4.66]:
		w.mark(f, x, 1.65, .054, .228, 3.01, .064, JADE)
		for i in range(-2, 3):
			w.mark(f, x + i * .043, 1.59, .09, .017, 2.64, .022, BRASS)
		for y in [.30, 2.956, 3.06]:
			w.mark(f, x, y, .079, .286, .088, .072, BRASS)
	# The two cream enamel tablets sit in a single chased metal frame.
	for bay in [[-1.77, 5.48, 6], [2.89, 3.245, 4]]:
		var panel = f.translated_local(Vector3(bay[0], 0, 0))
		w.mark(panel, 0, 1.53, .037, bay[1], 1.993, .029, JADE)
		for sign_y in [.601, 2.46]:
			w.mark(panel, 0, sign_y, .055, bay[1] - .092, .023, .011, BONE)
		for j in bay[2]:
			var step = bay[1] / bay[2]
			var x = step * (j + .5 - bay[2] * .5)
			w.mark(panel, x, .319, .033, step - .035, .216, .033, BRASS)
			w.mark(panel, x, .319, .052, step - .086, .165, .013, JADE)
			w.mark(panel, x, 3.212, .113, .139, .106, .031, INK)
		for s in [-1, 1]:
			var edge = s * (bay[1] * .5 - .059)
			w.mark(panel, edge, 1.53, .056, .023, 1.86, .012, BONE)
			for y in [.675, 2.382]:
				w.mark(panel, edge - s * .07, y, .064, .092, .093, .021, BRASS)
			for j in 3:
				w.mark(
					panel,
					edge - s * .135,
					2.837 + (j - 1) * .076,
					.066,
					.16 if j != 1 else .29,
					.024,
					.038,
					AMBER
				)
		if bay[0] < 0.:
			_title(w, panel, "PHOTO SUPPLIES", 2.836, 4.94)
			_camera(w, panel)
		else:
			_title(w, panel, "GLASS PLATES", 2.836, 2.94)
			_plate(w, panel)
	w.flush(59.)


func _title(w, f, words, y, width):
	var label = w.row.title(w, words, f * Vector3(0, y, .105), width)
	label.rotation.y = PI
	label.double_sided = false
	label.visibility_range_end = 51.
	label.modulate = Color("ffdfa5")


func _camera(w, f):
	# Folded field camera in three-quarter profile, behind a lacquered lens.
	for s in [-1, 1]:
		for i in 5:
			var flourish = (
				f
				* Transform3D(
					Basis(Vector3.BACK, s * (i - 2) * .145), Vector3(s * 1.24, 1.51, .062)
				)
			)
			w.mark(flourish, s * .68, 0, 0, 1.23 - .11 * abs(i - 2), .033, .017, BRASS)
	w.mark(f, 0, .827, .077, 3.21, .108, .04, BONE)
	w.mark(f, -.995, 1.558, .073, .65, 1.51, .031, INK)
	for x in [-1.306, -.692]:
		w.mark(f, x, 1.558, .086, .05, 1.538, .023, BONE)
	for i in 9:
		var x = -.587 + i * .158
		var h = 1.361 - i * .055
		w.mark(f, x, 1.565, .075, .168, h, .028, INK)
		w.mark(f, x - .059, 1.565, .092, .039, h, .012, BRASS)
	w.mark(f, .773, 1.559, .079, 1.29, 1.37, .041, BRASS)
	w.mark(f, .773, 1.559, .10, 1.219, 1.284, .011, INK)
	var center = f.translated_local(Vector3(.773, 1.559, 0))
	for i in 36:
		var spoke = center * Transform3D(Basis(Vector3.BACK, TAU * i / 36.), Vector3.ZERO)
		w.mark(spoke, 0, .526, .112, .096, .075, .021, BRASS)
		w.mark(spoke, 0, .443, .115, .081, .028, .016, BONE)
		if i % 3 == 0:
			w.mark(spoke, 0, .536, .125, .025, .056, .01, AMBER)
		if i % 4 == 0:
			var blade = spoke * Transform3D(Basis(Vector3.BACK, .57), Vector3(0, .276, .11))
			w.mark(blade, 0, 0, 0, .236, .093, .014, JADE)
			w.mark(blade, 0, .027, .012, .201, .011, .01, BRASS)
	w.mark(center, -.179, .23, .134, .102, .071, .009, BONE)
	w.mark(center, -.119, .157, .134, .04, .039, .009, AMBER)


func _plate(w, f):
	# A framed skyline negative with crop marks and a small inventory number.
	w.mark(f, 0, 1.576, .066, 2.52, 1.472, .019, BRASS)
	w.mark(f, 0, 1.576, .079, 2.464, 1.42, .013, INK)
	for i in 16:
		var h = [.34, .49, .62, .37, .72, .91, 1.13, .85, .56, .67, .41, .46, .74, .57, .45, .3][i]
		var x = (i - 7.5) * .144
		w.mark(f, x, .92 + h * .5, .094, .144, h, .015, BONE)
		for j in int((h - .09) / .129):
			w.mark(f, x, 1.008 + j * .129, .108, .066, .078, .015, JADE)
	for s in [-1, 1]:
		for y in [1.026, 2.121]:
			w.mark(f, 1.117 * s, y, .115, .173, .025, .014, BRASS)
			w.mark(f, 1.117 * s, y, .116, .025, .173, .016, BRASS)
	for i in 12:
		var star = f * Transform3D(Basis(Vector3.BACK, TAU * i / 12.), Vector3(.708, 1.957, .1))
		w.mark(star, 0, .121, 0, .069, .048, .017, AMBER)
	_title(w, f, "No. 215", .732, .774)
