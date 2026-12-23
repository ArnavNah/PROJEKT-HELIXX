extends CharacterBody3D

signal jinked
signal perfect_jinked
signal hard_impact(normal_speed: float)

const WingTrails := preload("res://scenes/player/wing_trails.gd")
const FlightEffects := preload("res://scenes/player/flight_effects.gd")
const HybridCamera := preload("res://scenes/camera/hybrid_camera_controller.gd")

@export_group("Hybrid Flight")
@export_range(1, 100, 0.1, "suffix:m/s") var hybrid_max_speed := 40.0
@export_range(1, 100, 0.1, "suffix:m/s²") var hybrid_acceleration := 32.0
@export var thrust_multiplier := 2.2
@export var counter_thrust := 1.5
@export var stop_drag_multiplier := 3.0
## Extra release drag near hover, where proportional braking would otherwise trail off.
@export_range(1.0, 3.0, 0.1) var near_hover_drag_multiplier := 2.0
## Ignore gentle contact and tangential motion along a wall.
@export_range(1, 40, 1, "suffix:m/s") var impact_threshold := 10.0
## How quickly the rotor thrust responds to changes in stick direction.
@export_range(1, 40, 0.5, "suffix:1/s") var thrust_response := 21.0
@export_range(1, 120, 1, "suffix:m/s²") var braking_limit := 72.0
@export var boosted_speed_multiplier := 1.6
@export var stop_threshold := 0.05
@export var min_altitude := 4.0
@export var max_altitude := 75.0
@export var climb_speed := 16.0
@export var vertical_response := 7.0
@export var vertical_release_response := 11.0
@export var heading_threshold := 3.0
@export_range(0.1, 40, 0.1, "suffix:m/s") var heading_ramp := 8.0
@export var heading_follow_rate := 7.5
@export var idle_follow_rate := 1.6
@export var max_turn_speed := 3.5
@export_range(1, 40, 0.5, "suffix:1/s") var yaw_response := 18.0

@export_group("Hybrid Tilt and Bob")
## Nose-down angle at steady forward cruise.
@export_range(0, 0.52, 0.005, "radians_as_degrees") var speed_pitch := deg_to_rad(10.0)
## Extra nose-down pitch while building forward speed.
@export_range(0, 0.52, 0.005, "radians_as_degrees") var acceleration_pitch := deg_to_rad(19.0)
## Nose-up angle while backing up.
@export_range(0, 0.52, 0.005, "radians_as_degrees") var reverse_pitch := deg_to_rad(8.0)
## Nose-up flare while slowing down.
@export_range(0, 0.52, 0.005, "radians_as_degrees") var hybrid_braking_pitch := deg_to_rad(11.0)
@export var acceleration_bank := deg_to_rad(17.0)
@export_range(0.1, 10, 0.1, "suffix:rad/s") var turn_rate_scale := 2.5
@export var moving_bank := deg_to_rad(16.0)
@export var combined_tilt_cap := deg_to_rad(32.0)
@export var tilt_amount := 1.0
@export_range(1, 30, 0.5, "suffix:1/s") var hybrid_pitch_response := 16.0
## Critically damped roll. Higher values reach the requested bank sooner.
@export_range(1, 30, 0.5, "suffix:1/s") var hybrid_roll_response := 15.0
@export var bob_rate := 2.2
@export var bob_height := 0.07
@export_subgroup("Idle Hover")
@export_range(0.0, 0.6, 0.01, "suffix:m") var hover_height := 0.28
@export_range(0.0, 0.3, 0.01, "suffix:m") var hover_sway := 0.14
@export_range(0.0, 5.0, 0.1, "degrees") var hover_bank := 2.2
@export_range(0.0, 5.0, 0.1, "degrees") var hover_pitch := 1.4

