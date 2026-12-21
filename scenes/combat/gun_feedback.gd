extends Node2D

const INK := Color(0.035, 0.055, 0.075, 0.95)
const SHADOW := Color(0.015, 0.025, 0.038, 0.65)
const SEARCH := Color(1.0, 0.78, 0.24)
const LOCK := Color(0.32, 1.0, 0.56)
const WING_LOCK := Color(0.46, 0.95, 0.68)
const LIFE := 0.62
const FINISH_LIFE := 0.85
const MERGE_WINDOW := 0.20
const MAX_MERGE_AGE := 0.32
const OUTLINE := 4
const MARGIN := 14.0
const FAN_X := [14.0, -14.0, 26.0, -26.0, 8.0, -8.0]
const CORNERS := [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]

class LockSlot:
	var target: CombatTarget
	var has_solution := false
	var primary := false
	var spread := 0.0
	var pulse := 0.0

class DamagePop:
	var target_id := 0
	var life_id := 0
	var point: Vector3
	var total := 0
	var hits := 0
	var text: String
	var lethal := false
	var age := 0.0
	var merge_age := 0.0
	var pulse_age := 0.0
	var lifetime := LIFE
	var pixels := 22
	var peak := 1.26
	var tilt := 0.0
	var spawn_offset := Vector2.ZERO
	var vel := Vector2.ZERO
	var baseline := Vector2.ZERO
	var half_size := Vector2.ZERO
	var draw_pos := Vector2.ZERO

@export var number_font: Font
@export_range(30, 40, 1) var max_damage_numbers := 36

var _locks: Dictionary = {}
var _stale_locks: Array[int] = []
var _drawn_targets: Array[CombatTarget] = []
var _fan_index := 0
var _pops: Array[DamagePop] = []
var _free: Array[DamagePop] = []
var _placed: Array[DamagePop] = []
var _needs_clear := false


func _ready() -> void:
	add_to_group(&"combat_feedback")
	if number_font == null:
		number_font = ThemeDB.fallback_font
	_placed.resize(max_damage_numbers)
	for i in max_damage_numbers:
		_free.append(DamagePop.new())


func clear_locks() -> void:
	if not _locks.is_empty():
		_locks.clear()
		_needs_clear = true
		queue_redraw()


func track_hardpoint(
	hardpoint_id: int, candidate: CombatTarget, has_solution: bool, is_primary: bool
) -> void:
	if candidate == null or not is_instance_valid(candidate) or not candidate.is_inside_tree():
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
	slot.has_solution = has_solution


func pop_damage_merged(
	victim: CombatTarget, life_id: int, point: Vector3, amount: int, lethal: bool
) -> void:
	if amount <= 0:
		return
	var tid := victim.get_instance_id() if is_instance_valid(victim) else 0
	for key in _locks:
		var slot: LockSlot = _locks[key]
		if slot.target == victim:
			slot.pulse = 1.0

	# An offscreen hit must neither move an onscreen burst nor evict a visible kill.
	var camera := get_viewport().get_camera_3d()
	if camera == null or not camera.is_position_in_frustum(point):
		return
	# take_hit can already have restored and moved the victim. Keep only hit-time data.
	var pop: DamagePop
	if tid != 0:
		for i in range(_pops.size() - 1, -1, -1):
			var existing := _pops[i]
			if existing.target_id != tid or existing.life_id != life_id:
				continue
			if (not existing.lethal and existing.merge_age < MERGE_WINDOW and existing.age < MAX_MERGE_AGE
					and (lethal or camera.is_position_in_frustum(existing.point))):
				pop = existing
			break
	var is_new := pop == null
	if is_new:
		pop = _acquire_number(lethal)
		if pop == null:
			return
		pop.target_id = tid
		pop.life_id = life_id
		pop.point = point
		pop.total = 0
		pop.hits = 0
		pop.age = 0.0
		pop.merge_age = 0.0
		var fan_x: float = FAN_X[_fan_index % FAN_X.size()]
		_fan_index += 1
		var dir := 1.0 if fan_x >= 0.0 else -1.0
		pop.spawn_offset = _pick_spawn_offset(camera, point, Vector2(fan_x, -20.0))
		pop.vel = Vector2(dir * randf_range(22.0, 44.0), -148.0)
		pop.tilt = dir * randf_range(0.04, 0.08)
		_pops.append(pop)

	# A burst merges smoothly while fresh; a kill seals the total and triggers a gold finisher pop.
	if lethal:
		pop.point = point
		pop.age = 0.0
		pop.hits = 1
		pop.vel = Vector2(pop.vel.x * 0.45, -172.0)
		pop.tilt = signf(pop.tilt) * 0.09 if pop.tilt != 0.0 else 0.06
		if not is_new:
			pop.spawn_offset = Vector2(pop.spawn_offset.x * 0.5, minf(pop.spawn_offset.y, -24.0))
	else:
		pop.hits += 1
		pop.merge_age = 0.0
		if not is_new:
			# Gently keep an actively climbing total readable without restarting its flight arc.
			pop.age = minf(pop.age, 0.24)
	pop.lethal = lethal
	pop.lifetime = FINISH_LIFE if lethal else LIFE
	pop.pulse_age = 0.0
	pop.total += amount
	pop.text = str(pop.total)
	pop.pixels = 32 if lethal else (25 if pop.total >= 32 else 22)
	pop.peak = 1.44 if lethal else (1.28 if is_new else 1.22)
	var extent := number_font.get_string_size(pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pop.pixels)
	pop.baseline = Vector2(-extent.x * 0.5, number_font.get_ascent(pop.pixels) - extent.y * 0.5)
	pop.half_size = (extent * 0.5 + Vector2.ONE * (OUTLINE + 2)) * 1.15


