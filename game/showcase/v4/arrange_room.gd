extends RefCounted
## Slide the six real furnishings in 4B. Each grip previews on this client
## only. The release spends the exact revision present at pickup.
const Device = preload("res://showcase/input_device.gd")
const PIXELS = 24.
const REACH = 3.5
var hover = -1
var held = -1
var hint = ""
var contact = Vector3.INF
var arm_age = 1.
var travel = 0.
var index = 7
var original = 7
var expected = 0
var direction = Vector2.RIGHT
var preview = -1
var released = -1
var tick = -1.


func reaching():
	return arm_age < .4 and contact.is_finite()


func cancel():
	released = -1
	held = -1
	hover = -1
	preview = -1
	contact = Vector3.INF
	arm_age = 1.
	hint = ""


func focus(town):
	var jam = town.stand.jam
	return (
		town.stand.dedicated and jam.seat and jam.home and not jam.message
		and not jam.shelf and not jam.editing and jam.room_owner >= 0
		and not town.bill.menu and not town.bill.tucked() and not town.bill.shared_card()
		and not town.street_scene.zoom and town.street_scene.house.travel < 0.
		and town.turntable.held < 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and not town.get_tree().paused and Device.player_view(town.player.camera)
	)


func allowed(jam):
	return jam.room_owner == 0 and (not jam.direction or (jam.kind == jam.VISIT
		and jam.direction == 1))


func inside(town, item, stop):
	var eye = town.player.camera
	var box = town.keepsake
	var point = box.grip_at(item, stop)
	var centre = box.grip_at(item, 7) - town.player.global_position
	centre.y = 0.
	return (eye.global_position.distance_to(point) <= REACH and centre.length() < 4.
		and eye.is_position_in_frustum(point))


func aim(town):
	var box = town.keepsake
	var eye = town.player.camera
	var axis = -eye.global_basis.z.normalized()
	var closest = 1.
	var result = -1
	for i in 6:
		if not (box.displayed & (1 << i)):
			continue
		var stop = (town.stand.jam.furnishings >> (i * 4)) & 15
		if not inside(town, i, stop):
			continue
		var v = box.grip_at(i, stop) - eye.global_position
		var miss = v.cross(axis).length() / box.grip_radius(i)
		if miss < closest:
			closest = miss
			result = i
	return result


func advance(town, delta):
	var jam = town.stand.jam
	var box = town.keepsake
	var active = is_instance_valid(box) and box.is_visible_in_tree()
	if not active or not focus(town):
		if active:
			box.focus_grip(-1, false)
			box.set_stops(jam.furnishings)
		cancel()
		return
	if released >= 0 and (jam.revision != expected or (
		not jam.fitting_order and (jam.command.is_empty() or jam.command[0] != jam.ARRANGE)
	)):
		released = -1
		preview = -1
	if held >= 0 and (not allowed(jam) or jam.revision != expected
		or not (box.displayed & (1 << held)) or not inside(town, held, original)):
		cancel()
	if held < 0:
		arm_age += delta
		hover = aim(town) if released < 0 else -1
	else:
		arm_age = minf(.29, arm_age + delta)
		contact = box.grip_at(held, index)
	box.set_stops(preview if preview >= 0 else jam.furnishings)
	box.focus_grip(hover, held >= 0)
	hint = ""
	if held >= 0:
		var axis = "↕" if absf(direction.y) > absf(direction.x) else "↔"
		var act = Device.pick("Move   ·   Click to place   ·   Right click to undo",
			"D-pad   Move   ·   A   Place   ·   B   Undo")
		hint = "%s   %d / 15   ·   %s" % [axis, index + 1, act]
	elif hover >= 0:
		var text = Device.pick("Click to slide", "A to slide") if allowed(jam) else "Host moves it"
		hint = "%s   ·   %s" % [jam.ITEMS[hover].capitalize(), text]


func grab(town):
	var jam = town.stand.jam
	var box = town.keepsake
	if not allowed(jam) or jam.processing_order or not jam.command.is_empty():
		return
	held = hover
	expected = jam.revision
	original = (jam.furnishings >> (4 * held)) & 15
	index = original
	travel = float(original)
	var eye = town.player.camera
	var start = eye.unproject_position(box.grip_at(held, 0))
	var end = eye.unproject_position(box.grip_at(held, 14))
	direction = start.direction_to(end) if start.distance_to(end) >= 5. else Vector2.RIGHT
	contact = box.grip_at(held, index)
	arm_age = .05


func slide(town, motion):
	travel = clampf(travel + motion, 0., 14.)
	var next = roundi(travel)
	if next == index:
		return
	var box = town.keepsake
	var jam = town.stand.jam
	if not inside(town, held, next):
		travel = index
		return
	index = next
	var offset = 4 * held
	preview = (jam.furnishings & ~(15 << offset)) | (index << offset)
	box.set_stops(preview)
	contact = box.grip_at(held, index)
	if tick + .11 < jam.age:
		box.notes[held].play()
		tick = jam.age


func release(town):
	var jam = town.stand.jam
	if index != original and inside(town, held, index) and jam.save_stop(held, index, expected):
		released = held
		town.keepsake.notes[held].play()
	else:
		preview = -1
		town.keepsake.set_stops(jam.furnishings)
	held = -1
	arm_age = .31


func use(town, event):
	if not is_instance_valid(town.keepsake) or not focus(town):
		return false
	if held >= 0 and event is InputEventMouseMotion:
		slide(town, event.relative.dot(direction) / PIXELS)
		return true
	if not event.is_pressed() or event.is_echo():
		return false
	var button = event.button_index if event is InputEventMouseButton else -1
	var pad = event.button_index if event is InputEventJoypadButton else -1
	var key = event.keycode if event is InputEventKey else 0
	var act = button == MOUSE_BUTTON_LEFT or Device.is_use(event) or key == KEY_E
	if held < 0:
		hover = aim(town) if act and released < 0 else -1
		if hover < 0:
			return false
		grab(town)
	elif act:
		release(town)
	elif button == MOUSE_BUTTON_RIGHT or Device.is_escape(event) or Device.is_pad_back(event):
		cancel()
		town.keepsake.set_stops(town.stand.jam.furnishings)
	elif key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] or pad in [
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN
	]:
		var increase = key in [KEY_RIGHT, KEY_UP] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT]
		slide(town, 1. if increase else -1.)
	else:
		return false
	return true