@export_group("Hybrid Jink")
@export var jink_impulse := 26.0
## Time between jink starts, including the roll.
@export_range(0.5, 10.0, 0.1, "suffix:s") var jink_cooldown := 2.5:
	set(value):
		# Count time already spent recharging when tuning mid-flight.
		if _cooldown > 0.0:
			var elapsed := jink_cooldown - _cooldown
			_cooldown = maxf(0.0, value - elapsed)
		jink_cooldown = value
@export_range(0.1, 2, 0.01, "suffix:s") var jink_roll_time := 0.5
## Brief invulnerability window during the barrel roll.
@export_range(0.05, 1.0, 0.01, "suffix:s") var jink_iframe_time := 0.35
@export_range(0.5, 5.0, 0.1, "suffix:s") var perfect_jink_boost_time := 2.0
@export_range(1.0, 2.5, 0.05) var perfect_jink_fire_rate_mult := 1.45

@export_group("Arcade Flight Feel")
## How strongly the nose whips ahead of velocity during sharp 60-180 degree turns.
@export_range(0.0, 1.0, 0.05) var drift_yaw_lead := 0.55
## Extra visual bank during lateral slip/drift around corners.
@export_range(0.0, 0.35, 0.01, "radians_as_degrees") var drift_bank_boost := deg_to_rad(7.0)
## Lightly favor the locked target when strafing laterally or hovering.
@export var combat_nose_bias_enabled := true
@export_range(0.0, 0.8, 0.05) var combat_nose_bias := 0.32
## Brief collective pitch flare on climb start and dip on dive start.
@export_range(0.0, 0.25, 0.005, "radians_as_degrees") var collective_pitch_kick := deg_to_rad(5.5)
## Extra top speed when deliberately skimming low (below ground_effect_height).
@export_range(0.0, 0.3, 0.01) var ground_effect_speed_bonus := 0.12
@export_range(4.0, 16.0, 0.5, "suffix:m") var ground_effect_height := 8.5

@export_group("Horizontal Flight")
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s") var max_speed: float = 44.0
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s²") var acceleration: float = 30.0
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m/s²") var release_braking: float = 45.0
@export_range(0.0, 720.0, 1.0, "or_greater", "suffix:°/s") var turn_rate_degrees: float = 240.0
@export_range(0.0, 360.0, 1.0, "suffix:°/s") var manual_yaw_speed: float = 100.0

@export_group("Flight Animation")
@export var flight_animation_enabled := true
@export_range(0.0, 45.0, 0.5, "degrees") var max_forward_pitch := 22.0
@export_range(0.0, 45.0, 0.5, "degrees") var max_backward_pitch := 12.0
@export_range(0.0, 45.0, 0.5, "degrees") var sustained_forward_pitch := 16.0
@export_range(0.0, 45.0, 0.5, "degrees") var braking_pitch := 12.0
@export_range(0.0, 45.0, 0.5, "degrees") var max_turn_bank := 30.0
@export_range(0.0, 45.0, 0.5, "degrees") var max_strafe_bank := 35.0
@export_range(0.0, 45.0, 0.5, "degrees") var stationary_turn_bank := 12.0
@export_range(0.0, 45.0, 0.5, "degrees") var combined_tilt_limit := 35.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var pitch_response := 7.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var bank_response := 8.0
@export_range(0.1, 25.0, 0.1, "suffix:1/s") var recovery_response := 5.0
@export_range(0.0, 5.0, 0.1, "suffix:m/s") var movement_threshold := 0.5
@export_range(0.0, 20.0, 0.5, "suffix:°/s") var turning_threshold := 3.0
@export var show_temp_tilt_debug := false

var manual_heading: bool = true
var hybrid_camera: HybridCamera
var health_ratio := 1.0
var altitude_agl := 9.0
var ground_effect_weight := 0.0
var _cooldown := 0.0
var _invulnerable_left := 0.0
var _perfect_jink_left := 0.0
var _perfect_jink_consumed := false
var _roll_elapsed := 0.0
var _roll_sign := 0.0
var _bob_phase := 0.0
var _hover_weight := 0.0
var _flight_acceleration := Vector3.ZERO
var _turn_velocity := 0.0
var _reversing := false
var _tilt_velocity := Vector2.ZERO
var _previous_vertical_velocity := 0.0
var _collective_kick := 0.0

