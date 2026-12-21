extends Node3D

const ClearanceSweep := preload("res://scenes/camera/camera_clearance_sweep.gd")
const FOCUS_EPSILON := 0.001

const Preset := preload("res://resources/camera/camera_preset.gd")

enum CameraPreset { NUCLEAR_STRIKE_ORIGINAL, HYBRID_DYNAMIC }

@export_group("Camera Presets")
@export var default_camera_preset := CameraPreset.NUCLEAR_STRIKE_ORIGINAL
@export var nuclear_strike_original: Preset = preload("res://resources/camera/nuclear_strike_original.tres")
@export var hybrid_dynamic: Preset = preload("res://resources/camera/hybrid_dynamic.tres")

## Time to blend views. Zero applies the selected view on the next physics tick.
@export_range(0.0, 2.0, 0.01, "suffix:s") var preset_transition_duration := 0.35
@export var show_camera_preset_indicator := true
## Keep Nuclear Strike centered on the physical marker without prediction or lag.
@export var lock_nuclear_follow := true
## Return to the tail after manual orbit. Disable to keep the chosen angle.
@export var stay_behind := true

@export_group("Shared Camera Shake")
@export_range(0.0, 2.0, 0.01, "suffix:m") var shake_on_jink := 0.1
@export_range(0.0, 1.0, 0.01, "suffix:m") var shake_on_impact := 0.075
@export_range(0.0, 0.5, 0.005, "suffix:m") var shake_on_kill := 0.04
## Shake amplitude removed per second.
@export_range(0.1, 10.0, 0.1, "suffix:m/s") var shake_decay := 0.6
## Subtle transient vertical lag during sudden climbs and dives. Zero at steady hover.
@export_range(0.0, 2.0, 0.05, "suffix:m") var max_vertical_lag := 0.85
@export_range(2.0, 30.0, 0.5, "suffix:1/s") var vertical_lag_response := 11.0
@export_group("Shared Camera Controls")
## Horizontal rotation per screen pixel of captured relative mouse motion.
@export_range(0.0001, 0.02, 0.0001, "suffix:rad/px") var mouse_sensitivity := 0.0025
@export_range(0.0, 6.0, 0.01, "suffix:rad/s") var key_turn_rate := 1.8
@export_range(0.0, 6.0, 0.01, "suffix:rad/s") var stick_turn_rate := 1.8
@export_range(0.0, 3.0, 0.05, "suffix:s") var orbit_hold_time := 0.75
@export_range(0.1, 20.0, 0.1, "suffix:1/s") var return_response := 5.0
@export_group("Shared Camera Obstruction")
## Preferred slant range in tight spaces. The live clearance sweep can shorten it.
@export_range(0.0, 50.0, 0.1, "suffix:m") var preferred_min_distance := 24.0
@export_range(0.1, 2.0, 0.01, "suffix:m") var camera_clearance_radius := 0.65
## Predictive sweep horizon for translation and continuous rotation.
@export_range(0.0, 0.5, 0.01, "suffix:s") var obstruction_lookahead := 0.2
@export_range(0.1, 20.0, 0.1, "suffix:1/s") var obstruction_recovery_response := 6.0

## Read in the flight controller's physics update. Yaw is latched before node physics runs.
var movement_yaw: float:
	get:
		return _yaw

var active_preset := CameraPreset.NUCLEAR_STRIKE_ORIGINAL
var _settings := Preset.new()
var _blend := 0.0
var _blend_start := 0.0
var _transition_progress := 1.0
var _distance_speed := 0.0
var _fov_speed := 0.0

var _target: Node3D
var _helicopter: CharacterBody3D
var _normal_max_speed := 1.0
var _sweep := ClearanceSweep.new()
var _yaw := 0.0
var _held_input_yaw := 0.0
var _holding_direction := false
var _orbit_hold := 0.0
var _returning := false
var _yaw_rate := 0.0
var _mouse_pixels := 0.0
var _discard_capture_motion := false
var _owns_mouse_capture := false
var _previous_body_position := Vector3.ZERO
var _smoothed_target := Vector3.ZERO
var _horizontal_distance := 30.0
var _obstruction_fraction := 1.0
var _shake_amplitude := 0.0
var _shake_time := 0.0
var _shake_scale := 1.0
var _rotor_scale := 1.0
var _sway_scale := 0.0
var _sway_phase := 0.0
var _rotor_phase := 0.0
var _vertical_lag := 0.0
var _restore_capture := false
var _test_presets: Array[Preset] = []
var _orbit_defaults: Dictionary[StringName, float] = {}

