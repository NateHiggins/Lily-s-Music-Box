shader_type spatial;
render_mode unshaded, cull_back;

// The native prism keeps its own brass finish. This ink pass covers
// only the front. Coordinates follow the cut even while a piece slides.
uniform sampler2D illustration : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec2 origin_uv;
uniform vec2 along;
uniform vec2 across;
varying vec2 page;
varying float face_z;

void vertex() {
	page = origin_uv + (VERTEX.x * along - VERTEX.y * across) * 10.0;
	face_z = NORMAL.z;
	if (NORMAL.z > 0.9) VERTEX.z += 0.00008;
}
void fragment() {
	if (face_z < 0.9) discard;
	ALBEDO = texture(illustration, page).rgb;
}
