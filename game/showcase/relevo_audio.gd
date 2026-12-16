extends Node
## ¡Relevo! • La última tanda. D minor, 150 bpm. The club's 30 Hz clock
## divides exactly into sixteenths. Build one short sample per instrument
## at its first entrance and transpose it at the player, never on city load.
const RATE = 22050
# Bass root, chord quality, alternating pairs of sixteenth and melody
# semitones from D4. The turnaround borrows C sharp from the dominant.
const SCORE = [
	[0, "minor", [0, 0, 3, 3, 6, 5, 8, 7, 11, 7, 13, 5, 14, 3]],
	[-2, "major", [2, 2, 4, 5, 6, 2, 10, 10, 12, 5]],
	[-4, "major", [0, 8, 3, 7, 5, 5, 6, 3, 10, 0, 12, 3, 15, 5]],
	[-5, "seven", [0, 7, 4, 5, 6, 2, 9, -1, 14, 2]],
	[0, "minor", [0, 3, 3, 5, 6, 7, 8, 12, 11, 12, 13, 10, 14, 7]],
	[5, "minor", [2, 8, 4, 5, 6, 8, 10, 12, 12, 10, 14, 8]],
	[-5, "seven", [0, 7, 3, 2, 6, -1, 8, 2, 11, 5, 13, 7, 14, 11]],
	[0, "minor", [0, 12, 3, 7, 6, 3, 8, 0, 14, 2]],
	[3, "major", [0, 3, 4, 7, 6, 10, 9, 12, 12, 10]],
	[-2, "major", [2, 5, 5, 7, 6, 5, 8, 2, 12, 10, 15, 12]],
	[0, "minor", [0, 15, 3, 14, 6, 12, 8, 7, 11, 3, 14, 7]],
	[0, "minor", [0, 12, 6, 7, 8, 12, 12, 7]],
	[-4, "major", [0, 8, 3, 12, 6, 15, 8, 12, 11, 8, 14, 7]],
	[5, "minor", [0, 5, 4, 0, 6, 3, 9, 5, 12, 8, 15, 7]],
	[-5, "seven", [0, 5, 3, 2, 6, -1, 8, 2, 10, 5, 12, 7, 14, 11]],
	[0, "minor", [0, 12, 4, 7, 6, 3, 8, 0, 13, -5, 15, -1]]
]
const LENGTH = {
	"bass": .52, "wood": .39, "horn": .36, "minor": .20, "major": .20, "seven": .20,
	"kick": .21, "rim": .12, "shaker": .09, "bell": .64, "jump": .16, "coin": .22,
	"hurt": .16, "hit": .11, "special": .34, "ko": .28,
}
const LEVELS = {
	"bell": -17., "coin": -18., "jump": -18., "hurt": -13., "hit": -13.,
	"special": -15., "ko": -14.
}
var _bank = {}
var _voices = []
var _tick = -1
var _phase = ""
var _age = 0.
var _ducked = false
var _volume = 0.
var _last_sound = {}


func _ready():
	set_process(false)


func quiet():
	_tick = -1
	_phase = ""
	_last_sound.clear()
	_ducked = false
	_volume = 0.
	for player in _voices:
		player.stop()
	set_process(false)


func duck(enabled: bool):
	_ducked = enabled


func _process(delta):
	_age += delta
	var target = -22. if _ducked or _age > .50 else 0.
	var change = move_toward(_volume, target, 80. * delta) - _volume
	if change:
		_volume += change
		for player in _voices:
			if player.playing:
				player.volume_db += change
	if _age > 2.:
		set_process(false)


func play_tick(s: Dictionary):
	if s.phase not in ["play", "won", "lost"]:
		if _tick >= 0:
			quiet()
		return
	if _tick == s.tick and _phase == s.phase:
		return
	if s.tick < _tick or (_phase != "play" and s.phase == "play"):
		quiet()
	_age = 0.
	set_process(true)
	if s.phase == "play":
		var step = floori(s.tick / 3.)
		if _tick < 0 or step != floori(_tick / 3.):
			_measure(step, s.zone, s.wave == 14, s.go)
		for sound in s.events:
			if not LEVELS.has(sound) or s.tick - _last_sound.get(sound, -30) < 3:
				continue
			_last_sound[sound] = s.tick
			var tone = 0
			if sound in ["hit", "hurt", "ko"]:
				tone = s.tick % 5 - 2
			elif sound == "coin":
				tone = [0, 3, 7, 12][step % 4]
			_note(sound, tone, LEVELS[sound], true)
	elif _phase != s.phase:
		_note("bell", 0 if s.phase == "won" else -8, -13., true)
		_note("bass", 0, -12.)
		_note("major" if s.phase == "won" else "minor", 0, -16.)
		_note("horn", 12 if s.phase == "won" else -5, -17.)
	_tick = s.tick
	_phase = s.phase


