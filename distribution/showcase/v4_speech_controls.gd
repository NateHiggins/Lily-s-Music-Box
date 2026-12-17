extends "v4_walk.gd"

func story_scope():
	return ["v4_speech_controls","Isolated pause card and live caption. Simulated fresh boot, persisted options, and reset."]

func run():
	var prefs=load("res://showcase/preferences.gd")
	var lines=load("res://showcase/showcase_lines.gd")
	prefs.restore()
	verify(prefs.caption_shade()==65,"new profile readable default")
	var host=Node.new()
	root.add_child(host)
	var card=load("res://showcase/pause_card.gd").new()
	host.add_child(card)
	var strip=lines.subtitle("Vantry")
	host.add_child(strip)
	var message=lines.text("vantry_land")
	strip.show_words(message)
	verify(strip.shown_text()==message and not message.is_empty(),"authored speech")
	card.present()
	card.open_controls(false)
	await process_frame
	await process_frame
	await shot("settings")
	verify(root.get_visible_rect().encloses(card.stack.get_global_rect()),"all settings fit")
	for value in [0,100,40]:
		card.shade.value=value
		await process_frame
		await process_frame
		for label in [strip._speaker,strip._line]:
			var band=label.has_theme_stylebox_override("normal")
			verify(band==(value!=0),"band "+str(value)+" "+label.name)
			if band:
				verify(is_equal_approx(label.get_theme_stylebox("normal").bg_color.a,value*.01),"alpha "+str(value))
	verify(card.sensitivity.value==100 and card.volume.value==100,"other settings unaffected")
	card._back()
	card.dismiss()
	prefs.loaded=false
	prefs.set_caption_shade(0)
	prefs.restore()
	verify(prefs.caption_shade()==40,"saved preference")
	card.present()
	card.open_controls(false)
	card._defaults()
	card._back()
	card.dismiss()
	verify(prefs.caption_shade()==65,"restore defaults")
	_save_checks()
	quit(failures)
