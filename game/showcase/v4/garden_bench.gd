extends "res://showcase/v4/tower_panel.gd"
## Faces toward the promenade. Walking round the back of the beds must
## never let a hand reach through a planter or the table.
const Flowers = preload("res://showcase/v4/garden_blooms.gd")
const Link = preload("res://showcase/v4/garden_link.gd")
const TYPES = ["Star Lily", "Poppy", "Marigold"]
const TONES = [Color("f9eccb"), Color("fc7867"), Color("ffbd37")]
const ACTIONS = ["UNDO", "WRAP", "SWAP"]
const KEY_HEIGHT = .785
const COUNTER = Vector3(20.7, .94, -5.5)
const PIVOT = Vector3(21.35, .945, -5.52)
var vase
var previous = -1
var display_age = 0.
var dots = []
var requested = []


func build():
	for i in 3:
		var pos = Flowers.BEDS[i] + Vector3(0, -.35, .52)
		part(self, pos, Vector3(1.59, .345, .049), GOLD)
		part(self, pos + Vector3.BACK * .03, Vector3(1.54, .305, .029), DARK)
		labels.append(sign_at(self, TYPES[i].to_upper(), pos + Vector3.BACK * .05, .142))
		part(self, pos + Vector3.UP * .24, Vector3(.127, .127, .025), TONES[i], true)
		var centre = Flowers.BEDS[i] + Vector3(0, .63, .24)
		var flower = Node3D.new()
		add_child(flower)
		flower.position = centre
		keys.append(flower)
	for i in 3:
		var key = Node3D.new()
		add_child(key)
		key.position = Vector3(20.7 + (i - 1) * .535, KEY_HEIGHT, -4.911)
		keys.append(key)
		part(self, key.position - Vector3.BACK * .062, Vector3(.521, .243, .059), GOLD)
		lights.append(part(key, Vector3(0, 0, -.029), Vector3(.495, .219, .064), DARK))
		labels.append(sign_at(key, ACTIONS[i], Vector3.BACK * .011, .098))
		dots.append(
			part(self, Vector3(key.position.x, .38, -4.944), Vector3(.11, .11, .029), DARK, true)
		)
	var signpost = Vector3(20.22, 1.185, -5.47)
	part(self, signpost, Vector3(.905, .465, .065), GOLD)
	part(self, signpost + Vector3.BACK * .035, Vector3(.87, .432, .025), DARK)
	part(self, signpost - Vector3.UP * .203, Vector3(.108, .113, .084), GOLD)
	caption = sign_at(self, "ORDER", signpost + Vector3(0, .133, .057), .098)
	for i in 3:
		requested.append(sign_at(self, "", signpost + Vector3((i - 1) * .255, -.065, .057), .148))


func aim(eye):
	var origin = to_local(eye.global_position)
	var ray = global_basis.inverse() * (-eye.global_basis.z)
	if ray.z >= -.16:
		return -1
	for i in 4:
		var bed = i < 3
		var at = Flowers.BEDS[i] if bed else COUNTER
		var diff = origin - at
		if diff.z <= .47 or Vector2(diff.x, diff.z).length() > 2.7:
			continue
		var hit = diff + ray * (((.25 if bed else .59) - diff.z) / ray.z)
		if absf(hit.x) > 1.09 or hit.y < -.73 or hit.y > (.92 if bed else .81):
			continue
		if bed:
			return i
		# The order placard and vase are never switches.
		if diff.z <= .59 or absf(hit.y + COUNTER.y - KEY_HEIGHT) > .16 or absf(hit.x) > .811:
			return -1
		return 4 + clampi(roundi(hit.x / .535), -1, 1)
	return -1


func arrange(delta, draft, order, focus, pressed, age, shared, offering):
	var items = Link.stems(draft)
	if previous != draft:
		previous = draft
		if is_instance_valid(vase):
			vase.hide()
			vase.queue_free()
		vase = Flowers.bouquet(self, items)
		vase.position = PIVOT
		display_age = 0.
	display_age += delta
	vase.rotation.z = sin(display_age * 22.) * exp(-8. * display_age) * .13
	var ticket = Link.stems(order)
	for i in 3:
		labels[i].modulate = SEA if i == focus else TONES[i]
		requested[i].text = TYPES[ticket[i]][0] if i < ticket.size() else "•"
		requested[i].modulate = TONES[ticket[i]] if i < ticket.size() else GOLD
		dots[i].material_override = (
			enamel(TONES[items[i]], true) if i < items.size() else enamel(DARK)
		)
		var hot = focus == i + 3
		var shine = (i == 1 and items.size() == 3) or (i == 2 and offering)
		keys[i + 3].position.z = -4.911
		if i + 3 == pressed:
			keys[i + 3].position.z -= (
				.029 * smoothstep(.05, .19, age) * (1. - smoothstep(.265, .4, age))
			)
		lights[i].material_override = enamel(GOLD if hot else DARK, hot)
		labels[i + 3].modulate = DARK if hot else SEA if shine else GOLD
	labels[5].text = ("STOP" if offering else "SWAP") if shared else "CARD"