@onready var _camera: Camera3D = $Camera3D
@onready var _menu := $CameraTestMenu
@onready var _controls := $FlightControls


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	if OS.is_debug_build():
		_menu.test_requested.connect(_controls.start_test)
		_menu.combat_bench_requested.connect(_controls.start_combat_benchmark)
		# Always scale the Inspector values, never a previous slider adjustment.
		for property in [&"mouse_sensitivity", &"stick_turn_rate", &"return_response"]:
			_orbit_defaults[property] = get(property)
		_menu.setup_return_delay(orbit_hold_time)
		_menu.orbit_changed.connect(_change_orbit_control)
		_menu.shake_changed.connect(_set_shake_scale)
		_menu.preset_selected.connect(_select_preset)
		_menu.lock_changed.connect(_set_follow_lock)
		_menu.behind_changed.connect(_set_stay_behind)
		_menu.setting_changed.connect(_change_test_setting)
		_menu.reset_requested.connect(_reset_test_settings)
		_menu.save_requested.connect(_save_test_settings)
		_menu.speed_changed.connect(func(speed: float) -> void: _normal_max_speed = speed)
		_menu.close_requested.connect(_toggle_menu)


## Call after placing the helicopter. Pass the active flight controller's normal speed limit.
func start_tracking(
	target: Node3D, helicopter: CharacterBody3D, normal_max_speed: float, initial_yaw: float
) -> void:
	stop_tracking()
	if nuclear_strike_original == null or hybrid_dynamic == null:
		push_error("HybridCameraRig requires both camera preset resources.")
		return
	active_preset = default_camera_preset
	_normal_max_speed = maxf(normal_max_speed, FOCUS_EPSILON)
	if OS.is_debug_build():
		_controls.bind_flight(helicopter)
		_menu.bind_flight(helicopter)
		_test_presets.assign([nuclear_strike_original.duplicate(), hybrid_dynamic.duplicate()])
		var config: ConfigFile = _menu.load_settings(_test_presets)
		var selected: Variant = config.get_value("camera", "preset", active_preset)
		var locked: Variant = config.get_value("camera", "lock", lock_nuclear_follow)
		var behind: Variant = config.get_value("camera", "behind", stay_behind)
		if selected is int and selected in CameraPreset.values():
			active_preset = selected
		if locked is bool:
			lock_nuclear_follow = locked
		if behind is bool:
			stay_behind = behind
	_transition_progress = 1.0
	_distance_speed = 0.0
	_fov_speed = 0.0
	_apply_blend(float(active_preset))
	_target = target
	_helicopter = helicopter
	_yaw = helicopter.global_rotation.y if stay_behind else wrapf(initial_yaw, -PI, PI)
	_orbit_hold = 0.0
	_returning = false
	_holding_direction = false
	_previous_body_position = helicopter.global_position
	_smoothed_target = target.global_position
	_horizontal_distance = maxf(_settings.base_distance, 1.0)
	_obstruction_fraction = 1.0
	_shake_amplitude = 0.0
	_vertical_lag = 0.0
	_sweep.configure(maxf(camera_clearance_radius, 0.1), helicopter.collision_mask, helicopter.get_rid())
	_camera.fov = _speed_fov(0.0)
	_camera.global_position = _smoothed_target + _orbit_offset(_yaw)
	_apply_pose(Vector3.ZERO, 0.0)
	reset_physics_interpolation()
	_camera.make_current()
	get_tree().physics_frame.connect(_update_movement_yaw)
	get_window().focus_exited.connect(_release_mouse)
	set_physics_process(true)
	set_process_input(true)
	if not OS.has_feature("web") and get_window().has_focus():
		_capture_mouse()


func stop_tracking() -> void:
	if get_tree().physics_frame.is_connected(_update_movement_yaw):
		get_tree().physics_frame.disconnect(_update_movement_yaw)
		get_window().focus_exited.disconnect(_release_mouse)
	_release_mouse()
	_menu.hide()
	_controls.stop()
	$PresetIndicator.hide()
	_yaw_rate = 0.0
	set_physics_process(false)
	set_process_input(false)
	if _camera.is_inside_tree() and _camera.is_current():
		_camera.clear_current(false)
	_target = null
	_helicopter = null


func _exit_tree() -> void:
	stop_tracking()


