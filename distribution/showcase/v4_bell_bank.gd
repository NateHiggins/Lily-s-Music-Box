extends "v4_walk.gd"

func story_scope():
	return ["v4_bell_bank", "Eastern Plaza fixture voices and repeated-note playback"]

func run():
	var band = load("res://showcase/ink_band.gd")
	var holder := Node3D.new()
	root.add_child(holder)
	var waves := {}
	var players := []
	var shared := true
	var clean := true
	var started := Time.get_ticks_usec()
	for hz in [293.66, 369.99, 440., 554.37, 587.33, 739.99]:
		for track in 3:
			var player: AudioStreamPlayer3D = band.make_bell(holder, hz)
			players.append(player)
			if waves.has(hz):
				shared = shared and waves[hz] == player.stream
			waves[hz] = player.stream
			clean = clean and player.stream.mix_rate == 22050 and player.stream.data.size() == 15876
	var cold := Time.get_ticks_usec() - started
	print("PLAZA 18 bells us ", cold)
	verify(clean and holder.get_child_count() == 18, "all 18 positions have full-length notes")
	verify(shared, "three tracks share one recording per pitch")
	verify(waves[440.] != waves[369.99] and waves[440.].data != waves[369.99].data, "different notes sound different")
	var reference: PackedByteArray = waves[293.66].data
	players[1].volume_db = -9.
	players[1].position = Vector3.RIGHT
	players[1].pitch_scale = .8
	verify(players[0].volume_db == -21. and players[0].position == Vector3.ZERO and players[0].pitch_scale == 1., "independent position, level and pitch")
	# Run beyond the bank limit while a fixture still holds the first voice.
	for i in 134:
		band.make_bell(holder, 900.125 + i)
	var again: AudioStreamPlayer3D = band.make_bell(holder, 293.66)
	verify(again.stream != players[0].stream and again.stream.data == reference and players[0].stream.data == reference, "eviction preserves live voices and regenerates identical samples")
	holder.free()
	_save_checks()
	quit(1 if failures else 0)
