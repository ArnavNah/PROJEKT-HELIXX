extends Node3D

const Target := preload("res://scenes/combat/gun_target.gd")

## A ray resolves the hit at launch. Deliver it on the last frame of the short streak.
signal impact(victim: Target, point: Vector3)

class Round:
	var victim: Target
	var start: Vector3
	var end: Vector3
	var normal: Vector3
	var age := 0.0
	var duration := 0.0
	var tracer: Node3D

var in_flight: bool:
	get:
		return not _rounds.is_empty()

var _rounds: Array[Round] = []
var _pool: Array[Node3D] = []
var _flash_age := 1.0
var _flash_size := 1.0
var _impact_left := 0.0

@onready var _flash: Node3D = $"../Pivot/Muzzle/Burst"
@onready var _tracer: Node3D = $Tracer
@onready var _spark: CPUParticles3D = $Sparks
@onready var _glint: MeshInstance3D = $Glint


func _ready() -> void:
	_pool.append(_tracer)


func fire(origin: Vector3, point: Vector3, normal: Vector3, victim: Target, _rate: float) -> void:
	var shot := Round.new()
	shot.start = origin
	shot.end = point
	shot.normal = normal
	shot.victim = victim
	shot.duration = clampf(origin.distance_to(point) / 620.0, 0.05, 0.072)
	if _pool.is_empty():
		shot.tracer = _tracer.duplicate()
		add_child(shot.tracer)
	else:
		shot.tracer = _pool.pop_back()
	_rounds.append(shot)
	_flash_age = 0.0
	_flash_size = randf_range(0.84, 1.18)
	_flash.rotation.z = randf_range(0.0, TAU)
	_flash.scale = Vector3.ONE * _flash_size
	_flash.reset_physics_interpolation()
	_flash.show()
	_place_streak(shot.tracer, origin, point, 0.0)
	shot.tracer.reset_physics_interpolation()
	shot.tracer.show()


func advance(delta: float) -> void:
	if _impact_left > 0.0:
		_impact_left = maxf(0.0, _impact_left - delta)
		_glint.scale = Vector3.ONE * maxf(0.01, _impact_left / 0.055)
		_glint.visible = _impact_left > 0.0
	if _flash.visible:
		_flash_age += delta
		var flash_weight := 1.0 - smoothstep(0.0, 0.045, _flash_age)
		_flash.scale = Vector3.ONE * maxf(0.01, flash_weight * _flash_size)
		_flash.visible = flash_weight > 0.0
	var index := 0
	while index < _rounds.size():
		var shot := _rounds[index]
		shot.age += delta
		if shot.age < shot.duration:
			_place_streak(shot.tracer, shot.start, shot.end, minf(1.0, (shot.age + delta * 0.5) / shot.duration))
			index += 1
			continue
		shot.tracer.hide()
		_pool.append(shot.tracer)
		_rounds.remove_at(index)
		if not is_instance_valid(shot.victim) or shot.victim.health <= 0 or not shot.victim.is_visible_in_tree():
			continue
		var hit_point := shot.end + shot.normal * 0.05
		_spark.global_position = hit_point
		_spark.reset_physics_interpolation()
		_spark.direction = shot.normal
		_spark.restart()
		_glint.global_position = hit_point
		_glint.scale = Vector3.ONE
		_glint.reset_physics_interpolation()
		_glint.show()
		_impact_left = 0.055
		impact.emit(shot.victim, shot.end)


func _place_streak(tracer: Node3D, start: Vector3, end: Vector3, progress: float) -> void:
	var travel := end - start
	var length_m := travel.length()
	if length_m < 0.001:
		tracer.global_position = end
		return
	var streak := minf(4.0, length_m * 0.24)
	var up := Vector3.BACK if absf(travel.y) > 0.999 * length_m else Vector3.UP
	var axis := Basis.looking_at(travel, up)
	axis.z *= streak
	var along := lerpf(streak * 0.5, length_m - streak * 0.5, progress)
	tracer.global_transform = Transform3D(axis, start + travel.normalized() * along)
