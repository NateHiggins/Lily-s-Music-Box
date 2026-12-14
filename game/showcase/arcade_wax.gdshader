shader_type spatial;
render_mode unshaded, depth_draw_never;
varying vec3 position;
varying vec3 eye;
void vertex() {
	position = VERTEX;
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}
void fragment() {
	vec3 ray = normalize(position-eye);
	vec2 ceiling = position.xz + ray.xz * (3.22/max(.04,-ray.y));
	float z = ceiling.y+44.76;
	float dz = abs(mod(z-41.+2.,4.)-2.);
	if (z < 38.) dz = min(abs(z-31.2), abs(z-35.));
	if (z > 58.7) dz = abs(z-60.4);
	// Polish is worn along the walking line. Break up the reflection
	// lengthwise so the pendants do not read as a row of floor lights.
	float grain = fract(sin(dot(floor(position.xz*140.),vec2(12.9898,78.233)))*43758.5453);
	vec2 blur = vec2(ceiling.x*.88,dz*.24+grain*.09);
	float light = .16/(.145+dot(blur,blur));
	vec2 tile = abs(fract(position.xz/.61+.5)-.5);
	float joint = smoothstep(.494-fwidth(tile.x),.5,max(tile.x,tile.y));
	float edge = smoothstep(1.6,2.67,abs(position.x));
	float shine = light * (.095+.06*(1.+ray.y))*smoothstep(.06,.48,-ray.y) * (.62+.38*grain);
	ALBEDO = mix(vec3(.023,.012,.012),vec3(1.,.61,.25),smoothstep(.0,.085,shine));
	ALPHA = min(.48,.032+.09*joint+.24*edge+shine);
}
