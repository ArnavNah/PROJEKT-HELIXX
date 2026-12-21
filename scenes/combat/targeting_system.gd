class_name TargetingSystem
extends Node

signal lock_invalidated(victim: CombatTarget)

const SCAN_PERIOD := 0.075
const MAX_SCAN_RANGE := 140.0
const SPLIT_PENALTY := 0.22
const BLOCKED_COOLDOWN_S := 0.25
const WORLD := 1
const PLAYER := 2
const TARGETS := 4

class CachedTarget:
	var target: CombatTarget
	var destructions := 0
	var target_id := 0
	var local_pos: Vector3
	var world_pos: Vector3

class ScoredCandidate:
	var target: CombatTarget
	var target_id := 0
	var cost := INF

@export var aircraft: CharacterBody3D
## Candidate checks per weapon per scan. Each check casts one or two visibility rays.
@export_range(1, 32) var visibility_raycast_budget := 6

var modifiers := WeaponModifiers.new()
var shots_fired := 0
var kills := 0
var scan_count := 0
var scan_total_usec := 0
var visibility_checks := 0
var visibility_raycasts := 0

var _candidate_pool: Array[CachedTarget] = []
var _candidate_count := 0
var _scored_pool: Array[ScoredCandidate] = []
var _scored_active: Array[ScoredCandidate] = []
var _claims: Dictionary = {}
var _blocked_until: Dictionary = {}
var _scan_cursor: Dictionary = {}
var _primary_hardpoint_id := 0
var _scan_in := 0.0
var _elapsed_s := 0.0

var _world_query := PhysicsRayQueryParameters3D.new()
var _shot_query := PhysicsRayQueryParameters3D.new()
var _aircraft_query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	process_physics_priority = 4
	if aircraft == null and get_parent() is CharacterBody3D:
		aircraft = get_parent() as CharacterBody3D

	_world_query.collision_mask = WORLD
	_world_query.collide_with_bodies = true
	_world_query.collide_with_areas = false
	_world_query.hit_from_inside = true

	_shot_query.collision_mask = WORLD | TARGETS
	_shot_query.collide_with_bodies = true
	_shot_query.collide_with_areas = true
	_shot_query.hit_from_inside = true

	_aircraft_query.collision_mask = PLAYER
	_aircraft_query.collide_with_bodies = true
	_aircraft_query.collide_with_areas = false
	_aircraft_query.hit_from_inside = true


func _physics_process(delta: float) -> void:
	if aircraft == null:
		return
	_elapsed_s += delta
	_scan_in -= delta
	if _scan_in <= 0.0:
		refresh_candidates()
		_scan_in = SCAN_PERIOD


func refresh_candidates() -> void:
	var t0 := Time.get_ticks_usec()
	_candidate_count = 0
	if aircraft == null or not is_inside_tree():
		return
	var max_sq := MAX_SCAN_RANGE * MAX_SCAN_RANGE
	var heli_pos := aircraft.global_position
	var inv_transform := aircraft.global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group(&"gun_targets"):
		var t := node as CombatTarget
		if t == null or not t.is_targetable():
			continue
		var wp := t.global_position
		if wp.distance_squared_to(heli_pos) > max_sq:
			continue
		var c: CachedTarget
		if _candidate_count < _candidate_pool.size():
			c = _candidate_pool[_candidate_count]
		else:
			c = CachedTarget.new()
			_candidate_pool.append(c)
		c.target = t
		c.destructions = t.destructions
		c.target_id = t.get_instance_id()
		c.world_pos = wp
		c.local_pos = inv_transform * wp
		_candidate_count += 1

	# Prune stale claims and expired blocked-target entries.
	var stale_keys: Array[int] = []
	for key: int in _claims:
		var claimed: CombatTarget = _claims[key]
		if not is_instance_valid(claimed) or not claimed.is_targetable():
			stale_keys.append(key)
	for key in stale_keys:
		_claims.erase(key)

	for hp_key: int in _blocked_until:
		var map: Dictionary = _blocked_until[hp_key]
		if map.is_empty():
			continue
		var expired: Array[int] = []
		for tid: int in map:
			if float(map[tid]) <= _elapsed_s:
				expired.append(tid)
		for tid in expired:
			map.erase(tid)

	scan_count += 1
	scan_total_usec += Time.get_ticks_usec() - t0


func active_candidate_count(root: Node = null) -> int:
	if root == null:
		return _candidate_count
	var count := 0
	for i in _candidate_count:
		var c := _candidate_pool[i]
		if is_instance_valid(c.target) and c.target.is_targetable() and c.destructions == c.target.destructions:
			if root.is_ancestor_of(c.target):
				count += 1
	return count


func register_primary(hardpoint_id: int) -> void:
	_primary_hardpoint_id = hardpoint_id


func set_claim(hardpoint_id: int, target: CombatTarget) -> void:
	if target == null:
		_claims.erase(hardpoint_id)
	else:
		_claims[hardpoint_id] = target