var _visual_tilt := Vector2.ZERO
var _local_motion := Vector2.ZERO
var _accepted_yaw_rate := 0.0

@onready var _visual_root: Node3D = $VisualRoot
@onready var _trails := $VisualRoot/WingTrails as WingTrails
@onready var _effects := $FlightEffects as FlightEffects
@onready var _ground: RayCast3D = $GroundDetection
@onready var _targeting: TargetingSystem = get_node_or_null(^"TargetingSystem") as TargetingSystem
@onready var _nose_gun: Node3D = get_node_or_null(^"VisualRoot/WeaponMounts/NoseMount/NoseGun")
@onready var _visual_rest_basis: Basis = _visual_root.basis
@onready var _visual_rest_position := _visual_root.position
@onready var _tilt_debug: Label = $TempTiltDebug


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func jink_ready_ratio() -> float:
	return 1.0 - clampf(_cooldown / maxf(jink_cooldown, 0.001), 0.0, 1.0)


func fire_rate_multiplier() -> float:
	return maxf(perfect_jink_fire_rate_mult, 1.0) if _perfect_jink_left > 0.0 else 1.0


func is_perfect_jink_active() -> bool:
	return _perfect_jink_left > 0.0


## Deferred hook for future enemy-attack close-call detection.
## Activates at most once per active jink i-frame window and never stacks multipliers.
func trigger_perfect_jink() -> bool:
	if _invulnerable_left <= 0.0 or _perfect_jink_consumed or perfect_jink_boost_time <= 0.0:
		return false
	_perfect_jink_consumed = true
	_perfect_jink_left = maxf(_perfect_jink_left, perfect_jink_boost_time)
	if is_instance_valid(_effects) and _effects.has_method(&"pulse_perfect_jink"):
		_effects.pulse_perfect_jink(_visual_root)
	perfect_jinked.emit()
	return true


func _physics_process(delta: float) -> void:
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	_perfect_jink_left = maxf(0.0, _perfect_jink_left - delta)
	if hybrid_camera != null:
		_fly_hybrid(delta)
		return

	var starting_position := global_position
	var starting_velocity := velocity
	var starting_yaw := global_rotation.y
	var direction := _flight_direction()
	var rate := release_braking if direction.is_zero_approx() else acceleration
	velocity.y = 0.0
	velocity = velocity.move_toward(direction * max_speed, rate * delta)

	if not velocity.is_zero_approx():
		if move_and_slide():
			_clear_blocked_velocity()
		velocity.y = 0.0

	if manual_heading:
		var keyboard_yaw := Input.get_axis(&"move_right", &"move_left")
		var pad_yaw := Input.get_axis(&"pad_yaw_right", &"pad_yaw_left")
		var yaw_input := clampf(keyboard_yaw + pad_yaw, -1.0, 1.0)
		var yaw_step := yaw_input * deg_to_rad(manual_yaw_speed) * delta
		_try_heading(global_rotation.y + yaw_step)
	elif not direction.is_zero_approx():
		_turn_toward(direction, delta)

	var actual_motion := (global_position - starting_position) / delta
	_accepted_yaw_rate = rad_to_deg(angle_difference(starting_yaw, global_rotation.y)) / delta
	_update_flight_animation(actual_motion, starting_velocity, direction, delta)


