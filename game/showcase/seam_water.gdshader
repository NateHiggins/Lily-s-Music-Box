shader_type spatial;
render_mode unshaded, cull_back;

// Use the sphere normal before nonuniform stretch so the contour stays
// round on the caps of the long droplets. One pass, including the ink.
varying vec3 bead_normal;

void vertex() {
	mat3 axes = mat3(MODELVIEW_MATRIX);
	bead_normal = mat3(normalize(axes[0]), normalize(axes[1]), normalize(axes[2])) * NORMAL;
}

void fragment() {
	vec3 n = normalize(bead_normal);
	float face = dot(n, VIEW);
	float aa = clamp(fwidth(face), 0.035, 0.19);
	vec3 ink = vec3(0.011, 0.015, 0.027);
	vec3 water = mix(vec3(0.11, 0.24, 0.29), vec3(0.57, 0.84, 0.89),
		smoothstep(-0.22, -0.08, -n.y + n.x * 0.22));
	float glint = dot(n, normalize(VIEW + vec3(-0.38, 0.38, 0.0)));
	water = mix(water, vec3(1.0, 0.98, 0.89), smoothstep(0.86, 0.94, glint));
	ALBEDO = mix(ink, water, smoothstep(0.61 - aa, 0.61 + aa, face));
}
