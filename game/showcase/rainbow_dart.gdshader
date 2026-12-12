shader_type spatial;
render_mode cull_back;
uniform vec3 enamel : source_color = vec3(.01,.8,.67);
uniform sampler2D brass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	float d = UV2.x*1000.;
	float r = UV2.y*1000.;
	vec3 ink = vec3(.008,.004,.018);
	vec3 gold = vec3(1.,.55,.07);
	vec3 cream = vec3(1.,.9,.66);
	vec3 paint = d < 21. ? vec3(.61,.72,.84) : gold;
	float metal = 1.;
	if (d > 33. && d < 65.) {
		paint = mix(ink, enamel, .18+.17*sin(d*2.6));
		if (abs(d-49.) < 5.) paint = enamel;
	} else if (d > 75. && d < 95.) {
		paint = ink;
	} else if (d > 99.) {
		float emblem = abs(d-128.) + abs(r-10.)*1.45;
		paint = r > 18. ? ink : r > 16. ? gold : enamel;
		if (emblem < 9.) paint = ink;
		if (emblem < 6.) paint = cream;
		if (r < 3.3) paint = gold;
		metal = .05;
	}
	float key = dot(NORMAL, normalize(vec3(-.42,.75,.54)));
	paint *= .57 + .43*smoothstep(.08,.16,key);
	paint += .25*smoothstep(.82,.85,key)*cream;
	paint = mix(ink,paint,smoothstep(.08,.26,dot(NORMAL,VIEW)));
	ALBEDO = paint*.47 + texture(brass,UV).rgb*.08*metal;
	EMISSION = paint*.76;
	METALLIC = metal*.68;
	ROUGHNESS = .24 + .37*texture(wear,UV).r;
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = .13*metal;
}
