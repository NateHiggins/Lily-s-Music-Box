shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec3 petal : source_color;
uniform float open_amount = 1.0;
uniform float breeze = 0.2;

void vertex() {
	// UV carries the offset from the centre of each blossom in the flower plane.
	VERTEX.xy -= UV * (1.0 - open_amount);
	float phase = MODEL_MATRIX[3].x + MODEL_MATRIX[3].z + VERTEX.x * 1.9;
	float tip = smoothstep(0.4, 1.3, VERTEX.y);
	VERTEX.x += tip * breeze * (0.029 * sin(TIME * 2.5 + phase) + 0.013 * sin(TIME * 5.1 + phase));
}

void fragment() {
	vec3 leaf = vec3(0.07,0.20,0.055);
	vec3 seed = mix(vec3(0.78,0.026,0.013),vec3(1.0,0.51,0.03),open_amount);
	ALBEDO = leaf * COLOR.g + petal * COLOR.r + seed * COLOR.b;
	EMISSION = ALBEDO * (0.10 + 0.22 * (COLOR.r + COLOR.b));
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
