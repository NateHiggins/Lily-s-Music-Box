shader_type spatial;
render_mode unshaded, shadows_disabled;

// The source is the measured exposure. Noise alters the local development of
// the emulsion; it cannot select targets or fill in a missing silhouette.
uniform sampler2D impression : source_color, filter_linear, repeat_disable;
uniform int mode = 0;
uniform bool quiet = false;

float hash_cell(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float ion_tracks(vec2 uv, float tick) {
	vec2 pos = uv * vec2(48.0, 29.0);
	vec2 cell = floor(pos);
	float seed = hash_cell(cell + tick * vec2(7.0, 19.0));
	vec2 local = fract(pos) - vec2(0.5);
	float angle = seed * 6.283185;
	vec2 axis = vec2(cos(angle), sin(angle));
	float along = dot(local, axis);
	float across = abs(dot(local, vec2(-axis.y, axis.x)));
	float streak = (1.0 - smoothstep(0.035, 0.11, across)) *
		(1.0 - smoothstep(0.16, 0.44, abs(along)));
	return smoothstep(0.67, 0.98, seed) * streak;
}

// Correlated drops diverge around a dense return. The wake stays local to
// its collision rather than flashing the whole chamber on an exposure.
float forked_wakes(vec2 uv, float tick) {
	vec2 grid = uv * vec2(23.0, 15.0);
	vec2 p = fract(grid) - 0.5;
	float seed = hash_cell(floor(grid) + floor(tick) * vec2(37.0, 11.0));
	float a = seed * 6.283185;
	p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	float split = max(p.y, 0.0) * (0.25 + 0.35 * seed);
	float fork = abs(abs(p.x + 0.24 * p.y*p.y) - split);
	return (1.0 - smoothstep(0.015, 0.075, fork)) * (1.0-smoothstep(0.18, 0.45, abs(p.y))) * smoothstep(0.4,0.9,seed);
}

void fragment() {
	vec3 stock = texture(impression, UV).rgb;
	vec2 edge = min(UV, vec2(1.0) - UV);
	float gate = smoothstep(0.060, 0.072, min(edge.x, edge.y));
	float density = 1.0 - smoothstep(0.10, 0.77, dot(stock, vec3(0.2126, 0.7152, 0.0722)));
	float tick = quiet ? 0.0 : TIME * 13.0;
	float frame = floor(tick);
	float phase = fract(tick);
	vec2 grain_cell = floor(UV * vec2(185.0, 111.0));
	float grain = hash_cell(grain_cell + frame * vec2(11.0, 7.0)) - 0.5;
	float outgoing = ion_tracks(UV, frame);
	float afterimage = ion_tracks(UV, frame - 1.0);
	float tracks = outgoing * (1.0 - 0.45 * phase) + 0.36 * afterimage * (1.0 - phase);
	// A packet runs from the pickup at the foot of the plate; a weaker
	// counter-moving train catches the dense returns on the way home.
	float radius = length((UV - vec2(0.5, 0.93)) * vec2(1.0, 0.60));
	float out_packet = 1.0 - smoothstep(0.0, 0.22, abs(fract(radius * 2.1 - tick * 0.085) - 0.5));
	float back_packet = 1.0 - smoothstep(0.0, 0.18, abs(fract(radius * 2.1 + tick * 0.085) - 0.5));
	tracks *= 0.62 + 0.65 * out_packet + 0.9 * density * back_packet;
	float activity = grain * mix(0.14, 0.25, density) - tracks * mix(0.14, 0.64, density);
	if (mode == 1) {
		activity = grain * 0.13 - mix(0.03, 0.41, density) * forked_wakes(UV, tick * 0.55) - 0.19 * tracks;
	} else if (mode == 2) {
		// Section mode is a quieter instrument: mineral returns are bright.
		activity = grain * 0.018;
	}
	ALBEDO = clamp(stock + gate * activity * (quiet ? 0.22 : 1.0), vec3(0.008), vec3(1.0));
}
