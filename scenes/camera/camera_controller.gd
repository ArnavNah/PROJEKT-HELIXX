extends Node3D

const CAMERA_CLEARANCE := 0.65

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

var _target: Node3D
var _helicopter: CharacterBody3D
var _dynamic_strike := false
var _boom_direction: Vector3
var _boom_fraction := 1.0
var _obstruction_sweep := PhysicsShapeQueryParameters3D.new()

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	var clearance := SphereShape3D.new()
	clearance.radius = CAMERA_CLEARANCE
	_obstruction_sweep.shape = clearance
	get_viewport().size_changed.connect(_update_framing)


func start_tracking(target: Node3D, helicopter: CharacterBody3D, dynamic_strike: bool) -> void:
	_target = target
	_helicopter = helicopter
	_dynamic_strike = dynamic_strike
	var elevation := deg_to_rad(elevation_angle)
	_boom_direction = Vector3(0.0, sin(elevation), cos(elevation))
	_boom_fraction = 1.0
	_obstruction_sweep.collision_mask = helicopter.collision_mask
	_obstruction_sweep.exclude = [helicopter.get_rid()]

	global_rotation = Vector3(0.0, _desired_heading(), 0.0)
	global_position = target.global_position
	_camera.position = _boom_direction * distance
	_update_framing()
	reset_physics_interpolation()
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
	# Rotate the lens while keeping the physical eye on the selected orbit.
	var viewport_size := get_viewport().get_visible_rect().size
	var half_height := tan(deg_to_rad(field_of_view * 0.5))
	var framing_ray := Vector3(
		(2.0 * target_viewport_x - 1.0) * half_height * viewport_size.aspect(),
		(1.0 - 2.0 * target_viewport_y) * half_height,
		-1.0,
	).normalized()
	var elevation := deg_to_rad(elevation_angle)
	var horizontal := cos(elevation)
	var yaw := asin(clampf(framing_ray.x / horizontal, -1.0, 1.0))
	var pitch := atan2(-sin(elevation), horizontal * cos(yaw))
	pitch -= atan2(framing_ray.y, -framing_ray.z)
	_camera.rotation = Vector3(pitch, yaw, 0.0)
	_camera.fov = field_of_view


func _update_obstructed_boom(delta: float) -> void:
	# Sweep from the live marker so position-follow lag cannot put the sweep origin inside a wall.
	var anchor := _target.global_position
	var desired_eye := to_global(_boom_direction * distance)
	_obstruction_sweep.transform = Transform3D(Basis.IDENTITY, anchor)
	_obstruction_sweep.motion = desired_eye - anchor
	var safe_fraction := get_world_3d().direct_space_state.cast_motion(_obstruction_sweep)[0]

	# Contract as soon as geometry blocks the boom and extend gradually once it clears.
	var recovery_weight := 1.0 - exp(-obstruction_recovery_response * delta)
	_boom_fraction = minf(safe_fraction, lerpf(_boom_fraction, 1.0, recovery_weight))
	_camera.global_position = anchor.lerp(desired_eye, _boom_fraction)
