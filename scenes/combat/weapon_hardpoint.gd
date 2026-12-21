class_name WeaponHardpoint
extends Node3D

signal target_destroyed(victim: CombatTarget, point: Vector3)

const SCAN_PERIOD := 0.075
const LOCK_EXIT_HYSTERESIS := 1.45

@export var settings: WeaponData = preload("res://resources/weapons/standard_machine_gun.tres")
@export var aircraft: CharacterBody3D
@export var targeting: TargetingSystem
@export var gun_model: Node3D
@export var is_primary := false
@export var enabled := true
@export var bore_offset := 0.0

var _target: CombatTarget
var _reference: Vector3
var _socket: Vector3
var _scan_in := 0.0
var _hold := 0.0
var _cooldown := 0.0
var _angles := Vector2.ZERO
var _recoil := 0.0
var _shot_counter := 0
var _shell_emit_left := 0.0
var _target_clear := false
var _aligned_lock := false
var _last_local_yaw := 0.0

@onready var _pivot: Node3D = $Pivot
@onready var _muzzle: Marker3D = $Pivot/Muzzle
@onready var _muzzle_rest := _muzzle.position
@onready var _barrel: Node3D = get_node_or_null(^"Pivot/BarrelGroup")
@onready var _barrel_rest := _barrel.position if _barrel != null else Vector3.ZERO
@onready var _flash: Node3D = get_node_or_null(^"Pivot/Muzzle/Burst")
@onready var _shells: CPUParticles3D = get_node_or_null(^"Pivot/BrassShells")


func _ready() -> void:
	process_physics_priority = 5
	if aircraft == null or settings == null:
		set_physics_process(false)
		return
	if targeting == null:
		targeting = aircraft.get_node_or_null(^"TargetingSystem") as TargetingSystem
	_reference = aircraft.to_local(_pivot.global_position)
	if gun_model != null:
		_socket = to_local(gun_model.global_position)
	if targeting != null:
		targeting.lock_invalidated.connect(_on_lock_invalidated)
		if is_primary:
			targeting.register_primary(get_instance_id())


func _on_lock_invalidated(victim: CombatTarget) -> void:
	if _target == victim:
		release_target()
		# A relocated drone must wait for the scheduled scan, without extra rays.
		if not victim.is_targetable():
			_scan_in = 0.0


func get_locked_target() -> CombatTarget:
	return _target if is_instance_valid(_target) and _target.is_targetable() else null


func get_locked_world_position() -> Variant:
	var t := get_locked_target()
	return t.global_position if t != null else null


func release_target() -> void:
	if _target != null:
		_target = null
		_target_clear = false
		_aligned_lock = false
		if targeting != null:
			targeting.set_claim(get_instance_id(), null)
		_notify_feedback(false)


func _physics_process(delta: float) -> void:
	_advance_local_vfx(delta)
	if not enabled or settings == null or targeting == null:
		release_target()
		return

	_recoil *= exp(-32.0 * delta)
	_cooldown = _cooldown - delta if _cooldown > 0.0 else 0.0
	_scan_in -= delta
	_hold -= delta

	# Immediately release a destroyed or invalidated target, then rescan.
	# When already idle (_target == null), strictly honor the 75 ms scan interval.
	var target_lost := false
	if _target != null and (not is_instance_valid(_target) or not _target.is_targetable()):
		_target = null
		_target_clear = false
		_aligned_lock = false
		targeting.set_claim(get_instance_id(), null)
		target_lost = true

	var mods := targeting.modifiers
	var reach := mods.effective_reach(settings)
	var arc := mods.effective_arc(settings)
	if target_lost or _scan_in <= 0.0:
		var next_target := targeting.select_target(
			get_instance_id(),
			_reference,
			_pivot.global_position,
			reach,
			arc,
			settings.min_pitch_deg,
			settings.max_pitch_deg,
			_target,
			_hold,
			settings.switch_margin,
			not is_primary,
			absf(_muzzle_rest.z)
		)
		if next_target != _target:
			_target = next_target
			_hold = settings.lock_hold
			_aligned_lock = false
		# select_target() only returns targets verified visible from the mount.
		_target_clear = _target != null
		_scan_in = SCAN_PERIOD

	var error := _track(delta, arc, mods.effective_tracking(settings))
	var tolerance := deg_to_rad(settings.aim_tolerance)
	_sync_barrel_and_muzzle()

	var valid_target := is_instance_valid(_target) and _target.is_targetable()
	if not valid_target:
		_aligned_lock = false
		_target_clear = false
	else:
		# Hysteresis prevents green/amber lock flickering on fast crossing drones.
		var threshold := tolerance * LOCK_EXIT_HYSTERESIS if _aligned_lock else tolerance
		_aligned_lock = error <= threshold

	if valid_target and _aligned_lock and _cooldown <= 0.00001:
		_try_fire(mods, reach)

	_notify_feedback(valid_target and _aligned_lock and _target_clear)


