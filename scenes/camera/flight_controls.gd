extends VBoxContainer

enum Display { COMPACT, DETAIL, OFF }
enum BenchState { IDLE, WARMUP, MEASURING }

const SAMPLE_US := 250000
const WARMUP_US := 1500000
const TEST_US := 10000000
const DRONE_SCENE := preload("res://scenes/combat/test_drone.tscn")

var _body: CharacterBody3D
var _targeting: TargetingSystem
var _mode: int = Display.COMPACT
var _sample_start := 0
var _frames := 0

var _bench_state: BenchState = BenchState.IDLE
var _combat_bench := false
var _bench_drone_count := 36
var _phase_start := 0
var _test_frames := 0
var _last_frame := 0
var _frame_times_us := PackedInt64Array()
var _peak_speed := 0.0
var _peak_draws := 0
var _bench_root: Node3D
var _bench_hurtboxes: Array[CombatTarget] = []
var _suspended_targets: Array[Dictionary] = []

@onready var _live: Label = $Strip/Body/Row/Live
@onready var _details: Label = $Strip/Body/Details
@onready var _result: Label = $Strip/Body/Result
var _spawn_shape_query := PhysicsShapeQueryParameters3D.new()
var _spawn_ray_query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	set_process(false)
	var probe := SphereShape3D.new()
	probe.radius = 1.6
	_spawn_shape_query.shape = probe
	_spawn_shape_query.collision_mask = 1
	_spawn_shape_query.collide_with_bodies = true
	_spawn_shape_query.collide_with_areas = false
	_spawn_ray_query.collision_mask = 1
	_spawn_ray_query.collide_with_bodies = true
	_spawn_ray_query.collide_with_areas = false
	if OS.is_debug_build():
		Input.joy_connection_changed.connect(_refresh_pad.unbind(2))


func bind_flight(body: CharacterBody3D) -> void:
	_body = body
	_targeting = body.get_node_or_null(^"TargetingSystem") as TargetingSystem
	_refresh_pad()
	_update_layout()


func stop() -> void:
	_end_combat_isolation()
	set_process(false)
	hide()
	_body = null
	_targeting = null
	_bench_state = BenchState.IDLE
	_combat_bench = false
	_result.hide()


func _refresh_pad() -> void:
	var connected := not Input.get_connected_joypads().is_empty()
	$Guide/Stack/Header/Status.text = "Pad connected" if connected else "No gamepad"


func toggle_guide() -> void:
	$Guide.visible = not $Guide.visible
	_update_layout()


func cycle_stats() -> void:
	if _bench_state != BenchState.IDLE:
		return
	_result.hide()
	_mode = (_mode + 1) % Display.size()
	_update_layout()


func _update_layout() -> void:
	var enabled := _mode != Display.OFF
	$Strip.visible = enabled
	_details.visible = _mode == Display.DETAIL
	visible = enabled or $Guide.visible
	if enabled and not is_processing():
		_sample_start = Time.get_ticks_usec()
		_frames = 0
		_live.text = "– FPS"
	set_process(enabled)


func start_test() -> void:
	if not OS.is_debug_build() or _bench_state != BenchState.IDLE:
		return
	_combat_bench = false
	_bench_state = BenchState.MEASURING
	_phase_start = -1
	_reset_measurement_accumulators()
	_mode = Display.COMPACT
	$Guide.hide()
	_result.text = "Flight test   10 s"
	_result.show()
	_update_layout()


func start_combat_benchmark(drone_count: int = 36) -> void:
	if not OS.is_debug_build() or not is_instance_valid(_body) or _bench_state != BenchState.IDLE:
		return
	_combat_bench = true
	_bench_drone_count = clampi(drone_count, 1, 400)
	_bench_state = BenchState.WARMUP
	_phase_start = -1
	_reset_measurement_accumulators()
	_suspend_permanent_targets()
	_spawn_bench_drones(_bench_drone_count)
	_mode = Display.COMPACT
	$Guide.hide()
	_result.text = "Combat bench (%d)   Warm-up" % _bench_drone_count
	_result.show()
	_update_layout()


