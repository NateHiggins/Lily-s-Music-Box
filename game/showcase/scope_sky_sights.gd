extends RefCounted
## Resolves the world-space reticle against the same sky uniforms used to draw
## Queens. The caller supplies the geometric line of sight. No clock is advanced.
const Astronomy := preload("res://scripts/building/skywatch_astronomy.gd")
const SKY_PATH := "res://shaders/queens_weather_sky.gdshader"
# Yale Bright Star Catalogue HR numbers, in the native director's BRIGHT_STARS order.
const HR := [2491, 2326, 5340, 7001, 1708, 1713, 2943, 2061, 7557, 1457, 5056, 6134, 424]
const NAMES := ["Sirius", "Canopus", "Arcturus", "Vega", "Capella", "Rigel",
	"Procyon", "Betelgeuse", "Altair", "Aldebaran", "Spica", "Antares", "Polaris"]
var _catalogue: Array[Dictionary] = []
var _points_texture: Texture2D

func identify(sky: ShaderMaterial, ray: Vector3, fov_degrees: float, clear_sky_ray: bool) -> Dictionary:
	if not clear_sky_ray or sky == null or sky.shader == null or sky.shader.resource_path != SKY_PATH:
		return {}
	if not ray.is_finite() or ray.length_squared() < .01:
		return {}
	var view := ray.normalized()
	if view.y <= .012:
		return {}
	var sun_value: Variant = sky.get_shader_parameter("sun_direction")
	var moon_value: Variant = sky.get_shader_parameter("moon_direction")
	if not (sun_value is Vector3 and moon_value is Vector3): return {}
	var sun: Vector3 = sun_value
	var moon: Vector3 = moon_value
	if not sun.is_normalized() or not moon.is_normalized():
		return {}
	# Queens applies height-integrated haze after all sky layers. In a
	# whiteout or a long low sight line, even a geometrically aligned body
	# can disappear into the air itself.
	var eye: Variant = sky.get_shader_parameter("wx_camera_km")
	var height_m: float = eye.y * 1000.0 if eye is Vector3 else 0.0
	var density := .00035
	if (sky.get_shader_parameter("living_enabled") == true):
		density = lerpf(.00015, .00055, _number(sky, "living_aerosol") / .4)
	var snowfall := _number(sky, "wx_whiteout")
	density = lerpf(density, .045, snowfall)
	var path := view.y * 3000.0 / 140.0
	var depth := density * exp(clampf(-height_m / 140.0, -40.0, 20.0)) * 3000.0 * (1.0 - exp(-path)) / path
	if depth > 2.5:
		if snowfall > .25: return _result("whiteout", "Snow whiteout")
		return {}
	var margin := deg_to_rad(clampf(fov_degrees * .009, .016, .19))
	var cover := _number(sky, "cloud_coverage")
	var night: bool = sky.get_shader_parameter("moon_phase_enabled") == true
	var moon_lit := _number(sky, "moon_illumination")
	var scale_value: Variant = sky.get_shader_parameter("moon_visual_scale")
	var moon_scale := 1.0 if scale_value == null else float(scale_value)
	var moon_radius := deg_to_rad(.2666) * moon_scale
	var solar_radius := _number(sky, "celestial_core_radius")
	var sky_gain := _number(sky, "celestial_strength")
	var optical := _optics(sky, view, sun, moon, night)
	if optical.get("id", "") == "rainbow": return optical
	var cloud := _cloud_sight(sky, view)
	if not cloud.is_empty():
		# A distant ceiling can cover a target even when its texture is
		# too foreshortened to identify as a cloud formation.
		if cloud.id != "tornado" and view.y <= .36: return {}
		return cloud
	if not optical.is_empty(): return optical
	if moon.y > .012 and view.angle_to(moon) <= moon_radius + margin:
		if (night or _number(sky, "moon_by_day") > .0) and moon_lit > .035 and cover < .78:
			return _result("moon", "Moon")
		return {}
	if not night and sun.y > .012 and sky_gain > .025 and cover < .83 and view.angle_to(sun) <= solar_radius + margin:
		return _result("sun", "Sun")
	# The Queens volumetric renderer obscures the star field behind cloud.
	# Suppress remote points on cloudy/dense-haze dates rather than handing
	# out a name solely from their ephemeris through an overcast dome.
	if cover > .42 or view.y < .07: return {}
	var planets: Variant = sky.get_shader_parameter("skywatch_planets")
	if planets != null and sun.y < -.045:
		for i in mini(planets.size(), Astronomy.PLANETS.size()):
			var state: Vector4 = planets[i]
			var aim := Vector3(state.x, state.y, state.z)
			var radius := .0028 if i == 3 else (.0042 if i == 4 else .0016)
			var strength := state.w * (1.0 - smoothstep(-.12, .025, sun.y)) * smoothstep(-.01, .09, state.y)
			if strength > .13 and state.y > .04 and view.angle_to(aim) <= radius + margin:
				var id: String = Astronomy.PLANETS[i]
				return _result(id, id.capitalize())
	if _number(sky, "star_strength") < .18: return {}
	return _named_star(sky, view, margin)

