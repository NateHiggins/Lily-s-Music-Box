shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec3 p;
void vertex(){
	p = VERTEX;
}
void fragment(){
	float fleck = fract(sin(dot(floor(p.xy*310. + p.zy*265.),vec2(12.9898,78.233)))*43758.5453);
	float paint = smoothstep(.14,.42,max(COLOR.r,max(COLOR.g,COLOR.b)));
	ALBEDO = COLOR.rgb*(.92+.08*fleck);
	ROUGHNESS = mix(.65,.25,paint);
	EMISSION = ALBEDO * .22;
}
