shader_type sky;
render_mode use_half_res_pass, disable_fog;
uniform sampler2D panorama_a : source_color, filter_linear_mipmap,
		repeat_enable;
uniform sampler2D panorama_b : source_color, filter_linear_mipmap,
		repeat_enable;
uniform bool panorama_a_celestial = false;
uniform bool panorama_b_celestial = false;
uniform vec3 equatorial_axis_x = vec3(1.0, 0.0, 0.0);
uniform vec3 equatorial_axis_y = vec3(0.0, 1.0, 0.0);
uniform vec3 equatorial_axis_z = vec3(0.0, 0.0, 1.0);
uniform float sky_blend = 0.0;
uniform float exposure = 0.76;
uniform vec3 fog_horizon_color = vec3(0.05, 0.06, 0.10);
uniform vec3 celestial_direction = vec3(0.0, 0.6, -0.8);
uniform vec3 sun_direction = vec3(0.0, -0.6, 0.8);
uniform vec3 celestial_color = vec3(0.60, 0.68, 0.88);
uniform float celestial_strength = 0.30;
uniform float celestial_core_radius = 0.038;
uniform float celestial_halo_radius = 0.31;
uniform bool moon_phase_enabled = false;
uniform float moon_illumination = 1.0;
uniform sampler2D moon_surface : source_color, filter_linear_mipmap,
		repeat_enable;
uniform float ray_strength = 0.0;
uniform float lower_cloud_strength = 0.28;
uniform float cloud_coverage = 0.28;
uniform float high_cloud_strength = 0.0;
uniform float cloud_phase = 0.0;
uniform vec3 cloud_wind_direction = vec3(1.0, 0.0, 0.0);
uniform float cloud_wind_speed = 8.0;
uniform float weather_flash = 0.0;
uniform vec3 strike_position = vec3(0.0); // kilometres, same frame as wx_camera_km
uniform float flash_intensity = 0.0;
uniform vec3 lightning_tint = vec3(.72,.48,1.0);
uniform vec3 bright_stars[12];
uniform float star_strength = 0.0;
uniform float urban_horizon_gain = 0.0;
uniform sampler3D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D cirrus_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 season_weights = vec4(0.0,0.0,0.0,1.0);
uniform float humidity = 0.52;
uniform float storm_strength = 0.0;
uniform vec3 wind_offset = vec3(0.0);
uniform float temporal_phase = 0.0;
// Naked-eye Sun (solar_optics.gd, Lily's sun_naked_eye ruling 2026-11-04). With
// sun_flatten left at 0 the old round core is drawn, so forced showcase states and
// V1 keep their look.
uniform float sun_flatten = 0.0;
uniform vec3 sun_air_depth = vec3(0.1);
uniform vec3 sun_tint = vec3(1.0);
uniform float sun_glare = 0.0;
uniform float sun_limb_u = 0.6;
// The Moon by day (Lily, 2026-11-04: the Sun and Moon can share the sky all year).
// By night the Moon stays the celestial source above; by day it is drawn here as
// well, pale, lit only on its sunlit side, at its grown size.
uniform vec3 moon_direction = vec3(0.0, 0.6, -0.8);
uniform float moon_by_day = 0.0;
// The one eclipse, 1 November 1929 (star_god.gd). Outside it the Moon never
// covers the Sun: the Sun is drawn over it.
uniform float eclipse_active = 0.0;
uniform vec2 eclipse_offset = vec2(0.0); // Moon centre from the Sun, Sun radii, Sun-disc frame
uniform float eclipse_moon_radius = 0.0; // Sun radii
uniform float eclipse_corona = 0.0;
uniform float eclipse_beads = 0.0;
uniform float eclipse_sky = 1.0; // daylight left in the sky: 1 normally, about 0.03 in totality
uniform float star_god_ripple = 0.0;
uniform float star_god_rift = 0.0;
#include "res://shaders/queens_weather_math.gdshaderinc"
#include "res://shaders/skywatch_planets.gdshaderinc"
#include "res://shaders/skywatch_moon.gdshaderinc"
#include "res://shaders/skywatch_stars.gdshaderinc"
#include "res://shaders/skywatch_sun.gdshaderinc"


// Smoked glass on a narrow view pointed at the Sun (0 elsewhere, and at night).
uniform float scope_solar_detail = 0.0;
// The showcase roof's Fog stop: the sky closes into the same fog colour the
// city geometry already wears. Zero everywhere else.
uniform float showcase_fog = 0.0;
float solar_filter(vec3 direction) {
	if (moon_phase_enabled || sun_flatten <= 0.0) return 0.0;
	// The telescope's solar glass covers the whole eyepiece field; the roof
	// raises scope_solar_detail only while the Sun is in (or entering) view.
	// A very narrow unscoped view keeps the old local glass around the disc.
	float off_sun = acos(clamp(dot(direction, normalize(celestial_direction)), -1.0, 1.0));
	float near_sun = sun_detail_amount(camera_fov) * (1.0 - smoothstep(radians(1.5), radians(3.0), off_sun));
	return max(scope_solar_detail, near_sun);
}
// Smoked amber glass: what fraction of each channel the filter lets through.
// The sky behind it reads as a dark amber field; the disc is lifted by the
// same per-channel factor (see celestial_base) so it keeps its own colour.
vec3 solar_glass(float filter_amount) {
	return mix(vec3(1.0), vec3(0.024, 0.0125, 0.0035), filter_amount);
}

// Kasten & Young relative air mass at an elevation in degrees.
float solar_air_mass(float elevation_deg) {
	float e = max(elevation_deg, -0.5);
	return 1.0 / (sin(radians(e)) + 0.50572 * pow(e + 6.07995, -1.6364));
}

