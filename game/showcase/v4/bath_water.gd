extends Node3D
## Water-level origin. The six suspended lamps and the brass vault ribs
## reflect in bath space, without reading the screen or a second camera.
const Hall = preload("res://showcase/v4/tower_hall.gd")
const SURFACE = """shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D bottom_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D water_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D water_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D water_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 mix_state;
uniform float phase;
varying vec3 pool_pos;
varying vec3 sightline;

void vertex() {
	vec2 p = VERTEX.xz;
	VERTEX.y += sin(p.x*6.4+phase*2.0)*.004+cos(p.y*5.9-phase*2.7)*.003;
	pool_pos = VERTEX;
	sightline = transpose(mat3(MODELVIEW_MATRIX)) * (MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}

float disturbance(float x, float kick) {
	float d = length(pool_pos.xz-vec2(x,-.40));
	float t = (1.-kick)*.68;
	float crest = sin(31.*d-t*32.);
	return crest * exp(-3.*abs(d-1.95*(t-.15))) * smoothstep(.02,.15,t)*smoothstep(0.,.32,kick);
}

void fragment() {
	vec2 p = pool_pos.xz;
	float t = phase;
	float hot = mix_state.x;
	float splash = disturbance(-2.20,mix_state.y)+disturbance(2.20,mix_state.z);
	float finale = mix_state.w;
	vec2 stock = p*4.;
	vec3 grain = texture(water_normal,stock+vec2(2.,-4.)*(t/62.831853)).rgb;
	float grit = texture(water_rough,stock).r;
	vec2 drift = vec2(sin(p.y*9.+t*2.+sin(p.x*6.-t)),cos(p.x*11.-t*2.3+sin(p.y*5.+t)));
	drift += vec2(sin(p.x*5.+t*1.3),sin(p.y*5.3+t*1.8))*.67;
	drift += (grain.rg-.5)*.47 + vec2(.65,-.45)*splash;
	vec3 eye = normalize(-sightline);
	vec2 bed = p+drift*.025-eye.xz*.25;
	vec3 floor_tint = texture(bottom_tile,bed/.6096).rgb;
	vec3 sea = mix(vec3(.009,.24,.42),vec3(.03,.50,.34),hot);
	vec3 glaze = sea*(.52+.29*floor_tint+.15*texture(water_colour,stock).rgb);
	float lace = sin(bed.x*14.+drift.y+t*1.3)+cos(bed.y*19.+drift.x-t);
	float caustic = 1.-smoothstep(.01,.10+min(.25,fwidth(lace)),abs(lace));
	glaze += caustic*vec3(.035,.163,.13)*(.47+.53*sin(p.y*4.+t));
	vec3 n = normalize(vec3(drift.x*.035,1.,drift.y*.041));
	vec3 ray = reflect(-eye,n);
	vec2 above = p+ray.xz*(1.71/max(.18,ray.y));
	vec2 lamp = vec2(above.x-4.*clamp(round(above.x*.25),-1.,1.),
		min(abs(above.y+1.846),abs(above.y-4.194)));
	float glow = 1./(1.+8.*dot(lamp,lamp));
	float ribs = 1.-smoothstep(.015,.073+min(fwidth(above.y),.28),abs(fract((above.y+.825)*.5+.5)-.5));
	float rim = min(2.9-abs(p.x),1.55-abs(p.y));
	float edge = 1.-smoothstep(.003,.061,rim+.008*drift.x);
	float glint = smoothstep(1.48,1.62,drift.x)*smoothstep(.09,.75,drift.y);
	float crown = max(0.,splash)+finale*.38*max(0.,cos(length(p)*14.-t*7.));
	ALBEDO = glaze;
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = .092;
	ROUGHNESS = .23+.20*grit;
	EMISSION = glaze*.72 + vec3(1.,.65,.25)*(glow*.82+glow*glow*.9)
		+ vec3(.39,.93,1.)*(edge*.31+glint*.74+ribs*.099+crown*.47);
}
"""
const JET = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float side;
uniform float strength;
uniform float phase;
varying float flow;
varying vec3 ink_normal;

void vertex() {
	// Each wheel dispenses a pulse. The leading and trailing edges traverse
	// the same parabola so the tail falls into the pool after the tap shuts.
	float age = 1.-strength;
	float start = smoothstep(.50,.99,age);
	float lead = smoothstep(.0,.42,age);
	float f = mix(start,lead,VERTEX.y+.5);
	flow = f;
	vec3 track = vec3(-.71*side,-.243,-.83);
	vec3 p = vec3(2.91*side,.214,.43)+track*f;
	p.y += f*(1.-f)*1.35;
	vec3 v = normalize(track+vec3(0.,1.35*(1.-2.*f),0.));
	vec3 a = normalize(cross(v,vec3(0.,1.,0.)));
	vec3 b = cross(a,v);
	vec3 normal_local = a*NORMAL.x + b*NORMAL.z;
	ink_normal = mat3(MODELVIEW_MATRIX)*normal_local;
	float gauge = (.047+.005*sin(f*31.-phase*34.))*(1.-.27*f);
	VERTEX = p+(a*VERTEX.x+b*VERTEX.z)*gauge;
}
void fragment() {
	vec3 tint = side < 0. ? vec3(.12,.81,1.) : vec3(1.,.54,.19);
	float edge = abs(dot(VIEW,normalize(ink_normal)));
	float streak = smoothstep(.66,.71,edge)-smoothstep(.82,.87,edge);
	vec3 core = tint*(.65+.19*cos(phase*31.-flow*26.))+vec3(.57,.62,.56)*streak;
	ALBEDO = mix(vec3(.02,.085,.114),core,smoothstep(.19,.26,edge));
}
"""
const STEAM = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float curtain;
varying float life;

void vertex() {
	float i = float(INSTANCE_ID);
	float t = fract(curtain*.83+i*.373);
	float side = mod(i,2.)*2.-1.;
	vec3 p = vec3(side*(2.24+.17*sin(t*8.+i)),.04+1.29*t,-1.11+.31*cos(i*4.+t*5.));
	vec4 centre = MODELVIEW_MATRIX*vec4(p,1.);
	vec2 offset = VERTEX.xy*vec2(.64,.86)*(.53+t);
	POSITION = PROJECTION_MATRIX * (centre + vec4(offset,0.,0.));
	life = sin(t*3.14159)*smoothstep(0.,.37,curtain)*(1.-smoothstep(3.34,4.,curtain));
}
void fragment() {
	vec2 d = UV*2.-1.;
	d.x += .17*sin(d.y*5.+curtain*4.);
	float puff = 1.-smoothstep(.02,.92,dot(d,d));
	ALBEDO = vec3(.78,.97,1.);
	ALPHA = life*puff*.19;
}
"""

