extends CharacterBody3D

@export_group("Horizontal Flight")
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s") var max_speed: float = 44.0
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s²") var acceleration: float = 30.0
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s²") var release_braking: float = 45.0
@export_range(0.0, 720.0, 1.0, "or_greater", "suffix:°/s") var turn_rate_degrees: float = 240.0
@export_range(0.0, 360.0, 1.0, "suffix:°/s") var manual_yaw_speed: float = 100.0

@export_group("Flight Animation")
@export var flight_animation_enabled := true
@export_range(0.0, 45.0, 0.5, "degrees") var max_forward_pitch := 22.0
@export_range(0.0, 45.0, 0.5, "degrees") var max_backward_pitch := 12.0
@export_range(0.0, 45.0, 0.5, "degrees") var sustained_forward_pitch := 16.0
@export_range(0.0, 45.0, 0.5, "degrees") var braking_pitch := 12.0
@export_range(0.0, 45.0, 0.5, "degrees") var max_turn_bank := 30.0
@export_range(0.0, 45.0, 0.5, "degrees") var max_strafe_bank := 35.0
@export_range(0.0, 45.0, 0.5, "degrees") var stationary_turn_bank := 12.0
@export_range(0.0, 45.0, 0.5, "degrees") var combined_tilt_limit := 35.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var pitch_response := 7.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var bank_response := 8.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var recovery_response := 5.0
@export_range(0.0, 5.0, 0.1, "suffix:m/s") var movement_threshold := 0.5
@export_range(0.0, 20.0, 0.5, "suffix:°/s") var turning_threshold := 3.0
@export var show_temp_tilt_debug := false

var manual_heading: bool = true

var _visual_tilt := Vector2.ZERO
var _local_motion := Vector2.ZERO
var _accepted_yaw_rate := 0.0

@onready var _visual_root: Node3D = $VisualRoot
@onready var _visual_rest_basis: Basis = _visual_root.basis
@onready var _tilt_debug: Label = $TempTiltDebug


func _physics_process(delta: float) -> void:
	var starting_position := global_position
	var starting_velocity := velocity
	var starting_yaw := global_rotation.y
	var direction := _flight_direction()
	var rate := release_braking if direction.is_zero_approx() else acceleration
	velocity.y = 0.0
	velocity = velocity.move_toward(direction * max_speed, rate * delta)

	if not velocity.is_zero_approx():
		if move_and_slide():
			_clear_blocked_velocity()
		velocity.y = 0.0

	if manual_heading:
		var keyboard_yaw := Input.get_axis(&"move_right", &"move_left")
		var pad_yaw := Input.get_axis(&"pad_yaw_right", &"pad_yaw_left")
		var yaw_input := clampf(keyboard_yaw + pad_yaw, -1.0, 1.0)
		var yaw_step := yaw_input * deg_to_rad(manual_yaw_speed) * delta
		_try_heading(global_rotation.y + yaw_step)
	elif not direction.is_zero_approx():
		_turn_toward(direction, delta)

	var actual_motion := (global_position - starting_position) / delta
	_accepted_yaw_rate = rad_to_deg(angle_difference(starting_yaw, global_rotation.y)) / delta
	_update_flight_animation(actual_motion, starting_velocity, direction, delta)


func _update_flight_animation(motion: Vector3, previous_velocity: Vector3, intent: Vector3, delta: float) -> void:
	var heading := Basis(Vector3.UP, global_rotation.y)
	var forward := -heading.z
	_local_motion = Vector2(motion.dot(heading.x), motion.dot(forward))
	if flight_animation_enabled:
		var forward_acceleration := (_local_motion.y - previous_velocity.dot(forward)) / delta
		var target := Vector2(
			_pitch_target(intent.dot(forward), forward_acceleration),
			_bank_target(intent.dot(heading.x)),
		)
		target = target.limit_length(combined_tilt_limit)
		var pitch_rate := recovery_response if is_zero_approx(target.x) else pitch_response
		var bank_rate := recovery_response if is_zero_approx(target.y) else bank_response
		_visual_tilt.x = lerpf(_visual_tilt.x, target.x, 1.0 - exp(-pitch_rate * delta))
		_visual_tilt.y = lerpf(_visual_tilt.y, target.y, 1.0 - exp(-bank_rate * delta))
		_visual_tilt = _visual_tilt.limit_length(combined_tilt_limit)
	else:
		_visual_tilt = Vector2.ZERO

	var tilt := Vector3(deg_to_rad(_visual_tilt.x), 0.0, deg_to_rad(_visual_tilt.y))
	_visual_root.basis = _visual_rest_basis * Basis.from_euler(tilt)
	_tilt_debug.visible = show_temp_tilt_debug
	if show_temp_tilt_debug:
		_tilt_debug.text = "Pitch %+.1f°   Roll %+.1f°\nForward %+.1f m/s   Lateral %+.1f m/s\nAccepted yaw %+.1f°/s" % [
			_visual_tilt.x, _visual_tilt.y, _local_motion.y, _local_motion.x, _accepted_yaw_rate,
		]