func clear_claim_for_target(target: CombatTarget) -> void:
	var keys: Array[int] = []
	for key: int in _claims:
		if _claims[key] == target:
			keys.append(key)
	for key in keys:
		_claims.erase(key)


func clear_all_claims() -> void:
	_claims.clear()
	_blocked_until.clear()
	_scan_cursor.clear()


func get_primary_target() -> CombatTarget:
	if _primary_hardpoint_id != 0 and _claims.has(_primary_hardpoint_id):
		var t: CombatTarget = _claims[_primary_hardpoint_id]
		if is_instance_valid(t) and t.is_targetable():
			return t
	for key: int in _claims:
		var t: CombatTarget = _claims[key]
		if is_instance_valid(t) and t.is_targetable():
			return t
	return null


func reset_stats() -> void:
	shots_fired = 0
	kills = 0
	scan_count = 0
	scan_total_usec = 0
	visibility_checks = 0
	visibility_raycasts = 0


func average_scan_ms() -> float:
	if scan_count <= 0:
		return 0.0
	return float(scan_total_usec) / (1000.0 * float(scan_count))


func record_shot() -> void:
	shots_fired += 1


func record_kill(victim: CombatTarget) -> void:
	kills += 1
	clear_claim_for_target(victim)
	lock_invalidated.emit(victim)


func mount_blocked(mount_world_pos: Vector3) -> bool:
	if aircraft == null:
		return true
	_world_query.from = aircraft.global_position
	_world_query.to = mount_world_pos
	return not aircraft.get_world_3d().direct_space_state.intersect_ray(_world_query).is_empty()


func raycast_world(origin: Vector3, end: Vector3) -> Dictionary:
	_world_query.from = origin
	_world_query.to = end
	return aircraft.get_world_3d().direct_space_state.intersect_ray(_world_query)


func shot_blocked_by_aircraft(origin: Vector3, end: Vector3, visibility: bool = false) -> bool:
	if aircraft == null:
		return false
	_aircraft_query.from = origin
	_aircraft_query.to = end
	if visibility:
		visibility_raycasts += 1
	return not aircraft.get_world_3d().direct_space_state.intersect_ray(_aircraft_query).is_empty()


## Only candidate visibility queries contribute to scan telemetry.
func raycast_shot(origin: Vector3, end: Vector3, visibility: bool = false) -> Dictionary:
	_shot_query.from = origin
	_shot_query.to = end
	if visibility:
		visibility_raycasts += 1
	return aircraft.get_world_3d().direct_space_state.intersect_ray(_shot_query)


func visible_target(
	origin: Vector3, candidate: CombatTarget, count_for_budget: bool = false, muzzle_offset: float = 0.0
) -> bool:
	if not is_instance_valid(candidate) or not candidate.is_targetable():
		return false
	if count_for_budget:
		visibility_checks += 1
	var hit := raycast_shot(origin, candidate.global_position, count_for_budget)
	if hit.get("collider") != candidate:
		return false
	var check_origin := origin
	if muzzle_offset > 0.001:
		var span: Vector3 = hit.position - origin
		var dist := span.length()
		if dist > 0.05:
			check_origin = origin + (span / dist) * minf(muzzle_offset, dist * 0.5)
	return not shot_blocked_by_aircraft(check_origin, hit.position, count_for_budget)


func target_cost(
	candidate: CombatTarget,
	local_pos: Vector3,
	mount_local_ref: Vector3,
	reach: float,
	firing_arc_deg: float,
	min_pitch_deg: float,
	max_pitch_deg: float
) -> float:
	if not is_instance_valid(candidate) or not candidate.is_targetable():
		return INF
	var offset := local_pos - mount_local_ref
	var distance := offset.length()
	if distance > reach or distance < 0.001:
		return INF
	var horizontal := Vector2(offset.x, offset.z).length()
	var pitch_deg := rad_to_deg(atan2(offset.y, horizontal))
	if pitch_deg < min_pitch_deg - 2.0 or pitch_deg > max_pitch_deg + 2.0:
		return INF
	if firing_arc_deg < 359.5:
		if horizontal >= 0.001:
			var ahead := -offset.z / horizontal
			if ahead < cos(deg_to_rad(firing_arc_deg * 0.5)) - 0.0001:
				return INF
			return (distance / maxf(candidate.priority_weight, 0.1)) * (1.0 + 0.08 * (1.0 - ahead))
	return distance / maxf(candidate.priority_weight, 0.1)