func _sync_barrel_and_muzzle() -> void:
	if gun_model != null:
		gun_model.global_transform = _pivot.global_transform.translated_local(Vector3(0.0, bore_offset, _recoil))
	if _barrel != null:
		_barrel.position = _barrel_rest + Vector3.BACK * _recoil
	_muzzle.position = _muzzle_rest + Vector3.BACK * _recoil


func _advance_local_vfx(delta: float) -> void:
	if _shell_emit_left > 0.0:
		_shell_emit_left = maxf(0.0, _shell_emit_left - delta)
		if _shell_emit_left <= 0.0 and _shells != null:
			_shells.emitting = false
	if _flash != null and _flash.has_method(&"advance"):
		_flash.advance(delta)


func _track(delta: float, arc_deg: float, track_deg_s: float) -> float:
	var has_target := is_instance_valid(_target) and _target.is_targetable()
	var aim_origin := _pivot.global_position
	var goal := aircraft.global_basis.inverse() * (-global_basis.z)
	if has_target:
		goal = aircraft.global_basis.inverse() * (_target.global_position - aim_origin)

	var unrestricted := arc_deg >= 359.5
	var half_arc := deg_to_rad(clampf(arc_deg * 0.5, 5.0, 179.5))
	var min_pitch := deg_to_rad(settings.min_pitch_deg)
	var max_pitch := deg_to_rad(settings.max_pitch_deg)
	var horizontal := Vector2(goal.x, goal.z).length()

	var desired_pitch := clampf(atan2(goal.y, horizontal), min_pitch, max_pitch)
	var desired_yaw := _angles.x
	if horizontal >= 0.05:
		var raw_yaw := atan2(-goal.x, -goal.z)
		if unrestricted:
			desired_yaw = wrapf(raw_yaw, -PI, PI)
		else:
			if absf(raw_yaw) > PI - 0.05:
				# Hold the nearest mechanical stop when a target is directly behind in the blind zone.
				desired_yaw = half_arc if _angles.x >= 0.0 else -half_arc
			else:
				desired_yaw = clampf(raw_yaw, -half_arc, half_arc)

	# Shortest-path yaw across -180/+180 for 360-degree mounts; bounded forward-side sweep for restricted arcs.
	var yaw_err := angle_difference(_angles.x, desired_yaw) if unrestricted else (desired_yaw - _angles.x)
	var pitch_err := desired_pitch - _angles.y
	var delta_vec := Vector2(yaw_err, pitch_err)
	var err_len := delta_vec.length()
	if err_len > 0.00001:
		var speed := deg_to_rad(track_deg_s)
		var response := 1.0 - exp(-28.0 * delta)
		var step := minf(err_len, clampf(err_len * response, speed * delta * 0.4, speed * delta))
		var move := delta_vec * (step / err_len)
		_angles.x += move.x
		_angles.y = clampf(_angles.y + move.y, min_pitch, max_pitch)
		if unrestricted:
			_angles.x = wrapf(_angles.x, -PI, PI)
		else:
			_angles.x = clampf(_angles.x, -half_arc, half_arc)

	var aim := aircraft.global_basis * (-Basis.from_euler(Vector3(_angles.y, _angles.x, 0.0)).z)
	var local_aim := (global_basis.inverse() * aim).normalized()
	var local_horiz_sq := local_aim.x * local_aim.x + local_aim.z * local_aim.z
	var local_yaw := atan2(-local_aim.x, -local_aim.z) if local_horiz_sq > 0.0004 else _last_local_yaw
	_last_local_yaw = local_yaw
	var turret_angles := Vector3(asin(clampf(local_aim.y, -1.0, 1.0)), local_yaw, 0.0)
	_pivot.global_basis = global_basis * Basis.from_euler(turret_angles)
	if gun_model != null:
		_pivot.global_position = to_global(_socket) - _pivot.global_basis.y * bore_offset
	if has_target:
		return (-_pivot.global_basis.z).angle_to(_target.global_position - _pivot.global_position)
	return (-_pivot.global_basis.z).angle_to(aircraft.global_basis * goal)