func _measure(step, zone, boss, chase):
	var bar = (floori(step / 16.) + [0, 8, 4][zone]) % 16
	var beat = step % 16
	var line = SCORE[bar]
	var root = line[0]
	# The bass and strum trade the last eighth. The rail platform adds
	# an offbeat rim, then the foundry brings in the horn on the answer.
	if beat in [0, 6, 10]:
		_note("bass", root + (7 if beat == 6 else 0), -15. if beat == 0 else -18.)
	if beat in [2, 6, 9, 12] or (beat == 14 and (chase or boss)):
		_note(line[1], root, -19. if beat in [2, 12] else -21.)
	if beat in [0, 8] or (boss and beat == 11):
		_note("kick", 0, -17.)
	if beat in [4, 12] or (beat == 15 and (zone == 1 or bar % 4 == 3)):
		_note("rim", -3 if beat == 12 else 0, -20.)
	if beat % 2 == 0 or (beat == 7 and zone != 0):
		_note("shaker", 2 if beat % 4 else -2, -23. if beat % 4 else -27.)
	var lead = line[2]
	var brass = (bar >= 8 and bar % 2 == 1) or (zone == 2 and bar % 4 == 2)
	for i in range(0, lead.size(), 2):
		if lead[i] == beat:
			_note("horn" if brass else "wood", lead[i + 1], -17. if brass else -15.)
			if (chase or boss) and beat in [0, 8]:
				_note("wood", lead[i + 1] - 12, -21.)


func _note(key, pitch, level, effect = false):
	if not _bank.has(key):
		_bank[key] = _make(key)
	var voice
	for player in _voices:
		if not player.playing:
			voice = player
			break
	if voice == null:
		if _voices.size() >= 20:
			return
		voice = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	voice.stream = _bank[key]
	voice.bus = &"Gameplay" if effect else &"Diegetic"
	voice.pitch_scale = pow(2., pitch / 12.)
	voice.volume_db = level + _volume
	voice.play()


static func _strum(t: float, third: float, seventh: bool) -> float:
	var a = TAU * 293.665
	var y = sin(a * t) * exp(-17. * t)
	if t > .005:
		y += sin(a * third * (t - .005)) * exp(-13. * (t - .005))
	if t > .010:
		y += sin(a * 1.49831 * (t - .010)) * exp(-16. * (t - .010))
	if t > .015:
		y += sin(a * (1.7818 if seventh else 2.) * (t - .015)) * exp(-20. * (t - .015))
	return y * .42


static func _make(key):
	var sample = AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	var n = roundi(LENGTH[key] * RATE)
	var pcm = PackedByteArray()
	pcm.resize(n * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1929
	var last = 0.
	for i in n:
		var t = float(i) / RATE
		var a = TAU * 293.665 * t
		var noise = rng.randf_range(-1., 1.)
		var brush = noise - last
		last = noise
		var y = 0.
		match key:
			"wood":
				y = sin(a) * exp(-10. * t) + .38 * sin(4.01 * a) * exp(-46. * t)
				y += .23 * (sin(9.81 * a) + noise) * exp(-160. * t)
			"bass":
				var b = a * .25 + .68 * (1. - exp(-80. * t))
				y = (sin(b) + .5 * sin(2. * b) + .27 * sin(3. * b)) * exp(-7. * t)
				y += .17 * brush * exp(-85. * t)
			"minor", "major", "seven":
				y = _strum(t, 1.18921 if key == "minor" else 1.25992, key == "seven")
				y += .26 * brush * exp(-65. * t)
			"horn":
				var b = a + .12 * sin(t * 33.) + .43 * exp(-56. * t)
				y = sin(b) + .48 * sin(2. * b) + .26 * sin(3. * b) + .16 * sin(4. * b)
				y *= minf(t * 70., 1.) * exp(-6. * t)
			"kick":
				y = 1.4 * sin(t * 324. + 6. * (1. - exp(-62. * t))) * exp(-18. * t)
			"rim":
				y = (noise + .7 * sin(a * 2.6) + .6 * sin(a * 3.71)) * exp(-49. * t)
			"shaker":
				y = brush * minf(1., t * 155.) * exp(-44. * t)
			"jump":
				y = sin(TAU * t * (220. + 1450. * t)) * exp(-11. * t)
			"coin":
				y = sin(a * 4.) * exp(-22. * t) + .55 * sin(a * 6.) * exp(-13. * t)
			"bell":
				y = (sin(a * 2.) + .36 * sin(a * 4.83) + .21 * sin(a * 7.11)) * exp(-6. * t)
			"hit":
				y = (noise + .94 * sin(a * .8)) * exp(-41. * t)
			"hurt":
				y = (.42 * noise + sin(TAU * t * (212. - 600. * t))) * exp(-18. * t)
			"special":
				y = (brush * .33 + sin(TAU * t * (164. + 1120. * t))) * sin(9.2 * t) * exp(-4. * t)
			"ko":
				y = (.66 * noise + 1.2 * sin(t * 530. + 7. * (1. - exp(-40. * t)))) * exp(-13. * t)
		var edge = minf(1., t * 950.) * minf(1., (n - i - 1) / 420.)
		pcm.encode_s16(i * 2, roundi(clampf(edge * y, -1.62, 1.62) * 19500.))
	sample.data = pcm
	return sample