func _reset_measurement_accumulators() -> void:
	_test_frames = 0
	# Reserve once per session. Only the populated prefix belongs to this measurement.
	if _frame_times_us.is_empty():
		_frame_times_us.resize(4096)
	_peak_speed = 0.0
	_peak_draws = 0
	if _targeting != null:
		_targeting.reset_stats()
	var vfx := get_tree().get_first_node_in_group(&"combat_vfx")
	if vfx != null and vfx.has_method(&"reset_pool_stats"):
		vfx.reset_pool_stats()
	var aftermath := get_tree().get_first_node_in_group(&"battle_aftermath")
	if aftermath != null and aftermath.has_method(&"reset_pool_stats"):
		aftermath.reset_pool_stats()


func _suspend_permanent_targets() -> void:
	_suspended_targets.clear()
	for node in get_tree().get_nodes_in_group(&"gun_targets"):
		var target := node as CombatTarget
		if target == null:
			continue
		var visual_owner: Node3D = target
		if target.get_parent() is Node3D and target.name == &"Hurtbox":
			visual_owner = target.get_parent() as Node3D
		var respawn: Timer = visual_owner.get_node_or_null(^"Respawn") as Timer
		var was_paused := respawn.paused if respawn != null else false
		if respawn != null:
			respawn.paused = true
		_suspended_targets.append({
			"target": target,
			"was_targetable": target.is_targetable(),
			"visual_owner": visual_owner,
			"was_visible": visual_owner.visible,
			"respawn": respawn,
			"was_paused": was_paused,
		})
		target.set_targetable(false)
		visual_owner.hide()
	_release_hardpoint_locks()


func _restore_permanent_targets() -> void:
	for entry in _suspended_targets:
		var target: CombatTarget = entry["target"]
		var visual_owner: Node3D = entry["visual_owner"]
		var respawn: Timer = entry["respawn"]
		if is_instance_valid(respawn):
			respawn.paused = bool(entry["was_paused"])
		if is_instance_valid(visual_owner):
			visual_owner.visible = bool(entry["was_visible"])
		if is_instance_valid(target):
			target.set_targetable(bool(entry["was_targetable"]) and target.health > 0)
	_suspended_targets.clear()
	_release_hardpoint_locks()


func _release_hardpoint_locks() -> void:
	if _targeting != null:
		_targeting.clear_all_claims()
	if is_instance_valid(_body):
		for child in _body.find_children("*", "Node3D", true, false):
			if child is WeaponHardpoint:
				(child as WeaponHardpoint).release_target()
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	if fb != null and fb.has_method(&"clear_locks"):
		fb.clear_locks()


func _spawn_bench_drones(count: int) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	_bench_root = Node3D.new()
	_bench_root.name = "BenchmarkDrones"
	parent.add_child(_bench_root)
	var origin := _body.global_position
	var fwd := -_body.global_basis.z
	var right := _body.global_basis.x
	var space := _body.get_world_3d().direct_space_state
	var ring_count := 4 if count >= 100 else 3
	for i in count:
		var drone := DRONE_SCENE.instantiate()
		var ring := i % ring_count
		var ring_slot := i / ring_count
		var slots_in_ring := maxi(1, ceili(float(count) / float(ring_count)))
		var frac := float(ring_slot) / float(maxi(slots_in_ring - 1, 1)) if slots_in_ring > 1 else 0.5
		# Spread drones deterministically across the forward engagement hemisphere within reach & pitch limits.
		var base_angle := lerpf(-1.42, 1.42, frac)
		var base_dist := 20.0 + float(ring) * (32.0 / float(ring_count))
		var fig_eight := (i % 2) == 0
		var phase := float(i) * 0.53
		var base_patrol := 5.0 + float(ring) * 2.2
		var bob := 1.6
		var band_offset := (float(ring) - float(ring_count - 1) * 0.5) * 3.0 + (1.4 if (i % 2) == 0 else -1.4)
		var placement := _find_valid_drone_placement(
			space, origin, fwd, right, base_angle, base_dist, band_offset, base_patrol, bob, fig_eight, phase
		)
		drone.position = placement["anchor"]
		drone.set(&"patrol_radius", placement["patrol_radius"])
		drone.set(&"angular_speed", 0.85 + float(ring) * 0.2)
		drone.set(&"figure_eight", fig_eight)
		drone.set(&"bob_height", bob)
		drone.set(&"start_phase", phase)
		drone.set(&"max_health", 72)
		drone.set(&"benchmark_mode", true)
		_bench_root.add_child(drone)
		_bench_hurtboxes.append(drone.get_node(^"Hurtbox") as CombatTarget)
	if _targeting != null:
		_targeting.refresh_candidates()