func _try_fire(mods: WeaponModifiers, reach: float) -> void:
	if targeting.mount_blocked(_pivot.global_position):
		_target_clear = false
		_target = null
		targeting.set_claim(get_instance_id(), null)
		_scan_in = SCAN_PERIOD
		return

	# Validate firing solution cleanly without hesitating on distant or fast-crossing targets
	# that are already aligned within aim_tolerance.
	var fire_origin := _pivot.global_position
	var barrel_dir := -_pivot.global_basis.z
	var hit := targeting.raycast_shot(fire_origin, fire_origin + barrel_dir * reach)
	if hit.get("collider") != _target:
		# If the barrel ray hit solid world geometry before reaching target range, respect cover.
		var barrel_collider: Variant = hit.get("collider")
		if barrel_collider != null and not (barrel_collider is CombatTarget):
			var wall_dist := fire_origin.distance_squared_to(hit.position)
			var target_dist := fire_origin.distance_squared_to(_target.global_position)
			if wall_dist < target_dist:
				_target_clear = false
				if not targeting.visible_target(fire_origin, _target, false, absf(_muzzle_rest.z)):
					_target = null
					targeting.set_claim(get_instance_id(), null)
					_scan_in = 0.0
				return
		# Direct target sightline check within alignment tolerance prevents distant/moving hesitation.
		var direct_vec := _target.global_position - fire_origin
		if direct_vec.length() > reach:
			_target_clear = false
			return
		hit = targeting.raycast_shot(fire_origin, _target.global_position)
		if hit.get("collider") != _target:
			_target_clear = false
			if not targeting.visible_target(fire_origin, _target, false, absf(_muzzle_rest.z)):
				_target = null
				targeting.set_claim(get_instance_id(), null)
				_scan_in = 0.0
			return

	var point: Vector3 = hit.position
	if (point - _muzzle.global_position).dot(barrel_dir) <= 0.0:
		_target_clear = false
		return
	# Prevent firing through the helicopter's own hull or world cover between muzzle and impact.
	if targeting.shot_blocked_by_aircraft(_muzzle.global_position, point):
		_target_clear = false
		return
	if not targeting.raycast_world(_muzzle.global_position, point).is_empty():
		_target_clear = false
		return

	_target_clear = true

	# Cosmetic-only visual impact jitter: clamped inside target bounds and blocked from clipping through cover.
	var visual_point := _compute_cosmetic_impact_point(point, _target)

	var ext_mult: float = aircraft.fire_rate_multiplier() if aircraft.has_method(&"fire_rate_multiplier") else 1.0
	var effective_rate := mods.effective_fire_rate(settings, ext_mult)
	var effective_dmg := mods.effective_damage(settings)
	_cooldown += 1.0 / effective_rate
	_recoil = settings.recoil_distance
	_shot_counter += 1
	var hot := (_shot_counter % maxi(settings.hot_cadence, 1)) == 0

	# Sync barrel & muzzle BEFORE spawning flash and tracer so all three share one exact origin.
	_sync_barrel_and_muzzle()
	var muzzle_origin := _muzzle.global_position

	# 1. Instant hitscan damage (guaranteed hit; zero overkill against fast moving targets).
	var victim := _target
	var destructions_before := victim.destructions
	var dealt := victim.take_hit(effective_dmg, visual_point)
	var lethal := victim.destructions != destructions_before
	targeting.record_shot()
	if dealt > 0:
		_pop_damage(victim, destructions_before, visual_point, dealt, lethal)
	if lethal:
		targeting.record_kill(victim)
		target_destroyed.emit(victim, visual_point)

	# 2. Multi-stage animated muzzle flash & optional brass shells attached to moving muzzle.
	if _flash != null and _flash.has_method(&"trigger"):
		_flash.trigger(
			settings.muzzle_flash_scale,
			settings.muzzle_flash_duration,
			settings.tracer_color,
			hot
		)
	if _shells != null and settings.eject_shells:
		_shell_emit_left = 0.12
		_shells.emitting = true

	# 3. Purely cosmetic pooled larger moving tracer + crisp scaled impact feedback.
	var vfx := get_tree().get_first_node_in_group(&"combat_vfx")
	if vfx != null and vfx.has_method(&"spawn_shot"):
		vfx.spawn_shot(
			muzzle_origin,
			visual_point,
			hit.normal,
			settings,
			hot,
			lethal
		)


func _compute_cosmetic_impact_point(exact_hit: Vector3, target: CombatTarget) -> Vector3:
	if settings.cosmetic_dispersion_deg <= 0.0:
		return exact_hit
	var spread_rad := deg_to_rad(settings.cosmetic_dispersion_deg)
	var dist := _muzzle.global_position.distance_to(exact_hit)
	var jitter_r := minf(dist * tan(spread_rad), target.lock_radius * 0.45)
	if jitter_r <= 0.001:
		return exact_hit
	var angle := randf_range(0.0, TAU)
	var r := sqrt(randf()) * jitter_r
	var offset := (_pivot.global_basis.x * cos(angle) + _pivot.global_basis.y * sin(angle)) * r
	var candidate := exact_hit + offset
	# Keep the visual hit anchored within the target's bounds.
	var from_center := candidate - target.global_position
	var max_from_center := target.lock_radius * 0.85
	if from_center.length() > max_from_center:
		candidate = target.global_position + from_center.normalized() * max_from_center
	# Reject cosmetic offsets that would project behind or through nearby world cover.
	if not targeting.raycast_world(exact_hit, candidate).is_empty():
		return exact_hit
	if not targeting.raycast_world(_muzzle.global_position, candidate).is_empty():
		return exact_hit
	return candidate


func _notify_feedback(has_firing_solution: bool) -> void:
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	if fb != null and fb.has_method(&"track_hardpoint"):
		fb.track_hardpoint(get_instance_id(), _target, has_firing_solution, is_primary)


func _pop_damage(victim: CombatTarget, life_id: int, point: Vector3, amount: int, lethal: bool) -> void:
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	if fb != null and fb.has_method(&"pop_damage_merged"):
		fb.pop_damage_merged(victim, life_id, point, amount, lethal)
