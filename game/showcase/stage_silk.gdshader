shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 dye : source_color;
uniform vec3 thread : source_color;
uniform int finish;
uniform int design;

// UV in metres. On the drummer's beaded fringe only the loose ends swing.
// Anchor the top row exactly while the skirt bones follow the beat.
void vertex() {
	if (UV2.x > 0.0) {
		float phase = TIME * 6.1 - UV2.x * 1.4 + VERTEX.z * 10.0;
		VERTEX.x += 0.010 * UV2.x * UV2.x * sin(phase);
	}
}

float stitch(float p, float width) {
	float aa = max(fwidth(p), .0001);
	float dist = abs(fract(p + .5) - .5);
	return (1.0 - smoothstep(width, width+aa, dist)) * (1.0 - smoothstep(.1, .48, aa));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0., 1.), 3.);
	vec3 base = dye;
	float rough = .39;
	float metal = .045;
	float shine = .38;
	if (finish <= 1) {
		// Bias-cut satin, moire fans and overlapping tinselled scallops.
		float bias = UV.x + UV.y * (design == 0 ? .8 : -.5);
		float grain = stitch(bias * 290., .065);
		float mark = 0.;
		if (design == 0) {
			mark = stitch(bias*32.,.013) * .17;
		} else if (design == 1) {
			vec2 fan = UV * vec2(11., 14.);
			float line = fan.y + abs(fract(fan.x) - .5) * 1.16;
			mark = .47 * stitch(line, .015) + .24 * stitch(line-.125, .018);
		} else {
			float arc = UV.y * 26.0 + cos(UV.x * 126.) * .21;
			mark = .40 * stitch(arc,.024);
		}
		base *= 1.0 + grain*.12 + edge * .5;
		base = mix(base, thread, .21 * mark);
		rough -= .065 * grain + mark * .16;
		metal += .28 * mark;
		shine = .32;
	} else if (finish == 2) {
		base += dye * edge * 2.;
		rough = .74;
		shine = .18;
	} else if (finish == 3) {
		metal = .75;
		rough = .25;
	} else if (finish == 4) {
		base = mix(dye, thread, edge * .52);
		metal = .30;
		rough = .16;
		shine = .72;
	} else if (finish == 5) {
		// Alternating inclinations break broad highlights into glints.
		vec2 p = UV * vec2(204., 216.);
		p.x += .5 * mod(floor(p.y), 2.);
		float resolved = 1. - smoothstep(.2, 1., length(fwidth(UV * 210.)));
		float tilt = fract(sin(dot(floor(p), vec2(41.23, 91.1))) * 1379.);
		float fleck = resolved * (tilt - .5);
		rough = .31 + .23 * fleck;
		metal = .49;
		base *= 1.0 + fleck * .67;
		NORMAL = normalize(n + vec3(.25,-.15,0.) * fleck);
	} else if (finish == 7) {
		rough = .63;
		shine = .22;
	} else if (finish == 8) {
		rough = .24;
		shine = .54;
	} else {
		base = mix(dye, thread, edge * .24);
		metal = .09;
		rough = .235;
		shine = .55;
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = shine;
}
