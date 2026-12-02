shader_type spatial;
render_mode unshaded, shadows_disabled;

// The source is the measured exposure. Noise alters the local development of
// the emulsion; it cannot select targets or fill in a missing silhouette.
uniform sampler2D impression : source_color, filter_linear, repeat_disable;
// Front strength, transmitted strength, front range and inter-surface separation.
uniform sampler2D echo_map : filter_linear, repeat_disable;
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
	vec3 result = stock + gate * activity * (quiet ? 0.22 : 1.0);
	if (mode > 0) {
		// Match each medium's physical margin before sampling the measured field.
		vec2 margin = mode == 2 ? vec2(2.0 / 44.0, 2.0 / 28.0) : vec2(0.0625);
		vec2 sensor_uv = clamp((UV - margin) / (1.0 - 2.0 * margin), vec2(0.0), vec2(1.0));
		vec4 echo = texture(echo_map, sensor_uv);
		float t = quiet ? 0.0 : TIME;
		// Curved condensation paths at a larger scale behind the short alpha tracks.
		// Depth sets their displacement and the phase of each droplet's travel.
		vec2 flow = sensor_uv * vec2(0.59, 0.67);
		flow.x += 0.032 * sin(flow.y * 10.0 + echo.b * 4.0) + 0.04 * echo.b;
		flow.y += 0.035 * sin(flow.x * 9.0 + 0.9 * t) + 0.013 * t;
		float vapor = forked_wakes(flow, floor(t * 0.75));
		float beta = vapor * sqrt(echo.r);
		// A distinct trailing return appears only where a second surface was measured.
		float delayed = forked_wakes(flow + vec2(0.008, 0.016 + echo.a * 0.075), floor(t * 0.75));
		float underprint = delayed * sqrt(echo.g);
		if (mode == 1) {
			vec2 cell = 1.0 / vec2(textureSize(echo_map, 0));
			vec4 beside = texture(echo_map, sensor_uv + cell * vec2(0.72, 0.38));
			float lip = clamp((beside.b - echo.b) * 3.5, -0.45, 0.45) * min(echo.r, beside.r);
			float veil = sqrt(echo.g) * (0.12 + 0.20 * echo.a);
			vec3 shadow = vec3(0.32, 0.27, 0.21) * beta + vec3(0.54, 0.25, 0.11) * underprint;
			result = stock + gate * ((grain * 0.13 - tracks * 0.15) * (quiet ? 0.22 : 1.0) + lip * vec3(0.74, 0.66, 0.46) - veil * vec3(0.60, 0.36, 0.16) - shadow);
		} else {
			// A slow vertical raster with a moving write spot and a decaying phosphor tail.
			// Free-running electronics can be seen in blank stock; only echoes carry detail.
			float age = fract(t * 0.55 - sensor_uv.y);
			float trace = exp(-age * 95.0);
			float persistence = exp(-age * 5.5);
			float spot = 1.0 - smoothstep(0.0, 0.16, abs(fract(t * 2.6) - sensor_uv.x));
			float scanline = 0.90 + 0.10 * cos(sensor_uv.y * 24.0 * 6.283185);
			float section = dot(stock, vec3(0.2126, 0.7152, 0.0722));
			float gamma = section * scanline * (quiet ? 1.0 : 0.75 + 0.61 * persistence);
			float beam = quiet ? 0.0 : trace * (0.16 + 0.27 * spot);
			vec3 phosphor = vec3(0.74, 0.96, 0.81) * (gamma + beam);
			phosphor += vec3(0.86, 0.59, 0.32) * (0.10 * tracks * echo.r);
			phosphor += vec3(0.38, 0.75, 0.88) * (0.13 * beta + 0.29 * underprint);
			result = mix(stock, phosphor + grain * 0.018, gate);
		}
	}
	ALBEDO = clamp(result, vec3(0.008), vec3(1.0));
}