func _pick_spawn_offset(camera: Camera3D, world_pt: Vector3, base_offset: Vector2) -> Vector2:
	# Nudge once at spawn time only so numbers never teleport or jitter mid-flight.
	var base_screen := camera.unproject_position(world_pt)
	var offset := base_offset
	for attempt in 4:
		var candidate := base_screen + offset
		var crowded := false
		for other in _pops:
			if other.age > 0.28 or not camera.is_position_in_frustum(other.point):
				continue
			var other_pos := camera.unproject_position(other.point) + other.spawn_offset
			var diff := candidate - other_pos
			if absf(diff.x) < 28.0 and absf(diff.y) < 20.0:
				crowded = true
				break
		if not crowded:
			return offset
		var side := 1.0 if (attempt % 2) == 0 else -1.0
		offset += Vector2(side * 20.0, -14.0)
	return offset


func _acquire_number(lethal: bool) -> DamagePop:
	if not _free.is_empty():
		return _free.pop_back()
	# Recycle the oldest normal first. Only another kill can replace a finisher.
	var oldest := -1
	for i in _pops.size():
		var candidate := _pops[i]
		if candidate.lethal and not lethal:
			continue
		if oldest == -1 or (not candidate.lethal and _pops[oldest].lethal):
			oldest = i
		elif candidate.lethal == _pops[oldest].lethal and candidate.age > _pops[oldest].age:
			oldest = i
	if oldest == -1:
		return null
	return _pops.pop_at(oldest)


func _process(delta: float) -> void:
	_stale_locks.clear()
	for key in _locks:
		var slot: LockSlot = _locks[key]
		if not is_instance_valid(slot.target) or not slot.target.is_inside_tree() or not slot.target.is_targetable():
			_stale_locks.append(key)
			continue
		slot.spread = move_toward(slot.spread, 0.0, delta * 7.5)
		slot.pulse = move_toward(slot.pulse, 0.0, delta * 14.0)
	for key in _stale_locks:
		_locks.erase(key)

	for i in range(_pops.size() - 1, -1, -1):
		var pop := _pops[i]
		pop.age += delta
		pop.merge_age += delta
		pop.pulse_age += delta
		if pop.age >= pop.lifetime:
			_free.append(pop)
			_pops.remove_at(i)

	var active := not _locks.is_empty() or not _pops.is_empty()
	if active or _needs_clear:
		_needs_clear = active
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	# Match the camera pose used by unproject_position on this render frame.
	var view := camera.get_camera_transform()
	_drawn_targets.clear()
	# Draw primary lock first so wing locks don't double-draw on the same target.
	for pass_index in 2:
		for key in _locks:
			var slot: LockSlot = _locks[key]
			if (
				slot.primary != (pass_index == 0)
				or not is_instance_valid(slot.target)
				or not slot.target.is_inside_tree()
				or not slot.target.is_targetable()
			):
				continue
			if slot.target in _drawn_targets:
				continue
			var point := slot.target.get_global_transform_interpolated().origin
			if (view.origin - point).dot(view.basis.z) >= camera.near:
				var any_solution := slot.has_solution or _target_has_any_solution(slot.target)
				_draw_lock(camera, slot, point, view.basis.x, any_solution)
				_drawn_targets.append(slot.target)
	var viewport_rect := get_viewport_rect()
	var safe := viewport_rect.grow(-MARGIN)
	var count := 0
	# Paint normal hits first and gold kills last so finishers always read cleanly on top.
	for pass_index in 2:
		for i in range(_pops.size() - 1, -1, -1):
			var pop := _pops[i]
			if pop.lethal != (pass_index == 0):
				continue
			var depth := (view.origin - pop.point).dot(view.basis.z)
			if depth < camera.near or depth > camera.far:
				continue
			var anchor := camera.unproject_position(pop.point)
			if not viewport_rect.has_point(anchor):
				continue
			pop.draw_pos = _sample_number_pos(pop, anchor, safe)
			_placed[count] = pop
			count += 1
	for i in range(count - 1, -1, -1):
		_draw_number(_placed[i])
	draw_set_transform(Vector2.ZERO)