func _pitch_target(forward_intent: float, forward_acceleration: float) -> float:
	var forward_speed := _local_motion.y
	var speed_limit := maxf(max_speed, 0.001)
	var speed_ratio := clampf(forward_speed / speed_limit, -1.0, 1.0)
	if forward_speed > movement_threshold:
		if forward_intent <= 0.0 and forward_acceleration < 0.0:
			# Fade braking pitch during the last 40% of forward speed.
			return braking_pitch * minf(speed_ratio / 0.4, 1.0)
		var thrust := clampf(forward_acceleration / maxf(acceleration, 0.001), 0.0, 1.0)
		return -lerpf(sustained_forward_pitch, max_forward_pitch, thrust) * speed_ratio
	if forward_speed < -movement_threshold:
		return -max_backward_pitch * speed_ratio
	return 0.0


func _bank_target(strafe_intent: float) -> float:
	var speed_limit := maxf(max_speed, 0.001)
	if absf(_accepted_yaw_rate) > turning_threshold:
		var yaw_limit := manual_yaw_speed if manual_heading else turn_rate_degrees
		var turn := clampf(_accepted_yaw_rate / maxf(yaw_limit, 0.001), -1.0, 1.0)
		var speed_ratio := minf(_local_motion.length() / speed_limit, 1.0)
		return turn * lerpf(stationary_turn_bank, max_turn_bank, speed_ratio)
	if manual_heading and absf(_local_motion.x) > movement_threshold:
		if strafe_intent * _local_motion.x > 0.0:
			return -max_strafe_bank * clampf(_local_motion.x / speed_limit, -1.0, 1.0)
	return 0.0


func _flight_direction() -> Vector3:
	var movement_basis := global_basis
	var left := &"strafe_left"
	var right_action := &"strafe_right"
	if not manual_heading:
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return Vector3.ZERO
		movement_basis = camera.global_basis
		left = &"move_left"
		right_action = &"move_right"

	# Apply the stick's radial deadzone before mixing in digital movement.
	var keyboard := Input.get_vector(left, right_action, &"move_backward", &"move_forward", 0.0)
	var pad := Input.get_vector(&"pad_left", &"pad_right", &"pad_backward", &"pad_forward")
	var input := (keyboard + pad).limit_length()
	var right := movement_basis.x
	var forward := -movement_basis.z
	right.y = 0.0
	forward.y = 0.0
	return (right.normalized() * input.x + forward.normalized() * input.y).limit_length()


func _clear_blocked_velocity() -> void:
	# Keep the slide along the wall, but drop the speed that was blocked by it.
	for index in get_slide_collision_count():
		var normal := get_slide_collision(index).get_normal()
		normal.y = 0.0
		normal = normal.normalized()
		if velocity.dot(normal) < 0.0:
			velocity = velocity.slide(normal)


func _turn_toward(direction: Vector3, delta: float) -> void:
	var desired := atan2(-direction.x, -direction.z)
	_try_heading(rotate_toward(global_rotation.y, desired, deg_to_rad(turn_rate_degrees) * delta))


func _try_heading(next: float) -> void:
	if is_zero_approx(angle_difference(global_rotation.y, next)):
		return

	# The offset fuselage box can swing into a wall even when the root stays still.
	var turned := Transform3D(Basis(Vector3.UP, next), global_position)
	if not test_move(turned, Vector3.ZERO, null, safe_margin, true):
		global_basis = turned.basis
