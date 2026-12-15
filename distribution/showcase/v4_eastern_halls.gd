extends "v4_club.gd"


## Walk up to both doors and work every counter with normal inputs.
## The second client never uses the local player's controls or wallet.
class Visitor:
	extends "res://showcase/v4/club.gd"

	func household_key_path():
		return "user://platform_guest.key"


var other = Visitor.new()
var spot = ["luggage", Vector3(1.2, -127., 2.25), 0., false]
var stops = {}


func _process(delta):
	if other.net:
		other.step(delta, spot, [4, 4, 3, 2, 3], 0.)
	return false


func _save_checks():
	var file = FileAccess.open(folder + "/runtime_contract.json", FileAccess.WRITE)
	(
		file
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 2,
						"kind": "runtime_contract",
						"selector": "v4",
						"production_runtime": false,
						"suite": "v4_eastern_halls",
						"scope":
						"One rendered visitor and a separately connected garden guest on loopback. Staged street approaches, walking inputs, door, counter, exit and return.",
						"source": {"probe": FileAccess.get_sha256(get_script().resource_path)},
						"checks": checks,
						"status": "PASS" if not failures else "FAIL"
					},
					"  "
				)
			)
		)
	)
	file.close()


func duet():
	demo._finish_roof(false)
	await create_timer(8.).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var h = demo.street_scene.house
	h.next_practice = 99999.
	var w = h.exterior
	for site in w.calls.sites:
		if "hall" in site:
			stops[site.hall] = site
			print("HALL ", site.address, " ", site.title, " ", site.base)
	verify(stops.size() == 2, "both entrances registered at street load")
	var start = demo.errands.pennies
	for row in [
		["conservatory", Vector3(84.64, -.02, 30.18), PI],
		["luggage", Vector3(117.5, -.02, -21.75), 0.]
	]:
		var base = Transform3D(Basis(Vector3.UP, row[2]), row[1])
		var label = row[0]
		var approach = base * Vector3(0, .1, 6.)
		var focus = base * Vector3(2.8 if label == "conservatory" else 0., 1.94, 0)
		await place(w, approach, focus)
		await create_timer(1.1).timeout
		await shot(label + "Front")
		if label not in stops:
			print(
				"NO DOOR ",
				label,
				" wall ",
				w.trace(base * Vector3(0, 1.42, .69), base * Vector3(0, 1.42, -.37)),
				" on route ",
				w.on_route(base.origin, base.basis.z, true)
			)
			continue
		verify(stops[label].title in w.calls.trail, label + " visible from street approach")
		var step = base * Vector3(0, 0, 1.55)
		aim(w, base * Vector3(0, 1.4, 0))
		await walk_to(w, Vector2(step.x, step.z))
		aim(w, base * Vector3(0, 1.4, 0))
		verify(
			await until(func(): return w.calls.nearby == stops[label], 1.), label + " within reach"
		)
		await shot(label + "Door")
		var street = demo.player.global_position
		await press(KEY_E)
		verify(
			await until(func(): return w.calls.room != null and demo.stand.jam.where == label, 3.),
			label + " opens to the right public room"
		)
		if not w.calls.room:
			print("FOOT ", street, " NEAR ", w.calls.nearby)
			continue
		await inside(w, label)
		if w.calls.room:
			await return_outside(w, label, street)
		if w.calls.room:
			break
		aim(w, base * Vector3(0, 1.4, 0))
		await create_timer(.41).timeout
		await press(KEY_E)
		verify(
			w.calls.room != null and w.calls.room.ticket != null,
			label + " second visit brings a special order"
		)
		if w.calls.room:
			await shot(label + "Return")
			await return_outside(w, label, street)
	verify(demo.errands.pennies == start + 4, "two personal wages paid once")
	if other.net:
		other.stop()


