extends Node3D

@export_range(5.0, 20.0, 0.5, "suffix:m") var wash_height := 12.0
@onready var _dust: CPUParticles3D = $Dust
@onready var _sparks: CPUParticles3D = $Sparks
@onready var _flash: CPUParticles3D = $Flash


func _ready() -> void:
	# Emit away from the hub. World-space particles stay behind as the aircraft moves.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in 32:
		var outward := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 32.0)
		points.append(outward * 2.6)
		normals.append((outward + Vector3.UP * 0.16).normalized())
	_dust.emission_points = points
	_dust.emission_normals = normals


func update_dust(ground: RayCast3D, body_height: float) -> void:
	if not ground.is_colliding() or ground.get_collision_normal().y < 0.85:
		_dust.emitting = false
		return
	var point := ground.get_collision_point()
	var strength := 1.0 - smoothstep(4.0, wash_height, body_height - point.y)
	var was_emitting := _dust.emitting
	_dust.emitting = strength > 0.01
	if _dust.emitting:
		var next_position := point + Vector3.UP * 0.18
		var jumped := not was_emitting or _dust.global_position.distance_squared_to(next_position) > 9.0
		_dust.global_position = next_position
		if jumped:
			_dust.reset_physics_interpolation()
		_dust.scale_amount_max = 1.7 * sqrt(strength)
		_dust.scale_amount_min = _dust.scale_amount_max * 0.45


func spark(point: Vector3, normal: Vector3, severity: float) -> void:
	_sparks.global_position = point + normal * 0.08
	_sparks.reset_physics_interpolation()
	_flash.global_position = point + normal * 0.2
	_flash.reset_physics_interpolation()
	_flash.restart()
	_sparks.direction = normal
	_sparks.initial_velocity_max = lerpf(8.0, 17.0, clampf(severity, 0.0, 1.0))
	_sparks.restart()
