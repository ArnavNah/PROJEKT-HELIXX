extends Node3D

const ClearanceSweep := preload("res://scenes/camera/camera_clearance_sweep.gd")
const FOCUS_EPSILON := 0.001

@export_group("Camera Feel")
## Exponential response of the predicted tracking point.
@export_range(0.1, 40.0, 0.1, "suffix:1/s") var follow_lag := 12.0
## Seconds of actual horizontal travel included in the tracking point.
@export_range(0.0, 1.0, 0.01, "suffix:s") var look_ahead := 0.22
@export_range(0.0, 30.0, 0.1, "suffix:m") var max_look_ahead := 9.0
## Horizontal orbit radius at rest, measured before obstruction handling.
@export_range(1.0, 100.0, 0.1, "suffix:m") var base_distance := 30.0
@export_range(0.0, 50.0, 0.1, "suffix:m") var speed_distance := 9.0
## Height above the tracking point per metre of horizontal orbit radius.
@export_range(0.05, 2.0, 0.01) var height_ratio := 0.42
@export_range(0.1, 20.0, 0.1, "suffix:1/s") var distance_response := 6.0
## Vertical field of view at rest.
@export_range(1.0, 120.0, 0.5, "degrees") var base_fov := 62.0
## Additional vertical field of view at normal maximum speed.
@export_range(0.0, 45.0, 0.5, "degrees") var speed_fov := 13.0
@export_range(0.1, 20.0, 0.1, "suffix:1/s") var fov_response := 3.0
@export_range(0.0, 10.0, 0.1, "suffix:m") var target_height_offset := 2.0
@export_range(0.0, 2.0, 0.01, "suffix:m") var shake_on_jink := 0.7
## Shake amplitude removed per second.
@export_range(0.1, 10.0, 0.1, "suffix:m/s") var shake_decay := 2.5
## Horizontal rotation per screen pixel of captured relative mouse motion.
@export_range(0.0001, 0.02, 0.0001, "suffix:rad/px") var mouse_sensitivity := 0.0025
@export_range(0.0, 6.0, 0.01, "suffix:rad/s") var key_turn_rate := 1.8
## Preferred slant range in tight spaces. The live clearance sweep can shorten it.
@export_range(0.0, 50.0, 0.1, "suffix:m") var preferred_min_distance := 24.0
@export_range(0.1, 2.0, 0.01, "suffix:m") var camera_clearance_radius := 0.65
## Predictive sweep horizon for translation and continuous rotation.
@export_range(0.0, 0.5, 0.01, "suffix:s") var obstruction_lookahead := 0.2
@export_range(0.1, 20.0, 0.1, "suffix:1/s") var obstruction_recovery_response := 6.0

## Read in the flight controller's physics update. Yaw is latched before node physics runs.
var movement_yaw: float:
	get:
		return _yaw

var _target: Node3D
var _helicopter: CharacterBody3D
var _normal_max_speed := 1.0
var _sweep := ClearanceSweep.new()
var _yaw := 0.0
var _yaw_rate := 0.0
var _mouse_pixels := 0.0
var _discard_capture_motion := false
var _owns_mouse_capture := false
var _previous_body_position := Vector3.ZERO
var _smoothed_target := Vector3.ZERO
var _horizontal_distance := 30.0
var _obstruction_fraction := 1.0
var _shake_amplitude := 0.0
var _shake_time := 0.0

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)


## Call after placing the helicopter. Pass the active flight controller's normal speed limit.
func start_tracking(
	target: Node3D, helicopter: CharacterBody3D, normal_max_speed: float, initial_yaw: float
) -> void:
	stop_tracking()
	_target = target
	_helicopter = helicopter
	_normal_max_speed = maxf(normal_max_speed, FOCUS_EPSILON)
	_yaw = wrapf(initial_yaw, -PI, PI)
	_previous_body_position = helicopter.global_position
	_smoothed_target = target.global_position
	_horizontal_distance = maxf(base_distance, 1.0)
	_obstruction_fraction = 1.0
	_shake_amplitude = 0.0
	_sweep.configure(maxf(camera_clearance_radius, 0.1), helicopter.collision_mask, helicopter.get_rid())
	_camera.fov = _speed_fov(0.0)
	_camera.global_position = _smoothed_target + _orbit_offset(_yaw)
	_apply_pose(Vector3.ZERO, 0.0)
	reset_physics_interpolation()
	_camera.make_current()
	get_tree().physics_frame.connect(_update_movement_yaw)
	get_window().focus_exited.connect(_release_mouse)
	set_physics_process(true)
	set_process_input(true)
	if not OS.has_feature("web") and get_window().has_focus():
		_capture_mouse()