func inside(w, label):
	var calls = w.calls
	var r = calls.room
	var band = demo.stand
	var jam = band.jam
	var glass = label == "conservatory"
	var before = demo.errands.pennies
	aim(r, Vector3(0, 2.34, -3.))
	await create_timer(.6).timeout
	await shot(label)
	verify(r.lodging == -1 and not calls.wing and r.marks.size() == 4, label + " clear public hall")
	if glass:
		aim(r, Vector3(0, 4.32, -3.))
		await shot("vault")
		verify(
			(
				other.connect_club("127.0.0.1", FileAccess.get_file_as_string(folder + "/invite"))
				== OK
			),
			"other player in left luggage"
		)
		verify(
			await until(func(): return other.seat == 2 and jam.count == 2, 5.),
			"two acknowledged seats"
		)
		verify(
			jam.roster.size() == 1 and other.roster.size() == 1 and band.actors.is_empty(),
			"shared origin never merges the two halls"
		)
		spot[0] = "conservatory"
		spot[1] = Vector3(1.43, -127., -1.15)
		verify(
			await until(func(): return band.actors.has(2) and other.roster.size() == 2, 3.),
			"gardeners meet under glass"
		)
		aim(r, r.marks[2])
		await shot("gardenGuest")
		await press(KEY_B)
		await press(KEY_F9)
		verify(not jam.tuned and not jam.offer and not jam.record, "garden stays live only")
	else:
		if other.net:
			verify(
				not band.actors.has(2) and jam.roster.size() == 1,
				"gardener remains across the tracks"
			)
			spot[0] = "luggage"
			spot[1] = Vector3(-1.61, -127., 2.86)
			verify(
				await until(func(): return band.actors.has(2) and other.roster.has(1), 3.),
				"companions reunite at left luggage"
			)
		aim(r, Vector3(3.3, 1.82, 1.68))
		var train = r.get_node_or_null("FerryExpress")
		var hand = r.get_node_or_null("MinuteHand")
		if train and hand:
			var at = train.position
			var rotation_before = hand.rotation.z
			await create_timer(1.41).timeout
			verify(train.position.distance_to(at) > .02, "waiting room miniature train travels")
			verify(
				absf(hand.rotation.z - rotation_before) > .0001, "keeper clock follows the calendar"
			)
		else:
			verify(false, "working timetable")
		await shot("express")
	var order = r.order.duplicate()
	for index in order.size():
		var k = order[index]
		await workstation(calls, k)
		verify(calls.progress == index + 1, label + " work order step " + str(index + 1))
		if glass and index == 0:
			verify(
				await until(func(): return other.flowers == 1 and jam.flowers == 1, 1.4),
				"first bed shared"
			)
			other.tending = 2
			verify(
				await until(func(): return other.flowers == 5 and jam.flowers == 5, 1.4),
				"visitor tends moonflower"
			)
			verify(
				calls.progress == 1 and demo.errands.pennies == before,
				"guest cannot advance personal order"
			)
		if glass and index == 1:
			verify(
				await until(
					func(): return other.flowers == 15 and jam.flowers == 15 and r.garden.encore,
					1.4
				),
				"three beds in duet"
			)
			await create_timer(.52).timeout
			verify(
				r.garden.open.min() > .85 and r.garden.moths.all(func(m): return m.visible),
				"flowers and moths open together"
			)
			verify(
				await until(func(): return r.garden.notes.any(func(n): return n.playing), .7),
				"a live flower voice"
			)
			verify(absf(r.garden.age - jam.clock) < .14, "garden follows the shared score")
			aim(r, Vector3(-2.78, 1.89, -1.15))
			await shot("iris")
			spot[1] = Vector3(1.68, -127., 2.24)
	await workstation(calls, 3)
	verify(
		calls.paid.has(calls.current.key) and demo.errands.pennies == before + 2,
		label + " keeper settles shift"
	)
	verify(jam.coins == 4 and other.coins == 4, label + " club wallets unchanged")
	await shot(label + "Wages")


func workstation(calls, k):
	var r = calls.room
	var mark = r.marks[k]
	var at = Vector2(0, -1.49) if k == 3 else Vector2(signf(mark.x) * 1.47, mark.z)
	await walk_to(r, at)
	aim(r, mark)
	verify(
		await until(func(): return calls.focus == k and calls.lock <= 0., 1.4),
		"face " + str(k) + " in " + calls.current.address
	)
	await press(KEY_E)


func return_outside(w, label, street):
	var calls = w.calls
	var r = calls.room
	await walk_to(r, Vector2(0., 3.21))
	aim(r, Vector3(0, 1.64, 4.45))
	verify(
		await until(func(): return calls.focus == 4 and calls.lock <= 0., 1.4),
		"face exit of " + label
	)
	await press(KEY_E)
	verify(
		await until(
			func():
				return (
					not calls.room
					and demo.stand.jam.where == "street"
					and demo.stand.actors.is_empty()
				),
			2.
		),
		label + " exit restores the street"
	)
	verify(demo.player.global_position.distance_to(street) < .26, "return to same doorstep")
	verify(
		demo.stand.jam.flowers == 0 and demo.stand.jam.tending == -1, "no bed request crosses doors"
	)
