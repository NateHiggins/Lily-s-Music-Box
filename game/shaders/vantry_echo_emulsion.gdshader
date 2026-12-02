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
	vec2 margin = mode == 2 ? vec2(2.0 / 44.0, 2.0 / 28.0) : vec2(0.0625);
	vec2 edge = min(UV, vec2(1.0) - UV);
	vec2 interior = smoothstep(margin, margin + vec2(0.009), edge);
	float gate = interior.x * interior.y;
	vec2 sensor_uv = clamp((UV - margin) / (1.0 - 2.0 * margin), vec2(0.0), vec2(1.0));
	vec4 echo = texture(echo_map, sensor_uv);
	float t = quiet ? 0.0 : TIME;
	float tick = t * 13.0;
	float frame = floor(tick);
	float phase = fract(tick);
	vec2 grain_cell = floor(UV * vec2(185.0, 111.0));
	float grain = hash_cell(grain_cell + frame * vec2(11.0, 7.0)) - 0.5;
	float tracks = ion_tracks(UV, frame) * (1.0 - 0.45 * phase);
	tracks += 0.36 * ion_tracks(UV, frame - 1.0) * (1.0 - phase);
	float radius = length((UV - vec2(0.5, 0.93)) * vec2(1.0, 0.60));
	float out_packet = 1.0 - smoothstep(0.0, 0.22, abs(fract(radius * 2.1 - tick * 0.085) - 0.5));
	float back_packet = 1.0 - smoothstep(0.0, 0.18, abs(fract(radius * 2.1 + tick * 0.085) - 0.5));
	tracks *= 0.62 + 0.65 * out_packet + 0.9 * echo.r * back_packet;
	float noise_gain = quiet ? 0.23 : 1.0;
	float signal = 0.0;
	if (mode == 0) {
		// Alpha shows only the strength of the first reflection.
		signal = 0.39 * sqrt(echo.r) + noise_gain * (tracks * (0.07 + 0.31 * echo.r) + grain * 0.042);
	} else {
		vec2 flow = sensor_uv * vec2(0.59, 0.67);
		flow.x += 0.032 * sin(flow.y * 10.0 + echo.b * 4.0) + 0.04 * echo.b;
		flow.y += 0.035 * sin(flow.x * 9.0 + 0.9 * t) + 0.013 * t;
		float beta = forked_wakes(flow, floor(t * 0.75)) * sqrt(echo.r);
		float delayed = forked_wakes(flow + vec2(0.008, 0.016 + echo.a * 0.075), floor(t * 0.75));
		float underprint = delayed * sqrt(echo.g);
		if (mode == 1) {
			// The sensor encodes five metres in [0,1]. Keep first-surface
			// brightness tied to range and mark each crossed metre.
			vec2 sample_step = 1.0 / vec2(textureSize(echo_map, 0));
			vec4 right = texture(echo_map, sensor_uv + vec2(sample_step.x, 0.0));
			vec4 below = texture(echo_map, sensor_uv + vec2(0.0, sample_step.y));
			float front_range = echo.b * 5.0;
			float front_band = floor(front_range);
			float contour = max(step(0.5, abs(floor(right.b * 5.0) - front_band)) * step(0.07, right.r),
				step(0.5, abs(floor(below.b * 5.0) - front_band)) * step(0.07, below.r));
			float front = sqrt(echo.r) * (mix(0.48, 0.16, echo.b) + 0.14 * contour);
			// A measured echo behind the first surface gets a separate
			// stippled field. Its spacing expresses how far behind it is.
			float rear_range = clamp(echo.b + echo.a, 0.0, 1.0);
			float rear_presence = smoothstep(0.025, 0.12, echo.g);
			float period = mix(20.0, 7.0, echo.a);
			float stripe = abs(fract((sensor_uv.x + 0.72 * sensor_uv.y) * period) - 0.5);
			float hatch = 1.0 - smoothstep(0.10, 0.22, stripe);
			float rear_edge = smoothstep(0.035, 0.16, max(abs(echo.g - right.g), abs(echo.g - below.g)));
			float rear = rear_presence * mix(0.52, 0.31, rear_range) * (0.14 + 0.76 * hatch + 0.45 * rear_edge);
			signal = front + rear + noise_gain * (0.06 * tracks + 0.09 * beta + 0.14 * underprint + grain * 0.022);
		} else {
			float age = fract(t * 0.55 - sensor_uv.y);
			float trace = exp(-age * 95.0);
			float persistence = exp(-age * 5.5);
			float spot = 1.0 - smoothstep(0.0, 0.16, abs(fract(t * 2.6) - sensor_uv.x));
			float scanline = 0.90 + 0.10 * cos(sensor_uv.y * 24.0 * 6.283185);
			float section = dot(stock, vec3(0.2126, 0.7152, 0.0722));
			float gamma = section * scanline * (quiet ? 1.0 : 0.75 + 0.61 * persistence);
			float beam = quiet ? 0.0 : trace * (0.16 + 0.27 * spot);
			signal = gamma + beam + 0.10 * tracks * echo.r + 0.13 * beta + 0.29 * underprint + grain * 0.018;
		}
	}
	vec3 black_glass = vec3(0.006, 0.013, 0.009);
	vec3 phosphor = vec3(0.74, 0.96, 0.81);
	float border = 0.022 * smoothstep(0.012, 0.038, min(edge.x, edge.y));
	ALBEDO = clamp(black_glass + phosphor * mix(border, max(0.0, signal), gate), vec3(0.0), vec3(1.0));
}