func _fly_hybrid(delta: float) -> void:
	var input := _movement_input(Basis.IDENTITY, &"move_left", &"move_right")
	var moving := not input.is_zero_approx()
	var input_yaw := hybrid_camera.flight_input_yaw(moving)
	var input_basis := Basis(Vector3.UP, input_yaw)
	var direction := input_basis * input
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var target_ge := 1.0 - smoothstep(4.5, ground_effect_height, altitude_agl) if moving else 0.0
	ground_effect_weight = lerpf(ground_effect_weight, target_ge, 1.0 - exp(-6.0 * delta))
	var effective_max_speed := hybrid_max_speed * (1.0 + ground_effect_speed_bonus * ground_effect_weight)
	var thrust := hybrid_acceleration * thrust_multiplier
	var drag := thrust / effective_max_speed
	# Ease into opposing thrust instead of switching the gain at a right-angle turn.
	var opposition := clampf(-direction.dot(horizontal) / effective_max_speed, 0.0, 1.0)
	var demand := direction * thrust * lerpf(1.0, counter_thrust, opposition)
	var resistance := drag if moving else drag * stop_drag_multiplier
	if not moving:
		var coast := smoothstep(0.0, 0.35, horizontal.length() / effective_max_speed)
		resistance *= lerpf(near_hover_drag_multiplier, 1.0, coast)
	var requested := (demand - horizontal * resistance).limit_length(braking_limit)
	_flight_acceleration = _flight_acceleration.lerp(requested, 1.0 - exp(-thrust_response * delta))
	var next_velocity := horizontal + _flight_acceleration * delta
	if moving:
		# The thrust cap can mask counter-thrust. Bleed off only sideways or opposing
		# momentum, keeping forward carry and the new thrust intact.
		var axis := direction.normalized()
		var carry := horizontal - axis * maxf(horizontal.dot(axis), 0.0)
		var steer_drag := drag * maxf(counter_thrust - 1.0, 0.0) * direction.length()
		next_velocity -= carry.limit_length(effective_max_speed) * (1.0 - exp(-steer_drag * delta))
	if not moving and (next_velocity.length() < stop_threshold or next_velocity.dot(horizontal) <= 0.0):
		horizontal = Vector3.ZERO
		_flight_acceleration = Vector3.ZERO
	else:
		horizontal = next_velocity

	_cooldown = maxf(0.0, _cooldown - delta)
	if Input.is_action_just_pressed(&"jink") and is_zero_approx(_cooldown):
		var dash := direction.normalized() if moving else global_basis.x
		horizontal += dash * jink_impulse
		var side_dot := dash.dot(global_basis.x)
		_roll_sign = 1.0 if side_dot < -0.1 else -1.0
		_roll_elapsed = 0.0
		_cooldown = jink_cooldown
		_invulnerable_left = maxf(jink_iframe_time, 0.0)
		_perfect_jink_consumed = false
		if _effects.has_method(&"start_jink_trail"):
			_effects.start_jink_trail(_visual_root, jink_roll_time)
		jinked.emit()
	horizontal = horizontal.limit_length(effective_max_speed * boosted_speed_multiplier)

	var vertical := Input.get_axis(&"descend", &"climb")
	var response := vertical_response if vertical != 0.0 else vertical_release_response
	var climb_rate := lerpf(velocity.y, vertical * climb_speed, 1.0 - exp(-response * delta))
	if vertical == 0.0 and absf(climb_rate) < stop_threshold:
		climb_rate = 0.0
	# Limit the requested displacement before the sweep. Roofs are solid, not altitude references.
	var height := global_position.y
	var next_height := clampf(height + climb_rate * delta, min_altitude, max_altitude)
	velocity = horizontal
	velocity.y = (next_height - height) / delta
	var incoming := velocity
	if move_and_slide():
		var impact_speed := 0.0
		var contact: KinematicCollision3D
		for index in get_slide_collision_count():
			var collision := get_slide_collision(index)
			var normal := collision.get_normal()
			var speed_into_surface := -incoming.dot(normal)
			if speed_into_surface > impact_speed:
				impact_speed = speed_into_surface
				contact = collision
			if velocity.dot(normal) < 0.0:
				velocity = velocity.slide(normal)
			if _flight_acceleration.dot(normal) < 0.0:
				_flight_acceleration = _flight_acceleration.slide(normal)
		if contact and impact_speed > impact_threshold:
			_effects.spark(contact.get_position(), contact.get_normal(), impact_speed / hybrid_max_speed)
			hard_impact.emit(impact_speed)

	if _ground.is_colliding():
		altitude_agl = maxf(0.0, global_position.y - _ground.get_collision_point().y)
	else:
		altitude_agl = global_position.y
	_effects.update_dust(_ground, global_position.y)
	if _effects.has_method(&"update_damage_and_ghosts"):
		_effects.update_damage_and_ghosts(delta, _visual_root, health_ratio)
	horizontal = Vector3(velocity.x, 0.0, velocity.z)
	# Keep the nose forward until backward momentum clears, even on release or W.
	if input.z > absf(input.x) * 0.1:
		_reversing = true
	elif horizontal.dot(input_basis.z) <= 0.0 or (moving and absf(input.x) > absf(input.z)):
		_reversing = false
	var yaw_rate := _follow_travel(horizontal, direction, moving, input_yaw, delta)
	_update_hybrid_visuals(horizontal, yaw_rate, moving, delta)


