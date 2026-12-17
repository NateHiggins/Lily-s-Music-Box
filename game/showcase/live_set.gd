extends Camera3D
## A second eye on the same room. The player camera keeps its transform, so
## cutting back to a listener never changes their position or gaze.
signal floor_changed(walking: bool)

const CITY_FAR := 3200.0
# The back bar fills these frames. Avoid drawing the streets behind its wall.
const COUNTER_INSERTS := ["fizz", "dance", "till", "toast", "smoke"]

# Each mark is in seconds on the performance transport. The negative space
# between phrases is the visitor's: walk the room and choose an angle.
const EDIT := [
	# Trace the invitation from the room to the first piano run and brushes.
	[0.0, "house"], [2.14, "keys"], [4.1, "till"], [5.86, "brushes"], [9.4, "floor"],
	[18.27, "adela"], [22.59, "profile"], [26.91, "bass"], [31.48, "floor"],
	[43.9, "iron"], [48.0, "river"], [51.73, "toast"], [53.9, "drums"],
	[58.2, "floor"], [72.43, "duet"], [74.94, "keys"],
	[80.5, "floor"], [101.69, "breaker"], [103.08, "drums"], [105.36, "dance"], [107.72, "profile"],
	[113.29, "lily"], [116.47, "floor"], [127.5, "marquee"],
	[133.5, "truss"], [137.55, "permit"], [139.45, "strings"], [145.0, "floor"],
	[154.1, "refrain"], [160.43, "reply"], [164.8, "floor"],
	[172.6, "carillon"], [175.5, "bow"]
]

var cuts: Array = EDIT
var exterior_frames := {}
var skyline: Node3D
const ROOF_ACTS := {
	# Relative to the scaled actor pivot. Keep the camera above the roof.
	"Tank":[.19,2.36], "Chorus":[.69,1.48], "Clock":[0.,2.16],
	"Insomniac":[.82,3.05], "Playbill":[.62,3.35], "Tug":[.83,2.87]
}

func is_outside(i: int) -> bool:
	return exterior_frames.has(i) or cuts[i][1] in ["iron", "river", "truss", "carillon", "marquee"]


func score_exteriors(id: String) -> void:
	# Copy only the cut records. Never mutate the shared seasonal score.
	exterior_frames = preload("res://showcase/programme.gd").NIGHTS[id][3]
	cuts = cuts.duplicate()
	# Open the final phrase to all three players without moving its downbeat.
	if cuts[-1][1] in ["duet", "drums"]:
		cuts[-1] = [cuts[-1][0], "bow"]
	if id=="a_threat_in_the_blue" and cuts[6][1]=="duet": cuts[6]=[cuts[6][0],"drums"]
	for i: int in exterior_frames:
		assert(cuts[i][1] != "floor")
		cuts[i] = [cuts[i][0], exterior_frames[i][0]]

var storm := false
var seasonal := false
var wash: Array = []
var tint := Color.WHITE
var key_frame: Node3D
var kit: Node3D
var rim_colors := {}
var room: Node3D
var bridge: Node3D
var carillon: Node3D
var crest: Node3D
var player_eye: Camera3D
var outdoor_precipitation := false
var upright: Node3D
var veil: ColorRect
var duration: float
var mark := -1
var walking := false
var stage_rims := {}
var invitation: Label


func setup(venue: Node3D, city: Node3D, eye: Camera3D, screen: CanvasLayer) -> void:
	room = venue
	skyline = city.adapter.root
	bridge = city.find_child("QueensboroBridge", true, false) as Node3D
	player_eye = eye
	cull_mask = eye.cull_mask
	outdoor_precipitation = eye.get_cull_mask_value(19)
	near = .035
	far = CITY_FAR
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color("#0d0714")
	screen.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.hide()


func begin(lights: Node3D) -> void:
	environment = player_eye.environment
	set_cull_mask_value(19,false)
	if is_instance_valid(invitation): invitation.queue_free()
	invitation = Label.new()
	invitation.add_theme_constant_override("outline_size", 5)
	invitation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	veil.get_parent().add_child(invitation)
	invitation.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	invitation.offset_top = 35
	invitation.hide()
	if lights != null:
		for spot: SpotLight3D in lights.get_children():
			if spot.light_color.r > .8 and spot.light_color.g < .1:
				stage_rims[spot] = spot.light_energy
				rim_colors[spot] = spot.light_color


