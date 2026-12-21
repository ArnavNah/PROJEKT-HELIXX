extends Node3D

const CAMERA_CLEARANCE := 0.65
const ClearanceSweep := preload("res://scenes/camera/camera_clearance_sweep.gd")

@export_group("Nuclear Strike View")
## Angle of the camera's position above the target's horizontal plane.
@export_range(1.0, 85.0, 0.5, "degrees") var elevation_angle: float = 40.0
@export_range(5.0, 200.0, 0.5, "suffix:m") var distance: float = 40.0
@export_range(15.0, 100.0, 0.5, "degrees") var field_of_view: float = 48.0
## Offset from the helicopter's heading.
@export_range(-180.0, 180.0, 0.5, "degrees") var initial_yaw_offset: float = 0.0
## Tracking marker's horizontal viewport fraction, measured from the left at rest.
@export_range(0.25, 0.75, 0.005) var target_viewport_x: float = 0.5
## Tracking marker's vertical viewport fraction, measured from the top at rest.
@export_range(0.25, 0.75, 0.005) var target_viewport_y: float = 0.58
## Position follow response.
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var follow_response: float = 10.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var heading_follow_response: float = 8.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var obstruction_recovery_response: float = 6.0
## Lift the eye toward an overhead view when a wall would crop the helicopter.
@export_range(0.0, 50.0, 0.5, "suffix:m") var close_view_distance: float = 26.0
## Start retracting before a moving boom crosses a roof or building corner.
@export_range(0.0, 0.5, 0.01, "suffix:s") var obstruction_lookahead: float = 0.2

var _target: Node3D
var _helicopter: CharacterBody3D
var _dynamic_strike := false
var _boom_direction: Vector3
var _boom_fraction := 1.0
var _view_elevation: float
var _previous_anchor: Vector3
var _previous_eye: Vector3
var _obstruction_sweep := ClearanceSweep.new()

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	set_physics_process(false)


func start_tracking(target: Node3D, helicopter: CharacterBody3D, dynamic_strike: bool) -> void:
	_target = target
	_helicopter = helicopter
	_dynamic_strike = dynamic_strike
	_view_elevation = deg_to_rad(elevation_angle)
	_boom_direction = Vector3(0.0, sin(_view_elevation), cos(_view_elevation))
	_boom_fraction = 1.0
	_obstruction_sweep.configure(CAMERA_CLEARANCE, helicopter.collision_mask, helicopter.get_rid())

	global_rotation = Vector3(0.0, _desired_heading(), 0.0)
	global_position = target.global_position
	_camera.position = _boom_direction * distance
	_previous_anchor = target.global_position
	_previous_eye = _camera.global_position
	var viewport := get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_update_framing):
		viewport.size_changed.connect(_update_framing)
	_update_framing()
	reset_physics_interpolation()
	set_physics_process(true)
	_camera.make_current()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target) or not is_instance_valid(_helicopter):
		return

	var position_weight := 1.0 - exp(-follow_response * delta)
	global_position = global_position.lerp(_target.global_position, position_weight)
	if _dynamic_strike:
		var heading_weight := 1.0 - exp(-heading_follow_response * delta)
		global_rotation.y = lerp_angle(global_rotation.y, _desired_heading(), heading_weight)
	_update_obstructed_boom(delta)


func _desired_heading() -> float:
	return _helicopter.global_rotation.y + deg_to_rad(initial_yaw_offset)


func _update_framing() -> void:
	if not is_instance_valid(_target):
		return
	# Rotate the lens while keeping the physical eye on the selected orbit.
	var viewport_size := get_viewport().get_visible_rect().size
	var half_height := tan(deg_to_rad(field_of_view * 0.5))
	var framing_ray := Vector3(
		(2.0 * target_viewport_x - 1.0) * half_height * viewport_size.aspect(),
		(1.0 - 2.0 * target_viewport_y) * half_height,
		-1.0,
	).normalized()
	var horizontal := maxf(cos(_view_elevation), 0.0001)
	var yaw := asin(clampf(framing_ray.x / horizontal, -1.0, 1.0))
	var pitch := atan2(-sin(_view_elevation), horizontal * cos(yaw))
	pitch -= atan2(framing_ray.y, -framing_ray.z)
	_camera.rotation = Vector3(pitch, yaw, 0.0)
	_camera.fov = field_of_view


func _clear_fraction(anchor: Vector3, motion: Vector3) -> float:
	return _obstruction_sweep.clear_fraction(get_world_3d().direct_space_state, anchor, motion)


func _update_obstructed_boom(delta: float) -> void:
	# Sweep from the live marker so position-follow lag cannot put the sweep origin inside a wall.
	var anchor := _target.global_position
	var desired_eye := to_global(_boom_direction * distance)
	var safe_fraction := _clear_fraction(anchor, desired_eye - anchor)
	var recovery_weight := 1.0 - exp(-obstruction_recovery_response * delta)
	var requested_fraction := lerpf(_boom_fraction, 1.0, recovery_weight)
	if obstruction_lookahead > 0.0:
		var prediction_steps := obstruction_lookahead / delta
		var future_anchor := anchor + (anchor - _previous_anchor) * prediction_steps
		var future_eye := desired_eye + (desired_eye - _previous_eye) * prediction_steps
		var future_clearance := _clear_fraction(future_anchor, future_eye - future_anchor)
		if future_clearance < requested_fraction:
			requested_fraction = move_toward(_boom_fraction, future_clearance, delta / obstruction_lookahead)
	_previous_anchor = anchor
	_previous_eye = desired_eye

	# The live sweep always takes priority over prediction and recovery.
	_boom_fraction = minf(safe_fraction, requested_fraction)
	var offset := (desired_eye - anchor) * _boom_fraction
	var elevation := deg_to_rad(elevation_angle)
	var range_limit := minf(close_view_distance, distance)
	if distance * _boom_fraction < range_limit:
		# Retain the safe horizontal reach and recover framing with height.
		# Use the nominal orbit for pitch so position-follow lag still works.
		var reach := _boom_direction.z * distance * _boom_fraction
		offset.y = sqrt(range_limit * range_limit - reach * reach)
		elevation = atan2(offset.y, reach)
		offset *= _clear_fraction(anchor, offset)

	_camera.global_position = anchor + offset
	if not is_equal_approx(elevation, _view_elevation):
		_view_elevation = elevation
		_update_framing()
