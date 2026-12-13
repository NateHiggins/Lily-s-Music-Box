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
var channels := {}
var active := {}

var kit_trim: Node3D
var wire_mesh: Mesh
const FINISH := {"Nickel":"nickel_plated","Pearl":"porcelain","Black":"bakelite_black","Gold":"brass"}

func fit(c: RefCounted) -> bool:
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
		var parent: Node3D = c.bass if parts[0]=="Bass" else kit_trim if parts[0]=="Kit" else keyboard
		part.reparent(parent,false)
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

func _target(midi: int, press: float) -> Vector3:
	return keys[midi].rest + Vector3.UP * (.036*(1.-press) - float(keys[midi].travel)*smoothstep(.65,1.,press))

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
	key.draw.position = Vector3.DOWN*float(key.travel)*depth
	var result := {"point":frame*target,"press":press,"depth":depth,"midi":hit.midi}
	hands[side] = result
	return result

func rest() -> void:
	for midi in active.values():
		if is_instance_valid(keys[midi].draw): keys[midi].draw.position = Vector3.ZERO
	active.clear()

func clear() -> void:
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
		var triangular:=maxf(0.,minf((t-stop)/(.70-stop),(1.-t)/.30))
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
	return Vector3(float(current.offset)*float(note.pull),0.,0.)
