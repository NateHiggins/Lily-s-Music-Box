extends "v4_walk.gd"

func story_scope():
	return ["v4_station_checks", "Station cues in both directions and isolated floor key inputs"]

func run():
	var guide = load("res://showcase/v4/station_guide.gd")
	for i in range(1,guide.PATH.size()-1):
		var point = guide.PATH[i]
		for back in [true,false]:
			var leg = guide.lead(point,back)
			verify(leg and leg[0] == guide.PATH[i+(-1 if back else 1)],"landing %d return %s" % [i,back])
	verify(guide.lead(Vector3(14,0,27),false)[0] == Vector3(26.5,0,15),"pass the shop")
	verify(guide.lead(Vector3(29,0,-4.2),true).is_empty(),"resume bar route")
	var piano = load("res://showcase/ward_keys.gd").new()
	var run = [[Transform3D.IDENTITY]]
	for notes in [[12,4,4,7,12,9,2],[2,9,7,2,9,12,7,4]]:
		piano.guide_deck = true
		piano.pause_phrase()
		var before = piano.row_finished_at
		for i in notes.size():
			piano.collect(run,notes[i])
			piano.note_count[0]+=1
			if i < notes.size()-1:
				verify(piano.row_finished_at == before,"no early reward "+str(notes.slice(0,i+1)))
		verify(piano.row_finished_at == piano.note_count[0] and piano.phrase == notes.slice(-5),"recover "+str(notes))
	piano.collect(run,4)
	piano.pause_phrase()
	piano.collect(run,7)
	verify(piano.pending.is_empty(),"reenter at an end after timeout")
	piano.guide_deck = false
	piano.pause_phrase()
	for pitch in [12,7,9,7,7]: piano.collect(run,pitch)
	verify(piano.phrase == [12,7,9,7,7] and piano.seeking,"improvisation still works")
	_save_checks()
	quit(failures)
