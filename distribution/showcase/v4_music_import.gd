extends "v4_walk.gd"

func story_scope():
	return ["v4_music_import","Compare the packed track with the same file imported from source in a clean project."]

func run():
	var packed=load("res://assets/audio/music/title/three_am_radiator.ogg")
	var clean=ResourceLoader.load("res://review.oggvorbisstr","",ResourceLoader.CACHE_MODE_IGNORE)
	verify(packed is AudioStreamOggVorbis and clean is AudioStreamOggVorbis,"both streams loaded")
	if not failures:
		print("STREAM LOOP packed=",packed.loop," clean=",clean.loop)
		print("STREAM LENGTH packed=",packed.get_length()," clean=",clean.get_length())
		var a=packed.packet_sequence
		var b=clean.packet_sequence
		verify(a.get("packet_data")!=null and a.get("packet_data")==b.get("packet_data"),"all compressed packets identical")
		verify(a.get("granule_positions")!=null and a.get("granule_positions")==b.get("granule_positions"),"sample positions identical")
		verify(packed.get_length()==clean.get_length(),"duration identical")
		verify(packed.loop==clean.loop,"same loop flag")
	_save_checks()
	quit(failures)
