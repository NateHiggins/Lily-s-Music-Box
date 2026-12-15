extends SceneTree
const Player = preload("res://showcase/v4/musician.gd")
const Forms = preload("res://showcase/v4/closet.gd").FORMS
var failures = 0


func _initialize():
	run.call_deferred()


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
	for form in Forms.size():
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
			row[3] = true
			musician.play(row, 2.1)
			musician.follow(.016, row, false, 2.1)
			if musician.rig.visible or musician.grips[0].visible or musician.grips[1].visible:
				failures += 1
		musician.free()
	print("GRIPS forms ", Forms.size(), " failures ", failures)
	quit(1 if failures else 0)
