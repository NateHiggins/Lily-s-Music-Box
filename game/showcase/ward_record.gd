extends RefCounted
## One local test pressing. The shop's punches form the call and the
## visitor's five footsteps supply the answer. No file or catalogue edits.
const RATE = 24000
const BASS = [
	[0,4,7,8],[9,7,4,3],[2,5,9,8],[7,5,4,2],
	[0,2,4,7],[5,9,12,11],[7,5,4,2],[0,4,7,6],
	[5,7,9,11],[5,4,2,1],[0,7,9,7],[9,7,4,3],
	[2,4,5,6],[7,9,11,7],[0,4,7,11],[0,7,12,0]
]
const CHORD = [
	[4,9,14],[4,7,12],[5,9,12],[5,11,14],
	[4,7,12],[5,9,14],[5,11,14],[4,9,12],
	[5,9,12],[5,8,12],[4,9,12],[4,7,12],
	[5,9,12],[5,11,14],[4,9,14],[4,7,9,12]
]
var worker: Thread
var waiting = []
var label = ""
var cutting = ""
var stream: AudioStreamWAV


func press(title_text, trade, order, phrase):
	var punches = order.duplicate()
	punches.reverse()
	waiting = [title_text,trade,punches,phrase.duplicate()]
	poll()


func poll():
	if worker:
		if worker.is_alive():return
		var audio = worker.wait_to_finish()
		worker = null
		if audio is PackedByteArray and not audio.is_empty():
			stream = AudioStreamWAV.new()
			stream.format = AudioStreamWAV.FORMAT_16_BITS
			stream.mix_rate = RATE
			stream.data = audio
			label = cutting
	if waiting.is_empty():return
	cutting = waiting[0]
	worker = Thread.new()
	var err = worker.start(compose.bind(waiting[1],waiting[2],waiting[3]),Thread.PRIORITY_LOW)
	waiting.clear()
	if err!=OK:
		worker = null
		push_warning("No worker available to cut a record")


func finish():
	if worker:
		worker.wait_to_finish()
		worker = null


# Offline mono mix on one worker. Only value data crosses the thread boundary.
# Piano, felt bass, reed, mallet, brush and side-stick share a sample cache.
static func tone(part:int, midi:int, key:int, cache:Dictionary, rng:RandomNumberGenerator) -> PackedFloat32Array:
	var tag := part*128+midi
	if cache.has(tag):return cache[tag]
	var length:float = [.83,.52,.68,1.14,.13,.09][part]
	var size := roundi(length*RATE)
	var v := PackedFloat32Array()
	v.resize(size)
	var hz := 440.*pow(2.,(midi+key-69.)/12.)
	var prev := 0.
	for i in size:
		var t := float(i)/RATE
		var a := TAU*hz*t
		var y := 0.
		match part:
			0:
				y = (sin(a)+.33*sin(2.006*a)+.12*sin(3.01*a)*exp(-14.*t))*exp(-4.8*t)
			1:
				a += .27*(1.-exp(-65.*t))
				y = (sin(a)+.38*sin(2.*a)+.29*sin(3.*a)*exp(-17.*t))*exp(-5.6*t)
			2:
				a += .055*sin(35.*t)+.64*exp(-23.*t)
				y = (sin(a)+.24*sin(a*3.)+.11*sin(a*5.))*minf(t*32.,1.)*exp(-2.7*t)
			3:
				y = (sin(a)+.27*sin(a*3.97)*exp(-14.*t))*exp(-4.1*t)
			4,5:
				var noise := rng.randf_range(-1.,1.)
				y = (noise-prev)*.65
				prev = noise
				if part==5:y += .7*sin(11900.*t)*exp(-55.*t)
				y *= exp(-34.*t)
		v[i] = y*minf(t*560.,1.)*minf((length-t)*40.,1.)
	cache[tag] = v
	return v


static func compose(trade:int, order:Array, phrase:Array) -> PackedByteArray:
	var key := trade%5-2
	var beat := 60./(118.+4.*(trade%6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1941+trade
	var cache := {}
	var events := []
	var answer := phrase if phrase.size()==5 else [0,4,9,7,2]
	var voice := 2 if trade%2==0 else 3
	events.append([.46,5,0,.064])
	for bar in 16:
		var base := bar*4.+.74
		var last := bar==15
		for i in 4:
			if last and i>0:break
			var when := base+i+rng.randf_range(-.014,.014)
			events.append([when,1,38+BASS[bar][i],.30 if i%2==0 else .245])
			events.append([when,4,0,.042 if i%2==0 else .087])
			if i%2:
				events.append([when+.64,4,0,.048])
				events.append([when+.012,5,0,.063])
		# A brushed pickup into the bridge and a soft triplet fill into the tag.
		if bar in [7,14]:
			for j in 3:
				events.append([base+3.+j/3.,5,0,.047+.016*j])
		var comp := [0.] if last else ([.65,2.] if bar%2==0 else [1.,2.66])
		for at in comp:
			for j in CHORD[bar].size():
				events.append([base+at+.011*j,0,50+CHORD[bar][j],.096])
		if last:
			events.append([base,2,74,.19])
			events.append([base+.61,3,86,.17])
		elif bar%4 in [0,2]:
			var pattern := [0.,.66,1.66,2.,3.] if order.size()==5 else [0.,1.,1.66,2.66]
			for j in order.size():
				var index:int = order[j] if bar<8 else order[order.size()-1-j]
				var note:int = [0,4,7][index] if bar!=8 else [0,5,9][index]
				events.append([base+pattern[j],voice,62+note,.205])
		else:
			var pattern := [0.,.67,1.67,2.,3.] if bar%4==1 else [.01,1.,1.68,2.65,3.31]
			for j in 5:
				var note:int = answer[j] if bar!=9 else [12,8,5,2,0][j]
				events.append([base+pattern[j],5-voice,62+note,.195])
	var mix := PackedFloat32Array()
	mix.resize(ceili((63.*beat+1.)*RATE))
	for event in events:
		var offset := roundi(event[0]*beat*RATE)
		var samples := tone(event[1],event[2],key,cache,rng)
		var gain:float = event[3]*rng.randf_range(.91,1.07)
		for j in mini(samples.size(),mix.size()-offset):
			mix[offset+j] += samples[j]*gain
	var bytes := PackedByteArray()
	bytes.resize(mix.size()*2)
	var delay := roundi(beat*RATE*.66)
	for i in mix.size():
		var x := mix[i]
		if i>=delay:x += .086*mix[i-delay]
		bytes.encode_s16(2*i,roundi(30300.*tanh(1.42*x)))
	return bytes
