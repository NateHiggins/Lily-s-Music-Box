extends RefCounted
## Ten five-note passages on surveyed pavements. A passer-by gets the lower
## register. Each footfall re-arms on leaving its key, including in reverse.
## First key x,z, walking axis and a phrase in the same pentatonic key.
const RUNS = [
	[-232,-65,Vector3.BACK,[0,4,7,9,12]],
	[-232,-17,Vector3.BACK,[12,9,7,2,4]],
	[-232,31,Vector3.BACK,[4,2,0,7,4]],
	[-232,58,Vector3.BACK,[7,9,14,12,7]],
	[-119,190.65,Vector3.RIGHT,[9,4,7,2,0]],
	[15,224,Vector3.RIGHT,[0,7,4,9,7]],
	[111,-208,Vector3.RIGHT,[4,7,12,9,4]],
	[230,-23,Vector3.BACK,[2,4,9,7,12]],
	[230,21,Vector3.BACK,[12,7,9,4,2]],
	[113,192,Vector3.RIGHT,[7,4,2,9,0]]
]
var strips = []
var voices = []
var note_count = [0,0]
var previous = {}
var phrase = []
var seeking = false
var pending = []
var source = Vector3.INF
var hold = 0.
var notice = ""


# During the Overlook lesson either end starts a new attempt. Leave all
# other five-note improvisations (including the music rooms) unrestricted.
const ROW = [4, 7, 12, 9, 2]
var guide_deck = false
var row_finished_at = -1

func _lesson(pitch):
	if not pending.is_empty():
		var next = pending.size() if pending.front() == ROW.front() else 4 - pending.size()
		if pitch == ROW[next]:
			return true
	pending.clear()
	if pitch in [ROW.front(), ROW.back()]:
		return true
	notice = "Start at either end. Walk across all 5 keys."
	return false

func collect(run, pitch):
	if hold <= 0. or run[0][0].origin != source:
		pending.clear()
	source = run[0][0].origin
	hold = 5.
	if guide_deck and not _lesson(pitch):
		return
	pending.append(pitch)
	if pending.size()==5:
		phrase = pending.duplicate()
		seeking = true
		pending.clear()
		if guide_deck:
			row_finished_at = note_count[0] + 1
			notice = "All 5 keys!"
		else:
			notice = "5 notes saved   •   Ask someone for a music room"
	else:
		notice = "Step on 5 piano keys   •   %d / 5" % pending.size()


func pause_phrase():
	pending.clear()
	hold = 0.
	notice = ""
var last_pitch = [-1,-1]


func sample():
	# A struck bar with a short, inharmonic attack and a softer wooden body.
	var wav = AudioStreamWAV.new()
	wav.mix_rate = 24000
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var data = PackedByteArray()
	data.resize(2 * wav.mix_rate)
	for i in wav.mix_rate:
		var t = float(i)/wav.mix_rate
		var phase = TAU*329.628*t
		var wave = sin(phase)*exp(-5.5*t) + .32*sin(phase*3.97)*exp(-19.*t)
		wave += .16*sin(phase*6.18)*exp(-52.*t)
		data.encode_s16(i*2,int(20800.*wave*minf(t*300.,1.)*minf((1.-t)*70.,1.)))
	wav.data = data
	return wav


