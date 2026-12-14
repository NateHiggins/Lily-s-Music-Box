extends Node3D
## The bag uses the live floor and camera. The glove rig targets the same
## projected handles and miniatures as the mouse, at any window aspect.
const NAMES = [
	"Remembrance lily",
	"Oxford shoe",
	"Brass key",
	"Evening paper",
	"Box camera",
	"Tonic",
	"Valve radio",
	"Pocket watch",
	"Starched shirt",
	"Paint tin",
	"Cherry pie",
	"Milk bottle"
]
const GOLD = Color("eab45b")
const NAVY = Color("163453")
const LEATHER = Color("632814")
const WHITE = Color("fff0cb")
const RED = Color("bb3421")
const GREEN = Color("24847a")
const INK = Color("201726")
var shells = []
var handles = []
var models = []
var gussets = []
var stock = {}
var host
var eye: Camera3D
var home: Transform3D
var lens: float
var elapsed := 0.
var closing := false
var focus := 11
var grab := -1.
var marked: Node3D
var woven: ShaderMaterial
var rest: Transform3D
var carry: Transform3D


func part(parent, mesh, at, dimensions, color):
	var m = MeshInstance3D.new()
	parent.add_child(m)
	m.mesh = mesh
	m.position = at
	m.scale = dimensions
	if color is Material:
		m.material_override = color
	else:
		if not stock.has(color):
			var paint = StandardMaterial3D.new()
			paint.albedo_color = color
			paint.metallic = .52 if color == GOLD else .08
			paint.roughness = .32 if color == GOLD else .64
			paint.emission_enabled = true
			paint.emission = color
			paint.emission_energy_multiplier = .38
			stock[color] = paint
		m.material_override = stock[color]
	return m


func box(p, x, y, z, w, h, d, c):
	return part(p, BoxMesh.new(), Vector3(x, y, z), Vector3(w, h, d), c)


func roundel(p, x, y, z, w, h, d, c):
	var sphere = SphereMesh.new()
	sphere.radial_segments = 16
	sphere.rings = 8
	return part(p, sphere, Vector3(x, y, z), Vector3(w, h, d), c)


func disc(p, x, y, z, w, h, c):
	var cy = CylinderMesh.new()
	cy.radial_segments = 24
	cy.height = 1.0
	return part(p, cy, Vector3(x, y, z), Vector3(w, h, w), c)


func stitch(p, a, b, r, c):
	var m = disc(p, 0, 0, 0, r, a.distance_to(b), c)
	m.position = (a + b) * .5
	m.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b))) * m.basis


func joint(p, at):
	var n = Node3D.new()
	p.add_child(n)
	n.position = at
	return n


func sew(owner_node):
	host = owner_node
	eye = host.demo.player.camera
	top_level = true
	hide()
	woven = ShaderMaterial.new()
	woven.shader = Shader.new()
	woven.shader.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex(){ UV=VERTEX.xy+vec2(.5); }
