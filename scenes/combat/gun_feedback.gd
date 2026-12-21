extends Node2D

const Target := preload("res://scenes/combat/gun_target.gd")
const INK := Color(0.035, 0.055, 0.075, 0.95)
const SEARCH := Color(1.0, 0.79, 0.33)
const LOCK := Color(0.55, 1.0, 0.82)
const LIFE := 0.48

class DamagePop:
	var point: Vector3
	var text: String
	var side: float
	var lethal: bool
	var age := 0.0

@export var number_font: Font

var _target: Target
var _locked := false
var _spread := 0.0
var _pulse := 0.0
var _side := 1.0
var _pops: Array[DamagePop] = []


func track(candidate: Target, error: float, tolerance: float) -> void:
	if candidate != _target:
		_target = candidate
		_spread = 1.0
		_pulse = 0.0
	_locked = error <= tolerance


func pop_damage(point: Vector3, amount: int, lethal: bool) -> void:
	var pop := DamagePop.new()
	pop.point = point
	pop.text = str(amount)
	pop.side = _side
	pop.lethal = lethal
	_pops.append(pop)
	_side = -_side
	_pulse = 1.0


func _process(delta: float) -> void:
	_spread = move_toward(_spread, 0.0, delta * 7.5)
	_pulse = move_toward(_pulse, 0.0, delta * 14.0)
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i].age += delta
		if _pops[i].age >= LIFE:
			_pops.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	if is_instance_valid(_target) and not camera.is_position_behind(_target.global_position):
		_draw_lock(camera)
	for pop in _pops:
		if not camera.is_position_behind(pop.point):
			_draw_number(camera.unproject_position(pop.point), pop)
	draw_set_transform(Vector2.ZERO)


func _draw_lock(camera: Camera3D) -> void:
	var point := _target.global_position
	var center := camera.unproject_position(point).round()
	var edge := camera.unproject_position(point + camera.global_basis.x * 1.25)
	var radius := clampf(center.distance_to(edge) + 5.0, 15.0, 42.0)
	var outer := roundf(radius + 10.0 * _spread * _spread + (0.0 if _locked else 4.0))
	var tint := LOCK.lerp(Color.WHITE, _pulse) if _locked else SEARCH
	for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var tip: Vector2 = center + corner * outer
		var bracket := PackedVector2Array([tip - Vector2(corner.x * 7, 0), tip, tip - Vector2(0, corner.y * 7)])
		draw_polyline(bracket, INK, 4.0)
		draw_polyline(bracket, tint, 2.0)
	var left := (center + Vector2(-20, radius + 7)).round()
	draw_rect(Rect2(left - Vector2.ONE, Vector2(42, 5)), INK)
	draw_rect(Rect2(left, Vector2(40.0 * _target.health / _target.max_health, 3)), tint)


func _draw_number(origin: Vector2, pop: DamagePop) -> void:
	# Fan successive hits outward and keep the impact point and health bar clear.
	var t := pop.age / LIFE
	var offset := Vector2(pop.side * (22.0 + 41.0 * t), -12.0 - 106.0 * t + 38.0 * t * t)
	var size := 1.0 + 0.38 * sin(PI * minf(t * 3.5, 1.0)) - 0.24 * t
	var opacity := 1.0 - smoothstep(0.56, 1.0, t)
	var fill := Color(1, 0.69, 0.16) if pop.lethal else Color(1, 0.97, 0.79)
	var pixels := 31 if pop.lethal else 23
	draw_set_transform((origin + offset).round(), pop.side * 0.11 * (1.0 - t), Vector2.ONE * size)
	var baseline := Vector2(-60, pixels * 0.32)
	draw_string_outline(number_font, baseline, pop.text, HORIZONTAL_ALIGNMENT_CENTER, 120, pixels, 5, Color(INK, opacity))
	draw_string(number_font, baseline, pop.text, HORIZONTAL_ALIGNMENT_CENTER, 120, pixels, Color(fill, opacity))
