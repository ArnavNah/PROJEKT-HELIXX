extends CharacterBody3D

@export_group("Horizontal Flight")
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s") var max_speed: float = 40.0
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s²") var acceleration: float = 30.0
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s²") var release_braking: float = 45.0
@export_range(0.0, 720.0, 1.0, "or_greater", "suffix:°/s") var turn_rate_degrees: float = 240.0
@export_range(0.0, 360.0, 1.0, "suffix:°/s") var manual_yaw_speed: float = 100.0

var manual_heading: bool = true


func _physics_process(delta: float) -> void:
	var direction := _flight_direction()
	var rate := release_braking if direction.is_zero_approx() else acceleration
	velocity.y = 0.0
	velocity = velocity.move_toward(direction * max_speed, rate * delta)

	if not velocity.is_zero_approx():
		if move_and_slide():
			_clear_blocked_velocity()
		velocity.y = 0.0

	if manual_heading:
		var yaw_input := Input.get_axis(&"move_right", &"move_left")
		var yaw_step := yaw_input * deg_to_rad(manual_yaw_speed) * delta
		_try_heading(global_rotation.y + yaw_step)
	elif not direction.is_zero_approx():
		_turn_toward(direction, delta)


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

	var input := Input.get_vector(left, right_action, &"move_backward", &"move_forward", 0.0)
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