void fragment(){
	vec2 q=(UV-0.5)*vec2(2.55,1.0);
	vec2 p=vec2(abs(q.x),q.y);
	float arch=length((p-vec2(0.84,-0.13))*vec2(1.0,1.26));
	vec3 dye=mix(vec3(.40,.122,.015),vec3(.024,.091,.16),smoothstep(.96,1.03,p.x+.24*sin(11.*p.y)));
	float scroll=abs(arch-.29-.046*sin(13.*p.x+4.*p.y));
	dye=mix(dye,vec3(.81,.38,.058),1.-smoothstep(.041,.055,scroll));
	dye=mix(dye,vec3(.125,.036,.017),1.-smoothstep(.009,.019,abs(scroll-.06)));
	float a=atan(q.y,q.x);
	float r=length(q);
	float rose=r-.061*cos(6.*a);
	dye=mix(dye,vec3(.73,.5,.22),1.-smoothstep(.31,.32,rose));
	dye=mix(dye,vec3(.42,.06,.016),1.-smoothstep(.245,.25,rose));
	dye=mix(dye,vec3(.93,.48,.079),1.-smoothstep(.134,.147,rose));
	if(r<.067)dye=vec3(.028,.15,.17);
	float fibre=.87+.08*sin(UV.x*1288.)+.05*cos(UV.y*593.);
	ALBEDO=dye*fibre;
	EMISSION=ALBEDO*.55;
	ROUGHNESS=.86;
}
"""
	# Two embroidered gussets pivot at the long edges of the leather base.
	box(self, 0, .041, 0, .842, .073, .544, LEATHER)
	box(self, 0, .083, 0, .834, .018, .54, GOLD)
	box(self, 0, .096, 0, .823, .016, .532, NAVY)
	for side in [-1., 1.]:
		box(self, .412 * side, .145, 0, .018, .136, .55, LEATHER)
		box(self, .412 * side, .216, 0, .022, .009, .55, GOLD)
		var fold = joint(self, Vector3(.399 * side, .088, 0))
		gussets.append(fold)
		for band in 10:
			var h = .031
			var w = .51 * (1. - band / 11.)
			box(
				fold,
				0,
				(band + .5) * h,
				0,
				.025,
				h + .002,
				w,
				NAVY if band % 2 else Color("203750")
			)
		var leaf = joint(self, Vector3(0, .086, .274 * side))
		shells.append(leaf)
		var face = BoxMesh.new()
		face.subdivide_width = 44
		face.subdivide_height = 22
		# Ease the corners into the clasp and give both broad sides a soft belly.
		var data = face.get_mesh_arrays()
		var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			var v = verts[i]
			v.z += side * (1.75 * (1. - 4. * v.x * v.x) * (1. - 4. * v.y * v.y))
			v.x *= 1. - .15 * pow(v.y + .5, 4.)
			verts[i] = v
		data[Mesh.ARRAY_VERTEX] = verts
		var skin = ArrayMesh.new()
		skin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		part(leaf, skin, Vector3(0, .21, 0), Vector3(.87, .42, .026), woven)
		for edge in [-1., 1.]:
			roundel(leaf, .374 * edge, .375, 0, .071, .078, .052, LEATHER)
			roundel(leaf, .374 * edge, .375, .02 * side, .022, .024, .022, GOLD)
		box(leaf, 0, .426, 0, .756, .024, .033, GOLD)
		box(leaf, 0, .423, 0, .75, .007, .036, LEATHER)
		box(leaf, 0, .398, .022 * side, .12, .052, .016, GOLD)
		roundel(leaf, 0, .395, .036 * side, .023, .023, .019, INK)
		roundel(leaf, side * .017, .454, 0, .035, .04, .035, GOLD)
		var handle = joint(leaf, Vector3(0, .445, 0))
		handles.append(handle)
		for k in 16:
			var a = PI * k / 16.
			var b = PI * (k + 1) / 16.
			stitch(
				handle,
				Vector3(.125 * cos(a), .128 * sin(a), 0),
				Vector3(.125 * cos(b), .128 * sin(b), 0),
				.023,
				GOLD if k in [0, 15] else LEATHER
			)
		for x in [-.125, .125]:
			roundel(handle, x, 0, 0, .041, .042, .043, GOLD)
	for i in 12:
		var pos = slot(i)
		var velvet = Color("125657") if (i + i / 4) % 2 == 0 else Color("652640")
		box(self, pos.x, .105, pos.z, .194, .012, .168, velvet)
		box(self, pos.x, .113, pos.z + .068, .068, .004, .018, GOLD)
		for j in [-1, 1]:
			disc(self, pos.x + j * .027, .116, pos.z + .068, .006, .002, LEATHER)

		var model = joint(self, pos)
		models.append(model)
		_doll(model, i)
		model.scale = Vector3.ONE * .074
	for i in 3:
		box(self, (i - 1) * .202, .132, 0, .008, .063, .525, GOLD)
	for z in [-.088, .088]:
		box(self, 0, .132, z, .81, .063, .007, GOLD)
	marked = joint(self, Vector3.ZERO)
	for s in [-1, 1]:
		box(marked, .096 * s, 0, 0, .005, .006, .163, WHITE)
		box(marked, 0, 0, .079 * s, .197, .006, .005, WHITE)


func slot(i):
	return Vector3((i % 4 - 1.5) * .202, .114, (floori(i / 4.) - 1) * .176)


func _doll(p, i):
	match i:
		0:
			stitch(p, Vector3(-.55, .11, .56), Vector3(.25, .25, -.23), .086, GREEN)
			for j in 6:
				var a = j * PI / 3.
				roundel(p, .22 + .28 * cos(a), .26, -.21 + .28 * sin(a), .35, .25, .55, WHITE).rotation.y = (
					PI * .5 - a
				)
			roundel(p, .22, .4, -.21, .21, .18, .21, GOLD)
		1:
			roundel(p, 0, .13, 0, 1.66, .23, .71, INK)
			roundel(p, 0, .28, 0, 1.59, .42, .69, LEATHER)
			roundel(p, -.43, .48, 0, .77, .57, .67, LEATHER)
			for j in 4:
				box(p, j * .12 - .35, .667 - .05 * j, 0, .044, .05, .44, WHITE)
		2:
			disc(p, -.48, .14, 0, .74, .13, GOLD)
			disc(p, -.48, .22, 0, .36, .04, NAVY)
			box(p, .28, .14, 0, 1.16, .16, .15, GOLD)
			for x in [.46, .73]:
				box(p, x, .14, .19, .15, .16, .32, GOLD)
		3:
			box(p, 0, .11, 0, 1.37, .2, 1.16, WHITE)
			box(p, 0, .22, -.39, 1.2, .03, .19, INK)
			box(p, -.34, .22, .11, .53, .03, .52, RED)
			for j in 5:
				box(p, .31, .22, j * .13 - .13, .54, .03, .051, INK)
		4:
			box(p, 0, .25, 0, 1.52, .47, 1.04, INK)
			box(p, -.48, .51, -.29, .27, .1, .19, WHITE)
			disc(p, .13, .51, 0, .88, .16, GOLD)
			disc(p, .13, .62, 0, .71, .13, NAVY)
			disc(p, 0, .7, -.09, .17, .03, WHITE)
		5, 11:
			var bottle = joint(p, Vector3(0, .31, 0))
			bottle.rotation.x = -PI / 2.
			disc(bottle, 0, -.19, 0, .65, .92, WHITE if i == 11 else GREEN)
			roundel(bottle, 0, .25, 0, .65, .53, .65, WHITE if i == 11 else GREEN)
			disc(bottle, 0, .48, 0, .34, .54, WHITE if i == 11 else GREEN)
			disc(bottle, 0, .75, 0, .4, .13, RED)
			disc(bottle, 0, -.17, 0, .662, .33, NAVY if i == 11 else GOLD)
		6:
			box(p, 0, .24, 0, 1.62, .47, 1.09, LEATHER)
			disc(p, -.31, .49, 0, .87, .04, INK)
			for j in 4:
				box(p, -.55 + .16 * j, .53, 0, .064, .07, .67, GOLD)
			for z in [-.22, .22]:
				disc(p, .43, .54, z, .31, .13, WHITE)
		7:
			disc(p, 0, .19, 0, 1.37, .29, GOLD)
			disc(p, 0, .35, 0, 1.15, .04, WHITE)
			disc(p, 0, .2, -.71, .27, .16, GOLD)
			for a in [.45, -1.3]:
				stitch(p, Vector3(0, .4, 0), Vector3(.48 * sin(a), .4, -.48 * cos(a)), .065, INK)
		8:
			box(p, 0, .14, 0, .97, .24, 1.21, WHITE)
			for s in [-1, 1]:
				box(p, .61 * s, .13, -.19, .34, .23, .74, WHITE).rotation.y = .37 * s
				box(p, .13 * s, .29, -.39, .14, .1, .38, NAVY).rotation.y = .58 * s
			for z in [0, .23, .46]:
				disc(p, 0, .28, z, .085, .06, INK)
		9:
			disc(p, 0, .39, 0, 1.17, .78, NAVY)
			disc(p, 0, .78, 0, 1.21, .1, GOLD)
			disc(p, 0, .84, 0, 1.04, .04, Color("ffbb09"))
			stitch(p, Vector3(-.72, .87, .73), Vector3(.68, .87, -.75), .12, LEATHER)
		10:
			disc(p, 0, .14, 0, 1.5, .22, WHITE)
			disc(p, 0, .32, 0, 1.33, .25, RED)
			for j in range(-2, 3):
				var span = sqrt(.44 - .06 * j * j) * 2.
				box(p, j * .24, .47, 0, .105, .08, span, GOLD)
				box(p, 0, .49, j * .24, span, .08, .103, GOLD)


func open():
	if visible:
		return
	home = eye.global_transform
	lens = eye.fov
	var yaw = Basis(Vector3.UP, eye.global_rotation.y)
	var feet = host.demo.player.global_position
	rest = Transform3D(yaw, feet - yaw.z * .39 + Vector3.UP * .013)
	carry = home.translated_local(Vector3(0, -.45, -.88))
	elapsed = 0.
	closing = false
	grab = -1.
	if host.fetched:
		focus = host.order
	elif host.selected >= 0:
		focus = host.selected
	for i in 12:
		models[i].visible = host.has_good(i)
		models[i].position = slot(i)
	show()
	pose(0.)


func pose(delta):
	elapsed = clampf(elapsed + delta * (-1. if closing else 1.), 0., 1.42)
	if closing and elapsed <= 0.:
		eye.global_transform = home
		eye.fov = lens
		hide()
		host.resume()
		return
	var lower = smoothstep(.43, .98, elapsed)
	var lean = smoothstep(.40, 1.27, elapsed)
	var unfold = smoothstep(.93, 1.36, elapsed)
	var up = smoothstep(0., .32, elapsed)
	global_transform = carry.interpolate_with(rest, lower)
	global_position += Vector3.UP * .11 * sin(lower * PI) - home.basis.y * .57 * (1. - up)
	scale = Vector3.ONE * (lerpf(.32, .86, up) + .14 * lower)
	var vantage = rest.translated(rest.basis * Vector3(0, 1.04, .27))
	vantage.basis = rest.basis * Basis(Vector3.RIGHT, -1.295)
	eye.global_transform = home.interpolate_with(vantage, lean)
	var size = eye.get_viewport().get_visible_rect().size
	var target_lens = rad_to_deg(2. * atan(maxf(.515, .59 * size.y / size.x)))
	eye.fov = lerpf(lens, target_lens, lean)
	for k in 2:
		var side = k * 2 - 1
		gussets[k].scale.y = lerpf(1., .32, unfold)
		shells[k].rotation.x = side * lerpf(-.646, 1.12, unfold)
		handles[k].rotation.x = side * lerpf(.646, .38, unfold)
	marked.position = slot(focus) + Vector3.UP * .012
	marked.visible = elapsed > 1.28
	if grab >= 0.:
		grab += delta
		var rise = smoothstep(.42, .94, grab)
		models[focus].position = slot(focus).lerp(Vector3(.17, .39, .24), rise)
		if grab >= 1.02:
			host.selected = focus
			models[focus].hide()
			closing = true
	elif not closing:
		for i in 12:
			models[i].position.y = .114 + (.021 if i == focus else 0.)


func screen(at):
	return eye.unproject_position(at) / eye.get_viewport().get_visible_rect().size


func palm(i):
	var side = i * 2 - 1
	var at = handles[i].to_global(Vector3(.097 * side, .062, 0))
	var home_hand = Vector2(.5 + side * .353, .82)
	var grip = 1. - smoothstep(.97, 1.35, elapsed)
	var hand = home_hand.lerp(screen(at), grip)
	if grab >= 0. and i == 1:
		var pick = screen(models[focus].global_position) + Vector2(.016, .049)
		hand = hand.lerp(pick, smoothstep(0., .39, grab) * (1. - smoothstep(.94, 1.38, grab)))
		grip = smoothstep(.31, .47, grab)
	return Vector3(hand.x, hand.y, grip)


func hover(point):
	var near = .14
	var found = -1
	for i in 12:
		var distance = point.distance_to(screen(to_global(slot(i))))
		if distance < near:
			found = i
			near = distance
	if found >= 0:
		focus = found
	return found >= 0


func take():
	if host.has_good(focus):
		grab = 0.