// The daylight Moon: its sunlit side only, the unlit side lost in the sky.
// xyz light to add, w the disc's coverage (for the eclipse's dark disc).
vec4 day_moon(vec3 direction) {
	vec3 moon = normalize(moon_direction);
	if (dot(direction, moon) <= 0.0) return vec4(0.0);
	vec3 reference = abs(moon.y) > 0.96 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(reference, moon));
	vec3 disc_up = normalize(cross(moon, right));
	float radius_sine = max(sin(radians(0.2666) * moon_visual_scale), 0.00001);
	vec2 disc = vec2(dot(direction, right), dot(direction, disc_up)) / radius_sine;
	float r2 = dot(disc, disc);
	if (r2 > 1.05) return vec4(0.0);
	float z = sqrt(max(0.0, 1.0 - r2));
	vec3 n = normalize(right * disc.x + disc_up * disc.y - moon * z);
	float sunlit = smoothstep(-0.018, 0.018, dot(n, normalize(sun_direction)));
	vec2 lunar_uv = vec2(atan(disc.x, z) / (2.0 * PI) + 0.5, 0.5 - asin(clamp(disc.y, -1.0, 1.0)) / PI);
	float edge = 1.0 - smoothstep(0.96, 1.0, sqrt(r2));
	return vec4(texture(moon_surface, lunar_uv).rgb * sunlit * edge, edge);
}

