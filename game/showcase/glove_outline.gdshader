shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
uniform vec3 ink : source_color = vec3(0.043, 0.043, 0.055);

void vertex() {
	// Project the normal as a direction in pixels, including its change
	// in perspective at the sides. No second mesh or depth compression.
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 delta = PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0);
	vec2 screen = (delta.xy * clip.w - clip.xy * delta.w) * VIEWPORT_SIZE;
	// Heavier than a resident's line (Lily, 2026-12-14), so her own hands
	// read apart at the edge of the frame.
	float width = max(2.2, VIEWPORT_SIZE.y * 0.0044) * COLOR.r;
	clip.xy += screen / max(length(screen), 0.00001) * width * 2.0 * clip.w / VIEWPORT_SIZE;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink;
}