func _find_valid_drone_placement(
	space: PhysicsDirectSpaceState3D,
	origin: Vector3,
	fwd: Vector3,
	right: Vector3,
	base_angle: float,
	base_dist: float,
	band_offset: float,
	base_patrol: float,
	bob: float,
	figure_eight: bool,
	start_phase: float
) -> Dictionary:
	# Deterministic bounded search: nominal slot, mild lateral/distance shifts, altitude lifts, then tighter patrol.
	const ATTEMPTS := [
		Vector4(0.0, 0.0, 0.0, 1.0),
		Vector4(0.18, 4.0, 3.0, 1.0),
		Vector4(-0.18, 4.0, 3.0, 1.0),
		Vector4(0.0, -5.0, 6.0, 0.75),
		Vector4(0.32, 8.0, 8.0, 0.75),
		Vector4(-0.32, 8.0, 8.0, 0.75),
		Vector4(0.0, 0.0, 12.0, 0.45),
	]
	const ARENA_LIMIT := 468.0
	const MIN_PITCH_TAN := -1.428148 # tan(-55 deg), comfortably inside -70/-75 deg weapon pitch limits.
	const MAX_PITCH_TAN := 0.324920  # tan(+18 deg), comfortably inside +25 deg weapon pitch limits.

	var fallback_anchor := origin + fwd * 24.0
	fallback_anchor.y = clampf(origin.y, 6.0, 68.0)

	for attempt: Vector4 in ATTEMPTS:
		var ang := clampf(base_angle + attempt.x, -1.5, 1.5)
		var dist := clampf(base_dist + attempt.y, 16.0, 56.0)
		var patrol := base_patrol * attempt.w
		var dir := fwd * cos(ang) + right * sin(ang)
		var anchor := origin + dir * dist
		anchor.x = clampf(anchor.x, -ARENA_LIMIT, ARENA_LIMIT)
		anchor.z = clampf(anchor.z, -ARENA_LIMIT, ARENA_LIMIT)
		var horiz_dist := Vector2(anchor.x - origin.x, anchor.z - origin.z).length()
		var min_y := maxf(4.5 + bob, origin.y + horiz_dist * MIN_PITCH_TAN)
		var max_y := minf(70.0 - bob, origin.y + horiz_dist * MAX_PITCH_TAN)
		if min_y > max_y:
			min_y = max_y
		anchor.y = clampf(origin.y + band_offset + attempt.z, min_y, max_y)
		if _is_drone_orbit_clear(space, origin, anchor, patrol, bob, figure_eight, start_phase):
			return {"anchor": anchor, "patrol_radius": patrol}

	# Final deterministic roof-cleared fallback so the requested drone population is always preserved.
	var fallback_dir := fwd * cos(base_angle) + right * sin(base_angle)
	fallback_anchor = origin + fallback_dir * clampf(base_dist, 18.0, 52.0)
	fallback_anchor.x = clampf(fallback_anchor.x, -ARENA_LIMIT, ARENA_LIMIT)
	fallback_anchor.z = clampf(fallback_anchor.z, -ARENA_LIMIT, ARENA_LIMIT)
	_spawn_ray_query.from = Vector3(fallback_anchor.x, 90.0, fallback_anchor.z)
	_spawn_ray_query.to = Vector3(fallback_anchor.x, -2.0, fallback_anchor.z)
	var roof := space.intersect_ray(_spawn_ray_query)
	var surface_y: float = roof.position.y if not roof.is_empty() else 0.0
	fallback_anchor.y = clampf(maxf(surface_y + 4.5 + bob, origin.y), 5.0 + bob, 72.0 - bob)
	var safe_patrol := 2.5 if _is_drone_orbit_clear(space, origin, fallback_anchor, 2.5, bob, figure_eight, start_phase) else 0.0
	return {"anchor": fallback_anchor, "patrol_radius": safe_patrol}


func _is_drone_orbit_clear(
	space: PhysicsDirectSpaceState3D,
	heli_origin: Vector3,
	anchor: Vector3,
	patrol_radius: float,
	bob: float,
	figure_eight: bool,
	start_phase: float
) -> bool:
	const MIN_HELI_DIST_SQ := 100.0 # Keep at least 10 m clear of the helicopter at spawn.
	if not _is_point_clear(space, heli_origin, anchor, MIN_HELI_DIST_SQ):
		return false
	if patrol_radius <= 0.01:
		return true
	# Sample 6 points around the full patrol period (TAU * 2.0 in test_drone.gd) including start_phase.
	for step in 6:
		var p := fmod(start_phase + (TAU * 2.0) * (float(step) / 6.0), TAU * 2.0)
		var x := cos(p) * patrol_radius
		var z := sin(p * (2.0 if figure_eight else 1.0)) * patrol_radius * (0.62 if figure_eight else 1.0)
		var y := sin(p * 1.5) * bob
		var sample := anchor + Vector3(x, y, z)
		if not _is_point_clear(space, heli_origin, sample, MIN_HELI_DIST_SQ):
			return false
	return true