func stop_tracking() -> void:
	if get_tree().physics_frame.is_connected(_update_movement_yaw):
		get_tree().physics_frame.disconnect(_update_movement_yaw)
		get_window().focus_exited.disconnect(_release_mouse)
	_release_mouse()
	_yaw_rate = 0.0
	set_physics_process(false)
	set_process_input(false)
	if _camera.is_inside_tree() and _camera.is_current():
		_camera.clear_current(false)
	_target = null
	_helicopter = null


func _exit_tree() -> void:
	stop_tracking()


## Connect the active flight controller's successful jink signal here.
func play_jink_shake() -> void:
	if is_physics_processing():
		_shake_amplitude = maxf(shake_on_jink, 0.0)
		_shake_time = 0.0


func _input(event: InputEvent) -> void:
	if not get_window().has_focus():
		return
	if event.is_action_pressed(&"ui_cancel") and _owns_mouse_capture:
		_release_mouse()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_capture_mouse()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _owns_mouse_capture:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_release_mouse()
		elif _discard_capture_motion:
			_discard_capture_motion = false
		else:
			_mouse_pixels += event.screen_relative.x


func _capture_mouse() -> void:
	_mouse_pixels = 0.0
	_discard_capture_motion = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_owns_mouse_capture = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _release_mouse() -> void:
	if _owns_mouse_capture and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_owns_mouse_capture = false
	_mouse_pixels = 0.0


func _update_movement_yaw() -> void:
	if not get_window().has_focus():
		_yaw_rate = 0.0
		return
	var delta := get_physics_process_delta_time()
	var key_rate := Input.get_axis(&"camera_rotate_right", &"camera_rotate_left") * key_turn_rate
	var angle_step := key_rate * delta - _mouse_pixels * mouse_sensitivity
	_yaw = wrapf(_yaw + angle_step, -PI, PI)
	# Bound extrapolation so a single mouse flick does not predict a second flick.
	_yaw_rate = clampf(angle_step / maxf(delta, FOCUS_EPSILON), -3.6, 3.6)
	_mouse_pixels = 0.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target) or not is_instance_valid(_helicopter):
		stop_tracking()
		return

	# Position delta reflects accepted collisions even on ticks that skip move_and_slide().
	var body_position := _helicopter.global_position
	var actual_velocity := (body_position - _previous_body_position) / delta
	_previous_body_position = body_position
	var horizontal_velocity := Vector3(actual_velocity.x, 0.0, actual_velocity.z)
	var speed_ratio := clampf(horizontal_velocity.length() / _normal_max_speed, 0.0, 1.0)
	var lead := (horizontal_velocity * maxf(look_ahead, 0.0)).limit_length(maxf(max_look_ahead, 0.0))
	_smoothed_target = _smoothed_target.lerp(
		_target.global_position + lead, _response_weight(follow_lag, delta)
	)
	var desired_distance := maxf(base_distance + speed_ratio * speed_distance, 1.0)
	_horizontal_distance = lerpf(
		_horizontal_distance, desired_distance, _response_weight(distance_response, delta)
	)
	_camera.fov = lerpf(_camera.fov, _speed_fov(speed_ratio), _response_weight(fov_response, delta))
	_apply_pose(actual_velocity, delta)
	_shake_amplitude = move_toward(_shake_amplitude, 0.0, maxf(shake_decay, 0.1) * delta)
	_shake_time += delta


func _speed_fov(speed_ratio: float) -> float:
	return clampf(base_fov + speed_ratio * speed_fov, 1.0, 179.0)


func _orbit_offset(yaw: float) -> Vector3:
	var height := _horizontal_distance * maxf(height_ratio, 0.05)
	return Vector3(sin(yaw) * _horizontal_distance, height, cos(yaw) * _horizontal_distance)


func _response_weight(rate: float, delta: float) -> float:
	return 1.0 - exp(-maxf(rate, 0.0) * delta)