func _follow_travel(horizontal: Vector3, direction: Vector3, moving: bool, input_yaw: float, delta: float) -> float:
	var speed := horizontal.length()
	var yaw := global_rotation.y
	var target := hybrid_camera.movement_yaw
	var rate := idle_follow_rate
	if _reversing:
		target = input_yaw if moving else yaw
		rate = heading_follow_rate
	elif speed > heading_threshold:
		var travel_yaw := atan2(-horizontal.x, -horizontal.z)
		target = travel_yaw
		rate = clampf((speed - heading_threshold) / heading_ramp, 0.0, 1.0) * heading_follow_rate
		# Tail-whip heli drift: lead the nose into sharp turns so the craft visibly slides.
		if moving and direction.length_squared() > 0.01 and drift_yaw_lead > 0.0:
			var input_dir_yaw := atan2(-direction.x, -direction.z)
			var turn_delta := angle_difference(travel_yaw, input_dir_yaw)
			var sharpness := smoothstep(0.35, 1.4, absf(turn_delta))
			target = wrapf(travel_yaw + turn_delta * sharpness * drift_yaw_lead, -PI, PI)
			rate *= lerpf(1.0, 1.35, sharpness)
	elif moving:
		target = yaw
	# Subtle strafe-orbit combat nose bias toward the active gun target.
	if combat_nose_bias_enabled and not _reversing:
		var locked_pos: Variant = null
		if _targeting != null:
			var pt := _targeting.get_primary_target()
			if pt != null:
				locked_pos = pt.global_position
		elif is_instance_valid(_nose_gun) and _nose_gun.has_method(&"get_locked_world_position"):
			locked_pos = _nose_gun.get_locked_world_position()
		if locked_pos is Vector3:
			var to_target := Vector3(locked_pos.x - global_position.x, 0.0, locked_pos.z - global_position.z)
			if to_target.length_squared() > 9.0:
				var target_yaw := atan2(-to_target.x, -to_target.z)
				if absf(angle_difference(target, target_yaw)) < deg_to_rad(85.0):
					var orbit_weight := 0.65
					if speed > heading_threshold:
						orbit_weight = 1.0 - absf(horizontal.normalized().dot(to_target.normalized()))
					target = lerp_angle(target, target_yaw, combat_nose_bias * orbit_weight)
	var error := angle_difference(yaw, target)
	var desired_rate := clampf(error * rate, -max_turn_speed, max_turn_speed)
	_turn_velocity = lerpf(_turn_velocity, desired_rate, 1.0 - exp(-yaw_response * delta))
	var step := _turn_velocity * delta
	if step * error >= 0.0 and absf(step) > absf(error):
		step = error
	_try_heading(yaw + step)
	_turn_velocity = angle_difference(yaw, global_rotation.y) / delta
	return _turn_velocity


