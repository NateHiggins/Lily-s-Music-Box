class_name PropAudio
extends RefCounted
## Curated recorded sound bank. The prototype's runtime sine/noise waveform
## generators were removed: a missing key is now silence plus a warning, never
## an invented test tone leaking into the shipped soundscape.

const RECORDED := {
	# Original offline-rendered LPC-style synthesis; never eligible teacher speech.
	"companion_babble_acknowledgement": "res://assets/audio/companion/acknowledgement.wav",
	"companion_babble_confusion": "res://assets/audio/companion/confusion.wav",
	"companion_say_oh": "res://assets/audio/companion/speech/oh.ogg",
	"companion_say_no": "res://assets/audio/companion/speech/no.ogg",
	"companion_say_listen": "res://assets/audio/companion/speech/listen.ogg",
	"companion_echo_cal_listen": "res://assets/audio/companion/speech/listen_cal.ogg",
	"companion_say_hello": "res://assets/audio/companion/speech/hello.ogg",
	"companion_say_yes": "res://assets/audio/companion/speech/yes.ogg",
	"companion_say_i": "res://assets/audio/companion/speech/i.ogg",
	"companion_say_am": "res://assets/audio/companion/speech/am.ogg",
	"companion_say_here": "res://assets/audio/companion/speech/here.ogg",
	"companion_say_can": "res://assets/audio/companion/speech/can.ogg",
	"companion_say_help": "res://assets/audio/companion/speech/help.ogg",
	"companion_say_okay": "res://assets/audio/companion/speech/okay.ogg",
	"companion_say_try": "res://assets/audio/companion/speech/try.ogg",
	"companion_say_again": "res://assets/audio/companion/speech/again.ogg",
	"companion_say_will": "res://assets/audio/companion/speech/will.ogg",
	"companion_say_introduce": "res://assets/audio/companion/speech/introduce.ogg",
	"companion_say_offer": "res://assets/audio/companion/speech/offer.ogg",
	"companion_say_recover": "res://assets/audio/companion/speech/recover.ogg",
	"companion_say_retry": "res://assets/audio/companion/speech/retry.ogg",
	"companion_say_correct": "res://assets/audio/companion/speech/correct.ogg",
	"companion_say_confident": "res://assets/audio/companion/speech/confident.ogg",
	"companion_encore": "res://assets/audio/companion/encore.wav",
	"companion_babble_concern": "res://assets/audio/companion/concern.wav",
	"ambient_city_loop":
		"res://assets/audio/freesound/processed/beds/ambient_city_night.ogg",
	"ambient_building_loop":
		"res://assets/audio/freesound/processed/beds/ambient_building_radiators.ogg",
	"ambient_basement_loop":
		"res://assets/audio/freesound/processed/beds/ambient_basement_elevator.ogg",
	"ambient_roof_loop":
		"res://assets/audio/freesound/processed/beds/ambient_roof_storm_city.ogg",
	"basement_stairs":
		"res://assets/audio/freesound/processed/events/stairs_footsteps.ogg",
	"door_squeak":
		"res://assets/audio/freesound/processed/events/door_squeak.wav",
	"radiator_whistle":
		"res://assets/audio/freesound/processed/events/radiator_whistle.ogg",
	"distant_rain_people":
		"res://assets/audio/freesound/processed/events/distant_rain_people_train.ogg",
	"power_down":
		"res://assets/audio/freesound/processed/events/electric_power_down.wav",
	"water_droplets":
		"res://assets/audio/freesound/processed/events/water_droplets.wav",
	"hail_window":
		"res://assets/audio/freesound/processed/events/hail_window.ogg",
	"streetlamp_buzz_loop":
		"res://assets/audio/freesound/processed/props/streetlamp_buzz.ogg",
	"rain_on_metal":
		"res://assets/audio/freesound/processed/props/rain_on_metal.ogg",
	"sink_water":
		"res://assets/audio/freesound/processed/props/sink_water.ogg",
	"shower_water":
		"res://assets/audio/freesound/processed/props/shower_water.ogg",
	"elevator_machine_loop":
		"res://assets/audio/freesound/processed/beds/ambient_basement_elevator.ogg",
	"knock":
		"res://assets/audio/freesound/processed/mechanical/pipe_knock.ogg",
	"tick":
		"res://assets/audio/freesound/processed/mechanical/metal_tick.ogg",
	"thud":
		"res://assets/audio/freesound/processed/mechanical/building_thud.ogg",
	"bell":
		"res://assets/audio/freesound/processed/mechanical/elevator_bell.ogg",
	"pop":
		"res://assets/audio/freesound/processed/mechanical/appliance_pop.ogg",
	"creak":
		"res://assets/audio/freesound/processed/mechanical/timber_creak.ogg",
	"whistle_loop":
		"res://assets/audio/freesound/processed/mechanical/pressure_whistle_loop.ogg",
	"breath":
		"res://assets/audio/freesound/processed/mechanical/distant_breath.ogg",
	"vocal":
		"res://assets/audio/freesound/processed/mechanical/operator_whistle.ogg",
	"murmur_loop":
		"res://assets/audio/freesound/processed/mechanical/line_murmur_loop.ogg",
	"hum_loop":
		"res://assets/audio/freesound/processed/mechanical/mechanical_hum_loop.ogg",
	"buzz_loop":
		"res://assets/audio/freesound/processed/mechanical/electrical_buzz_loop.ogg",
	"agitate_loop":
		"res://assets/audio/freesound/processed/mechanical/washer_agitate_loop.ogg",
	"vantry_chirp":
		"res://assets/audio/freesound/processed/mechanical/vantry_line_chirp.ogg",
	"cellular_channel":
		"res://assets/audio/freesound/processed/cellular/cellular_channel_tick.ogg",
	"cellular_cilia":
		"res://assets/audio/freesound/processed/cellular/cellular_cilia_friction.ogg",
	"cellular_relay":
		"res://assets/audio/freesound/processed/cellular/cellular_relay_hiss.ogg",
	"cellular_vesicle":
		"res://assets/audio/freesound/processed/cellular/cellular_vesicle_release.ogg",
	# Object sounds that replaced shared placeholder keys, cut from CC0
	# recordings by art/tools/build_object_audio.py (ruling
	# audio_reuse_ceilings_20261201).
	"clock_tick":
		"res://assets/audio/freesound/processed/objects/clock_tick.ogg",
	"book_tap":
		"res://assets/audio/freesound/processed/objects/book_tap.ogg",
	"paper_rustle":
		"res://assets/audio/freesound/processed/objects/paper_rustle.ogg",
	"switch_click":
		"res://assets/audio/freesound/processed/objects/switch_click.ogg",
	"radiator_knock":
		"res://assets/audio/freesound/processed/objects/radiator_knock.ogg",
	"key_clink":
		"res://assets/audio/freesound/processed/objects/key_clink.ogg",
	"toaster_pop":
		"res://assets/audio/freesound/processed/objects/toaster_pop.ogg",
	"latch_click":
		"res://assets/audio/freesound/processed/objects/latch_click.ogg",
	"fridge_hum_loop":
		"res://assets/audio/freesound/processed/objects/fridge_hum_loop.ogg",
	"glass_slide":
		"res://assets/audio/freesound/processed/objects/glass_slide.ogg",
	# Street warnings, cut from CC0 recordings by art/tools/build_street_warning_audio.py.
	"klaxon":
		"res://assets/audio/freesound/processed/traffic/klaxon.wav",
	"bulb_horn":
		"res://assets/audio/freesound/processed/traffic/bulb_horn.wav",
	"foot_gong":
		"res://assets/audio/freesound/processed/traffic/foot_gong.wav",
	"brake_shriek":
		"res://assets/audio/freesound/processed/traffic/brake_shriek.wav",
	"whip_crack":
		"res://assets/audio/freesound/processed/traffic/whip_crack.wav",
}
static var _cache: Dictionary = {}
static var _warned: Dictionary = {}


static func get_stream(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache[key]
	if not RECORDED.has(key):
		if not _warned.has(key):
			push_warning("PropAudio: unknown recorded key %s" % key)
			_warned[key] = true
		return null
	var path: String = RECORDED[key]
	if not ResourceLoader.exists(path):
		if not _warned.has(key):
			push_warning("PropAudio: recorded source missing for %s: %s" %
					[key, path])
			_warned[key] = true
		return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis and key.ends_with("_loop"):
		stream.loop = true
	elif stream is AudioStreamWAV and key.ends_with("_loop"):
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_cache[key] = stream
	return stream


static func clear_cache() -> void:
	_cache.clear()


static func release_stream(key: String, stream: AudioStream) -> void:
	# Scene-owned autoplay players may create decoder objects. Release only the
	# matching cache entry when that owner is torn down; other live players keep
	# their own resource reference and unrelated cached sounds remain warm.
	if _cache.get(key) == stream:
		_cache.erase(key)