func finish() -> void:
	far = CITY_FAR
	for spot: SpotLight3D in stage_rims:
		spot.light_energy = stage_rims[spot]
		spot.light_color = rim_colors[spot]
	if is_instance_valid(invitation):
		invitation.hide()
	mark = -1
	walking = false
	veil.hide()
	player_eye.make_current()


func walk_on(weight: float) -> void:
	var at := Vector3(-1.65, -.95, 33.12).lerp(Vector3(-1.45, -.52, 33.40), weight)
	var aim := Vector3(-.04, -1.51, 34.70).lerp(Vector3(-1.53, -1.42, 36.31), weight)
	_frame(room, at, aim, lerpf(58.0, 47.0, weight))


func _first_floor() -> int:
	for i in cuts.size():
		if cuts[i][1] == "floor": return i
	return -1


var score_time := 0.0

func sample(seconds: float) -> void:
	score_time = seconds
	var index := cuts.size() - 1
	while index > 0 and seconds < float(cuts[index][0]):
		index -= 1
	var start := float(cuts[index][0])
	var end := float(cuts[index + 1][0]) if index + 1 < cuts.size() else duration
	var shot: String = cuts[index][1]
	if index != mark:
		mark = index
		var outside := is_outside(index)
		far = 12.0 if not outside and shot in COUNTER_INSERTS else CITY_FAR
		environment = null if outside else player_eye.environment
		set_cull_mask_value(19,outside and outdoor_precipitation)
		if walking != (shot == "floor"):
			walking = not walking
			if walking:
				player_eye.make_current()
			else:
				make_current()
			floor_changed.emit(walking)
		print("LIVE SET ", shot, " ", seconds)
	var chorus := smoothstep(25.0, 31.0, seconds) - smoothstep(54.0, 59.0, seconds)
	chorus += smoothstep(108.0, 115.0, seconds) - smoothstep(173.0, 181.0, seconds)
	# Let the blue from the ironwork arrive in the room before the next cut.
	# Long washes keep the changes readable without strobing the player.
	var blue := smoothstep(43.9, 52., seconds) - smoothstep(54., 58.2, seconds)
	blue += smoothstep(133.5, 139.45, seconds) - smoothstep(141.,145.,seconds)
	if storm:
		blue = smoothstep(2., 10., seconds) - smoothstep(23.9, 29., seconds)
		chorus = smoothstep(16.94, 21.4, seconds) - smoothstep(23.9, 27.32, seconds)
	if seasonal:
		blue = smoothstep(wash[0],wash[1],seconds) - smoothstep(wash[2],wash[3],seconds)
		chorus = smoothstep(wash[1],wash[2],seconds) - smoothstep(wash[2],wash[3],seconds)
	for spot: SpotLight3D in stage_rims:
		var warm: Color = rim_colors[spot]
		spot.light_color = warm.lerp(tint if seasonal else Color("#54cce9"),blue * (.95 if storm or seasonal else .62))
		spot.light_energy = stage_rims[spot] * (2.1 + 1.4 * chorus)
	# Remind the visitor at the first handoff and once after the bridge.
	# Leave all directed shots free of control prompts.
	invitation.visible = walking and ((seasonal and index == _first_floor()) or start<10. or is_equal_approx(start,58.2)) and seconds < start + 3.8
	if invitation.visible:
		var menu := "Start" if preload("res://showcase/input_device.gd").is_pad() else "Esc"
		invitation.text = "Walk around   ·   %s   Pause" % menu
		invitation.modulate.a = smoothstep(.18, .5, seconds - start) * (1.0 - smoothstep(2.6, 3.8, seconds - start))
	# Dip briefly at a control handoff, cut on the beat within each phrase.
	var from_floor: bool = index > 0 and cuts[index - 1][1] == "floor"
	var to_floor: bool = index + 1 < cuts.size() and cuts[index + 1][1] == "floor"
	var fade := 1.0 - smoothstep(0.0, .23, seconds - start) if walking or from_floor else 0.0
	if walking or to_floor or index == cuts.size() - 1:
		fade = maxf(fade, smoothstep(end - .19, end, seconds))
	veil.modulate.a = fade
	veil.visible = fade > 0.0
	if walking:
		return
	var u := smoothstep(start, end, seconds)
	if exterior_frames.has(index):
		var frame: Array = exterior_frames[index]
		var travel := u if int(frame[3]) > 0 else 1. - u
		if shot == "skyline" and is_instance_valid(skyline):
			_frame(skyline,Vector3(-34.,38.+6.*travel,-9.+9.*travel),Vector3(-250.,24.,-17.),45.)
		elif ROOF_ACTS.has(shot) and is_instance_valid(carillon):
			var path := "QueensboroOrchestra/Tug" if shot=="Tug" else shot
			var actor := carillon.get_parent().get_node_or_null(path) as Node3D
			if is_instance_valid(actor):
				var framing: Array = ROOF_ACTS[shot]
				var height := float(framing[0])
				# Look down over the wheelhouse to clear the far elevated line.
				var lift := 1.24 if shot == "Tug" else (1.18 if shot == "Chorus" else .18)
				_frame(actor,Vector3(-.73+1.46*travel,height+lift,float(framing[1])),
					Vector3(0,height,0),40.)
			else: _bridge("river",travel)
		elif shot == "marquee":
			# Cross the lithograph and the pool of red light over the stair.
			_frame(room, Vector3(3.65-2.4*travel,1.12+.65*travel,23.34),
				Vector3(2.82-1.55*travel,1.76,28.32),42.)
		elif shot == "carillon" and is_instance_valid(carillon):
			_frame(carillon,Vector3(-1.22+travel*1.53,1.57,4.3-travel*.32),Vector3(0,1.35,0),41.)
		else:
			_bridge("river" if shot=="carillon" else shot,travel,float(frame[4]))
		fov = lerpf(float(frame[1]),float(frame[2]),u)
		return
	match shot:
		"house", "bow":
			if shot == "bow":
				u = 1.0 - u
				_frame(room,Vector3(-.79-.24*u,-.66-.23*u,33.19),Vector3(-1.53,-1.42,36.31),47.)
				return
			_frame(room, Vector3(-1.45 - .20*u, -.52 - .48*u, 33.40 + .32*u),
					Vector3(-1.53, -1.42, 36.31), 47.0 - 5.0*u)
		"till":
			_frame(room,Vector3(-4.37-.18*u,-1.36,30.98),Vector3(-4.58,-1.527,30.025),36.-3.*u)
		"toast":
			_frame(room,Vector3(-3.81+.2*u,-1.385,30.74),Vector3(-3.68,-1.60,30.09),33.-2.*u)
		"fizz":
			_frame(room,Vector3(-2.35+.22*u,-1.255,30.98),Vector3(-2.16,-1.425+.016*u,30.01),40.-1.*u)
		"smoke":
			_frame(room,Vector3(-.65-.19*u,-1.40,30.82),Vector3(-.85,-1.53+.013*u,30.04),35.-2.*u)
		"permit":
			# Track inside the hanging lamp so its face never covers the conductor.
			_frame(room,Vector3(.54+.14*u,-1.29,30.49),Vector3(.89,-1.52,30.04),46.+3.*u)
		"fan":
			_frame(room,Vector3(-1.8+.65*u,-1.92,30.92),Vector3(-1.51,-1.17,29.97),35.,.06*(1.-2.*u))
		"dance":
			_frame(room,Vector3(-3.83+.72*u,-2.48,32.27),Vector3(-3.26,-2.35,30.85),46.,-.075*(1.-u))
		"tilt":
			# Keep the lead centred as the room slips out of level.
			_frame(room,Vector3(-2.28-.2*u,-1.30,35.05+.24*u),Vector3(-2.93,-1.46,36.78),31.-5.*u,-.12*u)
		"threat":
			_frame(room,Vector3(-2.65+.33*u,-1.52,35.59-.49*u),Vector3(-2.94,-1.43,36.8),33.-12.*u,.08*(1.-u))
		"silhouette":
			_frame(room,Vector3(-2.26-.45*u,-.77,35.1),Vector3(-2.89,-1.49,36.75),36.-4.*u,-.046)
		"refrain" when seasonal:
			_frame(room,Vector3(-2.64+.22*u,-1.38,35.43+.16*u),
					Vector3(-2.98,-1.51,36.82),24.-1.5*u)
		"adela":
			_frame(room, Vector3(-2.22 - .30*u, -1.24, 35.13 + .16*u),
					Vector3(-2.99, -1.57, 36.73), 30.0 - 3.0*u)
		"profile":
			_frame(room, Vector3(-2.77 - .33*u, -1.16, 35.28),
					Vector3(-2.98, -1.55, 36.80), 27.0 + 4.0*u)
		"refrain":
			_frame(room, Vector3(-2.17 - .12*u, -1.37, 35.28 + .25*u),
					Vector3(-2.96, -1.47, 36.82), 26.0 - 3.0*u)
		"reply", "lily" when seasonal:
			# Stay on the drummer's side so the bass neck clears Lily's face.
			var close := shot == "reply"
			_frame(room,Vector3(-.85-.23*u,-1.14,34.24+.14*u),
					Vector3(-1.47,-1.30,35.99),21.+2.*u if close else 29.-3.*u)
		"reply":
			_frame(room, Vector3(-2.08 - .12*u, -1.08, 34.22),
					Vector3(-1.43, -1.27, 35.99), 25.0 + 3.0*u)
		"strings":
			# Slide up the speaking length, from the pluck to the stopped note.
			var climb := smoothstep(.22, .75, u)
			_frame(upright, Vector3(.24 - .1*u, .98 + .40*climb, .98),
					Vector3(.0, .94 + .50*climb, .19), 44., .035*(1.-u))
		"duet" when seasonal:
			_frame(room,Vector3(-1.08-.31*u,-1.1,33.31+.2*u),
					Vector3(-2.22,-1.47,36.36),32.-2.*u)
		"duet":
			_frame(room, Vector3(-3.73 + .34*u, -1.18, 33.48),
					Vector3(-2.14, -1.39, 36.37), 32.0)
		"bells", "reeds":
			# Ride inside the space between the pianist and fallboard.
			var slide := u if shot == "bells" else 1.-u
			_frame(key_frame,Vector3(.31-.62*slide,1.035,-.608),
					Vector3(.14-.28*slide,.948,-.33),49.)
		"jingle":
			_frame(kit, Vector3(-1.26,1.38,-.17+.17*u),Vector3(-.66,1.01,.15),31.)
		"keys":
			_frame(room, Vector3(-2.90, -1.32, 36.10 + .29*u),
					Vector3(-3.30, -1.93, 36.66), 31.0)
		"brushes":
			_frame(room, Vector3(-.12 + .10*u, -.54, 37.04),
					Vector3(-.14, -1.78, 36.80), 30.0)
		"breaker":
			if is_instance_valid(crest):
				_frame(crest,Vector3(-.50+.61*u,.34,1.42+.26*u),Vector3(-.08,.24,0),34.+4.*u,-.041*(1.-u))
			else:walk_on(1.)
		"drums":
			_frame(room, Vector3(.48 - .21*u, -.53, 36.18),
					Vector3(-.08, -1.61, 36.86), 42.0 - 3.0*u)
		"lily":
			_frame(room, Vector3(-2.25 + .35*u, -1.13, 33.99 + .12*u),
					Vector3(-1.43, -1.33, 35.93), 28.0)
		"bass":
			_frame(room, Vector3(-.81 - .18*u, -1.58 + .28*u, 34.35),
					Vector3(-1.52, -1.55 + .31*u, 35.83), 34.0)
		"marquee":
			_frame(room, Vector3(6.6 - 1.8*u, 1.35, 22.0),
					Vector3(4.5, 1.85, 28.4), 42.0)
		"carillon":
			if is_instance_valid(carillon):
				_frame(carillon,Vector3(-1.22+u*1.53,1.57,4.3-u*.32),Vector3(0,1.35,0),41.)
			else: _bridge("river",u)
		"iron", "river", "truss":
			_bridge(shot, u)


func _bridge(shot: String, u: float, lift := 0.) -> void:
	if not is_instance_valid(bridge):
		walk_on(1.0)
		return
	match shot:
		"iron":
			_frame(bridge, Vector3(477.0 + 9.0*u, 63.0, 49.0),
					Vector3(496.0, 73.0+lift, 13.0), 49.0, -.06)
		"river":
			_frame(bridge, Vector3(595.0 + 39.0*u, 13.0 + 9.0*u, 113.0),
					Vector3(467.0, 51.0+lift, 0.0), 38.0)
		"truss":
			_frame(bridge, Vector3(683.0 - 9.0*u, 72.0, -46.0),
					Vector3(663.0, 73.0+lift, -13.0), 50.0, .035)


func _frame(anchor: Node3D, at: Vector3, aim: Vector3, lens: float, roll := 0.0) -> void:
	global_position = anchor.to_global(at)
	look_at(anchor.to_global(aim), Vector3.UP)
	rotate_object_local(Vector3.BACK, roll)
	fov = lens

