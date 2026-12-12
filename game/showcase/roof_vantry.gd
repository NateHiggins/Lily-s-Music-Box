extends "res://showcase/vantry_idle.gd"
## A committed choice fires when the native finger bottoms out on ENTER.
const ARM_RATE := 4.5
var arm: Node
var activation := Callable()
var previous_permission := Callable()
var queued_press := Callable()

func bind(mechanism: Node) -> void:
	super(mechanism)
	arm = rig.typing_arm
	if arm != null:
		arm.key_pressed.connect(_pressed)
		arm.finished.connect(_stowed)

func _pressed(key: String) -> void:
	if key == "ENTER" and activation.is_valid():
		var activate := activation
		activation = Callable()
		activate.call()

func _permitted() -> bool:
	return is_instance_valid(rig) and rig.is_inside_tree()

func _stowed(_completed: bool) -> void:
	if previous_permission.is_valid():
		arm.permitted = previous_permission
		previous_permission = Callable()
	# The clock still works if the mechanism is interrupted by another owner.
	if activation.is_valid():
		var fallback := activation
		activation = Callable()
		fallback.call()
	if queued_press.is_valid():
		var next := queued_press
		queued_press = Callable()
		press_enter(next)

func press_enter(action: Callable) -> void:
	rest_face()
	if arm == null:
		action.call()
		return
	if arm.active():
		if activation.is_valid():
			activation = action
		else:
			queued_press = action
		return
	previous_permission = arm.permitted
	arm.permitted = _permitted
	var key: Array[String] = ["ENTER"]
	if arm.begin(key):
		activation = action
		arm.set_process(false)
	else:
		arm.permitted = previous_permission
		previous_permission = Callable()
		action.call()

func cancel_activation() -> void:
	var before_contact := activation.is_valid()
	activation = Callable()
	queued_press = Callable()
	if before_contact and is_instance_valid(arm) and arm.active():
		arm.cancel(false)

func tick(delta: float, idle: bool) -> void:
	if is_instance_valid(arm) and previous_permission.is_valid() and arm.active():
		arm.advance(delta * ARM_RATE)
		return
	super(delta, idle)

func release() -> void:
	cancel_activation()
	rest_face()
	if is_instance_valid(arm):
		arm.key_pressed.disconnect(_pressed)
		arm.finished.disconnect(_stowed)
		if previous_permission.is_valid():
			arm.cancel(false)
			arm.permitted = previous_permission
			arm.set_process(arm.active())
	rig = null
	arm = null
