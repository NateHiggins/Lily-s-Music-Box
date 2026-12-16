shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// The three lengths of each instance transform carry diameter, life and
// path. All trajectories run in world space from a single fixed launch.
uniform float age = 0.0;
uniform float fall = 1.0;

varying float lamp_level;
varying float flare;

void vertex() {
	float width = length(MODEL_MATRIX[0].xyz);
	float life = max(0.01, length(MODEL_MATRIX[1].xyz));
	float path = length(MODEL_MATRIX[2].xyz);
	float t = (age - INSTANCE_CUSTOM.w) / life;
	float u = clamp(t, 0.0, 1.0);
	vec3 p = MODEL_MATRIX[3].xyz;
	vec3 direction = INSTANCE_CUSTOM.xyz;
	vec3 velocity = direction;
	if (path < 1.5) {
		// The head of a shell slows, then trails embers under gravity.
		float drag = exp(-3.4 * u);
		p += direction * (1.0 - drag);
		p.y -= fall * u * u;
		velocity = 3.4 * drag * direction;
		velocity.y -= 2.0 * fall * u;
	} else if (path < 2.5) {
		p += direction * u * (1.55 - .55 * u);
	} else {
		p += direction * u;
		p.y += sin(PI * u) * fall * 1.25;
		velocity.y += cos(PI * u) * fall * 1.25 * PI;
	}
	vec2 heading = (VIEW_MATRIX * vec4(velocity, 0.0)).xy;
	heading /= max(.0001, length(heading));
	float stretch = path < 1.5 ? 1.0 + 1.8 * exp(-7.0 * u) : 1.8;
	vec2 corner = vec2(heading.y, -heading.x) * VERTEX.x + heading * VERTEX.y * stretch;
	vec4 eye = VIEW_MATRIX * vec4(p, 1.0);
	eye.xy += corner * width * (1.0 - .55 * u);
	POSITION = PROJECTION_MATRIX * eye;
	float seed = INSTANCE_CUSTOM.x * 4.1 + INSTANCE_CUSTOM.y * 8.7;
	flare = .5 + .5 * sin(16.0 * t + seed);
	lamp_level = smoothstep(0.0, .045, t) * (1.0 - smoothstep(.55, 1.0, t));
	lamp_level *= .76 + .24 * flare;
}

void fragment() {
	vec2 q = abs(UV * 2.0 - 1.0);
	float r2 = dot(q, q);
	float spark = exp(-25.0 * r2);
	float halo = max(0.0, exp(-4.8 * r2) - .009);
	float glint = exp(-30.0 * min(q.x, q.y)) * max(0.0, 1.0 - r2);
	ALBEDO = COLOR.rgb * (1.35 + 2.5 * spark) + vec3(.72) * spark;
	ALPHA = lamp_level * min(1.0, spark + .44 * halo + .52 * glint * flare);
}