func _update_hybrid_visuals(horizontal: Vector3, yaw_rate: float, moving: bool, delta: float) -> void:
	var forward := -global_basis.z
	var right := global_basis.x
	var forward_speed := horizontal.dot(forward)
	# Project world acceleration after turning so yaw alone cannot create a pitch kick.
	var force := _flight_acceleration / braking_limit
	var speed_ratio := minf(horizontal.length() / hybrid_max_speed, 1.0)
	var travel := clampf(forward_speed / hybrid_max_speed, -1.0, 1.0)
	var longitudinal := force.dot(forward)
	var pitch := -travel * speed_pitch
	if travel < 0.0:
		# Reverse thrust gives way to reverse speed. Braking out of reverse levels the nose.
		pitch = reverse_pitch * minf(-travel + maxf(-longitudinal, 0.0), 1.0)
	elif longitudinal >= 0.0:
		pitch -= longitudinal * acceleration_pitch
	else:
		# Fade the braking flare near hover so a short tap doesn't rock the nose back.
		var flare := hybrid_braking_pitch * smoothstep(0.0, 0.35, travel)
		pitch = lerpf(pitch, flare, -longitudinal)
	# Collective pitch kick: brief nose-up flare on climb initiation, slight dip on dive.
	var vertical_accel := clampf((velocity.y - _previous_vertical_velocity) / delta, -36.0, 36.0)
	_previous_vertical_velocity = velocity.y
	_collective_kick = lerpf(_collective_kick, vertical_accel / 36.0, 1.0 - exp(-10.0 * delta))
	pitch += _collective_kick * collective_pitch_kick
	# Braking after release is not a command to bank in the opposite direction.
	var slip := 0.0
	if horizontal.length() > 6.0:
		slip = horizontal.normalized().dot(right) * speed_ratio
	var roll := 0.0
	if moving:
		# Give sustained turns weight even when the lateral thrust has eased off.
		var turn := clampf(yaw_rate / turn_rate_scale, -1.0, 1.0)
		var turn_weight := speed_ratio * (2.0 - speed_ratio)
		roll = -force.dot(right) * acceleration_bank * lerpf(0.8, 1.0, speed_ratio)
		roll += turn * moving_bank * turn_weight
		roll -= slip * drift_bank_boost
	var target := (Vector2(pitch, roll) * tilt_amount).limit_length(combined_tilt_cap)
	if not flight_animation_enabled:
		target = Vector2.ZERO
	# Preserve pitch and roll velocity across thrust changes with independent damped springs.
	var response := Vector2(
		_tilt_rate(hybrid_pitch_response, _visual_tilt.x, target.x),
		_tilt_rate(hybrid_roll_response, _visual_tilt.y, target.y)
	)
	var error := _visual_tilt - target
	var slope := _tilt_velocity + response * error
	var decay := Vector2(exp(-response.x * delta), exp(-response.y * delta))
	_visual_tilt = target + (error + slope * delta) * decay
	_tilt_velocity = (_tilt_velocity - response * slope * delta) * decay
	if not _visual_tilt.is_finite():
		_visual_tilt = Vector2.ZERO
		_tilt_velocity = Vector2.ZERO

	_roll_elapsed = minf(_roll_elapsed + delta, jink_roll_time)
	var progress := _roll_elapsed / jink_roll_time
	var barrel := _roll_sign * TAU * smoothstep(0.0, 1.0, progress)
	var rolling := _roll_sign != 0.0 and progress < 1.0
	var angles := (_visual_tilt + _update_hover(moving or rolling, delta)).limit_length(combined_tilt_cap)
	var ordinary := Basis.from_euler(Vector3(angles.x, 0.0, angles.y))
	_visual_root.basis = _visual_rest_basis * ordinary * Basis(Vector3.BACK, barrel)
	var jink := sin(PI * progress) if _roll_sign != 0.0 else 0.0
	var bank := smoothstep(0.12, 0.32, absf(_visual_tilt.y)) * smoothstep(0.35, 0.8, speed_ratio)
	var drift := smoothstep(0.18, 0.55, absf(slip)) * smoothstep(0.4, 0.85, speed_ratio)
	_trails.advance(delta, _visual_root.global_transform, maxf(jink, maxf(bank * 0.55, drift * 0.85)))
	_show_debug("Hybrid Arcade", angles * (180.0 / PI), rad_to_deg(yaw_rate))


