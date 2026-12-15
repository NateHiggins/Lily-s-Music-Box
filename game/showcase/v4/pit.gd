extends RefCounted
## Four banks of eight spatial voices. The seat determines the pitch or drum.
const HZ = [196., 246.94, 293.66, 329.63, 392., 493.88, 587.33, 659.26]
const NAMES = ["Bell", "Bass", "Clarinet", "Brushes"]
const KIT = ["Kick", "Snare", "Hat", "Tom", "Kick", "Brush", "Ride", "Rim"]
const SCALE = ["G", "B", "D", "E", "G", "B", "D", "E"]
const RATE = 22050


static func label(voice, seat):
	var n = (seat - 1) % 8
	return KIT[n] if voice == 3 else NAMES[voice] + " " + SCALE[n]


static func make(parent, voice, index):
	var hz = HZ[index]
	if voice == 0:
		return preload("res://showcase/ink_band.gd").make_bell(parent, hz)
	var audio = AudioStreamPlayer3D.new()
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	var samples = PackedByteArray()
	var length = int(RATE * [.36, .48, .28, .32][voice])
	samples.resize(length * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1929 + index
	var previous = 0.
	for i in length:
		var t = float(i) / RATE
		var a = TAU * t * hz
		var noise = rng.randf_range(-1., 1.)
		var y = 0.
		match voice:
			1:
				# String pulled sharp, then settling. Finger noise dies before the fundamental.
				a = a * .25 + .35 * (1. - exp(-45. * t))
				y = (
					(
						sin(a)
						+ .46 * sin(2. * a) * exp(-6. * t)
						+ (.24 * sin(3. * a) + .1 * noise) * exp(-35. * t)
					)
					* exp(-7. * t)
				)
			2:
				# Closed bore, late vibrato and a soft tongue attack.
				a += .07 * sin(34. * t) * minf(t * 8., 1.)
				y = (
					(.8 * sin(a) + .26 * sin(3. * a) + .09 * sin(5. * a) + .035 * noise)
					* minf(t * 65., 1.)
					* exp(-4. * t)
				)
			3:
				var brush = noise - previous
				match index:
					0, 4:
						y = (
							1.25
							* sin(TAU * (48. + index * 3.) * t + 6. * (1. - exp(-55. * t)))
							* exp(-14. * t)
						)
					1, 5:
						y = (.68 * noise + .48 * sin(1200. * t) * exp(-12. * t)) * exp(-18. * t)
						if index == 5:
							y *= minf(18. * t, 1.) * 2.
					2, 6:
						y = (
							(.31 * brush + .13 * sin(9.71 * a) + .11 * sin(6.01 * a))
							* exp((-51. if index == 2 else -12.) * t)
						)
					3:
						y = sin(810. * t + 2. * (1. - exp(-70. * t))) * exp(-13. * t)
					7:
						y = (.64 * sin(2.1 * a) + .52 * sin(3.4 * a) + .23 * brush) * exp(-59. * t)
		previous = noise
		var fade = minf(t * 700., 1.) * minf((length - i - 1) / 660., 1.)
		samples.encode_s16(2 * i, roundi(clampf(y * fade, -1.75, 1.75) * 17000.))
	wav.data = samples
	audio.stream = wav
	parent.add_child(audio)
	return audio
