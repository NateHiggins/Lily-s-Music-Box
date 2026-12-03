shader_type spatial;
render_mode unshaded, shadows_disabled;

// The source is the measured exposure. Noise alters the local development of
// the emulsion; it cannot select targets or fill in a missing silhouette.
uniform sampler2D impression : source_color, filter_linear, repeat_disable;
// Front strength, transmitted strength, front range and inter-surface separation.
uniform sampler2D echo_map : filter_linear, repeat_disable;
uniform int mode = 0;
uniform bool quiet = false;

const float BETA_PROFILE_TOP = 0.59;
const float BETA_RANGE_TOP = 0.625;
const float BETA_RANGE_HEIGHT = 0.34;
const float BETA_SCOPE_EDGE = 0.86;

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

float range_tick(float row, float range) {
	return 1.0 - smoothstep(0.010, 0.027, abs(row - range));
}

float beta_range_scale(vec2 uv, float row, vec4 aim) {
	float column = abs(uv.x - 0.93);
	float spine = 1.0 - smoothstep(0.003, 0.008, column);
	float graduations = (1.0 - smoothstep(0.06, 0.12, abs(fract(row * 5.0 + 0.5) - 0.5))) *
		(1.0 - smoothstep(0.016, 0.022, column));
	float first = range_tick(row, aim.b) * step(0.025, aim.r) *
		step(uv.x, 0.93) * (1.0 - smoothstep(0.045, 0.052, column));
	float second = range_tick(row, min(1.0, aim.b + aim.a)) * step(0.025, aim.g) *
		step(0.93, uv.x) * (1.0 - smoothstep(0.045, 0.052, column));
	return 0.008 + 0.09 * spine + 0.17 * graduations + 0.38 * first + 0.76 * second;
}