var _clock := 0.
var _surface := ShaderMaterial.new()
var _steam := ShaderMaterial.new()
var _mist := MultiMeshInstance3D.new()
var _jets: Array[MeshInstance3D] = []


func build():
	name = "PlungeWater"
	var surface_shader := Shader.new()
	surface_shader.code = SURFACE
	_surface.shader = surface_shader
	var water = MatLib.get_mat("water_clear")
	_surface.set_shader_parameter("water_colour", water.albedo_texture)
	_surface.set_shader_parameter("water_normal", water.normal_texture)
	_surface.set_shader_parameter("water_rough", water.roughness_texture)
	_surface.set_shader_parameter("bottom_tile", MatLib.get_mat("bath_floor_tile").albedo_texture)
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.82, 3.12)
	plane.subdivide_width = 64
	plane.subdivide_depth = 32
	_mesh(plane, _surface).extra_cull_margin = .06
	_streams()
	_steam.shader = Shader.new()
	_steam.shader.code = STEAM
	var cards = MultiMesh.new()
	cards.transform_format = MultiMesh.TRANSFORM_3D
	cards.mesh = QuadMesh.new()
	cards.instance_count = 16
	for i in 16:
		cards.set_instance_transform(i, Transform3D.IDENTITY)
	cards.custom_aabb = AABB(Vector3(-3., -.6, -2.), Vector3(6., 2.8, 2.3))
	_mist.multimesh = cards
	_mist.material_override = _steam
	_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mist.visibility_range_end = 19.
	add_child(_mist)
	_mist.hide()


func _mesh(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var draw = MeshInstance3D.new()
	draw.mesh = mesh
	draw.material_override = paint
	draw.visibility_range_end = 29.
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)
	return draw


func _streams():
	var shader := Shader.new()
	shader.code = JET
	var stream = CylinderMesh.new()
	stream.radial_segments = 10
	stream.rings = 25
	stream.top_radius = 1.
	stream.bottom_radius = 1.
	stream.height = 1.
	stream.cap_top = false
	stream.cap_bottom = false
	var spouts = Hall.Batch.new()
	var ring = CylinderMesh.new()
	ring.radial_segments = 12
	ring.rings = 0
	ring.top_radius = .5
	ring.bottom_radius = .5
	ring.height = 1.
	var shape = ring.surface_get_arrays(0)
	for side in [-1., 1.]:
		var paint := ShaderMaterial.new()
		paint.shader = shader
		paint.set_shader_parameter("side", side)
		var jet = _mesh(stream, paint)
		jet.custom_aabb = AABB(Vector3(2.51 * side - .63, -.1, -.49), Vector3(1.26, .94, 1.06))
		jet.hide()
		_jets.append(jet)
		# Two matching brass outlets on the tiled coping.
		var base := Vector3(2.994 * side, .124, .43)
		spouts.put(shape, base, Vector3(.127, .161, .127), Basis.IDENTITY, true)
		spouts.put(shape, base - Vector3.UP * .044, Vector3(.163, .06, .163), Basis.IDENTITY, true)
		var axis := Basis(Quaternion(Vector3.UP, Vector3(-.71 * side, 1.107, -.83).normalized()))
		var lip := Vector3(2.91 * side, .214, .43)
		spouts.put(shape, lip - axis.y * .04, Vector3(.108, .136, .108), axis, true)
		spouts.put(shape, lip, Vector3(.132, .031, .132), axis, true)
	var brass = MatLib.get_mat("brass").duplicate() as StandardMaterial3D
	brass.uv1_triplanar = false
	_mesh(spouts.bake(), brass)


func advance(delta, level, blue, red, party):
	_clock = fposmod(_clock + delta, 20. * PI)
	_surface.set_shader_parameter("phase", _clock)
	_surface.set_shader_parameter("mix_state", Vector4(level / 8., blue, red, party))
	for i in 2:
		var jet = _jets[i]
		var pulse = blue if i == 0 else red
		jet.visible = pulse > .01
		if jet.visible:
			var surface = jet.material_override as ShaderMaterial
			surface.set_shader_parameter("strength", pulse)
			surface.set_shader_parameter("phase", _clock)
	_mist.visible = party > 0.
	if _mist.visible:
		_steam.set_shader_parameter("curtain", 4. * (1. - party))
