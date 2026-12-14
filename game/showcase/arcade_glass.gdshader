shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;

// Passage coordinates keep the reflected cornice and lamp row in place
// even when a shop door rotates. No screen copy or reflection viewport.
uniform mat4 to_hall;
uniform bool exposed = false;
uniform bool wet = false;
uniform bool opal = false;
varying vec3 place;

void vertex() {
	place = (to_hall * MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

float cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	vec3 n = normalize(mat3(to_hall) * mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 v = normalize(mat3(to_hall) * mat3(INV_VIEW_MATRIX) * VIEW);
	vec2 uv = vec2(abs(n.x) > .68 ? place.z : place.x, place.y);
	if (exposed) uv = vec2(place.z,place.x + sign(place.x - 14.) * (9.81-place.y));
	float streak = sin(uv.x*33.0 + sin(uv.y*2.1))*.004 + sin(uv.x*9.3+uv.y)*.009;
	float drop = 0.;
	if (wet && exposed) {
		vec2 grid = uv*vec2(17.,7.);
		float speed = cell(vec2(floor(grid.x),2.));
		grid.y -= sign(place.x-14.) * TIME * (.19 + speed*.58);
		float seed = cell(floor(grid));
		vec2 d = fract(grid) - vec2(.25+.5*seed,.52);
		d.x += sin(grid.y*1.7)*.04;
		d.y *= 1.45;
		drop = step(.76,seed)*(1.-smoothstep(.04,.145,length(d)));
		streak += drop*.037;
	}
	n = normalize(n + vec3(streak,streak*.6,streak*.4));
	float fresnel = pow(1.-abs(clamp(dot(n,v),-1.,1.)),3.);
	vec3 ray = reflect(-v,n);
	// Project the lamp row onto a virtual plane half way across the aisle.
	float t = clamp(abs(place.x-14.)/max(.12,abs(ray.x)),.2,16.);
	if (exposed) t = max(0.,place.y-3.22)/max(.13,-ray.y);
	vec3 hit = place + ray*t;
	vec2 lamp = vec2(min(min(abs(hit.z-41.),abs(hit.z-46.)),min(abs(hit.z-52.27),abs(hit.z-57.))),exposed ? hit.x-14. : hit.y-3.22);
	if (hit.z<38.) lamp.x = min(abs(hit.z-31.2),abs(hit.z-35.));
	if (hit.z>58.7) lamp.x = hit.z-60.4;
	if (exposed) lamp *= vec2(.55,1.55);
	float glow = .078/(.08+dot(lamp,lamp));
	float seam = abs(fract((place.x-14.)/.875+.5)-.5);
	float dirt = exposed ? 1.-smoothstep(.02,.12,seam) : 0.;
	float rail = 1.-smoothstep(.018,.065,abs(hit.y-3.63));
	float bars = 1.-smoothstep(.01,.06,abs(fract(hit.z*.5)-.5));
	float sheen = smoothstep(.25,.95,ray.y+.09);
	vec3 light = vec3(1.,.47,.13)*(glow+.23*rail);
	light += vec3(.25,.42,.58)*sheen*(1.-.72*bars);
	vec3 tint = exposed ? vec3(.085,.19,.24) : vec3(.029,.064,.084);
	if (opal) tint = mix(vec3(.12,.22,.24),vec3(.67,.41,.16),smoothstep(.1,.95,abs(sin(uv.x*1.64))));
	if (opal) tint *= vec3(.35,.49,.64)* (.43+.54*smoothstep(4.1,6.5,place.y)) * (.63+.37*smoothstep(0.,.19,abs(fract(uv.x/.31)-.5)));
	ALBEDO = tint*(1.-.64*dirt) + light*(opal ? .12 : 1.)*(1.-.78*dirt) + vec3(.48,.61,.69)*(fresnel*.4+drop*.7+streak);
	ALPHA = min(.93,(opal ? .84 : (exposed ? .135 : .16)) + .35*fresnel + .26*glow + .08*rail + .32*drop + .19*dirt);
}
