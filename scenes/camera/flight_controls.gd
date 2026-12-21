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
var _worst_us := 0
var _peak_speed := 0.0
var _peak_draws := 0
var _bench_root: Node3D
var _bench_hurtboxes: Array[CombatTarget] = []
var _suspended_targets: Array[Dictionary] = []

@onready var _live: Label = $Strip/Body/Row/Live
@onready var _details: Label = $Strip/Body/Details
@onready var _result: Label = $Strip/Body/Result


func _ready() -> void:
	set_process(false)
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
	_worst_us = 0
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
		for child in _body.find_children("*", "WeaponHardpoint", true, false):
			if child.has_method(&"release_target"):
				child.release_target()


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
	var ring_count := 4 if count >= 100 else 3
	for i in count:
		var drone := DRONE_SCENE.instantiate()
		var ring := i % ring_count
		var ring_slot := i / ring_count
		var slots_in_ring := maxi(1, ceili(float(count) / float(ring_count)))
		var frac := float(ring_slot) / float(maxi(slots_in_ring - 1, 1)) if slots_in_ring > 1 else 0.5
		# Spread drones across the forward combat hemisphere within weapon reach.
		var angle := lerpf(-1.45, 1.45, frac)
		var dist := 19.0 + float(ring) * (34.0 / float(ring_count))
		var pos := origin + (fwd * cos(angle) + right * sin(angle)) * dist
		pos.y = clampf(6.0 + float(ring) * 3.8 + float(i % 2) * 2.2, 5.0, 24.0)
		drone.position = pos
		drone.set(&"patrol_radius", 5.0 + float(ring) * 2.5)
		drone.set(&"angular_speed", 0.85 + float(ring) * 0.2)
		drone.set(&"figure_eight", (i % 2) == 0)
		drone.set(&"start_phase", float(i) * 0.53)
		drone.set(&"max_health", 72)
		drone.set(&"benchmark_mode", true)
		_bench_root.add_child(drone)
		_bench_hurtboxes.append(drone.get_node(^"Hurtbox") as CombatTarget)
	if _targeting != null:
		_targeting.refresh_candidates()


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
	_test_frames += 1
	_worst_us = maxi(_worst_us, now - _last_frame)
	_last_frame = now
	_peak_speed = maxf(_peak_speed, _horizontal_speed())
	_peak_draws = maxi(_peak_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	var duration := now - _phase_start
	if duration >= TEST_US:
		var duration_s := float(duration) / 1000000.0
		var avg_fps := float(_test_frames) / duration_s
		var worst_ms := float(_worst_us) / 1000.0
		if _combat_bench:
			_finish_combat_benchmark(avg_fps, worst_ms, duration_s)
		else:
			_result.text = "Avg %.1f FPS   Worst %.1f ms\nPeak speed %.1f m/s" % [
				avg_fps, worst_ms, _peak_speed
			]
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


func _finish_combat_benchmark(avg_fps: float, worst_ms: float, duration_s: float) -> void:
	var shots := _targeting.shots_fired if _targeting != null else 0
	var kills := _targeting.kills if _targeting != null else 0
	var scan_ms := _targeting.average_scan_ms() if _targeting != null else 0.0
	var checks_per_s := float(_targeting.visibility_checks) / duration_s if _targeting != null else 0.0
	var rays_per_s := float(_targeting.visibility_raycasts) / duration_s if _targeting != null else 0.0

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
		"Combat bench   Selected drones %d\n"
		+ "Active drones %d   Target candidates %d\n"
		+ "Avg %.1f FPS   Worst %.1f ms   Peak draws %d\n"
		+ "Shots fired %d   Confirmed kills %d   Avg scan %.3f ms\n"
		+ "Visibility checks/s %.1f   Visibility rays/s %.1f\n%s"
	) % [
		_bench_drone_count, _active_drone_count(), _candidate_count(),
		avg_fps, worst_ms, _peak_draws, shots, kills, scan_ms, checks_per_s, rays_per_s, pool_line
	]
	print("[CombatBench] ", _result.text.replace("\n", " | "))
	_end_combat_isolation()