func install(w):
	var wav = sample()
	for i in 6:
		var sound = AudioStreamPlayer3D.new()
		sound.stream = wav
		sound.max_distance = 13.
		sound.unit_size = 2.
		if AudioServer.get_bus_index("Music")>=0:
			sound.bus = "Music"
		w.add_child(sound)
		var light = MeshInstance3D.new()
		light.mesh = BoxMesh.new()
		light.mesh.material = w.materials[4 if i<3 else 7]
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.hide()
		w.add_child(light)
		var quaver = w.row.cast(w,"Quaver",Vector3.ZERO)
		quaver.hide()
		voices.append({"note":quaver,"sound":sound,"light":light,"left":0.,"base":Transform3D.IDENTITY})
	for row in RUNS:
		var start = Vector3(row[0],0,row[1])
		var keys = []
		for j in 5:
			var at = start + row[2]*(2.*j)
			var hit = w.blocks.ground(at)
			if hit.is_empty():
				continue
			var across = hit.normal.cross(row[2]).normalized()
			var base = Transform3D(Basis(across,hit.normal,across.cross(hit.normal)),hit.position)
			keys.append([base,row[3][j]])
			# Piano enamel inset in a brass threshold. The narrow raised
			# accidentals stay inside the clear lane between kerb fittings.
			base.basis.x *= .74
			w.mark(base,0,.031,0,1.38,.018,.94,0)
			w.mark(base,0,.042,0,1.32,.009,.88,1)
			w.mark(base,0,.049,0,1.24,.009,.78,5)
			for side in [-1,1]:
				w.mark(base,side*.48,.059,side*.295,.28,.019,.153,0)
				w.mark(base,side*.48,.07,side*.345,.28,.005,.024,1)
			var diamond = base*Transform3D(Basis(Vector3.UP,PI*.25),Vector3(0,.06,0))
			w.mark(diamond,0,0,0,.226,.009,.226,6)
			w.mark(diamond,0,.006,0,.143,.006,.143,1)
			w.mark(diamond,0,.012,0,.074,.007,.074,0)
		if keys.size():
			strips.append(keys)
		w.flush(35.)


func step(actor, pos, run, occupied, muted):
	for key in run:
		var local = key[0].affine_inverse()*pos
		if absf(local.x)>.53 or absf(local.z)>.51 or absf(local.y)>.24:
			continue
		occupied[actor] = key[0].origin
		if previous.get(actor) == key[0].origin:
			return
		var part = 0 if actor<0 else 1
		if part==0:
			collect(run,key[1])
		var voice = voices[3*part+note_count[part]%3]
		voice.base = key[0]
		voice.left = .93
		voice.sound.position = key[0].origin+Vector3.UP*.18
		voice.sound.pitch_scale = pow(2.,key[1]/12.)*(1. if part==0 else .5)
		voice.sound.volume_db = -11. if part==0 else -19.
		if not muted:
			voice.sound.play()
		last_pitch[part] = key[1]
		note_count[part] += 1
		return


func advance(w,delta,pos):
	if voices.is_empty():
		return
	if hold>0.:
		hold -= delta
		if hold<=0.:pause_phrase()
	var occupied = {}
	var quiet = w.row.busy or w.calls.roost.active != null
	for run in strips:
		if run[0][0].origin.distance_squared_to(pos)>22.*22.:
			continue
		step(-1,pos,run,occupied,quiet)
		for i in w.blocks.walkers:
			var actor = w.blocks.walkers[i].node
			if actor.visible and actor.position.distance_squared_to(pos)<144.:
				step(i,actor.position,run,occupied,quiet)
	previous = occupied
	for voice in voices:
		if voice.left<=0.:
			continue
		voice.left = maxf(0.,voice.left-delta)
		voice.note.visible = voice.left>0.
		if voice.note.visible:
			var t = 1.-voice.left/.93
			var dir = pos-voice.base.origin
			voice.note.position = voice.base*Vector3(.38+.32*sin(4.*t),.16+1.19*t,0)
			voice.note.rotation = Vector3(0,atan2(dir.x,dir.z),.44*cos(t*6.))
			voice.note.scale = Vector3.ONE*(.03+.29*sin(PI*t))
		voice.light.visible = voice.left>.45
		if voice.light.visible:
			var a = (voice.left-.45)/.48
			voice.light.transform = voice.base * Transform3D(
				Basis.from_scale(Vector3(.89*a,.012,.064+.57*a*a)),
				Vector3(0,.09,0))
