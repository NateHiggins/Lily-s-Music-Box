// The guide bells' living skin, drawn in ink (Lily, 2026-12-05: "give the bells the
// same style of shader as the waking cell while enhancing its comic book lines cel
// shading, the purple is flat and lifeless").
//
// From the waking cell (waking_colony_membrane.gdshader): a soap-film opal that rides
// the skin's uneven thickness and the angle it is seen at, a Fresnel rim, and veins
// that lie at two depths under the skin and slide against each other as the eye moves.
// From the ink world: a contour drawn a constant number of pixels wide where the form
// turns from the eye, heavier on the shadow side of a fixed cartoon key light, and
// light that falls in three flat bands with a hard-edged glint.
//
// Look only. Shape, motion and behaviour stay in guide_bell_deform.gdshaderinc.

uniform float living_ink_px : hint_range(0.0, 6.0) = 2.4;   // at 1080 lines
uniform vec3 living_key_light = vec3(-0.55, 0.65, 0.52);   // view space, as the hose arm's ink
uniform float living_film_nm = 720.0;
uniform float living_film_spread_nm = 230.0;

vec3 living_hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// 1 on a vein (the wall between two cells of a 3D cellular field), 0 between veins.
float living_veins(vec3 p, float width) {
	// A slow warp so the net wanders like grown tissue, not a tiling.
	p += 0.45 * sin(p.yzx * 1.37 + vec3(1.7, 4.1, 2.3)) + 0.2 * sin(p.zxy * 3.1);
	vec3 i = floor(p);
	vec3 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 r = o + living_hash3(i + o) - f;
				float d = dot(r, r);
				if (d < f1) {
					f2 = f1;
					f1 = d;
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return 1.0 - smoothstep(0.0, width, sqrt(f2) - sqrt(f1));
}

// Two-beam interference in a film of index 1.36 for three wavelengths (the cell's film).
vec3 living_film(float d_nm, float cos_t) {
	vec3 phase = 6.2831853 * 2.0 * 1.36 * d_nm * cos_t / vec3(650.0, 540.0, 450.0);
	return 0.5 + 0.5 * cos(phase);
}

// The opal, kept pale and pearly like the cell's.
vec3 living_opal(float veins, float cos_v, float phase) {
	float d = living_film_nm + living_film_spread_nm * (veins * 0.7 + 0.5 * sin(phase) - 0.2);
	return mix(vec3(0.85), living_film(d, mix(0.25, 1.0, cos_v)), 0.62);
}

// Flat cel bands: shade, half-tone, full light (kept below a plain N.L at its peak, so a hot
// lamp does not burn the tissue white). aa is the width of each step.
float living_band(float x, float aa) {
	return smoothstep(0.08 - aa, 0.08 + aa, x) * 0.36 + smoothstep(0.5 - aa, 0.5 + aa, x) * 0.4;
}

// The rim in two hard bands, so the opal reads as a drawn halo, not a soft glow.
float living_rim(float fres, float aa) {
	return smoothstep(0.22 - aa, 0.22 + aa, fres) * 0.45 + smoothstep(0.5 - aa, 0.5 + aa, fres) * 0.55;
}

// The ink contour: 1 within width_px pixels of where the form turns from the eye.
// Thin where the key light falls on the form, heavy where it turns away.
float living_ink(vec3 n, vec3 view, float width_px, float lines) {
	float facing = dot(n, view);
	float lit = clamp(dot(n, normalize(living_key_light)), 0.0, 1.0);
	float width = width_px * lines / 1080.0 * mix(1.55, 0.55, lit);
	float edge = facing / max(fwidth(facing), 1e-5);
	return 1.0 - smoothstep(width - 0.75, width + 0.75, edge);
}

// One light, drawn in bands: flat diffuse steps, a banded glow through the thin
// tissue from behind, and a hard glint. No light reaches the ink.
void living_light(vec3 n, vec3 l, vec3 v, float attenuation, vec3 colour, vec3 backlight,
		float specular_amount, float ink, inout vec3 diffuse, inout vec3 specular) {
	float ndl = dot(n, l);
	float paint = 1.0 - ink;
	diffuse += living_band(clamp(ndl, 0.0, 1.0) * attenuation, 0.025) * colour / PI * paint;
	float through = clamp(-ndl, 0.0, 1.0) * attenuation;
	diffuse += backlight * (smoothstep(0.12, 0.16, through) * 0.6 + smoothstep(0.5, 0.54, through) * 0.4) * colour / PI * paint;
	float glint = smoothstep(0.988, 0.991, dot(n, normalize(l + v))) * attenuation;
	specular += glint * colour * 0.3 * specular_amount * paint;
}
