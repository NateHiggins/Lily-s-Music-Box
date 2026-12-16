extends SceneTree
const Player = preload("res://showcase/v4/musician.gd")
const FORMS = preload("res://showcase/v4/closet.gd").FORMS
var failures = 0


func _initialize():
	run.call_deferred()


func require(ok, what, musician, time):
	if not ok:
		failures += 1
		if failures <= 10:
			print("GRIP ", musician.appearance[0], " voice ", musician.voice, " at ", time, " ", what)


func check_fan(musician, i, time, landing, points):
	# Stem runs from y=0 to y=1. These are the five endpoints in handle
	# space. Measure in the snare's own frame, before dance or costume scale.
	var brush = musician.tools[i]
	for wire in range(-2, 3):
		var tip = brush.transform * Vector3(.014 * wire, .209, 0.)
		require(tip.y >= .090, "wire below head", musician, time)
		if landing:
			require(absf(tip.y - .0909) <= .001, "wire missed beat", musician, time)
		if landing or tip.y <= .092:
			require(Vector2(tip.x, tip.z).length() <= .15, "wire outside skin", musician, time)
		points.append(musician.rig.transform * tip)


func inspect(musician, time, landing = -1):
	var points = PackedVector3Array()
	for i in 2:
		var side = 2 * i - 1
		var hand = musician.actor.hands[i]
		var grip = musician.grips[i]
		var held = musician.playing and (i == 1 or musician.voice != 0)
		require(grip.visible == held and hand.visible, "grip or sleeve hidden", musician, time)
		for draw in hand.get_children():
			if draw is MeshInstance3D:
				require(draw.visible != held, "open mitt mask", musician, time)
		# Same cuff endpoint the sleeve solver takes from the old hand pivot.
		var wrist = hand.transform * Vector3(-side * .116, 0., 0.)
		if not held:
			var rest = hand.basis.orthonormalized()
			require(rest.is_equal_approx(Basis.IDENTITY), "wave retained grip roll", musician, time)
			continue
		var cuff = (wrist - grip.position).normalized()
		var outboard = grip.basis.x.normalized() * side
		require(cuff.dot(outboard) > .999, "sleeve misses cuff", musician, time)
		var shaft = musician.rig.basis.y
		if musician.voice == 0:
			# The handbell handle runs from zero to .135; stay between brim and cap.
			var on_handle = musician.rig.transform.affine_inverse() * grip.position
			require(Vector2(on_handle.x, on_handle.z).length() < .001
				and on_handle.y > .03 and on_handle.y < .11, "missed bell handle", musician, time)
		if musician.voice == 3:
			shaft = musician.rig.basis * musician.tools[i].basis.y
			check_fan(musician, i, time, i == landing, points)
		if musician.voice != 1 or i == 0:
			var alignment = grip.basis.y.normalized().dot(shaft.normalized())
			require(absf(alignment) > .999, "grip off shaft", musician, time)
		points.append(grip.position)
		points.append(wrist)
	return points


func sample(musician, row, time):
	musician.play(row, time)
	musician.follow(.016, row, false, time)
	return inspect(musician, time)


func check_interval(musician, row, time):
	# Include the release, lift and approach and both sides of the loop seam.
	for j in range(1, 8):
		sample(musician, row, time + .25 * j / 8.)
	var edge = time + .25
	var before = sample(musician, row, edge - .0001)
	var after = sample(musician, row, edge + .0001)
	require(before.size() == after.size(), "missing contact at beat", musician, edge)
	for k in mini(before.size(), after.size()):
		require(before[k].distance_to(after[k]) <= .002, "jump at beat", musician, edge)


func run():
	var camera = Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 1, 3)
	var city = {
		"parts": {},
		"sleeve": CylinderMesh.new(),
		"beat": 0.,
		"kick": 0.,
		"snare": 0.,
		"voice": 0.,
		"track": "",
		"weather": "",
		"raining": false,
		"wind": 0.,
		"busy": false
	}
	if not preload("res://showcase/ink_band.gd").load_castings(
		"res://showcase/ink_city.glb", city.parts
	):
		quit(2)
		return
	city.sleeve.material = city.parts.StemBlack[0].surface_get_material(0)
	for form in FORMS.size():
		var musician = Player.new()
		root.add_child(musician)
		var look = [form, form % 8, form % 7, form % 6, form % 6]
		musician.fit(city, form % 2, look)
		for voice in 4:
			var row = ["roof", Vector3.ZERO, PI, false, look, 255, true, false, voice]
			for step in 8:
				var time = step * .25
				musician.play(row, time)
				musician.follow(.016, row, false, time)
				if not musician.rig.visible or musician.voice != voice:
					failures += 1
				for hand in musician.actor.hands:
					if not hand.global_position.is_finite():
						failures += 1
				for i in 2:
					var grip = musician.grips[i]
					if grip.visible != (i == 1 or voice != 0):
						failures += 1
					if (
						grip.visible
						and (
							grip.global_position.distance_to(
								musician.actor.hands[i].global_position
							)
							> .001
						)
					):
						failures += 1
				if voice == 3:
					var brush = musician.tools[step % 2]
					var grip = musician.actor.hands[step % 2]
					var tip = brush.transform * Vector3(0, .209, 0)
					if (
						absf(tip.y - .088) > .006
						or grip.global_position.distance_to(brush.global_position) > .001
					):
						failures += 1
				inspect(musician, time, step % 2)
				check_interval(musician, row, time)
			row[3] = true
			musician.play(row, 2.1)
			musician.follow(.016, row, false, 2.1)
			inspect(musician, 2.1)
			if musician.rig.visible or musician.grips[0].visible or musician.grips[1].visible:
				failures += 1
		musician.free()
	print("GRIPS forms ", FORMS.size(), " failures ", failures)
	quit(1 if failures else 0)
