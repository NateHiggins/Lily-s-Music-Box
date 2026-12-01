extends NeonSignProp
## The Harukiya's own sign over its stage: the wave-and-sun emblem in a
## black fan cabinet, the name in gold tube on a band beneath, hung on two
## short chains under the ceiling and centred on the curtain. It is the
## same F01_BAR_STAGE_SIGN owner (hours still light it through set_lit and
## the conductor still reaches it); only its glass and tin are new.
##
## The origin is the sea horizon at the centre of the fan. `radius` and
## `ceiling_rise` come from the destination layout.
const Emblem := preload("res://scripts/props/harukiya_neon_emblem.gd")
const ENERGY := 1.45
const CHAIN := Color(0.16, 0.15, 0.14)

var radius := 0.78
## Height from the horizon up to the ceiling the chains hang from.
var ceiling_rise := 0.90

var _emblem_mats: Array = []
var _rays: Array = []
var _letter_mat: StandardMaterial3D

func _build_visual() -> void:
	var face := Node3D.new()
	face.name = "Face"
	add_child(face)
	var built: Dictionary = Emblem.build_face(face, radius, 0.017, 0.055, ENERGY)
	_emblem_mats = built.materials
	_rays = built.rays
	# The name band under the horizon, the same black tin as the fan.
	var band_w := 2.5 * radius
	var band_h := 0.34 * radius
	var band := MeshInstance3D.new()
	band.name = "NameBand"
	var box := BoxMesh.new()
	box.size = Vector3(band_w, band_h, 0.07)
	band.mesh = box
	band.position = Vector3(0, -band_h * 0.5, -0.035)
	band.material_override = Emblem.finish(Emblem.CABINET, 0.45, 0.5)
	face.add_child(band)
	for sx: float in [-1.0, 1.0]:
		var end := MeshInstance3D.new()
		var cap := BoxMesh.new()
		cap.size = Vector3(0.025, band_h + 0.025, 0.09)
		end.mesh = cap
		end.position = Vector3(sx * band_w * 0.5, -band_h * 0.5, -0.03)
		end.material_override = Emblem.finish(Emblem.RIM, 0.75, 0.42)
		face.add_child(end)
	var cell := band_h * 0.62 / 5.0
	_letter_mat = Emblem.lettering(face, sign_text, cell, 0.011, 0.05,
			-band_h * 0.5 - 2.5 * cell, Emblem.GOLD, ENERGY)
	# Two chains from the fan's shoulders to eyes in the ceiling.
	for sx: float in [-0.55, 0.55]:
		var top_y := sqrt(1.0 - sx * sx) * radius * 1.06
		var length := maxf(0.02, ceiling_rise - top_y)
		var chain := make_cyl(0.006, 0.006, length,
				Vector3(sx * radius * 1.06, top_y + length * 0.5, -0.035), CHAIN, 0.6, 0.6)
		chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var eye := make_cyl(0.022, 0.022, 0.012,
				Vector3(sx * radius * 1.06, ceiling_rise - 0.006, -0.035), CHAIN, 0.6, 0.6)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Transformer hung behind the band, conduit to the ceiling: the hardware
	# the trade never hid.
	var transformer := Vector3(radius * 0.9, -band_h * 0.5, -0.20)
	_tin_box(Vector3(0.20, 0.16, 0.14), transformer, Color(0.055, 0.055, 0.062), 0.45, 0.5)
	var conduit := make_cyl(0.012, 0.012, ceiling_rise + band_h * 0.5,
			Vector3(transformer.x, (ceiling_rise - band_h * 0.5) * 0.5, -0.20), CHAIN, 0.6, 0.6)
	conduit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.42, 0.36)
	_glow.light_energy = GLOW_ENERGY
	_glow.omni_range = 3.2
	_glow.omni_attenuation = 1.6
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, radius * 0.4, 0.45)
	add_child(_glow)

func _build_primary_interaction() -> void:
	var area := Area3D.new()
	area.name = "NeonSignInspection"
	area.collision_layer = 1
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.add_to_group("functional_interaction_areas")
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.5 * radius, 1.4 * radius, 0.30)
	collision.shape = shape
	collision.position = Vector3(0, 0.36 * radius, 0.10)
	area.add_child(collision)
	add_child(area)

func _tin_box(size: Vector3, at: Vector3, colour: Color, metallic := 0.0, roughness := 0.8) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	draw.mesh = box
	draw.position = at
	draw.material_override = Emblem.finish(colour, metallic, roughness)
	add_child(draw)
	return draw

func _perform_synced_event(_index: int, accent: float, _pitch: float) -> void:
	_surge = maxf(_surge, accent)

func _process(delta: float) -> void:
	if _letter_mat == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var idle := 1.0 + sin(now * 7.3) * 0.03
	var want := idle * (1.0 + _surge * 1.4) if _lit else 0.02
	# Deep infection drops the name for a beat, the way NeonSignProp drops a letter.
	var name_out := _lit and Conductor.infection > 0.55 and fmod(now * 1.7, 5.0) < Conductor.infection * 0.4
	for material: StandardMaterial3D in _emblem_mats:
		material.emission_energy_multiplier = lerpf(material.emission_energy_multiplier, ENERGY * want, delta * 14.0)
	# REDUCE FLASHING (Lily, access_flicker_beats_20261201): the name's
	# dropout eases out and back as a slow dip instead of cutting.
	var name_rate := 2.0 if bool(GameBoot.settings.get("reduce_flashing", false)) else 14.0
	_letter_mat.emission_energy_multiplier = lerpf(_letter_mat.emission_energy_multiplier,
			0.02 if name_out else ENERGY * want, delta * name_rate)
	Emblem.chase(_rays, now, _lit, ENERGY * idle * (1.0 + _surge))
	if _glow:
		_glow.light_energy = lerpf(_glow.light_energy, GLOW_ENERGY * want, delta * 14.0)
	_surge = maxf(0.0, _surge - delta * 3.2)
