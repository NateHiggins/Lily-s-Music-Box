extends "res://showcase/ink_stage.gd"
## Shot-free resident stage. Each casting is shared across shifts and has one touch socket.
const FAINT = 250.
const TURN = FAINT - 3.
const TYPES = [
	"mouse",
	"poodle",
	"dog",
	"rabbit",
	"cat",
	"frog",
	"dinosaur",
	"strip_cat",
	"brick_mouse",
	"clown",
	"clown_dog",
	"bear",
	"tiger",
	"sailor",
	"dresser",
	"silver_shoes",
	"straw",
	"tin",
	"mime",
	"sleuth",
	"doctor",
	"bird",
	"goat",
	"bath",
	"tram",
	"captain",
	"constable",
	"dancer",
	"bones",
	"clock",
	"plate",
	"piano"
]
const NAMES = [
	"Kip Washer",
	"Delia Plume",
	"Rufus Fold",
	"Skip Punch",
	"Sol Pendle",
	"Pip Tread",
	"Nell Highline",
	"Sylvie Loop",
	"Nibs Kiln",
	"Arlo Blot",
	"Scuff",
	"Bram Clover",
	"Kit Coil",
	"Rafe Splice",
	"Della Pleat",
	"Mabel Glint",
	"Orlo Ream",
	"Ivor Rivet",
	"Percy Pocket",
	"Quill Trace",
	"Doc Latch",
	"Lark",
	"Moss",
	"Pearl Basin",
	"Bell Car",
	"Cap Stan",
	"Gil Bristle",
	"Otto Tuft",
	"Vera Step",
	"Jo Twist",
	"Dot Buckle",
	"Knell",
	"Rattle",
	"Tick",
	"Tock",
	"Chip",
	"Saucer",
	"Dimple",
	"Trill",
	"Reed",
	"Una Keys",
	"Floss",
	"June",
	"Click",
	"Clack"
]
const PEOPLE = [
	[0, -3.8, -10.57, 5, 9],
	[4, -3.9, 33.45, 19, 23],
	[4, 0.98, 33.95, 16, 22],
	[1, 17, 8, 7, 15],
	[1, -37.25, -46, 11, 17],
	[3, 12.62, 43.1, 14, 20],
	[1, 62, -132, 6, 10],
	[1, 116.3, 65.6, 4, 9],
	[1, 117.7, 65.6, 5, 8],
	[2, -0.66, -5.05, 12, 18],
	[2, 1.02, -3.82, 9, 16],
	[2, 0.77, -2.41, 6, 10],
	[1, -27.6, 71.6, 8, 12],
	[4, -1.3, 33.35, 20, 23],
	[3, 16.32, 43.65, 15, 19],
	[3, 11.62, 46.07, 9, 11],
	[3, 11.6, 55.54, 5, 8],
	[3, 13.64, 61.46, 10, 16],
	[1, 5, 8, 16, 20],
	[3, 11.58, 52.96, 7, 10],
	[3, 16.48, 47.35, 10, 13],
	[0, -4.1, -7.3],
	[0, -3.15, -7.1],
	[0, 3.8, -8.15],
	[1, 19, 8],
	[1, -55.9, 66],
	[1, 50, 95],
	[1, 52, 95],
	[3, 11.3, 40],
	[3, 16.7, 49],
	[3, 11.33, 54],
	[3, 15.38, 57],
	[3, 16.24, 56],
	[3, 8.78, 43],
	[3, 19.04, 54.9],
	[3, 19.8, 62.5],
	[3, 21, 62.5],
	[3, 22.2, 62.5],
	[3, 18.8, 51],
	[3, 18.8, 52.2],
	[4, -6, 33.64],
	[4, -2.44, 34.52],
	[4, -0.18, 34.57],
	[4, -5.18, 32.7],
	[4, -5.24, 34.9]
]
const EXTRAS = [
	21, 22, 23, 24, 25, 26, 26, 27, 27, 27, 28, 28, 29, 29, 30, 30, 30, 21, 22, 31, 27, 27, 28, 28
]
const INK = """shader_type spatial;
render_mode unshaded;
instance uniform float curl : instance_index(0);
instance uniform float droop : instance_index(1);
instance uniform vec2 arc : instance_index(2);
instance uniform float response : instance_index(3);
instance uniform float manner : instance_index(4);
instance uniform float cadence : instance_index(5);

"""
const MOTION = """
    float g = COLOR.g;
    // Ear discs use the camera axes around two labelled centres.
    if(manner==0. && ((g>.60 && g<.66)||(g>.84 && g<.88))) {
        vec3 centre=vec3(g<.66 ? -.268 : .268,1.464,0.);
        mat3 basis=mat3(normalize(MODELVIEW_MATRIX[0].xyz),normalize(MODELVIEW_MATRIX[1].xyz),normalize(MODELVIEW_MATRIX[2].xyz));
        VERTEX=centre+transpose(basis)*(VERTEX-centre);
        NORMAL=transpose(basis)*NORMAL;
    }
    float step_time = floor(TIME*12.)/12.;
    float swing = sin(step_time*3.1 + manner*2.7);
    float t = response;
    float nod = sin(t*3.14159);
    float flick = sin(t*6.28318);
    if (manner == 6.) {
        VERTEX.y += smoothstep(.4,1.3,VERTEX.y)*(.025*swing+.14*nod);
    } else {
        float pulse = .025*sin(cadence*3.14159 + manner) + .015*swing;
        VERTEX.x += VERTEX.y*(pulse+.11*flick);
        VERTEX.y *= 1.+pulse*.55;
        if (g>.66 && g<.87) VERTEX.x += .07*nod;
        if (g>.36 && g<.61 || g>.88) {
            VERTEX.y += .032*swing + nod*.14;
            VERTEX.x += .035*flick;
        }
        if (g>.88) {
            VERTEX.y += (.07+.04*mod(manner,4.))*abs(flick);
            if (manner==8.) { VERTEX.x-=1.62*t; VERTEX.y+=1.55*nod+.68*t; }
            if (manner==16.) VERTEX.x+=.23*flick;
            if (manner==19.) VERTEX.x-=.38*nod;
            if (manner==18.) VERTEX.y+=.57*nod;
        }
        if (manner==9. || manner==18.) {
            VERTEX.y *= 1.-(manner==9. ? .95 : .32)*nod;
            VERTEX.x *= 1.+.31*nod;
        }
        if(manner==5. || manner==12.) VERTEX.y+=abs(flick)*(manner==5. ? .13 : .47);
        if(manner==11.) VERTEX.y*=1.+.14*nod;
        if(manner==1. || manner==13.) VERTEX.z+=nod*.13*VERTEX.y*VERTEX.y;
        if(manner==14.) VERTEX.x+=.12*sin(7.*VERTEX.y+t*6.28)*nod;
        if(manner==17.) VERTEX.x+=.045*floor(nod*3.)*VERTEX.y;
        if(manner==15. && g>.15 && g<.35) VERTEX.y+=.14*nod;
    }
"""
var actors = {}
var pose_timer = 0.
var demo
var clock_time = 0.
var route_time = 0.
var outer