func _named_star(sky: ShaderMaterial, ray: Vector3, margin: float) -> Dictionary:
	if sky.get_shader_parameter("skywatch_stars_enabled") != true:
		var fallback: Variant = sky.get_shader_parameter("bright_stars")
		if fallback != null:
			for i in mini(fallback.size(), NAMES.size() - 1):
				if fallback[i].length_squared() > .9 and ray.angle_to(fallback[i]) < margin:
					return {"id": NAMES[i].to_lower(), "name": NAMES[i], "kind": "star"}
		return {}
	var points := sky.get_shader_parameter("star_points") as Texture2D
	if points != _points_texture and points != null:
		_index_bright_stars(points, sky.get_shader_parameter("star_properties") as Texture2D)
	var equatorial := Basis(sky.get_shader_parameter("equatorial_axis_x"), sky.get_shader_parameter("equatorial_axis_y"), sky.get_shader_parameter("equatorial_axis_z"))
	var years := _number(sky, "star_epoch_years")
	for star: Dictionary in _catalogue:
		var direction: Vector3 = equatorial * (star.position + star.motion * years).normalized()
		if direction.y > .07 and ray.angle_to(direction) <= margin:
			var title: String = star.title
			return {"id": title.to_lower(), "name": title, "kind": "star"}
	return {}

func _index_bright_stars(points: Texture2D, properties: Texture2D) -> void:
	_points_texture = points
	_catalogue.clear()
	if properties == null: return
	# These two small baked textures are read once. The shader's HR key
	# wraps at 2048; these 13 targets each have a unique key among BSC5 stars brighter than magnitude 2.1.
	var positions := points.get_image()
	var motions := properties.get_image()
	if positions == null or motions == null or positions.get_size() != motions.get_size(): return
	var keys := {}
	for i in HR.size(): keys[HR[i] % 2048] = i
	for y in positions.get_height():
		for x in positions.get_width():
			var meta := motions.get_pixel(x,y)
			var index: int = keys.get(roundi(meta.a), -1)
			if index < 0: continue
			var star := positions.get_pixel(x,y)
			var n := Vector3(star.r,star.g,star.b)
			if star.a > 2.1: continue
			var east := Vector3(-n.y,n.x,0.).normalized()
			var motion := (east * meta.g + n.cross(east) * meta.b) * deg_to_rad(1./3600.)
			_catalogue.append({"title":NAMES[index], "position":n, "motion":motion})

static func _cloud_sight(sky: ShaderMaterial, ray: Vector3) -> Dictionary:
	var levels: Variant = sky.get_shader_parameter("spectacle")
	var eye := Vector3.ZERO
	var raw_eye: Variant = sky.get_shader_parameter("wx_camera_km")
	if raw_eye is Vector3: eye = raw_eye
	var funnel: float = _number(sky, "vortex_intensity")
	if funnel > .42:
		var center: Vector2 = sky.get_shader_parameter("wx_vortex_center")
		var horizontal := Vector2(ray.x, ray.z)
		var distance := (center - Vector2(eye.x,eye.z)).dot(horizontal) / maxf(.0001,horizontal.length_squared())
		var point := eye + ray * distance
		var base := lerpf(1.25,.62,maxf(_number(sky, "wx_hail"),_number(sky, "wx_cyclone")))
		if distance > 0. and distance < 18.0 and point.y > .015 and point.y < base - .07:
			var h := clampf((point.y-.005)/(base+.48-.005),0.,1.)
			var phase := _number(sky, "wx_phase")
			var bend := Vector2(sin(h*7.+phase), cos(h*5.-phase))*.055*h
			var radius := .035 + .18*pow(h,1.4) + .48*pow(h,6.)
			if Vector2(point.x,point.z).distance_to(center+bend) < maxf(.005,radius/1.16-.01):
				return _result("tornado","Tornado")
	# The active mammatus slab has a continuous underside up to 1.42 km.
	# At a high viewing angle the ray crosses it within the native march.
	if levels != null and levels.size() > 0 and levels[0] > .45 and eye.y < .85 and 1.35 - eye.y < ray.y * 40.:
		return _result("mammatus","Mammatus clouds")
	# Both sheet and rounded genera have a continuous body at this cover:
	# living_density blends toward its positive solid-body branch above .96.
	var layer: Variant = sky.get_shader_parameter("living_layer_0")
	if sky.get_shader_parameter("living_enabled") != true or not layer is Vector4:
		return {}
	var reaches_deck: bool = eye.y < layer.y and layer.y + layer.z * .5 - eye.y < ray.y * 24.0
	if reaches_deck and layer.x >= .98 and layer.z > .1 and int(layer.w) in [4, 5, 6, 7, 8, 9]:
		return _result("overcast","Low overcast")
	return {}