func _is_point_clear(
	space: PhysicsDirectSpaceState3D, heli_origin: Vector3, point: Vector3, min_heli_dist_sq: float
) -> bool:
	if point.y < 3.2 or absf(point.x) > 480.0 or absf(point.z) > 480.0:
		return false
	if point.distance_squared_to(heli_origin) < min_heli_dist_sq:
		return false
	_spawn_shape_query.transform = Transform3D(Basis.IDENTITY, point)
	return space.intersect_shape(_spawn_shape_query, 1).is_empty()


func _active_drone_count() -> int:
	var count := 0
	for hurtbox in _bench_hurtboxes:
		if is_instance_valid(hurtbox) and hurtbox.is_inside_tree() and hurtbox.health > 0:
			count += 1
	return count


func _candidate_count() -> int:
	if not is_instance_valid(_bench_root) or not is_instance_valid(_targeting):
		return 0
	return _targeting.active_candidate_count(_bench_root)


func _end_combat_isolation() -> void:
	# Release all weapon locks and feedback references BEFORE detaching benchmark drones from the tree.
	_release_hardpoint_locks()
	_bench_hurtboxes.clear()
	if is_instance_valid(_bench_root):
		if _bench_root.get_parent() != null:
			_bench_root.get_parent().remove_child(_bench_root)
		_bench_root.queue_free()
	_bench_root = null
	if not _suspended_targets.is_empty():
		_restore_permanent_targets()
	if _targeting != null:
		_targeting.refresh_candidates()


func _process(_delta: float) -> void:
	if not is_instance_valid(_body):
		stop()
		return
	# Measure elapsed wall time, independent of game time scale and physics ticks.
	var now := Time.get_ticks_usec()
	_frames += 1
	var elapsed := now - _sample_start

	if _bench_state == BenchState.WARMUP:
		if _phase_start == -1:
			_phase_start = now
		elif now - _phase_start >= WARMUP_US:
			_bench_state = BenchState.MEASURING
			_phase_start = now
			_last_frame = now
			_reset_measurement_accumulators()
			_result.text = "Combat bench (%d)   10 s" % _bench_drone_count
	elif _bench_state == BenchState.MEASURING:
		if _phase_start == -1:
			_phase_start = now
			_last_frame = now
		else:
			_record_frame(now, elapsed >= SAMPLE_US)

	if elapsed < SAMPLE_US:
		return
	var ms := elapsed / (1000.0 * _frames)
	_live.text = "%.0f FPS   %.1f ms" % [1000.0 / ms, ms]
	_sample_start = now
	_frames = 0
	if _details.visible:
		var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var memory := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		_details.text = "Speed %5.1f m/s    Alt %5.1f m\nDraws %5d        Mem %5.1f MiB" % [
			_horizontal_speed(), _body.global_position.y, calls, memory
		]


func _horizontal_speed() -> float:
	return Vector2(_body.velocity.x, _body.velocity.z).length()