func setup(music):
	conductor = music
	demo = music.demo
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	if (
		doc.append_from_buffer(
			FileAccess.get_file_as_bytes("res://showcase/quarter.glb"), "", state
		)
		!= OK
	):
		push_error("Missing quarter library")
		return
	var lib = doc.generate_scene(state)
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = (
		INK
		+ "void vertex(){"
		+ MOTION
		+ """
    }
    void fragment(){
        float tone=COLOR.r;
        float value=tone<.08 ? .003 : tone<.46 ? .26 : tone<.80 ? .57 : 1.;
        if(value<.01 && COLOR.g>.15 && COLOR.g<.58 && abs(NORMAL.z)<.27) value=1.;
        if(value>.01 && abs(NORMAL.z)<.19)value=.003;
        ALBEDO=vec3(value);
    }"""
	)
	var line = ShaderMaterial.new()
	line.shader = Shader.new()
	var source = preload("res://showcase/ink_line.gdshader").code.replace("1.45, .68", "2.95, 1.15")
	line.shader.code = (
		INK.replace("unshaded;", "unshaded,cull_front,shadows_disabled;")
		+ "void vertex(){"
		+ MOTION
		+ source.substr(source.find("vec4 p ="))
	)
	mat.next_pass = line
	for draw in lib.find_children("*", "MeshInstance3D", true, false):
		draw.mesh.surface_set_material(0, mat)
		conductor.parts[str(draw.name)] = [draw.mesh]
	lib.free()
	populate(0, conductor.deck)


