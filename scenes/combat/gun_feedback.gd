extends Node2D

const INK := Color(0.035, 0.055, 0.075, 0.95)
const SEARCH := Color(1.0, 0.79, 0.33)
const LOCK := Color(0.55, 1.0, 0.82)
const WING_LOCK := Color(0.45, 0.92, 1.0)
const LIFE := 0.56
const MERGE_WINDOW := 0.22

class LockSlot:
	var target: CombatTarget
	var locked := false
	var primary := false
	var spread := 0.0
	var pulse := 0.0

class DamagePop:
	var target_id := 0
	var point: Vector3
	var total := 0
	var text: String
	var side: float
	var lethal: bool
	var age := 0.0
	var merge_age := 0.0
	var bounce := 1.0

@export var number_font: Font

var _locks: Dictionary = {}
var _side := 1.0
var _pops: Array[DamagePop] = []
var _needs_clear := false


func _ready() -> void:
	add_to_group(&"combat_feedback")
	if number_font == null:
		number_font = ThemeDB.fallback_font


func track(candidate: CombatTarget, error: float, tolerance: float) -> void:
	track_hardpoint(0, candidate, error, tolerance, true)


func track_hardpoint(
	hardpoint_id: int, candidate: CombatTarget, error: float, tolerance: float, is_primary: bool
) -> void:
	if candidate == null or not is_instance_valid(candidate):
		_locks.erase(hardpoint_id)
		return
	var slot: LockSlot
	if _locks.has(hardpoint_id):
		slot = _locks[hardpoint_id]
	else:
		slot = LockSlot.new()
		_locks[hardpoint_id] = slot
	if candidate != slot.target:
		slot.target = candidate
		slot.spread = 1.0
		slot.pulse = 0.0
	slot.primary = is_primary
	slot.locked = error <= tolerance


func pop_damage_merged(victim: CombatTarget, point: Vector3, amount: int, lethal: bool) -> void:
	var tid := victim.get_instance_id() if is_instance_valid(victim) else 0
	for slot: LockSlot in _locks.values():
		if slot.target == victim:
			slot.pulse = 1.0
	# Merge rapid hits on the same target into a single climbing damage number.
	if tid != 0:
		for i in range(_pops.size() - 1, -1, -1):
			var existing := _pops[i]
			if existing.target_id == tid and not existing.lethal and existing.merge_age < MERGE_WINDOW:
				existing.total += amount
				existing.text = str(existing.total)
				existing.point = point
				existing.merge_age = 0.0
				existing.age = minf(existing.age, 0.08)
				existing.bounce = 1.0
				if lethal:
					existing.lethal = true
					existing.age = 0.0
				return
	var pop := DamagePop.new()
	pop.target_id = tid
	pop.point = point
	pop.total = amount
	pop.text = str(amount)
	pop.side = _side
	pop.lethal = lethal
	pop.bounce = 1.0
	_pops.append(pop)
	_side = -_side


func pop_damage(point: Vector3, amount: int, lethal: bool) -> void:
	pop_damage_merged(null, point, amount, lethal)


func _process(delta: float) -> void:
	var stale: Array = []
	for key in _locks:
		var slot: LockSlot = _locks[key]
		if not is_instance_valid(slot.target) or not slot.target.is_targetable():
			stale.append(key)
			continue
		slot.spread = move_toward(slot.spread, 0.0, delta * 7.5)
		slot.pulse = move_toward(slot.pulse, 0.0, delta * 14.0)
	for key in stale:
		_locks.erase(key)

	for i in range(_pops.size() - 1, -1, -1):
		var pop := _pops[i]
		pop.age += delta
		pop.merge_age += delta
		pop.bounce = move_toward(pop.bounce, 0.0, delta * 7.5)
		if pop.age >= LIFE:
			_pops.remove_at(i)

	var active := not _locks.is_empty() or not _pops.is_empty()
	if active or _needs_clear:
		_needs_clear = active
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var drawn_targets: Dictionary = {}
	# Draw primary lock first so wing locks don't double-draw on the same target.
	for slot: LockSlot in _locks.values():
		if slot.primary and is_instance_valid(slot.target) and not camera.is_position_behind(slot.target.global_position):
			_draw_lock(camera, slot)
			drawn_targets[slot.target] = true
	for slot: LockSlot in _locks.values():
		if not slot.primary and is_instance_valid(slot.target) and not drawn_targets.has(slot.target):
			if not camera.is_position_behind(slot.target.global_position):
				_draw_lock(camera, slot)
				drawn_targets[slot.target] = true
	for pop in _pops:
		if not camera.is_position_behind(pop.point):
			_draw_number(camera.unproject_position(pop.point), pop)
	draw_set_transform(Vector2.ZERO)


func _draw_lock(camera: Camera3D, slot: LockSlot) -> void:
	var target := slot.target
	var point := target.global_position
	var center := camera.unproject_position(point).round()
	var edge := camera.unproject_position(point + camera.global_basis.x * target.lock_radius)
	var radius := clampf(center.distance_to(edge) + 5.0, 15.0, 42.0)
	var outer := roundf(radius + 10.0 * slot.spread * slot.spread + (0.0 if slot.locked else 4.0))
	var base_lock := LOCK if slot.primary else WING_LOCK
	var tint := base_lock.lerp(Color.WHITE, slot.pulse) if slot.locked else SEARCH
	var arm := 7.0 if slot.primary else 5.0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var tip: Vector2 = center + corner * outer
		var bracket := PackedVector2Array([tip - Vector2(corner.x * arm, 0), tip, tip - Vector2(0, corner.y * arm)])
		draw_polyline(bracket, INK, 4.0 if slot.primary else 3.0)
		draw_polyline(bracket, tint, 2.0 if slot.primary else 1.5)
	var bar_w := 40.0 if slot.primary else 30.0
	var left := (center + Vector2(-bar_w * 0.5, radius + 7.0)).round()
	draw_rect(Rect2(left - Vector2.ONE, Vector2(bar_w + 2.0, 5.0)), INK)
	draw_rect(Rect2(left, Vector2(bar_w * float(target.health) / float(maxi(target.max_health, 1)), 3.0)), tint)


func _draw_number(origin: Vector2, pop: DamagePop) -> void:
	var t := pop.age / LIFE
	var offset := Vector2(pop.side * (20.0 + 36.0 * t), -14.0 - 94.0 * t + 34.0 * t * t)
	var size := 1.0 + 0.36 * pop.bounce - 0.18 * t
	var opacity := 1.0 - smoothstep(0.6, 1.0, t)
	var fill := Color(1.0, 0.72, 0.18) if pop.lethal else Color(1.0, 0.97, 0.79)
	var pixels := 31 if pop.lethal else (26 if pop.total >= 24 else 22)
	draw_set_transform((origin + offset).round(), pop.side * 0.08 * (1.0 - t), Vector2.ONE * size)
	var baseline := Vector2(-60.0, pixels * 0.32)
	draw_string_outline(number_font, baseline, pop.text, HORIZONTAL_ALIGNMENT_CENTER, 120, pixels, 5, Color(INK, opacity))
	draw_string(number_font, baseline, pop.text, HORIZONTAL_ALIGNMENT_CENTER, 120, pixels, Color(fill, opacity))