## Connect the active flight controller's successful jink signal here.
func play_jink_shake() -> void:
	_start_shake(shake_on_jink)


func play_impact_shake(normal_speed: float) -> void:
	_start_shake(shake_on_impact * minf(normal_speed / _normal_max_speed, 1.0))


func play_kill_shake(weight: float = 1.0) -> void:
	_start_shake(shake_on_kill * clampf(weight, 0.3, 2.0))


func _set_shake_scale(value: float, rotor: float, sway: float) -> void:
	_sway_scale = sway
	_rotor_scale = rotor
	_shake_scale = value
	if is_zero_approx(value):
		_shake_amplitude = 0.0


func _start_shake(amplitude: float) -> void:
	# A collision during a jink must not stack with or restart a stronger impulse.
	if is_physics_processing() and _shake_scale > 0.0 and amplitude > _shake_amplitude:
		_shake_amplitude = amplitude
		_shake_time = 0.0


func _input(event: InputEvent) -> void:
	if not get_window().has_focus():
		return
	if OS.is_debug_build() and event.is_action_pressed(&"camera_debug_menu"):
		_toggle_menu()
	elif OS.is_debug_build() and event.is_action_pressed(&"flight_controls_help"):
		_controls.toggle_guide()
	elif OS.is_debug_build() and event.is_action_pressed(&"flight_stats"):
		_controls.cycle_stats()
	elif OS.is_debug_build() and event.is_action_pressed(&"camera_toggle_lock"):
		if active_preset == CameraPreset.NUCLEAR_STRIKE_ORIGINAL:
			_set_follow_lock(not lock_nuclear_follow)
	elif event.is_action_pressed(&"camera_preset_nuclear_strike"):
		_select_preset(CameraPreset.NUCLEAR_STRIKE_ORIGINAL)
	elif event.is_action_pressed(&"camera_preset_hybrid_dynamic"):
		_select_preset(CameraPreset.HYBRID_DYNAMIC)
	elif event.is_action_pressed(&"camera_cycle_preset"):
		if active_preset == CameraPreset.HYBRID_DYNAMIC:
			_select_preset(CameraPreset.NUCLEAR_STRIKE_ORIGINAL)
		else:
			_select_preset(CameraPreset.HYBRID_DYNAMIC)
	elif _menu.visible:
		if event.is_action_pressed(&"ui_cancel"):
			_restore_capture = false
			_toggle_menu()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel") and _owns_mouse_capture:
		_release_mouse()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_capture_mouse()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _owns_mouse_capture:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_release_mouse()
		elif _discard_capture_motion:
			_discard_capture_motion = false
		else:
			_mouse_pixels += event.screen_relative.x


func _toggle_menu() -> void:
	if _menu.visible:
		_menu.hide()
		if _restore_capture and get_window().has_focus():
			_capture_mouse()
		return
	_restore_capture = _owns_mouse_capture
	_release_mouse()
	_menu.show()
	_refresh_menu()


func _refresh_menu() -> void:
	if _menu.visible:
		_menu.refresh(active_preset, lock_nuclear_follow, stay_behind, _test_presets[active_preset])


func _change_orbit_control(property: StringName, value: float) -> void:
	if property == &"orbit_hold_time":
		# Preserve time already waited if the delay changes during a hold.
		if _orbit_hold > 0.0:
			_orbit_hold = maxf(0.0, _orbit_hold + value - orbit_hold_time)
		orbit_hold_time = value
	else:
		set(property, _orbit_defaults[property] * value)


func _change_test_setting(property: StringName, value: float) -> void:
	_test_presets[active_preset].set(property, value)
	_apply_blend(_blend)


func _save_test_settings() -> void:
	_menu.save_settings(_test_presets, active_preset, lock_nuclear_follow, stay_behind)


func _reset_test_settings() -> void:
	_menu.mark_changed()
	var original := active_preset == CameraPreset.NUCLEAR_STRIKE_ORIGINAL
	var source := nuclear_strike_original if original else hybrid_dynamic
	_test_presets[active_preset] = source.duplicate()
	_apply_blend(_blend)
	_refresh_menu()


func _set_stay_behind(enabled: bool) -> void:
	_menu.mark_changed()
	stay_behind = enabled
	_orbit_hold = 0.0
	_returning = enabled
	_mouse_pixels = 0.0
	_holding_direction = false


func _set_follow_lock(enabled: bool) -> void:
	_menu.mark_changed()
	lock_nuclear_follow = enabled
	_refresh_menu()
	_show_indicator()