func _tilt_rate(rate: float, current: float, target: float) -> float:
	if current * target < 0.0:
		return rate * 0.90
	if absf(target) < absf(current):
		return rate * 0.75
	return rate


func _update_hover(maneuvering: bool, delta: float) -> Vector2:
	# Wait for braking and vertical motion to settle. Yield quickly to player input.
	var idle := flight_animation_enabled and not maneuvering and velocity.length() < stop_threshold
	var rate := 2.8 if idle else 12.0
	_hover_weight = lerpf(_hover_weight, float(idle), 1.0 - exp(-rate * delta))
	# The three rhythms line up after four bobs, so wrapping never snaps the pose.
	_bob_phase = fmod(_bob_phase + bob_rate * delta, 4.0 * TAU)
	var lift := lerpf(bob_height, hover_height, _hover_weight) * sin(_bob_phase)
	var sway := sin(_bob_phase * 0.75) * _hover_weight
	var pitch := sin(_bob_phase * 1.25) * _hover_weight
	_visual_root.position = _visual_rest_position + Vector3(sway * hover_sway, lift, 0.0)
	# Bank back toward center at the edge of each sway. Only the model moves.
	return Vector2(pitch * deg_to_rad(hover_pitch), sway * deg_to_rad(hover_bank))


func _show_debug(profile: String, angles: Vector2, yaw_rate: float) -> void:
	_tilt_debug.visible = show_temp_tilt_debug
	if show_temp_tilt_debug:
		_tilt_debug.text = "%s   %d FPS\nHorizontal %.1f m/s   Vertical %+.1f m/s   Altitude %.1f m\nPitch %+.1f°   Roll %+.1f°   Yaw %+.1f°/s   Jink %.2f s" % [
			profile, Engine.get_frames_per_second(), Vector2(velocity.x, velocity.z).length(),
			velocity.y, global_position.y, angles.x, angles.y, yaw_rate, _cooldown,
		]


func _update_flight_animation(motion: Vector3, previous_velocity: Vector3, intent: Vector3, delta: float) -> void:
	var heading := Basis(Vector3.UP, global_rotation.y)
	var forward := -heading.z
	_local_motion = Vector2(motion.dot(heading.x), motion.dot(forward))
	if flight_animation_enabled:
		var forward_acceleration := (_local_motion.y - previous_velocity.dot(forward)) / delta
		var target := Vector2(
			_pitch_target(intent.dot(forward), forward_acceleration),
			_bank_target(intent.dot(heading.x)),
		)
		target = target.limit_length(combined_tilt_limit)
		var pitch_rate := recovery_response if is_zero_approx(target.x) else pitch_response
		var bank_rate := recovery_response if is_zero_approx(target.y) else bank_response
		_visual_tilt.x = lerpf(_visual_tilt.x, target.x, 1.0 - exp(-pitch_rate * delta))
		_visual_tilt.y = lerpf(_visual_tilt.y, target.y, 1.0 - exp(-bank_rate * delta))
		_visual_tilt = _visual_tilt.limit_length(combined_tilt_limit)
	else:
		_visual_tilt = Vector2.ZERO

	var tilt := Vector3(deg_to_rad(_visual_tilt.x), 0.0, deg_to_rad(_visual_tilt.y))
	_visual_root.basis = _visual_rest_basis * Basis.from_euler(tilt)
	_show_debug("Dynamic Strike" if manual_heading else "Modern Arcade", _visual_tilt, _accepted_yaw_rate)