func _apply_pose(actual_velocity: Vector3, delta: float) -> void:
	var anchor := _target.global_position
	var space := get_world_3d().direct_space_state
	var desired_eye := _smoothed_target + _orbit_offset(_yaw)
	var sweep_origin := _safe_origin(space, anchor)
	if not sweep_origin.is_finite():
		_orient_camera(_camera.global_position, anchor, 0.0)
		return

	var required_fraction := _sweep.clear_fraction(space, sweep_origin, desired_eye - sweep_origin)
	if delta > 0.0 and obstruction_lookahead > 0.0:
		var predicted_displacement := (actual_velocity * obstruction_lookahead).limit_length(16.0)
		var future_origin := sweep_origin + predicted_displacement
		var future_yaw := _yaw + _yaw_rate * obstruction_lookahead
		var future_eye := _smoothed_target + predicted_displacement + _orbit_offset(future_yaw)
		if _sweep.is_clear(space, future_origin):
			var predicted_fraction := _sweep.clear_fraction(space, future_origin, future_eye - future_origin)
			required_fraction = minf(required_fraction, predicted_fraction)

	if delta <= 0.0:
		_obstruction_fraction = required_fraction
	elif required_fraction < _obstruction_fraction:
		var contraction_rate := 1.0 / maxf(obstruction_lookahead, 0.05)
		_obstruction_fraction = move_toward(_obstruction_fraction, required_fraction, delta * contraction_rate)
	else:
		_obstruction_fraction = lerpf(
			_obstruction_fraction, required_fraction, _response_weight(obstruction_recovery_response, delta)
		)

	var offset := desired_eye - anchor
	var reach := Vector2(offset.x, offset.z).length()
	var preferred_range := minf(maxf(preferred_min_distance, 0.0), offset.length())
	var horizontal_reach := reach * _obstruction_fraction
	var lift_height := sqrt(maxf(preferred_range * preferred_range - horizontal_reach * horizontal_reach, 0.0))
	var view_height := maxf(offset.y, lift_height)
	var elevated_eye := anchor + Vector3(offset.x * _obstruction_fraction, view_height, offset.z * _obstruction_fraction)
	var safe_eye := _sweep_eye(space, sweep_origin, elevated_eye)

	# Preserve the yaw-only flight reference through tilt, obstruction and positional shake.
	var framing_target := anchor.lerp(_smoothed_target, _obstruction_fraction)
	var framing_height := minf(maxf(target_height_offset, 0.0), safe_eye.distance_to(anchor) * 0.25)
	_orient_camera(safe_eye, framing_target, framing_height)
	if _shake_amplitude > 0.0:
		var shake := Vector3(sin(_shake_time * 97.0), sin(_shake_time * 131.0 + 1.0), 0.0)
		var shaken_eye := safe_eye + _camera.global_basis * shake.limit_length() * _shake_amplitude
		_camera.global_position = _sweep_eye(space, sweep_origin, shaken_eye)


func _safe_origin(space: PhysicsDirectSpaceState3D, anchor: Vector3) -> Vector3:
	# cast_motion ignores initial overlaps. Try a nearby clear point if the marker hugs a wall.
	if _sweep.is_clear(space, anchor):
		return anchor
	var raised_anchor := anchor + Vector3.UP * (2.0 * camera_clearance_radius)
	if _sweep.is_clear(space, raised_anchor):
		return raised_anchor
	var previous_eye := _camera.global_position
	if _sweep.is_clear(space, previous_eye):
		return previous_eye
	return Vector3.INF


func _sweep_eye(space: PhysicsDirectSpaceState3D, origin: Vector3, eye: Vector3) -> Vector3:
	var motion := eye - origin
	var fraction := _sweep.clear_fraction(space, origin, motion)
	if fraction < 1.0:
		# Keep rounding and contact tolerance from putting the final sphere on the surface.
		fraction = maxf(0.0, fraction - 0.05 / maxf(motion.length(), FOCUS_EPSILON))
	return origin + motion * fraction


func _orient_camera(eye: Vector3, target: Vector3, height_offset: float) -> void:
	var backward := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var vertical := target.y + height_offset - eye.y
	var depth := maxf((eye - target).dot(backward), FOCUS_EPSILON)
	# Yaw anchors projected movement. The signed pitch is safe even on an overhead boom.
	var pitch := atan2(vertical, depth)
	_camera.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, _yaw, 0.0)), eye)