func _select_preset(preset: CameraPreset) -> void:
	if active_preset == preset:
		return
	if OS.is_debug_build():
		_menu.mark_changed()
	active_preset = preset
	_blend_start = _blend
	_transition_progress = 0.0
	_refresh_menu()
	_show_indicator()


func _show_indicator() -> void:
	if show_camera_preset_indicator:
		if active_preset == CameraPreset.HYBRID_DYNAMIC:
			$PresetIndicator.text = "F2 · HYBRID DYNAMIC"
		else:
			$PresetIndicator.text = "F1 · NUCLEAR · " + ("LOCKED" if lock_nuclear_follow else "SMOOTH")
		$PresetIndicator.show()
		$HideIndicator.start()


func _apply_blend(weight: float) -> void:
	_blend = weight
	var original := nuclear_strike_original if _test_presets.is_empty() else _test_presets[0]
	var dynamic := hybrid_dynamic if _test_presets.is_empty() else _test_presets[1]
	_settings.follow_lag = lerpf(original.follow_lag, dynamic.follow_lag, weight)
	_settings.look_ahead = lerpf(original.look_ahead, dynamic.look_ahead, weight)
	_settings.max_look_ahead = lerpf(original.max_look_ahead, dynamic.max_look_ahead, weight)
	_settings.base_distance = lerpf(original.base_distance, dynamic.base_distance, weight)
	_settings.speed_distance = lerpf(original.speed_distance, dynamic.speed_distance, weight)
	_settings.height_ratio = lerpf(original.height_ratio, dynamic.height_ratio, weight)
	_settings.distance_response = lerpf(original.distance_response, dynamic.distance_response, weight)
	_settings.base_fov = lerpf(original.base_fov, dynamic.base_fov, weight)
	_settings.speed_fov = lerpf(original.speed_fov, dynamic.speed_fov, weight)
	_settings.fov_response = lerpf(original.fov_response, dynamic.fov_response, weight)
	_settings.target_height_offset = lerpf(original.target_height_offset, dynamic.target_height_offset, weight)


func _lead(horizontal_velocity: Vector3) -> Vector3:
	var prediction := horizontal_velocity * maxf(_settings.look_ahead, 0.0)
	return prediction.limit_length(maxf(_settings.max_look_ahead, 0.0))


func _advance_transition(delta: float, horizontal_velocity: Vector3) -> void:
	if _transition_progress >= 1.0:
		return
	var previous_lead := _lead(horizontal_velocity)
	if preset_transition_duration <= 0.0:
		_transition_progress = 1.0
	else:
		_transition_progress = minf(1.0, _transition_progress + delta / preset_transition_duration)
	var weight := smoothstep(0.0, 1.0, _transition_progress)
	_apply_blend(lerpf(_blend_start, float(active_preset), weight))
	# Apply only the change in prediction from switching. Flight lag remains continuous.
	_smoothed_target += _lead(horizontal_velocity) - previous_lead


func _capture_mouse() -> void:
	_mouse_pixels = 0.0
	_discard_capture_motion = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_owns_mouse_capture = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _release_mouse() -> void:
	if _owns_mouse_capture and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_owns_mouse_capture = false
	_mouse_pixels = 0.0


func flight_input_yaw(moving: bool) -> float:
	# A held lateral or reverse command must not turn itself as the camera follows the tail.
	if not stay_behind:
		return _yaw
	if not _holding_direction or _orbit_hold > 0.0:
		_held_input_yaw = _yaw
	_holding_direction = moving
	return _held_input_yaw


