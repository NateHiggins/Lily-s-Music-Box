extends Node
## Negative 215. Every reel starts on its own downbeat. The room and clock
## belong to this player, so a cut can never leave the last scene sounding.
const ROOT = "res://showcase/v4/negative/"
const REELS = [
	"car",
	"mirror",
	"company",
	"work",
	"home",
	"improvement",
	"freedom",
	"portrait",
	"revisions",
	"collection",
	"phone",
	"roof"
]
const EFFECTS = ["bell", "clack", "tap", "shutter", "wind", "stamp", "ring", "lift"]
var beat := ""
var reel: AudioStreamPlayer
var outgoing: AudioStreamPlayer
var sounds := {}
var strikes := {}
var spoken := {}
var delivered := {}
var narrator: AudioStreamPlayer

# Reel-local times. Captions remain available without a Dialogue bus.
const LINES = {
	"car": [[15.8, "bird"]],
	"mirror": [[1.1, "mirror_line"]],
	"company": [[1.55, "host1"], [6.05, "host2"], [12.2, "host3"]],
	"improvement": [[1.5, "improv_line"]],
	"portrait": [[.72, "portrait_line"]],
	"revisions": [[9.2, "corridor1"], [17.1, "corridor2"]],
	"collection": [[1.6, "price"]],
}


func speak(key):
	if key in spoken:
		return
	spoken[key] = true
	if is_instance_valid(narrator):
		narrator.queue_free()
	narrator = _voice(key, &"Dialogue")
	if narrator:
		delivered[key] = true
		narrator.play()


func follow(t, acted, exposed, taps):
	if exposed and beat == "portrait":
		return
	if beat == "phone" and acted >= 0:
		if acted >= 5.:
			speak("vantry2")
		elif acted > .36:
			speak("vantry1")
	elif beat == "freedom" and taps > 0 and acted >= 1.:
		speak("freedom_line")
	elif beat in LINES:
		for marker in LINES[beat]:
			if t >= marker[0] and t - marker[0] < .45:
				speak(marker[1])


func _voice(key: String, bus: StringName) -> AudioStreamPlayer:
	var path := ROOT + key + ".ogg"
	if not FileAccess.file_exists(path):
		push_warning("Negative 215 missing sound " + path)
		return null
	var sample := AudioStreamOggVorbis.load_from_file(path)
	if sample == null:
		return null
	if key == "portrait":
		# The stuck chord starts seven seconds into this shot. Keep only the
		# last four bars revolving if a player takes longer framing the print.
		sample.loop_offset = 16.
		sample.loop = true
	var player := AudioStreamPlayer.new()
	player.stream = sample
	if AudioServer.get_bus_index(bus) >= 0:
		player.bus = bus
	add_child(player)
	return player


func _release(seconds: float) -> void:
	if is_instance_valid(outgoing):
		outgoing.stop()
		outgoing.queue_free()
		outgoing = null
	if not is_instance_valid(reel):
		return
	outgoing = reel
	reel = null
	var fade := outgoing.create_tween()
	fade.tween_property(outgoing, "volume_db", -60., seconds)
	fade.tween_callback(outgoing.queue_free)


func enter(section: String) -> void:
	if section == beat:
		return
	if is_instance_valid(narrator):
		narrator.queue_free()
		narrator = null
	spoken.clear()
	_release(.29)
	if beat == "phone":
		_hush_ring()
	beat = section
	if beat not in REELS:
		return
	reel = _voice(beat, &"RoomTone" if beat == "revisions" else &"Music")
	if reel:
		reel.volume_db = -4.
		reel.play()


func _hush_ring() -> void:
	if sounds.has("ring"):
		sounds.ring.stop()


func cue(action: String) -> void:
	if action not in EFFECTS:
		return
	if action == "lift":
		_hush_ring()
	if action == "shutter" and beat == "portrait" and reel:
		if is_instance_valid(narrator):
			narrator.stop()
		_release(.15)
	if not sounds.has(action):
		var player := _voice(action, &"Interaction")
		if not player:
			return
		player.max_polyphony = 3 if action in ["tap", "clack"] else 1
		player.volume_db = -3.
		sounds[action] = player
	var voice: AudioStreamPlayer = sounds[action]
	var count: int = strikes.get(action, 0)
	if action in ["tap", "clack", "stamp"]:
		# Small mechanical variation without touching the simulation RNG.
		voice.pitch_scale = [1., 1.032, .984, 1.012, .974][count % 5]
	strikes[action] = count + 1
	voice.play()
