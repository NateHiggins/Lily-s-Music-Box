extends RefCounted
## Display action only. Both instruments follow the existing live transport.
const PITCH := 1.0 / 43.0
const NATURALS := [0, 2, 4, 5, 7, 9, 11]
const WIRES := ["E1", "A1", "D2", "G2"]
const SEGMENTS := 32
var frame: Transform3D
var keys := {}
var original: Array[MeshInstance3D] = []
var keyboard: Node3D
var hands := {}
var wires := []
var pluck_position := .70
var channels := {}
var active := {}
var _fitted_piano: bool = ProjectSettings.get_setting("application/run/main_scene") == "res://showcase/v4.tscn"

var kit_trim: Node3D
var registers_by_type := {}
var bell_keys := {}
var wire_mesh: Mesh

# The recording remains intact. Quiet stage doubles follow its contact clock.
var voice: AudioStreamPlayer
var shaker: AudioStreamPlayer
var next_note := 0
var next_hat := 0
var cymbals := {}
var hat_travel := .021
var press_last := 0.
var playhead := 0.
var recoil_start := -1.
var hat_cues: Array = []

func _tone(kind: String) -> AudioStreamPlayer:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(22050)
	for i in 11025:
		var t := i / 22050.
		var p := TAU * 523.251 * t
		var value := sin(p) + .32*sin(2.76*p) + .15*sin(5.4*p)
		var gain := exp(-9.*t)
		if kind == "Reed":
			value = sin(p)+.34*sin(2.*p)+.21*sin(3.*p)+.12*sin(5.*p)
			gain = smoothstep(0.,.042,t)*(1.-smoothstep(.11,.34,t))
		elif kind == "Jingle":
			value = sin(8.31*p)+sin(9.17*p)+sin(11.12*p)+sin(13.03*p)
			gain = exp(-32.*t)
		pcm.encode_s16(2*i,int(7800.*value*gain*minf(1.,t*900.)*(1.-smoothstep(.41,.5,t))))
	wav.data = pcm
	var channel := AudioStreamPlayer.new()
	keyboard.add_child(channel)
	channel.stream = wav
	channel.volume_db = -25. if kind == "Jingle" else -21.
	return channel

func score_stops(row: Dictionary, attacks: Array) -> void:
	if not row.action.is_empty(): voice = _tone(row.action)
	if row.jingle:
		shaker = _tone("Jingle")
		hat_cues = attacks

func accompany(seconds: float) -> void:
	playhead=seconds
	if voice:
		while next_note < channels.right.size() and channels.right[next_note].at <= seconds:
			var note: Dictionary = channels.right[next_note]
			next_note += 1
			if seconds - note.at < .12:
				voice.pitch_scale = pow(2.,(note.midi-72.)/12.)
				voice.play()
	if shaker:
		while next_hat < hat_cues.size() and hat_cues[next_hat].time <= seconds:
			if seconds - hat_cues[next_hat].time < .12: shaker.play()
			next_hat += 1

func registers(row: Dictionary) -> void:
	for group: String in registers_by_type:
		for part in registers_by_type[group]:
			part.visible = row.jingle if group == "Jingle" else row.action == group

func pedal(amount: float) -> void:
	# Only the upper plate moves. As the pedal releases the bronze rocks
	# about its felt washer, with the amplitude bounded by the open gap.
	if press_last>=.82 and amount<.82: recoil_start=playhead
	press_last=amount
	var age=maxf(0.,playhead-recoil_start)
	var tilt=.061*(1.-amount)*exp(-age*9.)*sin(57.*age)
	for plate in cymbals:
		if not is_instance_valid(plate):continue
		var base: Transform3D=cymbals[plate]
		plate.transform=Transform3D(Basis(Vector3.RIGHT,tilt)*base.basis,base.origin+Vector3.DOWN*hat_travel*amount)
	for part in registers_by_type.get("Jingle",[]):
		part.position.y = -.021*amount

const FINISH := {"Nickel":"nickel_plated","Pearl":"porcelain","Black":"bakelite_black","Gold":"brass"}