// A horizontal cut through the aim line. The vertical axis is range, shared
// with the side scale: near at the top, far at the bottom. Empty beams leave
// the graph empty, including beneath a front surface that stops the signal.
float beta_section(vec2 uv, float range, vec4 beam, vec2 column_info) {
	float front = step(0.025, beam.r);
	float rear = front * step(0.025, beam.g);
	float rear_range = min(1.0, beam.b + beam.a);
	float grid = range_tick(range, clamp(floor(range * 5.0 + 0.5) / 5.0, 0.0, 1.0));
	float front_trace = front * (1.0 - smoothstep(0.018, 0.045, abs(range - beam.b)));
	float rear_trace = rear * (1.0 - smoothstep(0.024, 0.055, abs(range - rear_range)));
	// Fit a dash inside each observed column. Isolated returns stay visible.
	float dash = 1.0 - smoothstep(0.28, 0.46, abs(column_info.x - 0.5));
	float divider = 1.0 - smoothstep(0.004, 0.010, abs(uv.y - BETA_PROFILE_TOP));
	float aim_line = 1.0 - smoothstep(0.002, 0.007, abs(uv.x - column_info.y));
	return 0.008 + 0.044 * grid + 0.11 * divider + 0.033 * aim_line +
		0.34 * front_trace + (0.10 + 0.64 * dash) * rear_trace;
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
		signal = 0.19 * pow(echo.r, 1.15) + noise_gain * (tracks * (0.06 + 0.24 * echo.r) + grain * 0.042);
	} else {
		vec2 flow = sensor_uv * vec2(0.59, 0.67);
		flow.x += 0.032 * sin(flow.y * 10.0 + echo.b * 4.0) + 0.04 * echo.b;
		flow.y += 0.035 * sin(flow.x * 9.0 + 0.9 * t) + 0.013 * t;
		float beta = forked_wakes(flow, floor(t * 0.75)) * sqrt(echo.r);
		float delayed = forked_wakes(flow + vec2(0.008, 0.016 + echo.a * 0.075), floor(t * 0.75));
		float underprint = delayed * sqrt(echo.g);
		if (mode == 1) {
			ivec2 grid = textureSize(echo_map, 0);
			vec2 sample_step = 1.0 / vec2(grid);
			vec4 right = texture(echo_map, sensor_uv + vec2(sample_step.x, 0.0));
			vec4 below = texture(echo_map, sensor_uv + vec2(0.0, sample_step.y));
			float front_range = echo.b * 5.0;
			float front_band = floor(front_range);
			float contour = max(step(0.5, abs(floor(right.b * 5.0) - front_band)) * step(0.07, right.r),
				step(0.5, abs(floor(below.b * 5.0) - front_band)) * step(0.07, below.r));
			float front = sqrt(echo.r) * (mix(0.10, 0.040, echo.b) + 0.10 * contour);
			// Read depth from the nearest actual beam, rather than warping
			// the hatch phase across interpolated depths at a silhouette.
			ivec2 cell = clamp(ivec2(sensor_uv * vec2(grid)), ivec2(0), grid - ivec2(1));
			vec4 measured = texelFetch(echo_map, cell, 0);
			float rear_presence = smoothstep(0.025, 0.11, echo.g) * step(0.025, measured.g);
			float gap = smoothstep(0.10, 0.55, measured.a);
			float slash = abs(fract((sensor_uv.x + 0.70 * sensor_uv.y) * 15.0) - 0.5);
			float dash = abs(fract((sensor_uv.x - sensor_uv.y) * 13.0) - 0.5);
			float hatch = (1.0 - smoothstep(0.08, 0.17, slash)) *
				(1.0 - smoothstep(mix(0.42, 0.14, gap), mix(0.50, 0.23, gap), dash));
			float rear_edge = smoothstep(0.035, 0.18, max(echo.g - right.g, echo.g - below.g));
			float rear_band = floor(min(1.0, measured.b + measured.a) * 5.0);
			ivec2 next_cell = min(cell + ivec2(1, 0), grid - ivec2(1));
			vec4 next_beam = texelFetch(echo_map, next_cell, 0);
			float next_band = floor(min(1.0, next_beam.b + next_beam.a) * 5.0);
			float rear_contour = step(0.025, next_beam.g) * step(0.5, abs(rear_band - next_band)) *
				smoothstep(0.55, 1.0, fract(sensor_uv.x * float(grid.x)));
			float rear = rear_presence * (0.035 + 0.105 * hatch + 0.24 * max(rear_edge, rear_contour));
			signal = front + rear + noise_gain * (0.045 * tracks + 0.07 * beta + 0.10 * underprint + grain * 0.018);
			vec4 aim = texelFetch(echo_map, grid / 2, 0);
			float sampled_row = (float(grid.y / 2) + 0.5) / float(grid.y);
			float cut_line = 1.0 - smoothstep(0.002, 0.005, abs(sensor_uv.y - sampled_row));
			signal += 0.085 * cut_line;
			if (sensor_uv.y >= BETA_PROFILE_TOP - 0.008) {
				// Share one range axis between the profile and the aim ruler.
				// Read exact beams so the plot leaves gaps behind a blocker.
				float range = (sensor_uv.y - BETA_RANGE_TOP) / BETA_RANGE_HEIGHT;
				vec4 beam = texelFetch(echo_map, ivec2(cell.x, grid.y / 2), 0);
				float aim_column = (float(grid.x / 2) + 0.5) / float(grid.x);
				float profile = beta_section(sensor_uv, range, beam,
					vec2(fract(sensor_uv.x * float(grid.x)), aim_column));
				float ruler = beta_range_scale(sensor_uv, range, aim);
				profile = mix(profile, ruler, smoothstep(BETA_SCOPE_EDGE - 0.005, BETA_SCOPE_EDGE + 0.005, sensor_uv.x));
				signal = mix(signal, profile, smoothstep(BETA_PROFILE_TOP - 0.008, BETA_PROFILE_TOP, sensor_uv.y));
			}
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
	vec3 black_glass = vec3(0.0015, 0.0055, 0.0024);
	vec3 phosphor = vec3(0.35, 0.94, 0.52);
	float border = 0.014 * smoothstep(0.012, 0.038, min(edge.x, edge.y));
	ALBEDO = clamp(black_glass + phosphor * mix(border, max(0.0, signal), gate), vec3(0.0), vec3(1.0));
}
