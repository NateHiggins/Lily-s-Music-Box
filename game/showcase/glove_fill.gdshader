shader_type spatial;
render_mode unshaded, cull_back;

uniform bool glove = false;
uniform vec3 ivory : source_color = vec3(0.957, 0.937, 0.902);
uniform vec3 shade : source_color = vec3(0.82, 0.79, 0.74);
uniform vec3 charcoal : source_color = vec3(0.094, 0.094, 0.11);
uniform vec3 ink : source_color = vec3(0.043, 0.043, 0.055);

void fragment() {
	vec3 n = normalize(NORMAL);
	float key = dot(n, normalize(vec3(-0.45, 0.8, 0.42)));
	float lit = smoothstep(-0.065, -0.015, key + COLOR.g - 0.93);
	vec3 paint = mix(shade, ivory, lit);
	// Analytic tapered darts on the back of the palm. UV2 follows the
	// skin through every pose. Filter to a pixel instead of outlining seams.
	vec2 p = UV2 - vec2(0.5);
	float lane = clamp(round(p.x / 0.081), -1.0, 1.0);
	float y = (p.y + abs(lane) * 0.009) / 0.095;
	float x = (p.x - lane * (0.081 + 0.007 * y)) / 0.011;
	float d = length(vec2(x * (1.0 + y * 0.28), y)) - 1.0;
	float aa = max(fwidth(d) * 0.55, 0.01);
	float line = (1.0 - smoothstep(-aa, aa, d)) * smoothstep(0.25, 0.8, COLOR.b);
	ALBEDO = glove ? mix(paint, ink, line) : mix(ink, charcoal, lit);
}