func fit(c: RefCounted) -> bool:
	pluck_position = c.pluck_position
	frame = c.piano_frame
	var stock: Node = c.bar.destination.get_parent().get_node("BarFurniture")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes("res://showcase/trio.glb"),"",state)!=OK: return false
	var model := doc.generate_scene(state)
	if not model: return false
	keyboard = Node3D.new()
	stock.add_child(keyboard)
	keyboard.global_transform = frame
	kit_trim = Node3D.new()
	c.kit.add_child(kit_trim)
	hat_travel=float(c.kit_data.pivots.get("HiHatUpper",{}).get("travel_m",.021))
	for plate in c.kit.find_children("*","MeshInstance3D",true,false):
		if str(plate.get_meta("harukiya_drum_part","")).begins_with("DrumKit_HiHatUpper_"):
			cymbals[plate]=plate.transform
	var finishes := {}
	for slot: String in FINISH:
		var mat := MatLib.get_mat(FINISH[slot]).duplicate() as StandardMaterial3D
		mat.uv1_triplanar = false
		mat.uv1_scale = Vector3.ONE / float(MatLib.SETS[FINISH[slot]][3])
		mat.normal_scale = .08
		mat.roughness = .54
		if slot=="Gold": mat.albedo_color = Color("#ffcf80")
		if slot=="Nickel":
			mat.emission_enabled = true
			mat.emission = Color("#c49163")
			mat.emission_energy_multiplier = .18
		finishes[slot] = mat
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var parts := str(part.name).split("_")
		var mat: StandardMaterial3D = finishes[parts[-1]]
		part.mesh.surface_set_material(0,mat)
		if parts[0]=="Wire":
			wire_mesh = part.mesh
			continue
		var parent: Node3D = c.bass if parts[0]=="Bass" else kit_trim if parts[0] in ["Kit","Jingle"] else keyboard
		part.reparent(parent,false)
		if parts[0] in ["Bell","Jingle","Reed","Celesta"]:
			var group := str(parts[0])
			if group == "Bell":
				bell_keys[int(parts[1])] = part
				group = "Celesta"
			if not registers_by_type.has(group): registers_by_type[group] = []
			registers_by_type[group].append(part)
			part.hide()
		if parts[0]!="Key": continue
		var midi := int(parts[1])
		var black := parts[-1]=="Black"
		var n := floori((midi-24)/12.)*7+NATURALS.find((midi-24)%12-int(black))
		var rest := Vector3(.5-(n+(1. if black else .5))*PITCH,.686 if black else .670,-.372 if black else -.458)
		keys[midi]={"draw":part,"rest":rest,"travel":.009 if black else .012}
	model.free()
	if keys.size()!=73 or not wire_mesh: return false
	for draw: MeshInstance3D in stock.find_children("*","MeshInstance3D",true,false):
		if str(draw.get_meta("bar_furniture_part","")).begins_with("Piano__key_"):
			original.append(draw)
			draw.hide()
	# The source has hand and attack time only. These pitches are estimates
	# from the harmonic onsets in the song, aligned in score order by hand.
	var pitches: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/piano_notes.json"))
	for side: String in ["left", "right"]:
		var rows: Array = c.attacks["piano"+side]
		var seq := []
		for i in rows.size():
			seq.append({"at":float(rows[i].time),"midi":int(pitches[side][i]),"strength":float(rows[i].strength)})
		channels[side] = seq
	for i in WIRES.size():
		_wire(c.bass, i, c.STRINGS[i])
	# Sit on the front of the bench so the raised keys are within reach.
	var seat: Vector3 = c.seated.adela_voss.world_support
	c._place_seated("adela_voss", seat - frame.basis.z * .005, frame.basis.z)

	return true

# Adela plays with the index pad. Lift the thumb from its root and arch
# the other fingers clear of adjacent keys during the 12 mm white-key dip.
func piano_curl(finger: String, joint: int, press: float) -> float:
	if not _fitted_piano:
		return 4. if finger == "Thumb" else 9.
	match finger:
		"Thumb": return -10. - 10. * press if joint == 1 else 4.
		"Middle": return 6. - 8. * press if joint == 1 else 8.
		"Ring": return 5. - 4. * press if joint == 1 else 8.
		_: return 7. if joint == 1 else (10. if joint == 2 else 9.)

func _target(midi: int, press: float) -> Vector3:
	# Finish the approach before the key starts moving. Follow the key
	# through its full travel and lift only after it has returned to rest.
	var approach := smoothstep(0., .65, press) if _fitted_piano else press
	return keys[midi].rest + Vector3.UP * (.036*(1.-approach) - float(keys[midi].travel)*smoothstep(.65,1.,press))

func piano(side: String, seconds: float) -> Dictionary:
	var seq: Array = channels[side]
	var i := 0
	while i+1 < seq.size() and seconds >= float(seq[i+1].at): i += 1
	var hit: Dictionary = seq[i]
	var next: Dictionary = seq[mini(i+1,seq.size()-1)]
	var age := seconds - float(hit.at)
	var gap := float(next.at) - float(hit.at)
	var release := minf(.23, gap*.42) if gap>0. else .23
	var press := smoothstep(-.10,0.,age) * (1. - smoothstep(.025,release,age))
	var target := _target(hit.midi,press)
	if gap>0.:
		var travel := smoothstep(maxf(release*.65,gap-.29), gap-minf(.085,gap*.24),age)
		var down := smoothstep(gap-minf(.085,gap*.24),gap,age)
		target = target.lerp(_target(next.midi,down),travel)
		if down>0.:
			press = down
			hit = next
	if active.has(side):
		var old: Dictionary = keys[active[side]]
		old.draw.position = Vector3.ZERO
	var key: Dictionary = keys[hit.midi]
	active[side] = hit.midi
	var depth := smoothstep(.65,1.,press)
	if side == "right" and not bell_keys.is_empty():
		for bar in bell_keys.values(): bar.position.z = 0.
		bell_keys[int(hit.midi)%13].position.z = -.007*depth
	key.draw.position = Vector3.DOWN*float(key.travel)*depth
	var result := {"point":frame*target,"press":press,"depth":depth,"midi":hit.midi}
	hands[side] = result
	return result