func _target_has_any_solution(target: CombatTarget) -> bool:
	for key in _locks:
		var slot: LockSlot = _locks[key]
		if slot.target == target and slot.has_solution:
			return true
	return false


func _draw_lock(
	camera: Camera3D, slot: LockSlot, point: Vector3, view_right: Vector3, has_solution: bool
) -> void:
	var target := slot.target
	var center := camera.unproject_position(point)
	var edge := camera.unproject_position(point + view_right * target.lock_radius)
	var radius := clampf(center.distance_to(edge) + 5.0, 15.0, 42.0)
	var outer := radius + 10.0 * slot.spread * slot.spread + (0.0 if has_solution else 4.0)
	var base_lock := LOCK if slot.primary else WING_LOCK
	var tint := base_lock.lerp(Color.WHITE, slot.pulse) if has_solution else SEARCH
	var arm := 7.0 if slot.primary else 5.0
	for corner: Vector2 in CORNERS:
		var tip: Vector2 = center + corner * outer
		var bracket := PackedVector2Array([tip - Vector2(corner.x * arm, 0), tip, tip - Vector2(0, corner.y * arm)])
		draw_polyline(bracket, INK, 4.0 if slot.primary else 3.0)
		draw_polyline(bracket, tint, 2.0 if slot.primary else 1.5)
	var bar_w := 40.0 if slot.primary else 30.0
	var left := center + Vector2(-bar_w * 0.5, radius + 7.0)
	draw_rect(Rect2(left - Vector2.ONE, Vector2(bar_w + 2.0, 5.0)), INK)
	draw_rect(Rect2(left, Vector2(bar_w * float(target.health) / float(maxi(target.max_health, 1)), 3.0)), tint)


func _sample_number_pos(pop: DamagePop, anchor: Vector2, safe: Rect2) -> Vector2:
	# Smooth damped horizontal fan + crisp upward pop that settles near its readable apex.
	var age := pop.age
	var drag := 4.8
	var dx := pop.vel.x * (1.0 - exp(-drag * age)) / drag
	var gravity := 190.0 if pop.lethal else 225.0
	var dy := pop.vel.y * age + 0.5 * gravity * age * age
	var pos := anchor + pop.spawn_offset + Vector2(dx, dy)
	var lower := safe.position + pop.half_size
	var upper := safe.end - pop.half_size
	return pos.clamp(lower, upper)


func _draw_number(pop: DamagePop) -> void:
	var t := clampf(pop.age / maxf(pop.lifetime, 0.001), 0.0, 1.0)
	var pulse := pop.pulse_age
	var rest_scale := 1.06 if pop.lethal else 1.0
	var size: float
	if pop.hits <= 1 or pop.lethal:
		# Snappy pop-in from small -> overshoot -> settle cleanly upright.
		if pulse < 0.065:
			var u := pulse / 0.065
			size = lerpf(0.42, pop.peak, 1.0 - (1.0 - u) * (1.0 - u))
		else:
			size = lerpf(pop.peak, rest_scale, smoothstep(0.065, 0.175, pulse))
	else:
		# Rhythmic micro-kick when additional damage merges into an active climbing total.
		if pulse < 0.045:
			size = lerpf(1.0, pop.peak, pulse / 0.045)
		else:
			size = lerpf(pop.peak, 1.0, smoothstep(0.045, 0.145, pulse))

	# Gentle scale taper and alpha dissolve during exit.
	var exit_t := smoothstep(0.68, 1.0, t)
	size *= lerpf(1.0, 0.84, exit_t)
	var opacity := 1.0 - exit_t

	# Brief crisp impact tilt that relaxes straight to 0 rad at the readable apex.
	var angle := pop.tilt * (1.0 - smoothstep(0.0, 0.22, pulse))

	# Brief frame-0 white flash into warm cream / amber-cream / ordnance gold.
	var base_fill: Color
	if pop.lethal:
		base_fill = Color(1.0, 0.78, 0.12)
	elif pop.total >= 40:
		base_fill = Color(1.0, 0.88, 0.50)
	else:
		base_fill = Color(1.0, 0.97, 0.86)
	var flash := 1.0 - smoothstep(0.0, 0.065, pulse)
	var fill := base_fill.lerp(Color.WHITE, flash * 0.85)

	draw_set_transform(pop.draw_pos, angle, Vector2.ONE * size)
	draw_string(number_font, pop.baseline + Vector2(1.5, 2.0), pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			pop.pixels, Color(SHADOW, opacity * SHADOW.a))
	draw_string_outline(number_font, pop.baseline, pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			pop.pixels, OUTLINE, Color(INK, opacity))
	draw_string(number_font, pop.baseline, pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			pop.pixels, Color(fill, opacity))