func _record_frame(now: int, refresh: bool) -> void:
	if _test_frames == _frame_times_us.size():
		_frame_times_us.resize(_test_frames * 2)
	_frame_times_us[_test_frames] = now - _last_frame
	_test_frames += 1
	_last_frame = now
	_peak_speed = maxf(_peak_speed, _horizontal_speed())
	_peak_draws = maxi(_peak_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	var duration := now - _phase_start
	if duration >= TEST_US:
		var pacing := _pacing_summary(duration)
		if _combat_bench:
			_finish_combat_benchmark(pacing, duration / 1000000.0)
		else:
			_result.text = pacing + "\nPeak speed %.1f m/s" % _peak_speed
			print("[FlightTest] ", _result.text.replace("\n", " | "))
		_bench_state = BenchState.IDLE
		_combat_bench = false
	elif refresh:
		var secs := ceili(float(TEST_US - duration) / 1000000.0)
		if _combat_bench:
			_result.text = "Combat bench   %d selected   %d s\nActive drones %d   Target candidates %d" % [
				_bench_drone_count, secs, _active_drone_count(), _candidate_count()
			]
		else:
			_result.text = "Flight test   %d s" % secs


func _pacing_summary(duration_us: int) -> String:
	if _test_frames <= 0 or _frame_times_us.is_empty():
		return "Avg 0.0 FPS   1% low 0.0 FPS\nAvg 0.00 ms   P99 0.00 ms   Worst 0.00 ms"
	# Sort once, after the timed interval. P99 is the nearest-rank frame duration.
	var count := mini(_test_frames, _frame_times_us.size())
	var samples := _frame_times_us.slice(0, count)
	samples.sort()
	var p99_idx := clampi(ceili(count * 0.99) - 1, 0, count - 1)
	var p99_us := samples[p99_idx]
	var slow_count := clampi(ceili(count * 0.01), 1, count)
	var slow_us := 0
	for i in range(count - slow_count, count):
		slow_us += maxi(samples[i], 0)
	# Convert the mean duration of the slowest 1% to FPS, independently of P99.
	var low_fps := (1000000.0 * slow_count / float(slow_us)) if slow_us > 0 else 0.0
	var avg_us := float(maxi(duration_us, 0)) / float(count)
	var avg_fps := (1000000.0 / avg_us) if avg_us > 0.0 else 0.0
	return "Avg %.1f FPS   1%% low %.1f FPS\nAvg %.2f ms   P99 %.2f ms   Worst %.2f ms" % [
		avg_fps, low_fps, avg_us / 1000.0, p99_us / 1000.0, samples[count - 1] / 1000.0
	]


func _finish_combat_benchmark(pacing: String, duration_s: float) -> void:
	var safe_duration_s := maxf(duration_s, 0.001)
	var shots := _targeting.shots_fired if _targeting != null else 0
	var kills := _targeting.kills if _targeting != null else 0
	var scan_ms := _targeting.average_scan_ms() if _targeting != null else 0.0
	var checks_per_s := float(_targeting.visibility_checks) / safe_duration_s if _targeting != null else 0.0
	var rays_per_s := float(_targeting.visibility_raycasts) / safe_duration_s if _targeting != null else 0.0

	var pool_line := "VFX n/a"
	var vfx := get_tree().get_first_node_in_group(&"combat_vfx")
	var aftermath := get_tree().get_first_node_in_group(&"battle_aftermath")
	if vfx != null and vfx.has_method(&"get_pool_stats"):
		var vs: Dictionary = vfx.get_pool_stats()
		var ex_total: int = int(vs["tracers_exhaust"]) + int(vs["flashes_exhaust"]) + int(vs["rings_exhaust"]) + int(vs["sparks_exhaust"])
		var aftermath_line := ""
		if aftermath != null and aftermath.has_method(&"get_pool_stats"):
			var as_: Dictionary = aftermath.get_pool_stats()
			ex_total += int(as_["blasts_exhaust"]) + int(as_["scorches_exhaust"])
			aftermath_line = "Blasts %d/%d  Scorches %d/%d  " % [
				int(as_["blasts_peak"]), int(as_["blasts_cap"]),
				int(as_["scorches_peak"]), int(as_["scorches_cap"])
			]
		pool_line = "VFX peak/cap  Tracers %d/%d  Flashes %d/%d  Rings %d/%d\n%sExhaustions %d" % [
			int(vs["tracers_peak"]), int(vs["tracers_cap"]),
			int(vs["flashes_peak"]), int(vs["flashes_cap"]),
			int(vs["rings_peak"]), int(vs["rings_cap"]),
			aftermath_line, ex_total
		]

	# Snapshot the isolated population and the last scan before restoring practice targets.
	_result.text = (
		"Combat bench   Selected drones %d   Peak draws %d\n"
		+ "Active drones %d   Target candidates %d\n"
		+ "%s\n"
		+ "Shots fired %d   Confirmed kills %d   Avg scan %.3f ms\n"
		+ "Visibility checks/s %.1f   Visibility rays/s %.1f\n%s"
	) % [
		_bench_drone_count, _peak_draws, _active_drone_count(), _candidate_count(),
		pacing, shots, kills, scan_ms, checks_per_s, rays_per_s, pool_line
	]
	print("[CombatBench] ", _result.text.replace("\n", " | "))
	_end_combat_isolation()
