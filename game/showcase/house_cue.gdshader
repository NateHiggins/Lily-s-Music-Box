shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// The bar's wood_dark stock, with the decorative veneer registered in UV2.
uniform sampler2D walnut : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_rough : filter_linear_mipmap_anisotropic, repeat_enable;

const vec3 INK = vec3(.009,.004,.019);
const vec3 OXBLOOD = vec3(.34,.014,.036);
const vec3 PEARL = vec3(1.,.886,.65);
const vec3 BRASS = vec3(1.,.49,.064);
const vec3 JADE = vec3(.012,.66,.54);

float band(float d, float a, float b, float aa) {
	return smoothstep(a-aa,a+aa,d) - smoothstep(b-aa,b+aa,d);
}

void fragment() {
	float d = UV2.x * 1000.;
	float aa = max(.12, fwidth(d)*.54);
	float turn = UV2.y;
	float arc = abs(fract(turn*4.+.5)-.5)*2.;
	float edge = clamp(fwidth(turn)*4.,.02,.45);
	vec2 stock = UV / 1.2;
	float grain = texture(walnut,stock).r;
	float rough = texture(grain_rough,stock).r;
	vec3 relief = texture(grain_normal,stock).rgb;
	vec3 maple = vec3(1.,.54,.15) * (.84+clamp(grain*3.,0.,.32));
	vec3 paint = maple;
	// Four nested, flared points lead the eye back down to the tip.
	float wing = arc*arc*114. + arc*45.;
	float point = d - 268. - wing;
	float blur = max(aa, fwidth(point)*.55);
	paint = mix(paint,INK,smoothstep(-blur,blur,point));
	paint = mix(paint,BRASS,smoothstep(13.-blur,13.+blur,point));
	paint = mix(paint,OXBLOOD,smoothstep(34.-blur,34.+blur,point));
	paint = mix(paint,INK,smoothstep(69.-blur,69.+blur,point));
	// Pearl lozenges in gold frames, with a green centre.
	float jewel = min(abs(d-551.)/73.,abs(d-879.)/99.);
	jewel = min(jewel,abs(d-1380.)/49.) + arc*1.38;
	paint = mix(paint,BRASS,1.-smoothstep(1.-edge,1.+edge,jewel));
	paint = mix(paint,INK,1.-smoothstep(.81-edge,.81+edge,jewel));
	paint = mix(paint,PEARL,1.-smoothstep(.63-edge,.63+edge,jewel));
	paint = mix(paint,JADE,1.-smoothstep(.42-edge,.42+edge,jewel));
	// Smooth chalk crown, leather, cream ferrule and black fibre pad.
	paint = mix(paint,INK,1.-smoothstep(65.-aa,65.+aa,d));
	paint = mix(paint,PEARL,band(d,16.,43.,aa));
	paint = mix(paint,vec3(.14,.032,.02),band(d,8.,13.,aa));
	paint = mix(paint,vec3(.008,.55,1.),1.-smoothstep(8.-aa,8.+aa,d));
	// Short sight bands behind the ferrule; repeat the rhythm at the joint.
	float collar = abs(d-730.);
	float gold = band(d,46.,49.,aa)+band(d,60.,63.,aa)+band(d,74.,77.,aa)
		+band(d,467.,472.,aa)+band(d,482.,493.,aa)+band(d,624.,629.,aa)
		+band(collar,3.,16.,aa)+band(collar,33.,38.,aa)
		+band(d,985.,996.,aa)+band(d,1310.,1320.,aa)+band(d,1444.,1452.,aa);
	float green = band(d,49.,60.,aa)+band(d,473.,481.,aa)+band(collar,20.,29.,aa);
	paint = mix(paint,BRASS,gold);
	paint = mix(paint,JADE,green);
	float linen = band(d,1002.,1308.,aa);
	float thread = sin(d*1.9+turn*25.13274)*sin(turn*100.53096-d*1.9);
	paint = mix(paint,vec3(.021,.087,.091)*(1.+thread*.55/(1.+aa)),linen);
	paint = mix(paint,PEARL,band(d,1452.,1470.,aa));
	paint = mix(paint,vec3(.016,.012,.024),smoothstep(1472.-aa,1472.+aa,d));

	float key = dot(NORMAL, normalize(vec3(-.62,.69,.38)));
	float cel = .46+.54*smoothstep(-.04,.035,key);
	float gleam = band(key,.81,.92,.025)*.22;
	float lacquer = band(d,15.,1471.,aa)*(1.-linen);
	vec3 colour = paint*cel + lacquer*gleam*mix(vec3(.55,.69,.9),PEARL,gold);
	colour = mix(INK,colour,smoothstep(.19,.31,dot(NORMAL,VIEW)));
	ALBEDO = colour*.36;
	EMISSION = colour*.74;
	ROUGHNESS = mix(.55+rough*.23,.26, lacquer);
	METALLIC = gold*.78;
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = .16*band(d,51.,395.,aa);
}