vec3 celestial_base(vec3 direction,out vec3 point_stars) {
	point_stars=vec3(0.0);
	float u = atan(direction.z, direction.x) / (2.0 * PI) + 0.5;
	// Half-dome source: top edge is zenith; bottom edge is horizon.
	// Views below the horizon hold on that final skyline texel instead of
	// exposing the dome's lower half. Fade that edge into distance haze
	// immediately so skyline pixels never stretch into vertical bars.
	float elevation = asin(clamp(direction.y, 0.0, 1.0));
	float v = 1.0 - elevation / (0.5 * PI);
	// A measured night map lives in inertial Galactic coordinates, not on the
	// building. Recover J2000 equatorial direction from the observer's local
	// horizon basis, then apply the standard IAU equatorial-to-Galactic matrix.
	vec3 equatorial = vec3(dot(direction, equatorial_axis_x),
			dot(direction, equatorial_axis_y),
			dot(direction, equatorial_axis_z));
	vec3 galactic = mat3(
			vec3(-0.0548755604, 0.4941094279, -0.8676661490),
			vec3(-0.8734370902, -0.4448296300, -0.1980763734),
			vec3(-0.4838350155, 0.7469822445, 0.4559837762)) * equatorial;
	vec2 galactic_uv = vec2(atan(galactic.y, galactic.x)
			/ (2.0 * PI) + 0.5,
			0.5 - asin(clamp(galactic.z, -1.0, 1.0)) / PI);
	vec4 authored_a = texture(panorama_a,
			panorama_a_celestial ? galactic_uv : vec2(u, v));
	vec4 authored_b = texture(panorama_b,
			panorama_b_celestial ? galactic_uv : vec2(u, v));
	vec4 authored = mix(authored_a, authored_b, sky_blend);
	if(skywatch_stars_enabled) {
		if(panorama_a_celestial) authored_a=vec4(.001,.002,.004,1.0);
		if(panorama_b_celestial) authored_b=vec4(.001,.002,.004,1.0);
		authored=mix(authored_a,authored_b,sky_blend);
	}
	float high_opacity = 0.0;
	float thickness = 0.0;
	vec3 color = authored.rgb * exposure;
	// Rayleigh angular phase and Henyey-Greenstein Mie halo, intentionally
	// overdriven at twilight. PhysicalSky mechanics, not a second sky owner.
	float mu = dot(direction,normalize(sun_direction));
	float daylight = smoothstep(-0.12,0.12,sun_direction.y);
	float twilight = (1.0-smoothstep(0.03,0.28,abs(sun_direction.y)))*daylight;
	float rayleigh = 0.75*(1.0+mu*mu);
	float g = mix(0.68,0.86,humidity);
	float mie = (1.0-g*g)/max(0.04,pow(1.0+g*g-2.0*g*mu,1.5));
	float horizon = pow(1.0-clamp(direction.y,0.0,1.0),3.0);
	vec3 blue = mix(vec3(0.075,0.20,0.48),vec3(0.018,0.075,0.34),season_weights.w);
	vec3 atmosphere = blue*rayleigh*(0.65+direction.y*.65);
	atmosphere += wx_mie_color(vec3(1.0,.82,.57),normalize(sun_direction))*mie*humidity*.045;
	atmosphere = mix(atmosphere,vec3(.84,.19,.16)*rayleigh+vec3(.65,.08,.45)*(1.0-mu)*.25,twilight*horizon*.82);
	// Preserve the approved night/stars, but do not paint the panorama's
	// fixed clouds back over a procedurally clear twilight.
	float atmospheric_day=smoothstep(-.18,-.035,sun_direction.y);
	atmosphere*=mix(.09,1.0,smoothstep(-.14,.08,sun_direction.y));
	color = mix(color,atmosphere*eclipse_sky,atmospheric_day);
	float source_angle = acos(clamp(dot(direction,
			normalize(celestial_direction)), -1.0, 1.0));
	float halo = 1.0 - smoothstep(celestial_core_radius,
			celestial_halo_radius, source_angle);
	float core = 1.0 - smoothstep(0.0, celestial_core_radius, source_angle);
	vec3 lunar_surface = vec3(1.0);
	vec3 sun_rim = vec3(0.0);
	float disc_gain = moon_phase_enabled ? 9.0 : 0.48;
	float sun_filter = 0.0;
	float lunar_occlusion=0.0;
	if (moon_phase_enabled) {
		// Project the visible hemisphere and light it from the real Sun vector.
		// This draws crescent/gibbous geometry in the existing sky submission;
		// illumination is not a circular opacity mask.
		vec3 moon = normalize(celestial_direction);
		vec3 reference = abs(moon.y) > 0.96 ? vec3(1.0, 0.0, 0.0)
				: vec3(0.0, 1.0, 0.0);
		vec3 right = normalize(cross(reference, moon));
		vec3 disc_up = normalize(cross(moon, right));
		float radius_sine = max(sin(celestial_core_radius*moon_visual_scale), 0.00001);
		vec2 disc = vec2(dot(direction, right), dot(direction, disc_up))
				/ radius_sine;
		float radial2 = dot(disc, disc);
		float sphere_z = sqrt(max(0.0, 1.0 - radial2));
		vec3 surface_normal = normalize(right * disc.x + disc_up * disc.y
				- moon * sphere_z);
		float sunlit = smoothstep(-0.018, 0.018,
				dot(surface_normal, normalize(sun_direction)));
		float disc_edge = 1.0 - smoothstep(0.96, 1.0, sqrt(radial2));
		lunar_occlusion=disc_edge;
		core = disc_edge * sunlit;
		// NASA LROC's cylindrical map is centered on the familiar near side.
		// Keep lunar north upright; libration is deliberately outside this
		// visual ephemeris, but geography is measured rather than invented.
		float lunar_lon = atan(disc.x, sphere_z);
		float lunar_lat = asin(clamp(disc.y, -1.0, 1.0));
		vec2 lunar_uv = vec2(lunar_lon / (2.0 * PI) + 0.5,
				0.5 - lunar_lat / PI);
		if(radial2<1.02) lunar_surface = texture(moon_surface, lunar_uv).rgb;
		lunar_surface *= lunar_eclipse_transmission(disc);
		if(moon_relief_enabled && radial2<1.0) {
			vec3 local_n=vec3(disc,sphere_z);
			vec3 solar=vec3(dot(normalize(sun_direction),right),dot(normalize(sun_direction),disc_up),-dot(normalize(sun_direction),moon));
			lunar_surface*=1.0-moon_name_shade(local_n,solar,length(fwidth(direction)));
			vec3 terrain=lunar_terrain_normal(local_n);
			float incidence=max(0.0,dot(terrain,solar));
			float shadow=moon_shadow_enabled ? lunar_terrain_shadow(local_n,solar) : 1.0;
			core=disc_edge*(.008+sqrt(incidence)*shadow);
		}
		// The old eighteen-degree additive halo washed a magnified Moon flat.
		// Keep a restrained atmospheric glow without flooding the eyepiece.
		halo *= .07*sqrt(max(moon_illumination, 0.0));
	} else if (sun_flatten > 0.0) {
		// Refraction lifts the lower limb more than the upper, so a low Sun is
		// squashed; the photosphere darkens toward its limb; and the extra air
		// below the centre reddens and dims the lower half before the upper.
		vec3 sun_centre = normalize(celestial_direction);
		vec3 across = cross(vec3(0.0, 1.0, 0.0), sun_centre);
		across = length(across) < 0.0001 ? vec3(1.0, 0.0, 0.0) : normalize(across);
		vec3 upward = normalize(cross(sun_centre, across));
		float radius_sine = max(sin(celestial_core_radius), 0.00001);
		vec2 disc = vec2(dot(direction, across), dot(direction, upward) / max(sun_flatten, 0.5)) / radius_sine;
		float radius = length(disc);
		float soft = max(fwidth(radius) * 1.5, 0.02);
		float disc_mask = (1.0 - smoothstep(1.0 - soft, 1.0, radius)) * step(0.0, dot(direction, sun_centre));
		float limb_mu = sqrt(max(0.0, 1.0 - radius * radius));
		float limb = 1.0 - sun_limb_u * (1.0 - limb_mu);
		float pixel_elevation = degrees(asin(clamp(direction.y, -1.0, 1.0)));
		float centre_elevation = degrees(asin(clamp(sun_centre.y, -1.0, 1.0)));
		vec3 across_disc = exp(-sun_air_depth * (solar_air_mass(pixel_elevation) - solar_air_mass(centre_elevation)));
		core = disc_mask;
		lunar_surface = sun_tint * limb * min(across_disc, vec3(1.6));
		// Phase A: the Sun rings, waves of light crossing its face.
		if (star_god_ripple > 0.0) {
			float wave = sin(radius * 22.0 - TIME * 3.1 + 2.0 * sin(3.0 * atan(disc.y, disc.x) + TIME * 0.7));
			lunar_surface *= 1.0 + star_god_ripple * 0.35 * wave * disc_mask;
		}
		// The rift it leaves: a black, cooling tear across the face.
		if (star_god_rift > 0.0) {
			vec2 tear_axis = normalize(vec2(0.82, -0.57));
			float tear = abs(dot(disc, vec2(-tear_axis.y, tear_axis.x)) + 0.12 * sin(dot(disc, tear_axis) * 7.0) + 0.18);
			float width = 0.05 + 0.03 * sin(dot(disc, tear_axis) * 13.0);
			lunar_surface *= 1.0 - star_god_rift * 0.92 * (1.0 - smoothstep(width * 0.6, width, tear));
		}
		if (eclipse_active > 0.0) {
			// The Moon covers the Sun. Its edge is the measured lunar limb (LOLA),
			// at the grown Moon's scale, so the last light breaks into beads.
			vec2 from_moon = disc - eclipse_offset;
			float moon_r = length(from_moon);
			float position_angle = atan(from_moon.y, from_moon.x);
			float relief = lunar_height(vec3(cos(position_angle), sin(position_angle), 0.0)) / max(moon_relief_gain, 0.001);
			float moon_edge = eclipse_moon_radius * (1.0 + relief);
			float covered = 1.0 - smoothstep(moon_edge - soft, moon_edge, moon_r);
			core *= 1.0 - covered;
			// The diamond ring: the last bead flares.
			halo *= 1.0 + 9.0 * eclipse_beads;
			if (eclipse_corona > 0.0 && moon_r > moon_edge) {
				// The corona, only where it shows past the Moon's limb: radial
				// streamers along the Sun's field, falling off steeply outward.
				float r_sun = max(radius, 1.0);
				float around = atan(disc.y, disc.x);
				float streamers = 0.35 + 0.65 * pow(sun_value_noise(vec3(around * 5.0, 0.0, 4.0)), 2.0);
				streamers *= 0.75 + 0.25 * sun_value_noise(vec3(around * 40.0, r_sun * 0.6, 1.0));
				float fall = pow(r_sun, -3.0) * (1.0 - smoothstep(3.0, 7.0, r_sun));
				sun_rim += vec3(0.98, 0.96, 0.92) * fall * streamers * eclipse_corona * 9.0;
			}
		}
		// Telescope fields resolve granulation, spots and the limb's prominences.
		float detail = max(scope_solar_detail, sun_detail_amount(camera_fov));
		// The Sun outshines the sky; in the eyepiece the solar filter brings it down
		// to a bright orange disc the granulation can show on.
		disc_gain = mix(6.0, 1.4, detail);
		// A narrow view on the Sun looks through smoked glass: the whole field, sky
		// and glare included, is darkened, not only the disc.
		sun_filter = solar_filter(direction);
		if (detail > 0.0) {
			lunar_surface *= sun_photosphere(disc, limb_mu, TIME, detail * step(radius, 1.0));
			// Smoked glass: the brass telescope shows an orange Sun.
			lunar_surface *= mix(vec3(1.0), vec3(1.0, 0.70, 0.36), detail);
			sun_rim = sun_prominences(disc, radius, TIME, detail) * sun_tint;
		}
		// Coarse summer haze spreads a broad white glare; clean air keeps it tight.
		halo *= 0.7 + 1.1 * sun_glare;
	}
	float obscured = pow(1.0 - thickness, 2.4)
			* (1.0 - high_opacity * 0.78);
	float star_field = 0.0;
	for (int i = 0; i < 12; i++) {
		if(skywatch_stars_enabled) break;
		float star_dot = dot(direction, normalize(bright_stars[i]));
		star_field = max(star_field, smoothstep(0.99991, 0.99998, star_dot));
	}
	// The unlit hemisphere still blocks stars and planets behind the Moon.
	color *= 1.0-lunar_occlusion;
	if(skywatch_stars_enabled && star_strength>.0001) {
		vec3 observer_up=vec3(equatorial_axis_x.y,equatorial_axis_y.y,equatorial_axis_z.y);
		point_stars=stellar_light(equatorial,observer_up,galactic.z)*star_strength*(1.0-lunar_occlusion);
	}
	color += vec3(0.76, 0.82, 1.0) * star_field * star_strength * obscured*(1.0-lunar_occlusion);
	color += skywatch_planet_light(direction,normalize(sun_direction))*(1.0-lunar_occlusion);
	color += celestial_color * celestial_strength * halo * 0.42 * obscured;
	vec3 disc_light = celestial_color * lunar_surface * celestial_strength
			* core * disc_gain * obscured + sun_rim * celestial_strength * obscured;
	// The naked-eye Sun shines through the horizon haze below (dimmed and
	// reddened by solar_optics already); the Moon and the old core sit in it.
	bool sun_through_haze = !moon_phase_enabled && sun_flatten > 0.0;
	if (!sun_through_haze) color += disc_light;
	if (moon_by_day > 0.0 && !moon_phase_enabled) {
		vec4 moon_day = day_moon(direction);
		// The eclipse's disc is darker than the sky beside it; otherwise the dark
		// side is lost in daylight and only the sunlit side shows.
		color *= 1.0 - 0.35 * eclipse_active * moon_day.w;
		color += moon_day.rgb * moon_by_day * 0.3 * obscured;
	}
	// Rare, vague fingers belong to the same hidden source. Cloud density
	// breaks them up; no crisp radial god-ray fan survives the rain.
	float fingers = pow(max(0.0, sin((u * 18.0 + cloud_phase) * 2.0 * PI)), 12.0);
	color += celestial_color * ray_strength * fingers * halo
			* (1.0 - thickness) * 0.18;
	// Long atmospheric paths extinguish stars before the zenith. This also
	// keeps any equirectangular pole stretch out of the playable horizon.
	float horizon_haze = smoothstep(0.60, 0.96, v);
	color = mix(color, fog_horizon_color, horizon_haze * 0.82);
	// sky() darkens the whole field through the amber glass at the very end; the
	// disc is lifted here, per channel, so it comes out at its own brightness.
	vec3 seen_disc = disc_light;
	if (sun_filter > 0.0) {
		// Through the glass the photosphere shows at one readable brightness
		// whatever the sky's exposure; granulation and the limb keep their relief.
		float source = celestial_strength * disc_gain * max(dot(celestial_color, vec3(0.3, 0.59, 0.11)), 0.001);
		seen_disc *= mix(vec3(1.0), vec3(1.0, 0.56, 0.17) * (0.95 / max(source, 0.0001)), sun_filter);
	}
	if (sun_through_haze) color += seen_disc * (1.0 - horizon_haze * 0.35) / solar_glass(sun_filter);
	point_stars *= 1.0-horizon_haze*.82;
	// Queens never owns a coal-black horizon. Keep the glow shallow so the
	// measured Milky Way survives overhead while distant building feet belong
	// to the same atmosphere as their silhouettes.
	float urban_band = smoothstep(0.72, 1.0, v);
	vec3 urban_glow = mix(vec3(0.055, 0.042, 0.036),
			fog_horizon_color * 1.35, 0.42);
	color += urban_glow * urban_horizon_gain * urban_band * 0.72;
	color += celestial_color * weather_flash * (0.09 + (1.0 - thickness) * 0.14);
	if (direction.y < 0.0) {
		float haze = smoothstep(0.0, 0.025, -direction.y);
		vec3 lower_air = fog_horizon_color
				* (0.34 + urban_horizon_gain * 0.74);
		color = mix(color, lower_air, haze);
	}
	return color;
}

