shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 paint : source_color;
void fragment(){
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
	float side = dot(n, normalize(vec3(-.32,.86,.45)));
	float tone = .52 + .21 * step(-.28,side) + .27 * step(.44,side);
	float edge = smoothstep(.12,.17,abs(dot(NORMAL,VIEW)));
	ALBEDO = mix(vec3(.004), paint.rgb*tone,edge);
}