func _update_movement_yaw() -> void:
	var delta := get_physics_process_delta_time()
	_orbit_hold = maxf(0.0, _orbit_hold - delta)
	if is_zero_approx(_orbit_hold):
		_orbit_hold = 0.0
	_yaw_rate = 0.0
	if not get_window().has_focus():
		return
	var key_rate := Input.get_axis(&"camera_rotate_right", &"camera_rotate_left") * key_turn_rate
	var stick_rate := Input.get_axis(&"pad_yaw_right", &"pad_yaw_left") * stick_turn_rate
	var angle_step := (key_rate + stick_rate) * delta - _mouse_pixels * mouse_sensitivity
	_mouse_pixels = 0.0
	if is_zero_approx(angle_step):
		return
	if stay_behind:
		_orbit_hold = maxf(orbit_hold_time, delta)
		_returning = true
	_yaw = wrapf(_yaw + angle_step, -PI, PI)
	# Bound extrapolation so a single mouse flick does not predict a second flick.
	_yaw_rate = clampf(angle_step / maxf(delta, FOCUS_EPSILON), -3.6, 3.6)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target) or not is_instance_valid(_helicopter):
		stop_tracking()
		return

	if stay_behind and _orbit_hold <= 0.0:
		var heading := _helicopter.global_rotation.y
		if _returning:
			_returning = absf(angle_difference(_yaw, heading)) > FOCUS_EPSILON
			if _returning:
				heading = lerp_angle(_yaw, heading, _response_weight(return_response, delta))
		_yaw_rate = angle_difference(_yaw, heading) / delta
		_yaw = wrapf(heading, -PI, PI)
	# Position delta reflects accepted collisions even on ticks that skip move_and_slide().
	var body_position := _helicopter.global_position
	var actual_velocity := (body_position - _previous_body_position) / delta
	_previous_body_position = body_position
	var horizontal_velocity := Vector3(actual_velocity.x, 0.0, actual_velocity.z)
	var speed_ratio := clampf(horizontal_velocity.length() / _normal_max_speed, 0.0, 1.0)
	_advance_transition(delta, horizontal_velocity)
	_smoothed_target = _smoothed_target.lerp(
		_target.global_position + _lead(horizontal_velocity), _response_weight(_settings.follow_lag, delta)
	)
	# Filter speed independently so a preset change finishes without a second zoom tail.
	_distance_speed = lerpf(_distance_speed, speed_ratio, _response_weight(_settings.distance_response, delta))
	_fov_speed = lerpf(_fov_speed, speed_ratio, _response_weight(_settings.fov_response, delta))
	_horizontal_distance = maxf(_settings.base_distance + _distance_speed * _settings.speed_distance, 1.0)
	_camera.fov = _speed_fov(_fov_speed)
	# Keep the rotor rhythm independent of impact and jink timers.
	_sway_phase = fmod(_sway_phase + delta * TAU / 12.0, TAU)
	_rotor_phase = fmod(_rotor_phase + delta * TAU, TAU)
	_apply_pose(actual_velocity, delta)
	_shake_amplitude = move_toward(_shake_amplitude, 0.0, maxf(shake_decay, 0.1) * delta)
	_shake_time += delta


func _speed_fov(speed_ratio: float) -> float:
	return clampf(_settings.base_fov + speed_ratio * _settings.speed_fov, 1.0, 179.0)


func _orbit_offset(yaw: float) -> Vector3:
	var height := _horizontal_distance * maxf(_settings.height_ratio, 0.05)
	return Vector3(sin(yaw) * _horizontal_distance, height, cos(yaw) * _horizontal_distance)


func _response_weight(rate: float, delta: float) -> float:
	return 1.0 - exp(-maxf(rate, 0.0) * delta)