func rest() -> void:
	press_last=0.
	recoil_start=-1.
	for plate in cymbals:
		if is_instance_valid(plate):plate.transform=cymbals[plate]
	for midi in active.values():
		if is_instance_valid(keys[midi].draw): keys[midi].draw.position = Vector3.ZERO
	active.clear()

func clear() -> void:
	rest()
	for draw in original:
		if is_instance_valid(draw): draw.show()
	if is_instance_valid(keyboard): keyboard.queue_free()
	if is_instance_valid(kit_trim): kit_trim.queue_free()

# Preserve the original peg windings and afterlength. Replace only the long
# straight run from nut to bridge with independently bending nickel links.
func _wire(bass: Node3D, index: int, lane: Dictionary) -> void:
	var source := bass.find_child("Bass_String_"+WIRES[index],true,false) as MeshInstance3D
	var data := source.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0,faces.size(),3):
		var y := (points[faces[i]].y + points[faces[i+1]].y + points[faces[i+2]].y)/3.
		if y<.63 or y>1.65: keep.append_array(faces.slice(i,i+3))
	data[Mesh.ARRAY_INDEX] = keep
	var ends := ArrayMesh.new()
	ends.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var finish := source.get_active_material(0)
	source.mesh=ends
	source.material_override=finish
	var wire := MultiMeshInstance3D.new()
	wire.name = WIRES[index]+"SpeakingLength"
	var stock := MultiMesh.new()
	stock.transform_format=MultiMesh.TRANSFORM_3D
	stock.mesh=wire_mesh
	stock.instance_count=SEGMENTS
	wire.multimesh=stock
	bass.add_child(wire)
	var a: Array=lane.nut
	var b: Array=lane.bridge
	wires.append({"mesh":stock,"start":Vector3(a[0],a[1],a[2]),"end":Vector3(b[0],b[1],b[2]),
		"age":10.,"stop":0.,"gain":0.,"attack":-10.,"offset":0.})
	_bend(index,0.,0.,0.)

func _bend(i: int, stop: float, pull: float, wave: float) -> void:
	var row: Dictionary=wires[i]
	var start: Vector3=row.start
	var end: Vector3=row.end
	var gauge: float=[1.22,1.09,.98,.86][i]
	var prev:=start
	for j in range(1,SEGMENTS+1):
		var t:=float(j)/SEGMENTS
		var f:=clampf((t-stop)/(1.-stop),0.,1.)
		var triangular:=maxf(0.,minf((t-stop)/(pluck_position-stop),(1.-t)/(1.-pluck_position)))
		var point:=start.lerp(end,t)
		point.x+=pull*triangular+wave*sin(PI*f)
		if stop>0.: point.z-=.003*minf(t/stop,1.-f)
		var d:=point-prev
		var basis:=Basis(Quaternion(Vector3.UP,d.normalized()))*Basis.from_scale(Vector3(gauge,d.length(),gauge))
		row.mesh.set_instance_transform(j-1,Transform3D(basis,prev))
		prev=point

func sound(note: Dictionary, now: float) -> Vector3:
	var index:=int(note.string)
	var current: Dictionary=wires[index]
	current.stop=float(note.stop)
	current.attack=float(note.seconds)
	current.gain=float(note.motion_strength)
	for i in wires.size():
		var row: Dictionary=wires[i]
		var elapsed:=now-float(row.attack)
		if i!=index and elapsed>.72 and row.age>.72: continue
		var pull:=0.
		var wave:=0.
		if elapsed<0.:
			pull=-.007*float(row.gain)*smoothstep(-.085,0.,elapsed)
		elif elapsed<.72:
			# Slow the visible fundamental to avoid aliasing at game frame rates.
			wave=-.007*float(row.gain)*exp(-6.*elapsed)*cos(TAU*(7.+i*.85)*elapsed)
		row.age=elapsed
		row.offset=pull+wave
		_bend(i,float(row.stop),pull,wave)
	# Follow the same point of the stopped string as the wire mesh, including
	# its depth towards the fingerboard and the decaying fundamental.
	if pluck_position != .70:
		var f := (pluck_position - float(current.stop)) / (1. - float(current.stop))
		var bend := float(current.offset) * (sin(PI*f) if current.age >= 0. else 1.)
		var depth := -.003 * (1. - f) if current.stop > 0. else 0.
		return Vector3(bend,0.,depth) * float(note.pull)
	return Vector3(float(current.offset)*float(note.pull),0.,0.)