float ellipsoid(vec3 p,vec3 radii) {
    float k0=length(p/radii);
    float k1=length(p/(radii*radii));
    if (k0<.00001) return -min(radii.x,min(radii.y,radii.z));
    return k0*(k0-1.0)/max(k1,.00001);
}
float soft_union(float a,float b,float k) {
    float h=clamp(.5+.5*(b-a)/k,0.0,1.0);
    return mix(b,a,h)-k*h*(1.0-h);
}
#define QUEENS_CLOUD_DECK
#include "res://shaders/sky_spectacle.gdshaderinc"
float density_tagged(vec3 p,out float fire,vec3 footprint,bool primary) {
    fire=0.0;
    float base=wx_cloud_base();
    float thickness=mix(0.60,3.0,season_weights.z);
    // The cyclone centre is regional/world space. Integrated calendar wind
    // moves only the sampled texture, never the finite storm's influence area.
    vec3 warped=wx_cyclone_warp(p);
    vec3 advected=warped-wind_offset; // Retained only for legacy animal SDFs.
    float bottom=base;
    float asperitas=max(wx_formation==1 ? wx_formation_strength : 0.0,spectacle[S_ASPERITAS]);
    if(asperitas>0.0) bottom=mix(base,wx_asperitas_bottom(warped,base),asperitas);
    vec3 q=warped;
    if(wx_formation==2) q=mix(q,wx_fluctus_warp(q,base,base+thickness),wx_formation_strength);
    float h=(q.y-bottom)/thickness;
    float deck=smoothstep(0.0,0.12,h)*(1.0-smoothstep(0.72,1.0,h));
    float result=0.0;
    if(living_enabled && asperitas<=0.001 && max(vortex_intensity,wx_cyclone)<.001) {
        result=living_density(p,living_layer_0,living_motion_0,living_brush_0,living_drift_0,living_flow_0,footprint,primary);
        // An opaque lower ceiling hides the middle stratum. Keep its observed
        // state, but spend no density/light taps on an invisible second deck.
        if(living_layer_0.x<.96) result+=living_density(p,living_layer_1,living_motion_1,living_brush_1,living_drift_1,living_flow_1,footprint,primary);
    } else if(deck>0.001) {
        float scale=mix(0.30,0.16,season_weights.z);
        vec3 cloud_lookup=q*scale+vec3(wx_cloud_drift.x,0.0,wx_cloud_drift.y);
        if(living_fluid_enabled) {
            vec3 flow=curl_noise3d(vec3(cloud_lookup.xz,h*.30+wx_texture_phase));
            cloud_lookup+=flow*.12;
            cloud_lookup.xz-=cloud_wind_direction.xz*h*h*min(cloud_wind_speed/15.0,2.0)*.05;
        }
        vec2 n=textureLod(cloud_noise,cloud_lookup,0.0).rg;
        if(living_fluid_enabled)n.r=textureLod(cloud_macro,cloud_lookup,1.0).r;
        float erosion=textureLod(cloud_noise,q*scale*4.3+vec3(wx_cloud_drift.z,0.0,wx_cloud_drift.w),0.0).g;
        float cover=max(cloud_coverage,0.96*max(vortex_intensity,wx_cyclone));
        cover=max(cover,0.82*spectacle[S_ASPERITAS]);
        cover=max(cover,0.96*asperitas);
        float shape=clamp((n.r-mix(0.70,0.34,cover))/0.14,0.0,1.0);
        float sheet=max(season_weights.x,max(wx_hail,max(wx_cyclone,vortex_intensity)));
        sheet=max(sheet,asperitas);
        shape=mix(shape,0.94,smoothstep(0.65,0.95,cover)*sheet);
        result=(living_fluid_enabled ? wx_height_erosion(shape,erosion,h,mix(1.0,.35,sheet)) : max(0.0,shape-(1.0-erosion)*mix(0.55,0.07,sheet)))*deck;
    }
    if(spectacle[S_FALLSTREAK]>0.0) {
        float streak;
        float hole=fallstreak(p,streak);
        result=max(mix(result,result*hole,spectacle[S_FALLSTREAK]),streak*.5*spectacle[S_FALLSTREAK]);
    }
    if(spectacle[S_VIRGA]>0.0) result=max(result,virga(p)*spectacle[S_VIRGA]);
    if(spectacle[S_MAMMATUS]>0.0 && p.y<1.42 && p.y>.85) {
        float pouches=mammatus(p)*spectacle[S_MAMMATUS];
        fire=pouches/max(max(result,pouches),.001);
        result=max(result,pouches);
    }
    if(wx_formation==3 && spectacle[S_LENTICULAR]<=0.0) result=max(result,wx_lenticular_density(p)*wx_formation_strength);
    if(wx_formation==2 && spectacle[S_KELVIN_HELMHOLTZ]<=0.0) result=max(result,wx_fluctus_density(p)*wx_formation_strength);
    result*=mix(0.85,1.5,max(season_weights.x,max(storm_strength,wx_hail)));
    return max(result,wx_vortex_density(p,base));
}
float density(vec3 p,vec3 footprint) {
    float fire;
    return density_tagged(p,fire,footprint,false);
}
vec4 wx_volumetric_clouds(vec3 direction,vec2 pixel_coords) {
    vec3 ro=wx_camera_km;
    float base=wx_cloud_base();
    float ceiling=base+mix(0.60,3.0,season_weights.z);
    float asperitas=max(wx_formation==1 ? wx_formation_strength : 0.0,spectacle[S_ASPERITAS]);
    if(living_enabled && asperitas<=.001 && max(vortex_intensity,wx_cyclone)<.001) {
        // Match density_tagged's active strata exactly. The old bounds marched
        // empty air beneath middle cloud and an invisible middle deck above an
        // opaque ceiling. High ice is handled by its separate analytic plane.
        base=100000.0; ceiling=-1.0;
        if(living_layer_0.x>.0001) {
            base=living_layer_0.y;
            ceiling=living_layer_0.y+living_layer_0.z;
        }
        if(living_layer_0.x<.96 && living_layer_1.x>.0001) {
            base=min(base,living_layer_1.y);
            ceiling=max(ceiling,living_layer_1.y+living_layer_1.z);
        }
    }
    if(spectacle[S_MAMMATUS]>0.0) { base=min(base,.88); ceiling=max(ceiling,1.6); }
    if(spectacle[S_VIRGA]+spectacle[S_FALLSTREAK]>0.0) { base=min(base,.40); ceiling=max(ceiling,2.0); }
    if(wx_formation==3) ceiling=max(ceiling,wx_lens_center.y+0.55);
    if(wx_formation==2) ceiling=max(ceiling,2.80);
    float lighting_base=base<10000.0 ? base : wx_cloud_base();
    bool ordinary_intervals=living_enabled && wx_formation==0
        && max(vortex_intensity,wx_cyclone)<.001
        && spectacle[S_ASPERITAS]+spectacle[S_MAMMATUS]+spectacle[S_VIRGA]+spectacle[S_FALLSTREAK]<.001;
    vec2 empty_gap=vec2(100000.0,-1.0);
    if(living_enabled && asperitas<=.001 && max(vortex_intensity,wx_cyclone)<.001
        && living_layer_0.x>.0001 && living_layer_0.x<.96 && living_layer_1.x>.0001
        && living_layer_1.y>living_layer_0.y+living_layer_0.z && direction.y>.0001
        && spectacle[S_MAMMATUS]+spectacle[S_VIRGA]+spectacle[S_FALLSTREAK]<.001) {
        empty_gap=vec2((living_layer_0.y+living_layer_0.z-ro.y)/direction.y,
            (living_layer_1.y-ro.y)/direction.y);
    }
    vec2 deck=vec2(100000.0,-1.0);
    if(direction.y>0.0001) {
        float underside=ordinary_intervals ? 0.0 : ((wx_formation==1 || spectacle[S_ASPERITAS]>0.0) ? 0.75 : 0.50);
        deck=vec2(max(0.0,(base-underside-ro.y)/direction.y),min(ordinary_intervals ? 24.0 : 40.0,(ceiling-ro.y)/direction.y));
        if(deck.y<=deck.x) deck=vec2(100000.0,-1.0);
    }
    vec2 funnel=vec2(100000.0,-1.0);
    if(vortex_intensity>0.001) {
        funnel=wx_ray_box(ro,direction,
            vec3(wx_vortex_center.x-0.80,0.002,wx_vortex_center.y-0.80),
            vec3(wx_vortex_center.x+0.80,base+0.52,wx_vortex_center.y+0.80));
        funnel.x=max(funnel.x,0.0); funnel.y=min(funnel.y,18.0);
        if(funnel.y<=funnel.x) funnel=vec2(100000.0,-1.0);
    }
    if(wx_formation==3 && wx_formation_strength>0.001) {
        vec2 lenses=wx_ray_box(ro,direction,wx_lens_center+vec3(-0.80,-0.10,-0.50),wx_lens_center+vec3(0.90,0.55,0.60));
        lenses.x=max(lenses.x,0.0);lenses.y=min(lenses.y,18.0);
        if(lenses.y>lenses.x) funnel=vec2(min(funnel.x,lenses.x),max(funnel.y,lenses.y));
    }
    if(wx_formation==2 && wx_formation_strength>0.001) {
        vec2 waves=wx_ray_box(ro,direction,vec3(-3.3,2.15,-4.4),vec3(1.3,2.8,-3.6));
        waves.x=max(waves.x,0.0);waves.y=min(waves.y,18.0);
        if(waves.y>waves.x) funnel=vec2(min(funnel.x,waves.x),max(funnel.y,waves.y));
    }
    float t=min(deck.x,funnel.x), finish=max(deck.y,funnel.y);
    if(t>=finish) return vec4(0.0);
    float base_steps=40.0;
    // Allocate the existing budget to actual cloud, not the empty kilometres
    // between strata. Two thin decks otherwise received only 6-7 samples each.
    float occupied_length=deck.y-deck.x;
    if(ordinary_intervals) occupied_length-=max(0.0,min(deck.y,empty_gap.y)-max(deck.x,empty_gap.x));
    float coarse=max(0.02,occupied_length/base_steps);
    // At grazing angles a vertical-only budget can step over kilometre-wide
    // holes and draw scan lines. 24 km / .16 km fits the existing 160-step cap.
    if(ordinary_intervals) coarse=min(coarse,.16);
    float fine=max(0.0125,(funnel.y-funnel.x)/80.0);
    // Deterministic two-point Gauss quadrature replaces pixel-hashed offsets.
    // It integrates each ordinary interval without screen-space grain; both
    // samples share lighting at its midpoint. Rare formations keep one tap.
    vec3 to_sun=normalize(sun_direction);
    float day=smoothstep(-0.12,0.10,to_sun.y);
    float night=1.0-smoothstep(-.18,-.07,to_sun.y);
    vec3 moon=normalize(celestial_direction);
    float moonlight=moon_phase_enabled ? night*moon_illumination*smoothstep(-.02,.15,moon.y) : 0.0;
    // Reuse the same two density taps. Below the horizon the Moon supplies
    // no direct light; upper-hemisphere skylight still reveals the cloud form.
    vec3 night_source=moon.y>.01 ? moon : vec3(0.0,1.0,0.0);
    vec3 light_axis=mix(to_sun,night_source,night);
    vec3 source=length(light_axis)>.001 ? normalize(light_axis) : vec3(0.0,1.0,0.0);
    vec3 night_air=fog_horizon_color*.25+vec3(.06,.09,.17);
    vec3 ambient=mix(fog_horizon_color*.95,night_air,night);
    ambient=mix(ambient,vec3(.61,.68,.80),day);
    ambient*=1.0-.65*max(storm_strength,max(wx_hail,vortex_intensity));
    vec3 sum=vec3(0.0); float transmittance=1.0;
    // The fine interval prevents a 70 m funnel tip disappearing between cloud samples.
    // Extra work applies only to rays intersecting its bounded volume.
    for(int i=0;i<160;i++) {
        if(t>=finish || transmittance<0.005) break;
        bool in_deck=t>=deck.x && t<deck.y;
        bool in_funnel=t>=funnel.x && t<funnel.y;
        if(!in_funnel && t>=empty_gap.x && t<empty_gap.y) { t=empty_gap.y; continue; }
        if(!in_deck && !in_funnel) {
            float next_t=min(t<deck.x ? deck.x : 100000.0,t<funnel.x ? funnel.x : 100000.0);
            t=next_t;
            continue;
        }
        float ds=in_funnel ? min(coarse,fine) : coarse;
        if(!in_funnel && t<empty_gap.x) ds=min(ds,empty_gap.x-t);
        if(t<funnel.x) ds=min(ds,funnel.x-t);
        if(t<deck.x) ds=min(ds,deck.x-t);
        ds=min(ds,finish-t);
        if(ds<0.000001) { t+=0.000001; continue; }
        vec3 p=ro+direction*(t+ds*.5);
        float fire;
        float d;
        if(ordinary_intervals) {
            vec3 half_footprint=abs(direction)*ds*.5;
            float other_fire;
            d=.5*(density_tagged(p-direction*(ds*.2886751346),fire,half_footprint,true)
                +density_tagged(p+direction*(ds*.2886751346),other_fire,half_footprint,true));
        } else d=density_tagged(p,fire,vec3(0.0),true);
        if(d>0.002) {
            // Every light tap calls the same density, including funnel and lenses.
            vec3 footprint=abs(direction)*ds;
            float near_density=density(p+source*0.12,footprint);
            // Sparse fair-weather wisps are optically thin: extend the nearby
            // extinction estimate instead of resampling a second whole stratum.
            // Dense ceilings and every severe/rare formation keep both taps.
            bool thin_fair=living_enabled && cloud_coverage<.60 && wx_formation==0
                && max(storm_strength,max(wx_hail,max(wx_cyclone,vortex_intensity)))<.001;
            float far_density=thin_fair ? near_density : density(p+source*0.35,footprint);
            float tau_sun=6.0*(near_density*0.12+far_density*0.23);
            if(vortex_intensity>0.001 && length(p.xz-wx_vortex_center)<0.50) {
                // Deck-scale taps skip a narrow funnel. Resolve its own core
                // at shorter distances so it cannot become a luminous rope.
                tau_sun+=6.0*(density(p+source*0.012,footprint)*0.012+density(p+source*0.035,footprint)*0.023);
                tau_sun+=d*1.3;
            }
            // Past about 10 km a grazing ray steps hundreds of metres at a time and
            // the deck aliases into rays; thin it into the horizon air instead.
            float horizon_fade=1.0-smoothstep(9.0,24.0,t);
            // Fade optical depth before Beer integration, so dividing a ray
            // interval cannot change its opacity. Keep rare formation optics.
            float alpha=ordinary_intervals ? 1.0-exp(-6.0*d*ds*horizon_fade)
                : (1.0-exp(-6.0*d*ds))*horizon_fade;
            float h=clamp((p.y-lighting_base)/max(ceiling-lighting_base,0.1),0.0,1.0);
            vec3 cloud_ambient=ambient*mix(1.0,.55+.45*exp(-tau_sun*.2),night);
            // Ordinary daytime clouds receive less diffuse sky light in their
            // occluded cores. Reuse the filtered shadow taps; the former uniform
            // ambient floor erased volume. Keep dated formations and night art.
            bool ordinary_day=living_enabled && wx_formation==0
                && max(storm_strength,max(wx_hail,max(wx_cyclone,vortex_intensity)))<.001
                && spectacle[S_ASPERITAS]+spectacle[S_MAMMATUS]+spectacle[S_VIRGA]+spectacle[S_FALLSTREAK]<.001;
            float relief_day=ordinary_day ? smoothstep(.06,.25,to_sun.y) : 0.0;
            cloud_ambient*=mix(1.0,.22+.78*exp(-.90*tau_sun),relief_day);
            vec3 lit=wx_powder_light(d,tau_sun,dot(direction,source),h,
                celestial_color*(day+moonlight*.35),cloud_ambient,to_sun);
            float asperitas=max(wx_formation==1 ? wx_formation_strength : 0.0,spectacle[S_ASPERITAS]);
            if(asperitas>0.0) {
                float relief=wx_asperitas_relief(wx_cyclone_warp(p),source);
                vec3 hollow=ambient*mix(vec3(.06,.08,.18),vec3(.20,.05,.14),1.0-smoothstep(.03,.28,abs(to_sun.y)));
                // Broad skylight sees the folds even with a high midday Sun.
                lit=mix(lit,mix(hollow,lit*1.15,relief),asperitas);
            }
            float gold=smoothstep(.24,0.0,to_sun.y)*smoothstep(-.10,.01,to_sun.y);
            lit=mix(lit,mix(ambient*.30,vec3(1.0,.40,.14)*(.35+.8*exp(-tau_sun)),gold),fire*.9);
            lit*=1.0-.9*noctilucent_light()*spectacle[S_NOCTILUCENT];
            lit*=mix(vec3(1.0),vec3(.80,.60,.38),spectacle[S_HABOOB]);
            // Local sheet discharge: density scatters a soft emissive sphere.
            // Existing Beer extinction handles occlusion; no additional noise taps.
            if(flash_intensity>0.001) {
                vec3 offset=p-strike_position;
                float sphere=exp(-dot(offset,offset)/.30);
                lit+=lightning_tint*flash_intensity*sphere*(1.0-exp(-d*4.0))*12.0;
            }
            // Distant deck dissolves into the horizon air instead of ending at a line.
            lit=mix(lit,wx_haze_color(to_sun)*(1.0-.5*night),1.0-exp(-t/24.0));
            sum+=transmittance*alpha*lit;
            transmittance*=1.0-alpha;
        }
        t+=ds;
    }
    return vec4(sum,1.0-transmittance); // Already premultiplied: do not multiply alpha twice.
}
vec4 volumetric_clouds(vec3 direction,vec2 pixel_coords) {
    vec4 deck=wx_volumetric_clouds(direction,pixel_coords);
    if(direction.y<.005) return deck;
    float jitter=0.5; // Match the deck's stable sample phase for rare formations.
    float near_t;
    vec4 objects=spectacle_objects(direction,jitter,near_t)*smoothstep(.005,.03,direction.y);
    float start=wx_cloud_base()/max(direction.y,.035);
    if(near_t<start) return vec4(objects.rgb+deck.rgb*(1.0-objects.a),objects.a+deck.a*(1.0-objects.a));
    return vec4(deck.rgb+objects.rgb*(1.0-deck.a),deck.a+objects.a*(1.0-deck.a));
}
void sky() {
    if (AT_CUBEMAP_PASS) {
        // Never raymarch the six reflection faces. Uniform animation invalidates
        // radiance, so this cheap approximation is deliberate.
		COLOR=wx_haze_color(normalize(sun_direction))*(.9+max(0.0,EYEDIR.y))
			+vec3(.035,.075,.15)*smoothstep(-.12,.12,sun_direction.y)*(1.0-cloud_coverage);
        COLOR*=1.0-0.12*wetness;
    } else if (AT_HALF_RES_PASS) {
        vec4 clouds=volumetric_clouds(EYEDIR,FRAGCOORD.xy);
        COLOR=clouds.rgb; ALPHA=clouds.a;
    } else {
        vec3 point_stars;
        vec3 base=celestial_base(EYEDIR,point_stars);
        if(skywatch_extended_optics)base=skywatch_twilight_geometry(EYEDIR,base)+skywatch_night_dust(EYEDIR);
        // Plane projection expands radially as 1/elevation squared. Derivatives
        // must be evaluated outside the horizon branch, across complete quads.
        vec3 high_p=wx_camera_km+EYEDIR*((living_layer_2.y+living_layer_2.z*.3-wx_camera_km.y)/max(EYEDIR.y,.015));
        vec3 high_footprint=abs(dFdx(high_p))+abs(dFdy(high_p));
        high_footprint.y=0.0;
        if(living_enabled && living_layer_2.x>.0001 && EYEDIR.y>.015) {
            float ice=living_density(high_p,living_layer_2,living_motion_2,living_brush_2,living_drift_2,living_flow_2,high_footprint,true);
            float ice_alpha=1.0-exp(-ice*living_layer_2.z*3.0/max(.12,EYEDIR.y));
            ice_alpha*=smoothstep(.04,.18,EYEDIR.y)*(1.0-(wx_formation==4 ? wx_formation_strength*.8 : 0.0));
            float high_sun=smoothstep(-.065,-.025,sun_direction.y);
            float high_night=1.0-smoothstep(-.18,-.07,sun_direction.y);
            float high_moon=moon_phase_enabled ? moon_illumination*smoothstep(-.02,.15,celestial_direction.y) : 0.0;
            vec3 ice_night=mix(vec3(.035,.055,.10),vec3(.15,.19,.28),high_moon);
            vec3 ice_color=mix(mix(fog_horizon_color*.7,ice_night,high_night),vec3(.70,.80,.95),high_sun);
            float amber=1.0-smoothstep(.015,.24,abs(sun_direction.y));
            ice_color=mix(ice_color,vec3(1.30,.55,.32),amber*high_sun);
            if(int(living_layer_2.w)==1) {
                // Cc cores have shallow relief; retain the original night and
                // low-Sun tint rather than darkening every ice genus.
                float core=smoothstep(.10,.85,ice/max(living_brush_2.y,.001));
                ice_color*=1.0-.22*core*smoothstep(.06,.25,sun_direction.y);
            }
            base=mix(base,ice_color,ice_alpha);
            point_stars*=1.0-ice_alpha;
        }
        vec2 high_uv=EYEDIR.xz/max(.15,EYEDIR.y)*.14;
        vec2 uv=high_uv+wx_cirrus_drift.xy;
        float cirrus=texture(cirrus_tex,uv).r*max(high_cloud_strength,wx_formation==4 ? wx_formation_strength*0.70 : 0.0)*(wx_formation==4 ? .85 : mix(.16,.45,season_weights.w));
        cirrus*=smoothstep(.04,.18,EYEDIR.y);
        if(living_enabled) cirrus=0.0; // The observed high genus owns ordinary ice cloud.
        if(wx_formation==4 && spectacle[S_NACREOUS]<=0.0) {
            vec2 pearl_uv=high_uv*vec2(.7,1.3)+wx_cirrus_drift.zw;
            vec2 patch=textureLod(cloud_noise,vec3(pearl_uv,.2+wx_texture_phase),1.0).rg;
            cirrus=smoothstep(.48,.66,patch.x*.6+patch.y*.4)*wx_formation_strength*.48*smoothstep(.04,.18,EYEDIR.y);
        }
        vec3 cirrus_color=fog_horizon_color*1.4+celestial_color*.12;
        if(wx_formation==4) {
            vec3 pearl=wx_nacreous(EYEDIR,normalize(sun_direction),texture(cirrus_tex,uv).r);
            cirrus_color=mix(cirrus_color,pearl*.35+vec3(.03,.025,.045),wx_nacreous_gate(normalize(sun_direction)));
        }
        base=mix(base,cirrus_color,cirrus);
        point_stars*=1.0-cirrus;
        base=spectacle_behind(EYEDIR,base);
        vec3 combined=base*(1.0-HALF_RES_COLOR.a)+HALF_RES_COLOR.rgb;
        // The march's early-opacity termination leaves residual transmission.
        // HDR stellar points must not turn that numerical remainder into stars
        // shining through an opaque ceiling. Reuse the existing cloud alpha.
        float point_transmission=1.0-HALF_RES_COLOR.a;
        point_transmission*=smoothstep(.015,.08,point_transmission);
        combined+=point_stars*point_transmission;
        combined=spectacle_front(EYEDIR,combined,HALF_RES_COLOR.a);
        float rho=mix(living_enabled ? mix(.00015,.00055,living_aerosol/.4) : .00035,0.045,wx_whiteout);
        rho=mix(rho,0.02,showcase_fog);
        float tau=wx_height_tau(wx_camera_km.y*1000.0,max(EYEDIR.y,0.0),3000.0,rho,140.0);
        vec3 haze=mix(wx_haze_color(normalize(sun_direction)),fog_horizon_color,showcase_fog);
        COLOR=mix(combined,haze,1.0-exp(-tau));
        COLOR*=solar_glass(solar_filter(EYEDIR));
    }
}
