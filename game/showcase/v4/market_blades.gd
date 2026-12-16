extends RefCounted
## Night Post wayfinding. Ward space, +Z south. The upper fingers point along
## the outward walk and the lower ones guide a return trip to the loading yard.
const IRON = 0
const GOLD = 1
const LAMP = 4
const JADE = 6

var posts = []


func install(w):
	# Each alternative stays between the two-metre guide lines, clear of the
	# actual turn at (-36,58), (-150,58) or (-150,178).
	_corner(
		w,
		[Vector2(-35, 59), Vector2(-35, 57), Vector2(-37, 59), Vector2(-37, 57)],
		PI,
		1,
		"NIGHT POST",
		"LOADING YARD"
	)
	_corner(
		w,
		[Vector2(-149, 57), Vector2(-151, 57), Vector2(-149, 59), Vector2(-151, 59)],
		PI * .5,
		-1,
		"NIGHT POST",
		"LOADING YARD"
	)
	_corner(
		w,
		[Vector2(-149, 179), Vector2(-149, 177), Vector2(-151, 179), Vector2(-151, 177)],
		PI,
		1,
		"SONGPOST",
		"24TH ST"
	)
	print("[SONGPOST] enamel fingers ", posts)


func _corner(w, choices, yaw, hand, outbound, home):
	for point in choices:
		var hit = w.blocks.ground(Vector3(point.x, 0, point.y))
		if not hit or not _clear(w, hit.position):
			continue
		var f = Transform3D(Basis(Vector3.UP, yaw), hit.position)
		var back = Transform3D(Basis(Vector3.UP, yaw + hand * PI * .5), hit.position)
		if not _room(w, f, hand, 2.98) or not _room(w, back, -hand, 2.47):
			continue
		w.service.guard(w, f, Vector3(.24, 2.28, .24))
		posts.append(hit.position)
		_standard(w, f)
		_blade(w, f, hand, 2.98, outbound)
		_blade(w, back, -hand, 2.47, home)
		# Batch each corner separately. Their common centroid lies a block
		# from the player and would cull the ironwork before the lettering.
		w.flush(46.)
		return
	push_warning("Songpost fingerpost has no clear footing near " + str(choices[0]))


func _clear(w, at):
	if not w.galleries.clear_of_walkers(w, at):
		return false
	for group in [w.blocks.posts, w.blocks.obstacles, w.galleries.supports]:
		for other in group:
			if Vector2(at.x - other.x, at.z - other.z).length_squared() < .81:
				return false
	for rect in w.service.footprints:
		if rect.grow(.4).has_point(Vector2(at.x, at.z)):
			return false
	return not w.trace(at + Vector3.UP * .08, at + Vector3.UP * 3.49)


func _room(w, f, hand, height):
	for lip in [-.19, .19]:
		var a = f * Vector3(0, height + lip, 0)
		if w.trace(a, a + f.basis.x * hand * 2.47):
			return false
	return true


func _standard(w, f):
	w.mark(f, 0, 1.65, 0, .102, 3.32, .102, IRON)
	for collar in [
		[.07, .16, .26, IRON],
		[.16, .032, .226, GOLD],
		[.42, .49, .168, JADE],
		[.68, .05, .197, GOLD],
		[.735, .064, .14, IRON],
		[2.215, .065, .154, GOLD],
		[2.72, .06, .161, GOLD],
		[3.23, .058, .173, GOLD],
		[3.328, .142, .116, LAMP],
		[3.417, .044, .162, GOLD],
		[3.458, .04, .077, IRON]
	]:
		w.mark(f, 0, collar[0], 0, collar[2], collar[1], collar[2], collar[3])
	for s in [-1, 1]:
		w.mark(f, 0, .423, s * .085, .021, .413, .009, GOLD)
		w.mark(f, s * .085, .423, 0, .009, .413, .021, GOLD)


func _blade(w, f, hand, height, words):
	# The square on point makes a real arrowhead, with an illuminated chevron
	# set into the enamel. No font fallback or mirrored letters on the return.
	var panel = f.translated_local(Vector3(0, height, 0))
	var tip = panel * Transform3D(Basis(Vector3.BACK, PI * .25), Vector3(hand * 2.23, 0, 0))
	w.mark(tip, 0, 0, 0, .311, .311, .069, GOLD)
	w.mark(tip, 0, 0, 0, .263, .263, .079, JADE)
	w.mark(panel, hand * 1.14, 0, 0, 2.19, .44, .071, GOLD)
	w.mark(panel, hand * 1.14, 0, 0, 2.19, .392, .081, JADE)
	w.mark(panel, hand * .113, 0, 0, .047, .408, .092, GOLD)
	for s in [-1, 1]:
		w.mark(panel, hand * .177, s * .121, 0, .026, .026, .093, GOLD)
		var bar = (
			panel
			* Transform3D(
				Basis(Vector3.BACK, s * hand * PI * .25), Vector3(hand * 2.221, -s * .057, 0)
			)
		)
		w.mark(bar, 0, 0, 0, .181, .034, .088, LAMP)
	var label = w.row.title(w, words, panel * Vector3(hand * 1.154, 0, .052), 1.87)
	label.rotation.y = f.basis.get_euler().y
	label.double_sided = false
	label.modulate = Color("ffebbd")
	label.outline_size = 3
	label.pixel_size = minf(
		.00435,
		(
			1.87
			/ maxf(
				1.,
				label.font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
			)
		)
	)
	label.visibility_range_end = 37.
