shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D picture : source_color, filter_nearest, repeat_disable;
uniform float height;
uniform bool flip_tiles;
varying vec2 face;

void vertex() {
	// The two glass inserts share a centre in cabinet-local metres.
	face = vec2(VERTEX.x / .72, (1.295 - VERTEX.y) / height) + .5;
}

void fragment() {
	vec2 corner = abs(face - .5) * 2.;
	float vignette = 1. - .20 * dot(corner, corner);
	vec3 color = texture(picture, face).rgb;
	if (flip_tiles) {
		vec2 cell = fract(face * vec2(32., 12.));
		vec2 inset = min(cell, 1. - cell);
		color *= mix(.36, 1., smoothstep(.0, .09, min(inset.x, inset.y)));
	}
	ALBEDO = (color * 1.32 + vec3(.008,.006,.012)) * vignette;
}
