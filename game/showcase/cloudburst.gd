extends RefCounted
## A new score on the existing stage. Bind before the cast takes its marks,
## so animation, captions, player handoffs and light share one audio clock.
const Score := preload("res://scripts/characters/harukiya_show_score.gd")
const MASTER := preload("res://assets/audio/music/library/waiting_for_the_cloudburst.ogg")
const SCORE := "res://showcase/cloudburst.json"
const CUTS := [
	[0., "river"], [2.54, "adela"], [5.71, "floor"],
	[9.73, "iron"], [13.33, "profile"], [16.75, "brushes"],
	[18.30, "strings"], [20.30, "refrain"], [24.10, "duet"],
	[27.32, "keys"], [29.06, "bow"]
]

static func arrange(session: Node, director: Camera3D) -> bool:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCORE))
	if absf(MASTER.get_length()-float(data.duration))>.025: return false
	if not Score._validate_mouth(data.voices.adela_voss,data.duration): return false
	if not Score._validate_bass(data.bass_notes,data.duration): return false
	if not Score._validate_attacks(data.attacks,data.duration): return false
	var transport: Node = session._transport
	var score: RefCounted = transport.score
	score.duration = MASTER.get_length()
	score.voices = data.voices
	score.attacks = data.attacks
	score.bass_notes = data.bass_notes
	var contacts: RefCounted = session._contacts
	if not contacts.bind_notes(score): return false
	for side in ["left","right"]:
		var seq := []
		for note in contacts.attacks["piano"+side]:
			seq.append({"at":float(note.time),"midi":int(note.midi),"strength":float(note.strength)})
		contacts.action.channels[side] = seq
	var feel: RefCounted = session._feel
	feel.beats = PackedFloat64Array(data.beats)
	feel.energy = PackedFloat32Array(data.energy)
	feel.bpm = 68.
	session._timing.prepare(score.voices)
	session._motion.prepare(feel,score.voices,score.duration,session._motion._base)
	transport._captions.song = data.master
	transport._captions.cues = data.captions
	transport._player.stream = MASTER
	director.duration = score.duration
	director.cuts = CUTS
	director.storm = true
	return true
