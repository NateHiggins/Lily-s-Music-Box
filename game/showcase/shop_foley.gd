extends RefCounted


## Short, local mechanical accents. Deterministic noise avoids touching the game RNG.
static func sound(trade: int) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 16000
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var raw := PackedByteArray()
	var count := 30400 if trade == 7 else 13600
	raw.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 215 + trade
	var prev := 0.
	var hiss := 0.
	var phase := 0.
	for n in count:
		var t := n / 16000.
		var noise := rng.randf_range(-1., 1.)
		var high := (noise - prev) * .5
		prev = noise
		hiss = lerpf(hiss, noise, .13)
		var v := 0.
		match trade:
			0, 3:
				var note := 89. if trade == 0 else 176.
				v = .55 * sin(TAU * t * note) * exp(-25. * t) + noise * exp(-47. * t)
				v += .27 * sin(TAU * t * note * 2.14) * exp(-14. * t)
			1:
				phase += TAU * (535. + 420. * sin(9. * t) + 65. * sin(t * 77.)) / 16000.
				v = (.33 * sin(phase) + .13 * sin(2. * phase) + .24 * high) * exp(-4.2 * t)
			2, 6:
				var arc := pow(maxf(0., cos(t * (51. if trade == 2 else 81.))), 4.)
				v = (
					(high * (.27 + .7 * arc) + .24 * sin(TAU * t * (1420. if trade == 2 else 120.)))
					* exp(-4.9 * t)
				)
			4:
				v = noise * exp(-81. * t) + .37 * sin(2221. * t) * exp(-22. * t) + high * exp(-15. * t)
			5, 8:
				v = (high * .55 + hiss) * sin(PI * minf(1., t / .81))
				if trade == 5:
					v += sin(TAU * t * 871.) * pow(maxf(0., cos(t * 39.)), 5.) * .38 * exp(-5. * t)
			7:
				for j in 9:
					var age := t - j * .114
					if age < 0.:
						break
					var ring := age * TAU * (523.25 if j % 3 else 659.25)
					v += .27 * (sin(ring) + .52 * sin(ring * 2.06) + .28 * sin(ring * 3.7)) * exp(-6.7 * age)
			9:
				var kick := fposmod(t, .098)
				v = (noise * .85 + .44 * sin(t * 966.)) * exp(-39. * kick - 1.9 * t)
			10:
				v = (
					(noise + sin(t * 1253.) * .41)
					* exp(-t * 3.1)
					* pow(maxf(0., cos(t * 37. + sin(t * 49.))), 6.)
				)
		v *= minf(1., n / 32.) * minf(1., (count - n) / 360.)
		raw.encode_s16(n * 2, roundi(26600. * tanh(v)))
	wave.data = raw
	return wave