func populate(zone, parent):
	for i in PEOPLE.size():
		var row = PEOPLE[i]
		if row[0] != zone or (actors.has(i) and is_instance_valid(actors[i].node)):
			continue
		var k = i if i < 21 else EXTRAS[i - 21]
		var at = Vector3(row[1], [19.355, 0., .015, .02, -2.8][zone], row[2])
		if zone == 1:
			var hit = parent.trace(at + Vector3.UP * 2., at - Vector3.UP * 7.)
			if hit.is_empty():
				continue
			at = hit.position
		var size = (
			3.55
			if k == 6
			else (
				.365
				if k == 8
				else (
					.51
					if k in [10, 21, 30]
					else .67 if k in [0, 4, 5, 7, 11, 12, 22] else .78 if k in [1, 2, 3] else 1.
				)
			)
		)
		var node = cast(parent, "toon_" + TYPES[k], at, size)
		if i == 26:
			node.scale *= Vector3(1.26, .9, 1.14)
		if i == 27:
			node.scale *= Vector3(.89, 1.09, .91)
		node.set_meta("neighbour", NAMES[i])
		var draw = node.get_child(0)
		draw.visibility_range_end = 233. if k == 6 else 32. if zone == 1 else 18.
		draw.visibility_range_end_margin = 1.
		draw.extra_cull_margin = 1.
		draw.set_instance_shader_parameter("manner", float(k))
		var mark = Node3D.new()
		node.add_child(mark)
		mark.set_meta("quarter_socket", true)
		var hand = (
			.601 if k in [11, 13, 20, 25, 26] else .395 if k in [2, 7, 9, 14, 18, 19, 27] else .476
		)
		mark.position = (
			Vector3(-.45, .45, .24)
			if k == 6
			else Vector3(hand, .9 if k < 21 else .8, .205 if k < 21 else .052)
		)
		if k in [0, 4, 5, 9, 14] or i >= 21:
			mark.position = Vector3(0., 1. if k == 9 else .73, .24)
		var yaw = PI if zone == 1 else 0.
		if zone == 4:
			yaw = PI * .5 if i != 2 else -PI * .5
		if zone == 3:
			yaw = PI if at.z > 60 else PI * .5 * sign(14. - at.x)
		if k in [4, 6, 26]:
			yaw = 0.
		if i == 12:
			yaw = -PI * .5
		node.rotation.y = yaw
		actors[i] = {
			"node": node,
			"draw": draw,
			"mark": mark,
			"base": at,
			"yaw": yaw,
			"time": -1.,
			"type": k,
			"zone": zone
		}
		if i == 25:
			outer = parent.trace(Vector3(245, 2, 8), Vector3(245, -7, 8))
		node.hide()
	print("QUARTER zone ", zone, " total ", actors.size())


func shift(i, hour):
	var row = PEOPLE[i]
	return row.size() > 3 and hour >= row[3] and hour < row[4]


func call_on(i):
	var actor = actors[i]
	actor.time = 0.
	if i == 8 and actors.has(7):
		actors[7].time = 0.


func delivery(t):
	# Six metres braking, planted pause, two seconds to look and reverse.
	var u = fposmod(t, 34.)
	var d = minf(u, 34. - u)
	var x = TURN - 18. + d * 2. if d < 6. else TURN - 6. * pow(maxf(0., 1. - (d - 6.) / 6.), 2.)
	return Vector2(sqrt(x * x - 64.), PI * .5 + PI * smoothstep(16., 18., u))


func _process(delta):
	if not is_instance_valid(demo.player):
		return
	clock_time += delta
	pose_timer -= delta
	if pose_timer > 0.:
		return
	var elapsed = clock_time
	clock_time = 0.
	pose_timer += .083333
	if pose_timer < 0.:
		pose_timer = 0.
	var road = demo.street_scene
	var venue = demo.bar_scene if is_instance_valid(demo.bar_scene) else demo.parked_bar
	if is_instance_valid(road) and road.house.exterior.is_inside_tree() and not actors.has(3):
		populate(1, road.house.exterior)
		populate(2, road.grocery)
	if (
		is_instance_valid(conductor.hall)
		and (not actors.has(5) or not is_instance_valid(actors[5].node))
	):
		populate(3, conductor.hall.get_parent())
	if (
		is_instance_valid(venue)
		and is_instance_valid(venue.room)
		and (not actors.has(1) or not is_instance_valid(actors[1].node))
	):
		populate(4, venue.room)
	var eye = get_viewport().get_camera_3d()
	if not eye:
		return
	var hour = int(demo.preview_clock.local_datetime().hour)
	route_time += elapsed
	for i in actors:
		var a = actors[i]
		var n = a.node
		if not is_instance_valid(n):
			continue
		var duty = shift(i, hour)
		if i == 25 and not outer.is_empty():
			if hour >= 17:
				var place = delivery(route_time)
				n.position = Vector3(place.x, outer.position.y, 8.)
				n.rotation.y = place.y
			else:
				n.position = a.base
				n.rotation.y = a.yaw
		var distance = n.global_position.distance_to(eye.global_position)
		n.visible = (
			distance < a.draw.visibility_range_end and (a.zone != 0 or conductor.deck.visible)
		)
		if not n.visible or not n.is_visible_in_tree():
			continue
		if a.mark.has_meta("visit_tap"):
			a.mark.remove_meta("visit_tap")
			call_on(i)
		if a.time >= 0.:
			a.time += elapsed
			if a.time > 1.45:
				a.time = -1.
		var t = maxf(0., a.time / 1.45)
		a.draw.set_instance_shader_parameter("response", t)
		a.draw.set_instance_shader_parameter(
			"cadence", floor(conductor.beat * 12.) / 12. if duty or i >= 21 else 0.
		)
		if i == 25 and hour >= 17:
			continue
		var look = n.get_parent().to_local(eye.global_position) - n.position
		var yaw = a.yaw
		if distance < 3.8 and i not in [6, 7, 8]:
			yaw = atan2(look.x, look.z)
		n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1., elapsed * 7.))
		if i == 4:
			n.position = a.base + Vector3(.44 * sin(t * TAU), 0., .44 * (1. - cos(t * TAU)))
		if i == 10:
			n.position = a.base + n.basis.z * .28 * sin(t * PI)