func _apply_pose(actual_velocity: Vector3, delta: float) -> void:
	var anchor := _target.global_position
	var space := get_world_3d().direct_space_state
	# Keep the smooth track warm for A/B switches. Lock only changes the orbit center.
	var center := anchor.lerp(_smoothed_target, _blend) if lock_nuclear_follow else _smoothed_target
	if delta > 0.0 and max_vertical_lag > 0.0:
		var target_vlag := clampf(-actual_velocity.y * 0.045, -max_vertical_lag, max_vertical_lag)
		_vertical_lag = lerpf(_vertical_lag, target_vlag, _response_weight(vertical_lag_response, delta))
		center.y += _vertical_lag
	if stay_behind:
		# Keep prediction on the view centerline even during manual orbit.
		center = anchor + (center - anchor).slide(Basis(Vector3.UP, _yaw).x)
	var desired_eye := center + _orbit_offset(_yaw)
	var sweep_origin := _safe_origin(space, anchor)
	if not sweep_origin.is_finite():
		_orient_camera(_camera.global_position, anchor, 0.0)
		return

	var required_fraction := _sweep.clear_fraction(space, sweep_origin, desired_eye - sweep_origin)
	if delta > 0.0 and obstruction_lookahead > 0.0:
		var predicted_displacement := (actual_velocity * obstruction_lookahead).limit_length(16.0)
		var future_origin := sweep_origin + predicted_displacement
		var future_yaw := _yaw + _yaw_rate * obstruction_lookahead
		var future_eye := center + predicted_displacement + _orbit_offset(future_yaw)
		if _sweep.is_clear(space, future_origin):
			var predicted_fraction := _sweep.clear_fraction(space, future_origin, future_eye - future_origin)
			required_fraction = minf(required_fraction, predicted_fraction)

	if delta <= 0.0:
		_obstruction_fraction = required_fraction
	elif required_fraction < _obstruction_fraction:
		var contraction_rate := 1.0 / maxf(obstruction_lookahead, 0.05)
		_obstruction_fraction = move_toward(_obstruction_fraction, required_fraction, delta * contraction_rate)
	else:
		_obstruction_fraction = lerpf(
			_obstruction_fraction, required_fraction, _response_weight(obstruction_recovery_response, delta)
		)

	var offset := desired_eye - anchor
	var reach := Vector2(offset.x, offset.z).length()
	var preferred_range := minf(maxf(preferred_min_distance, 0.0), offset.length())
	var horizontal_reach := reach * _obstruction_fraction
	var lift_height := sqrt(maxf(preferred_range * preferred_range - horizontal_reach * horizontal_reach, 0.0))
	var view_height := maxf(offset.y, lift_height)
	var elevated_eye := anchor + Vector3(offset.x * _obstruction_fraction, view_height, offset.z * _obstruction_fraction)
	var safe_eye := _sweep_eye(space, sweep_origin, elevated_eye)

	# Preserve the yaw-only flight reference through tilt, obstruction and positional shake.
	var framing_target := anchor.lerp(center, _obstruction_fraction)
	var framing_height := minf(maxf(_settings.target_height_offset, 0.0), safe_eye.distance_to(anchor) * 0.25)
	_orient_camera(safe_eye, framing_target, framing_height)
	if _shake_scale > 0.0 and (_sway_scale > 0.0 or _rotor_scale > 0.0 or _shake_amplitude > 0.0):
		# Scale vibration with visible height so both presets feel similar at hover.
		var view_height_m := 2.0 * safe_eye.distance_to(anchor) * tan(deg_to_rad(_camera.fov * 0.5))
		var rotor := Vector3(
			0.55 * sin(4.0 * _rotor_phase),
			0.8 * sin(6.0 * _rotor_phase) + 0.2 * sin(11.0 * _rotor_phase), 0.0
		)
		var vibration := rotor * view_height_m * 0.00075 * _rotor_scale * (1.0 - 0.4 * _distance_speed)
		var pulse := Vector3(sin(_shake_time * 97.0), sin(_shake_time * 131.0 + 1.0), 0.0)
		# Slow figure-eight drift in camera space keeps the horizon and movement yaw level.
		var drift := Vector3(sin(2.0 * _sway_phase), 0.55 * sin(3.0 * _sway_phase), 0.0)
		var sway := drift * view_height_m * 0.012 * _sway_scale
		var offset_local := sway + vibration + pulse.limit_length() * _shake_amplitude
		var shaken_eye := safe_eye + _camera.global_basis * offset_local * _shake_scale
		_camera.global_position = _sweep_eye(space, sweep_origin, shaken_eye)


func _safe_origin(space: PhysicsDirectSpaceState3D, anchor: Vector3) -> Vector3:
	# cast_motion ignores initial overlaps. Try a nearby clear point if the marker hugs a wall.
	if _sweep.is_clear(space, anchor):
		return anchor
	var raised_anchor := anchor + Vector3.UP * (2.0 * camera_clearance_radius)
	if _sweep.is_clear(space, raised_anchor):
		return raised_anchor
	var previous_eye := _camera.global_position
	if _sweep.is_clear(space, previous_eye):
		return previous_eye
	return Vector3.INF


func _sweep_eye(space: PhysicsDirectSpaceState3D, origin: Vector3, eye: Vector3) -> Vector3:
	var motion := eye - origin
	var fraction := _sweep.clear_fraction(space, origin, motion)
	if fraction < 1.0:
		# Keep rounding and contact tolerance from putting the final sphere on the surface.
		fraction = maxf(0.0, fraction - 0.05 / maxf(motion.length(), FOCUS_EPSILON))
	return origin + motion * fraction


func _orient_camera(eye: Vector3, target: Vector3, height_offset: float) -> void:
	var backward := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var vertical := target.y + height_offset - eye.y
	var depth := maxf((eye - target).dot(backward), FOCUS_EPSILON)
	# Yaw anchors projected movement. The signed pitch is safe even on an overhead boom.
	var pitch := atan2(vertical, depth)
	_camera.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, _yaw, 0.0)), eye)