static func _optics(sky: ShaderMaterial, ray: Vector3, sun: Vector3, moon: Vector3, night: bool) -> Dictionary:
	# Narrow analytic portions of sky_spectacle.gdshaderinc. The slot being
	# active alone cannot identify a rainbow, halo or aurora at the reticle.
	var levels: Variant = sky.get_shader_parameter("spectacle")
	var bearings: Variant = sky.get_shader_parameter("spectacle_bearing")
	if levels == null or levels.size() < 34: return {}
	var altitude := rad_to_deg(asin(clampf(ray.y,-1.,1.)))
	var az := atan2(ray.x,-ray.z)
	if levels[29] > .20 and sun.y > .02 and ray.y > .035:
		var bow := rad_to_deg(ray.angle_to(-sun))
		if (bow >= 40.7 and bow <= 42.35) or (bow >= 50.7 and bow <= 53.25):
			return _result("rainbow","Rainbow")
	var lunar: bool = night and (sky.get_shader_parameter("skywatch_extended_optics") == true)
	var source := moon if lunar else sun
	var elevation := rad_to_deg(asin(clampf(source.y,-1.,1.)))
	var moon_gain := .42 * sqrt(_number(sky, "moon_illumination")) * smoothstep(0.,8.,elevation) if lunar else 1.
	var ice: Variant = sky.get_shader_parameter("skywatch_ice_complex")
	var extra := Vector3.ZERO
	if ice is Vector3: extra = ice
	if elevation > .6 and moon_gain > .14:
		var theta := rad_to_deg(ray.angle_to(source))
		var az_delta := absf(wrapf(az - atan2(source.x,-source.z),-PI,PI))
		if maxf(levels[31],extra.y) * moon_gain > .14 and absf(altitude-elevation) < 1.25:
			var e := deg_to_rad(elevation)
			var separation := deg_to_rad(22. + elevation * .12)
			var offset := acos(clampf((cos(separation) - sin(e)*sin(e)) / maxf(.01, cos(e)*cos(e)), -1., 1.))
			if rad_to_deg(absf(az_delta-offset)) * cos(e) < .84:
				return _result("moon_dogs" if lunar else "sun_dogs","Moon dogs" if lunar else "Sun dogs")
		if maxf(levels[30],extra.x) * moon_gain > .14 and theta >= 21.85 and theta <= 23.1:
			return _result("halo_22", "22-degree lunar halo" if lunar else "22-degree solar halo")
		if not lunar and levels[32] > .2 and absf(altitude - (elevation-46.)) < 1.55 and az_delta < deg_to_rad(51.):
			return _result("circumhorizontal_arc","Circumhorizontal arc")
		if not lunar and levels[33] > .2 and absf((90.-altitude)-maxf(2.,44.-elevation)) < 1.35 and az_delta < deg_to_rad(39.):
			return _result("circumzenithal_arc","Circumzenithal arc")
	if levels[20] > .26 and bearings != null and bearings.size() > 20:
		# All three animated green curtains overlap this core angular sector.
		# Their low edges oscillate, so leave the uncertain fringes unlabeled.
		if absf(wrapf(az-float(bearings[20]),-PI,PI)) < .95 and altitude >= 19. and altitude <= 30.:
			return _result("aurora","Northern lights")
	return {}

static func _number(sky: ShaderMaterial, key: StringName) -> float:
	var value: Variant = sky.get_shader_parameter(key)
	return float(value) if value is float or value is int else 0.0

static func _result(id: String, title: String) -> Dictionary:
	return {"id":id,"name":title}