func select_target(
	hardpoint_id: int,
	mount_local_ref: Vector3,
	mount_world_pos: Vector3,
	reach: float,
	firing_arc_deg: float,
	min_pitch_deg: float,
	max_pitch_deg: float,
	current_target: CombatTarget,
	hold_remaining: float,
	switch_margin: float,
	prefer_split: bool = true,
	muzzle_offset: float = 0.0
) -> CombatTarget:
	var t0 := Time.get_ticks_usec()
	if aircraft == null or mount_blocked(mount_world_pos):
		set_claim(hardpoint_id, null)
		scan_total_usec += Time.get_ticks_usec() - t0
		return null

	var budget := maxi(visibility_raycast_budget, 1)
	var checks_used := 0
	var best: CombatTarget = null
	var best_cost := INF
	var blocked_map: Dictionary = _blocked_until.get(hardpoint_id, {})
	if not _blocked_until.has(hardpoint_id):
		_blocked_until[hardpoint_id] = blocked_map

	# 1. Prioritize the current valid target before evaluating new candidates.
	if is_instance_valid(current_target) and current_target.is_targetable():
		var cur_local := aircraft.to_local(current_target.global_position)
		var cur_cost := target_cost(
			current_target, cur_local, mount_local_ref, reach, firing_arc_deg, min_pitch_deg, max_pitch_deg
		)
		if cur_cost < INF:
			checks_used += 1
			if visible_target(mount_world_pos, current_target, true, muzzle_offset):
				blocked_map.erase(current_target.get_instance_id())
				if hold_remaining > 0.0 or checks_used >= budget:
					set_claim(hardpoint_id, current_target)
					_scan_cursor[hardpoint_id] = 0
					scan_total_usec += Time.get_ticks_usec() - t0
					return current_target
				best = current_target
				best_cost = cur_cost * (1.0 - switch_margin)
			else:
				blocked_map[current_target.get_instance_id()] = _elapsed_s + BLOCKED_COOLDOWN_S

	# 2. Filter and score all candidates by distance, arc, pitch and split-fire penalty before raycasting.
	_scored_active.clear()
	var scored_idx := 0
	for i in _candidate_count:
		var c := _candidate_pool[i]
		if c.target == current_target or not is_instance_valid(c.target) or not c.target.is_targetable():
			continue
		# Never score a relocated drone using its previous life's cached position.
		if c.destructions != c.target.destructions:
			continue
		var cost := target_cost(
			c.target, c.local_pos, mount_local_ref, reach, firing_arc_deg, min_pitch_deg, max_pitch_deg
		)
		if cost >= best_cost:
			continue
		if prefer_split and _claimed_by_other(hardpoint_id, c.target):
			cost *= (1.0 + SPLIT_PENALTY)
			if cost >= best_cost:
				continue
		var entry: ScoredCandidate
		if scored_idx < _scored_pool.size():
			entry = _scored_pool[scored_idx]
		else:
			entry = ScoredCandidate.new()
			_scored_pool.append(entry)
		entry.target = c.target
		entry.target_id = c.target_id
		entry.cost = cost
		_scored_active.append(entry)
		scored_idx += 1

	var total := _scored_active.size()
	if total > 1:
		_scored_active.sort_custom(_sort_by_cost)

	# 3. Raycast top-scoring unblocked candidates up to the budget; continue across scans if obstructed.
	var found_new := false
	var start_cursor: int = int(_scan_cursor.get(hardpoint_id, 0))
	if total > 0:
		start_cursor = start_cursor % total
		var checked := 0
		var idx := start_cursor
		while checked < total and checks_used < budget:
			var sc := _scored_active[idx]
			idx = (idx + 1) % total
			checked += 1
			if blocked_map.has(sc.target_id) and float(blocked_map[sc.target_id]) > _elapsed_s:
				continue
			checks_used += 1
			if visible_target(mount_world_pos, sc.target, true, muzzle_offset):
				best = sc.target
				best_cost = sc.cost
				found_new = true
				break
			blocked_map[sc.target_id] = _elapsed_s + BLOCKED_COOLDOWN_S

		# If all candidates were temporarily marked blocked and budget remains, probe in rotation.
		if not found_new and best == null and checks_used < budget:
			var probe_idx := start_cursor
			var probed := 0
			while probed < total and checks_used < budget:
				var sc := _scored_active[probe_idx]
				probe_idx = (probe_idx + 1) % total
				probed += 1
				if not blocked_map.has(sc.target_id):
					continue
				checks_used += 1
				if visible_target(mount_world_pos, sc.target, true, muzzle_offset):
					blocked_map.erase(sc.target_id)
					best = sc.target
					best_cost = sc.cost
					found_new = true
					break
				blocked_map[sc.target_id] = _elapsed_s + BLOCKED_COOLDOWN_S
			_scan_cursor[hardpoint_id] = probe_idx
		elif found_new:
			_scan_cursor[hardpoint_id] = 0
		else:
			_scan_cursor[hardpoint_id] = idx
	else:
		_scan_cursor[hardpoint_id] = 0

	set_claim(hardpoint_id, best)
	scan_total_usec += Time.get_ticks_usec() - t0
	return best


func _sort_by_cost(a: ScoredCandidate, b: ScoredCandidate) -> bool:
	return a.cost < b.cost


func _claimed_by_other(hardpoint_id: int, target: CombatTarget) -> bool:
	for key: int in _claims:
		if key != hardpoint_id and _claims[key] == target:
			return true
	return false
