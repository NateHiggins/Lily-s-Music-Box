shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform sampler2D lithograph : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float age = 0.0;
uniform float seed = 0.0;

float fibre(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 p = UV;
	vec2 edge = min(p,1.0-p);
	float grain = fibre(floor(p*vec2(480.,720.))+seed);
	float rip = fibre(vec2(floor(p.x*42.),seed));
	float torn = max(0.,1.-abs(p.x-(.16+.68*fract(seed*.47)))*5.);
	float fray = age*(.014*rip+.009*grain);
	if (edge.x < fray || p.y < fray || 1.-p.y < fray + age*torn*(.05+.085*rip)) discard;
	vec3 paper = mix(vec3(.91,.73,.45),vec3(.47,.28,.14),age);
	vec3 ink = texture(lithograph,vec2(p.x,(p.y-.108)/.784)).rgb;
	float value = dot(ink,vec3(.299,.587,.114));
	ink = mix(ink,paper*(.35+value*.7),age*.78);
	float paste = smoothstep(.65,.98,grain)*age*.27;
	vec3 color = mix(ink,paper,paste);
	if (edge.y < .108 || edge.x < .033) color = paper;
	if (edge.y < .092 && edge.x > .034) color = vec3(.022,.013,.02) + paper*.12*age;
	if (abs(edge.y-.098)<.002 || abs(edge.x-.024)<.003) color *= .26;
	float fold = abs(p.y-.501+.006*(p.x-.5));
	color += paper*age*.23*(1.-smoothstep(.0,.006,fold));
	ALBEDO = color*(.92+.08*grain)*(1.-.37*age);
}
