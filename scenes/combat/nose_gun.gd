extends Node3D

const GunSettings := preload("res://resources/weapons/machine_gun.gd")
const Target := preload("res://scenes/combat/gun_target.gd")
const SCAN_PERIOD := 0.075
const BORE_OFFSET := 0.19
const WORLD := 1
const TARGETS := 4

@export var settings: GunSettings = preload("res://resources/weapons/standard_machine_gun.tres")
@export var aircraft: CharacterBody3D
@export var gun_model: Node3D

var _target: Target
var _reference: Vector3
var _socket: Vector3
var _scan_in := 0.0
var _hold := 0.0
var _cooldown := 0.0
var _angles := Vector2.ZERO
var _recoil := 0.0

@onready var _pivot: Node3D = $Pivot
@onready var _muzzle: Marker3D = $Pivot/Muzzle
@onready var _muzzle_rest := _muzzle.position
@onready var _shot := $Shot
@onready var _feedback := $Feedback


func _ready() -> void:
	# Score from a stable mount in airframe space, trace from the animated gun.
	_reference = aircraft.to_local(_pivot.global_position)
	_socket = to_local(gun_model.global_position)
	_shot.impact.connect(_on_impact)


func _physics_process(delta: float) -> void:
	_shot.advance(delta)
	_recoil *= exp(-32.0 * delta)
	_cooldown = _cooldown - delta if _cooldown > 0.0 else 0.0
	_scan_in -= delta
	_hold -= delta
	if _scan_in <= 0.0 or (is_instance_valid(_target) and _cost(_target) == INF):
		_select_target()
		_scan_in = SCAN_PERIOD

	var error := _track(delta)
	var tolerance := deg_to_rad(settings.aim_tolerance)
	if is_instance_valid(_target) and error <= tolerance and _cooldown <= 0.00001:
		_try_fire()
	# Keep the turret collar pinned to the chin socket and the flash attached during kickback.
	gun_model.global_transform = _pivot.global_transform.translated_local(Vector3(0.0, BORE_OFFSET, _recoil))
	_muzzle.position = _muzzle_rest + Vector3.BACK * _recoil
	_feedback.track(_target, error, tolerance)


func _cost(candidate: Target) -> float:
	if not is_instance_valid(candidate) or candidate.health <= 0 or not candidate.is_visible_in_tree():
		return INF
	var offset := aircraft.to_local(candidate.global_position) - _reference
	var distance := offset.length()
	var horizontal := Vector2(offset.x, offset.z).length()
	if horizontal < 0.001 or distance > settings.reach:
		return INF
	var ahead := -offset.z / horizontal
	if ahead < cos(deg_to_rad(settings.firing_arc * 0.5)) - 0.0001:
		return INF
	# Distance dominates. Prefer the center of the arc for similar distances.
	return distance * (1.0 + 0.08 * (1.0 - ahead))


func _select_target() -> void:
	if _mount_blocked():
		_target = null
		return
	var best: Target
	var best_cost := INF
	# Briefly commit to a new lock. Cover, destruction and leaving the arc always cancel it.
	var current := _cost(_target)
	if current < INF and _visible_target(_target):
		if _hold > 0.0:
			return
		best = _target
		best_cost = current * (1.0 - settings.switch_margin)
	for node in get_tree().get_nodes_in_group(&"gun_targets"):
		var candidate := node as Target
		if candidate == _target:
			continue
		var cost := _cost(candidate)
		if cost < best_cost and _visible_target(candidate):
			best_cost = cost
			best = candidate
	if best != _target:
		_target = best
		_hold = settings.lock_hold


func _ray(origin: Vector3, end: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, end, mask)
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)


func _mount_blocked() -> bool:
	return not _ray(aircraft.global_position, _pivot.global_position, WORLD).is_empty()


func _visible_target(candidate: Target) -> bool:
	var hit := _ray(_pivot.global_position, candidate.global_position, WORLD | TARGETS)
	return hit.get("collider") == candidate


func _track(delta: float) -> float:
	var goal := aircraft.global_basis.inverse() * (-global_basis.z)
	if is_instance_valid(_target):
		goal = aircraft.global_basis.inverse() * (_target.global_position - _pivot.global_position)
	var half_arc := deg_to_rad(settings.firing_arc * 0.5)
	var desired := Vector2(
		clampf(atan2(-goal.x, maxf(-goal.z, 0.0001)), -half_arc, half_arc),
		atan2(goal.y, Vector2(goal.x, goal.z).length())
	)
	# Slow down as the barrel arrives. Keep enough speed to follow a close flyby.
	var speed := deg_to_rad(settings.tracking_speed)
	var response := 1.0 - exp(-23.0 * delta)
	var step := clampf(_angles.distance_to(desired) * response, speed * delta * 0.25, speed * delta)
	_angles = _angles.move_toward(desired, step)
	var aim := aircraft.global_basis * (-Basis.from_euler(Vector3(_angles.y, _angles.x, 0.0)).z)
	var local_aim := global_basis.inverse() * aim
	var turret_angles := Vector3(
		asin(clampf(local_aim.y, -1.0, 1.0)),
		atan2(-local_aim.x, -local_aim.z),
		0.0
	)
	_pivot.global_basis = global_basis * Basis.from_euler(turret_angles)
	_pivot.global_position = to_global(_socket) - _pivot.global_basis.y * BORE_OFFSET
	if is_instance_valid(_target):
		return (-_pivot.global_basis.z).angle_to(_target.global_position - _pivot.global_position)
	return (-_pivot.global_basis.z).angle_to(aircraft.global_basis * goal)


func _try_fire() -> void:
	# The muzzle can extend beyond the fuselage collider. Cover must still block it.
	if _mount_blocked():
		_target = null
		_scan_in = SCAN_PERIOD
		return
	var end := _pivot.global_position - _pivot.global_basis.z * settings.reach
	var hit := _ray(_pivot.global_position, end, WORLD | TARGETS)
	if hit.get("collider") != _target:
		# The barrel may still be crossing the edge of a distant plate.
		if not _visible_target(_target):
			_target = null
			_scan_in = 0.0
		return
	var point: Vector3 = hit.position
	if (point - _muzzle.global_position).dot(-_pivot.global_basis.z) <= 0.0:
		return
	_cooldown += 1.0 / settings.fire_rate
	_recoil = 0.11
	_shot.fire(_muzzle.global_position, point, hit.normal, _target, settings.fire_rate)


func _on_impact(victim: Target, point: Vector3) -> void:
	var dealt := victim.take_hit(settings.damage)
	if dealt > 0:
		_feedback.pop_damage(point, dealt, victim.health == 0)
	if victim == _target and victim.health == 0:
		_target = null
		_scan_in = 0.0
