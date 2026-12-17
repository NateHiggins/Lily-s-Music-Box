extends Node3D
## One close conversation at a time. No scanning for ambient speakers.
const Lines = preload("res://showcase/showcase_lines.gd")
const Bag = preload("res://showcase/carpetbag.gd")
const ROOT = "res://showcase/quarter_voice/"
var rows = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/quarter_lines.json"))
var envelopes = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/quarter_lips.json"))
var voice = AudioStreamPlayer3D.new()
var effect = AudioStreamPlayer3D.new()
var strip = Lines.subtitle("")
var index := -1
var take := -1
var last_show := -1
var pending := 0.
var actor
var envelope := ""
var area := -1
var variation := 0
var duck := {}


func _mix(active):
	# Separate effects leave user volume settings and existing effects intact.
	if active:
		for bus in ["World", "Music", "Diegetic"]:
			var slot = AudioServer.get_bus_index(bus)
			if slot < 0 or duck.has(bus):
				continue
			var pad = AudioEffectAmplify.new()
			pad.volume_db = -13. if bus == "World" else -5.
			AudioServer.add_bus_effect(slot, pad)
			duck[bus] = pad
	else:
		for bus in duck:
			var slot = AudioServer.get_bus_index(bus)
			if slot < 0:
				continue
			for j in AudioServer.get_bus_effect_count(slot):
				if AudioServer.get_bus_effect(slot, j) == duck[bus]:
					AudioServer.remove_bus_effect(slot, j)
					break
		duck.clear()


func _exit_tree():
	_mix(false)


func _ready():
	add_child(strip)
	strip.layer = 184
	for label in [strip._speaker, strip._line]:
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 8)
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.add_theme_constant_override("shadow_outline_size", 5)
	strip.process_mode = Node.PROCESS_MODE_INHERIT
	for emitter in [voice, effect]:
		add_child(emitter)
		emitter.bus = &"Dialogue" if emitter == voice else &"Gameplay"
		emitter.unit_size = 2.4
		emitter.panning_strength = .62
		emitter.max_db = 0.
		emitter.max_distance = 8.
	set_process(false)


func clip(key):
	var path = ROOT + key + ".ogg"
	if FileAccess.file_exists(path):
		return AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
	push_warning("Missing resident recording " + key)
	return null


func silence():
	if index >= 0 and is_instance_valid(actor.draw):
		actor.draw.set_instance_shader_parameter("speech", 0.)
	if is_in_group("quarter_conversation"):
		remove_from_group("quarter_conversation")
	_mix(false)
	index = -1
	voice.stop()
	effect.stop()
	strip.clear()
	set_process(false)


func answer(i, resident, bag):
	if index == i and (pending > 0. or voice.playing):
		return
	silence()
	add_to_group("quarter_conversation")
	_mix(true)
	index = i
	actor = resident
	# Nell is nine metres tall. Her listener has to step back to see her face.
	voice.max_distance = 19. if i == 6 else 8.
	voice.unit_size = 7. if i == 6 else 2.4
	area = bag.area()
	var part = rows[i]
	var memory = bag.memory
	var count = int(memory.greetings.get(part.name, 0))
	var showing = bag.selected == int(part.item) and bag.has_good(bag.selected)
	take = 2 if showing and last_show != i else count % 2
	last_show = i if take == 2 else -1
	memory.greetings[part.name] = count + 1
	if showing and not memory.helped.has(part.name):
		memory.helped[part.name] = true
		if bag.settle(1):
			bag.tell("%s   ·   +1¢   ·   %d / %d favours" % [part.name, memory.helped.size(), rows.size()])
		else:
			memory.helped.erase(part.name)
			last_show = -1
	elif take == 0 and not memory.helped.has(part.name):
		var key_hint = preload("res://showcase/input_device.gd").pick("E", "A")
		bag.tell(key_hint + "   Ask " + part.name + " for a hint", 2.6)
	elif take == 1:
		var item = int(part.item)
		var hint = "Carpetbag" if bag.has_good(item) else bag.shop(item)
		bag.tell("%s   ·   %s   ·   %s" % [part.name, Bag.NAMES[item], hint], 4.)
	var key = "%d_%d" % [i, take]
	envelope = envelopes.get(key, "")
	voice.stream = clip(key)
	effect.stream = clip("%d_cue" % i)
	variation = (variation + 1) % 3
	effect.pitch_scale = [.93, 1., 1.08][variation]
	effect.global_position = actor.mark.global_position
	if effect.stream:
		effect.play()
	strip._speaker.text = part.name + "   [" + part.cue + "]"
	strip.show_words(part.lines[take])
	pending = .13
	set_process(true)


func _process(delta):
	var bag = get_parent().demo.errands
	if (not is_instance_valid(actor.mark) or not actor.mark.is_visible_in_tree()
		or area != bag.area() or bag.demo.player.camera.global_position.distance_to(
			actor.mark.global_position) > voice.max_distance - .2):
		silence()
		return
	var height = get_viewport().get_visible_rect().size.y
	strip.offset.y = 0. if SubtitleStyle.at_top() else -minf(112., height * .13)
	voice.global_position = actor.mark.global_position
	if pending > 0.:
		pending -= delta
		if pending <= 0. and voice.stream:
			voice.play()
		return
	if not voice.playing and not duck.is_empty():
		_mix(false)
	if not voice.playing and not strip.visible:
		silence()
