shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform bool pavement_joints = false;

// Pigment, tar seams and a service cover all ride the moving asphalt vertices.
// UVs are road-local metres at 1.65 repeats per metre.
float grain(vec2 p) {
	vec2 cell = floor(p);
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	VERTEX += NORMAL * 0.003;
}

void fragment() {
	if (pavement_joints) {
		vec2 stone = UV * vec2(27., 4.);
		float row = floor(stone.y / 1.18);
		float width = 1.62;
		vec2 lines = vec2((stone.x + mod(row, 2.) * width * .5) / width, stone.y / 1.18);
		vec2 edges = abs(fract(lines + .5) - .5) * vec2(width, 1.18);
		float distance_to_joint = min(edges.x, edges.y) + .005 * sin(stone.x * 19. + stone.y * 11.);
		if (distance_to_joint > .016) {
			discard;
		}
		float bevel = smoothstep(.003, .015, distance_to_joint);
		ALBEDO = mix(vec3(.072, .063, .065), vec3(.32, .29, .27), bevel);
		ROUGHNESS = .93;
	} else {
		vec2 p = UV / 1.65;
		if (length(p) > 2.94) {
			discard;
		}
		float wear = grain(p * 150.0) * 0.6 + grain(p * 25.0) * 0.4;
		float chip = 0.017 * sin(p.x * 25.0) + 0.009 * sin(p.x * 57.0);
		// A broken centre line and the oil-darkened track alongside it.
		float lane = abs(p.y - 0.15 + chip);
		bool paint = lane < 0.076 && fract((p.x + 0.8) / 2.45) < 0.77 && wear > 0.25;
		float seam = p.y + 1.32 + 0.055 * sin(p.x * 4.1) + 0.026 * sin(p.x * 12.0);
		float branch = p.x * 0.60 - p.y - 0.77 + 0.035 * sin(p.x * 17.0);
		bool tar = abs(seam) < 0.027 || (abs(branch) < 0.019 && p.x < -0.12 && p.x > -1.7);
		// A small, ribbed iron service cover catches the grazing light.
		vec2 cover = p - vec2(-0.58, 0.98);
		float radius = length(cover);
		bool iron = radius < 0.43;
		if (!paint && !iron && !tar) {
			discard;
		}
		if (iron) {
			float rim = smoothstep(0.006, 0.019, abs(radius - 0.395));
			float ribs = radius < 0.34 ? smoothstep(0.18, 0.40, abs(fract((cover.x + cover.y * 0.34) * 12.0) - 0.5)) : 0.45;
			ALBEDO = mix(vec3(0.06, 0.08, 0.09), vec3(0.29, 0.35, 0.35), ribs * rim);
			METALLIC = 0.64;
			ROUGHNESS = 0.29 + 0.18 * wear;
		} else if (paint) {
			ALBEDO = mix(vec3(0.41, 0.25, 0.11), vec3(0.86, 0.65, 0.29), wear);
			ROUGHNESS = 0.53;
		} else {
			ALBEDO = vec3(0.075, 0.075, 0.085);
			ROUGHNESS = 0.19;
		}
	}
}