func _pitch_target(forward_intent: float, forward_acceleration: float) -> float:
	var forward_speed := _local_motion.y
	var speed_limit := maxf(max_speed, 0.001)
	var speed_ratio := clampf(forward_speed / speed_limit, -1.0, 1.0)
	if forward_speed > movement_threshold:
		if forward_intent <= 0.0 and forward_acceleration < 0.0:
			# Fade braking pitch during the last 40% of forward speed.
			return braking_pitch * minf(speed_ratio / 0.4, 1.0)
		var thrust := clampf(forward_acceleration / maxf(acceleration, 0.001), 0.0, 1.0)
		return -lerpf(sustained_forward_pitch, max_forward_pitch, thrust) * speed_ratio
	if forward_speed < -movement_threshold:
		return -max_backward_pitch * speed_ratio
	return 0.0


func _bank_target(strafe_intent: float) -> float:
	var speed_limit := maxf(max_speed, 0.001)
	if absf(_accepted_yaw_rate) > turning_threshold:
		var yaw_limit := manual_yaw_speed if manual_heading else turn_rate_degrees
		var turn := clampf(_accepted_yaw_rate / maxf(yaw_limit, 0.001), -1.0, 1.0)
		var speed_ratio := minf(_local_motion.length() / speed_limit, 1.0)
		return turn * lerpf(stationary_turn_bank, max_turn_bank, speed_ratio)
	if manual_heading and absf(_local_motion.x) > movement_threshold:
		if strafe_intent * _local_motion.x > 0.0:
			return -max_strafe_bank * clampf(_local_motion.x / speed_limit, -1.0, 1.0)
	return 0.0


func _flight_direction() -> Vector3:
	var movement_basis := global_basis
	var left := &"strafe_left"
	var right_action := &"strafe_right"
	if not manual_heading:
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return Vector3.ZERO
		movement_basis = camera.global_basis
		left = &"move_left"
		right_action = &"move_right"

	return _movement_input(movement_basis, left, right_action)


func _movement_input(movement_basis: Basis, left: StringName, right_action: StringName) -> Vector3:
	# Apply the stick's radial deadzone before mixing in digital movement.
	var keyboard := Input.get_vector(left, right_action, &"move_backward", &"move_forward", 0.0)
	var pad := Input.get_vector(&"pad_left", &"pad_right", &"pad_backward", &"pad_forward")
	var input := (keyboard + pad).limit_length()
	var right := movement_basis.x
	var forward := -movement_basis.z
	right.y = 0.0
	forward.y = 0.0
	return (right.normalized() * input.x + forward.normalized() * input.y).limit_length()


func _clear_blocked_velocity() -> void:
	# Keep the slide along the wall, but drop the speed that was blocked by it.
	for index in get_slide_collision_count():
		var normal := get_slide_collision(index).get_normal()
		normal.y = 0.0
		normal = normal.normalized()
		if velocity.dot(normal) < 0.0:
			velocity = velocity.slide(normal)


func _turn_toward(direction: Vector3, delta: float) -> void:
	var desired := atan2(-direction.x, -direction.z)
	_try_heading(rotate_toward(global_rotation.y, desired, deg_to_rad(turn_rate_degrees) * delta))


func _try_heading(next: float) -> void:
	if is_zero_approx(angle_difference(global_rotation.y, next)):
		return

	# The offset fuselage box can swing into a wall even when the root stays still.
	var turned := Transform3D(Basis(Vector3.UP, next), global_position)
	if not test_move(turned, Vector3.ZERO, null, safe_margin, true):
		global_basis = turned.basis
