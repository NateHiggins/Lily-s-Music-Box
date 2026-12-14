shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform vec2 origin = vec2(0.0);
varying vec3 position;
varying vec3 eye;
void vertex() {
	position = VERTEX;
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}
void fragment() {
	vec3 ray = normalize(position-eye);
	vec2 floor_uv=position.xz+origin;
	vec2 ceiling = floor_uv + ray.xz * (3.22/max(.04,-ray.y));
	float z = ceiling.y+44.76;
	float dz = min(min(abs(z-41.),abs(z-46.)),min(abs(z-52.27),abs(z-57.)));
	if (z < 38.) dz = min(abs(z-31.2), abs(z-35.));
	if (z > 58.7) dz = abs(z-60.4);
	// Polish is worn along the walking line. Break up the reflection
	// lengthwise so the pendants do not read as a row of floor lights.
	float grain = fract(sin(dot(floor(floor_uv*140.),vec2(12.9898,78.233)))*43758.5453);
	vec2 blur = vec2(ceiling.x*.88,dz*.24+grain*.09);
	float light = .16/(.145+dot(blur,blur));
	// A checker laid across both passages, with continuous grout and a
	// brass filet. Filter the alternating squares out before they alias.
	vec2 cell = floor_uv / .6;
	vec2 span = fwidth(cell);
	vec2 edge = abs(fract(cell)-.5);
	float seam = max(smoothstep(.493-span.x,.5,edge.x), smoothstep(.493-span.y,.5,edge.y));
	float alternate = mod(floor(cell.x)+floor(cell.y),2.);
	float fade = 1.-smoothstep(.17,.73,max(span.x,span.y));
	float dark = mix(.5,alternate,fade);
	float join = min(abs(floor_uv.x),abs(floor_uv.y-15.0));
	float band = abs(join-2.44);
	float fillet = 1.-smoothstep(.009,.009+max(.001,fwidth(band)),abs(band-.043));
	float wear = .85+.15*grain-.1*(1.-smoothstep(.2,1.4,join));
	float shine = light*(.095+.06*(1.+ray.y))*smoothstep(.06,.48,-ray.y)*(.62+.38*grain);
	vec3 enamel = mix(vec3(.4,.28,.171),vec3(.015,.021,.026),dark);
	enamel = mix(enamel,vec3(.49,.258,.062),fillet);
	float opacity = (.097+.43*dark+.235*seam*fade)*wear;
	opacity = mix(opacity,.8,fillet);
	ALBEDO = mix(enamel,vec3(1.,.61,.25),clamp(shine/(.062+opacity),0.,1.));
	ALPHA = clamp(opacity+shine,0.,.82);
}
