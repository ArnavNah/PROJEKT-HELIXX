extends PanelContainer

signal preset_selected(index: int)
signal lock_changed(enabled: bool)
signal behind_changed(enabled: bool)
signal setting_changed(property: StringName, value: float)
signal orbit_changed(property: StringName, value: float)
signal shake_changed(scale: float, rotor: float, sway: float)
signal reset_requested
signal save_requested
signal speed_changed(speed: float)
signal close_requested
signal test_requested
signal combat_bench_requested(drone_count: int)

const SETTINGS_PATH := "user://flight_test.cfg"
const DEFAULT_ROTOR_PERCENT := 25.0
const CAMERA_SECTIONS := ["nuclear_strike", "hybrid_dynamic"]
const Preset := preload("res://resources/camera/camera_preset.gd")
# A critically damped step from rest reaches 90% at rate * time = 3.89.
const TILT_TIME_FACTOR := 3.89

var _helicopter: CharacterBody3D
var _flight_defaults: Dictionary[StringName, float] = {}

@onready var _movement: GridContainer = $Stack/Movement
@onready var _banking: GridContainer = $Stack/Banking
@onready var _pitch: GridContainer = $Stack/Pitch
@onready var _flight_sections: Dictionary[GridContainer, String] = {
	_movement: "movement", _banking: "banking", _pitch: "pitch"
}
@onready var _original: Button = $Stack/Presets/Original
@onready var _dynamic: Button = $Stack/Presets/Dynamic
@onready var _lock: CheckButton = $Stack/Lock
@onready var _controls: GridContainer = $Stack/Controls
@onready var _orbit: GridContainer = $Stack/Orbit
@onready var _shake: GridContainer = $Stack/ShakePanel/Controls
@onready var _shake_enabled: CheckButton = $Stack/ShakePanel/Enabled


func _ready() -> void:
	if not OS.is_debug_build():
		return
	_original.pressed.connect(preset_selected.emit.bind(0))
	_dynamic.pressed.connect(preset_selected.emit.bind(1))
	_lock.toggled.connect(lock_changed.emit)
	$Stack/Behind.toggled.connect(behind_changed.emit)
	$Stack/ResetCamera.pressed.connect(reset_requested.emit)
	$Stack/Actions/Save.pressed.connect(save_requested.emit)
	$Stack/Actions/Close.pressed.connect(close_requested.emit)
	$Stack/Actions/Test.pressed.connect(func() -> void:
		close_requested.emit()
		test_requested.emit()
	)
	for entry: Array in [[$Stack/BenchRow/Drones36, 36], [$Stack/BenchRow/Drones50, 50], [$Stack/BenchRow/Drones100, 100], [$Stack/BenchRow/Drones200, 200]]:
		var btn: Button = entry[0]
		var count: int = entry[1]
		btn.pressed.connect(func() -> void:
			close_requested.emit()
			combat_bench_requested.emit(count)
		)
	for page in $Stack/Pages.get_children():
		page.pressed.connect(_show_page)
	$Stack/PitchHeader/Reset.pressed.connect(_reset_group.bind(_pitch))
	$Stack/MoveHeader/Reset.pressed.connect(_reset_group.bind(_movement))
	$Stack/BankHeader/Reset.pressed.connect(_reset_group.bind(_banking))
	$Stack/OrbitHeader/Reset.pressed.connect(_reset_orbit)
	$Stack/Balanced.pressed.connect(_apply_balanced)
	$Stack/ShakePanel/Reset.pressed.connect(_set_shake_controls.bind(true, 100.0))
	_shake_enabled.toggled.connect(func(_enabled: bool) -> void: _update_shake())
	_add_slider(&"intensity", "Intensity", 0, 200, 5, "%", _shake, 100.0)
	_add_slider(&"rotor", "Rotor vibration", 0, 200, 5, "%", _shake, DEFAULT_ROTOR_PERCENT)
	_add_slider(&"sway", "Smooth sway", 0, 100, 5, "%", _shake, 0.0)
	_add_slider(&"mouse_sensitivity", "Mouse", 0.1, 3, 0.05, "×", _orbit)
	_add_slider(&"stick_turn_rate", "Right stick", 0.1, 3, 0.05, "×", _orbit)
	_add_slider(&"return_response", "Return speed", 0.1, 4, 0.05, "×", _orbit)
	_orbit.get_node("return_response").tooltip_text = "Higher values return faster when Stay behind helicopter is on."
	_add_slider(&"hybrid_max_speed", "Top speed", 10, 100, 1, " m/s", _movement)
	_add_slider(&"hybrid_acceleration", "Acceleration", 5, 60, 1, " m/s²", _movement)
	_add_slider(&"stop_drag_multiplier", "Braking", 0.5, 6, 0.1, "×", _movement)
	_add_slider(&"yaw_response", "Turn smoothing", 25, 250, 1, " ms", _movement)
	_add_slider(&"jink_cooldown", "Jink cooldown", 0.5, 10.0, 0.1, " s", _movement)
	_add_slider(&"acceleration_bank", "Lateral bank", 0, 30, 0.5, "°", _banking)
	_add_slider(&"moving_bank", "Turn bank", 0, 30, 0.5, "°", _banking)
	_add_slider(&"hybrid_roll_response", "Smoothing", 0.13, 1.0, 0.01, " s", _banking)
	_add_slider(&"acceleration_pitch", "Nose dip", 0, 30, 0.5, "°", _pitch)
	_add_slider(&"speed_pitch", "Cruising angle", 0, 30, 0.5, "°", _pitch)
	_add_slider(&"hybrid_braking_pitch", "Braking pitch", 0, 30, 0.5, "°", _pitch)
	_add_slider(&"hybrid_pitch_response", "Smoothing", 0.13, 1.0, 0.01, " s", _pitch)
	_add_slider(&"base_fov", "Base FOV", 35, 90, 1, "°")
	_add_slider(&"base_distance", "Orbit", 15, 60, 0.5, " m")
	_add_slider(&"height_ratio", "Height ratio", 0.2, 1.5, 0.01, "")
	_add_slider(&"target_height_offset", "Aim height", 0, 8, 0.1, " m")
	_add_slider(&"follow_lag", "Follow rate", 1, 30, 1, "/s")
	_add_slider(&"look_ahead", "Look-ahead", 0, 0.5, 0.01, " s")
	_add_slider(&"speed_fov", "Speed FOV", 0, 30, 1, "°")
	_add_slider(&"speed_distance", "Speed orbit", 0, 20, 0.5, " m")
	_movement.get_node("stop_drag_multiplier").tooltip_text = "Higher values slow the helicopter faster on release."
	_movement.get_node("yaw_response").tooltip_text = "Longer smoothing softens direction changes."
	_movement.get_node("jink_cooldown").tooltip_text = "Seconds between jinks, including the roll."
	_banking.get_node("hybrid_roll_response").tooltip_text = "Longer smoothing softens roll."
	_pitch.get_node("hybrid_pitch_response").tooltip_text = "Soften the nose dip and braking flare."
	_shake.get_node("sway").tooltip_text = "Slow drift with a level horizon in both views."
	_show_page()


func _show_page() -> void:
	var camera: bool = $Stack/Pages/Camera.button_pressed
	$Stack/ShakePanel.visible = $Stack/Pages/Shake.button_pressed
	for node in [$Stack/Balanced, $Stack/MoveHeader, _movement, $Stack/Divider, $Stack/BankHeader, _banking]:
		node.visible = $Stack/Pages/Flight.button_pressed
	for node in [$Stack/PitchHeader, _pitch]:
		node.visible = $Stack/Pages/Pitch.button_pressed
	for node in [$Stack/OrbitHeader, _orbit]:
		node.visible = $Stack/Pages/Orbit.button_pressed
	for node in [$Stack/Presets, $Stack/Behind, _controls, $Stack/ResetCamera]:
		node.visible = camera
	_lock.visible = camera and _original.button_pressed
	reset_size()


func setup_return_delay(default_seconds: float) -> void:
	_add_slider(&"orbit_hold_time", "Return delay", 0, 3, 0.05, " s", _orbit, default_seconds)
	_orbit.get_node("orbit_hold_time").tooltip_text = "Wait after the last orbit input before returning behind the helicopter."


func _reset_orbit() -> void:
	for child in _orbit.get_children():
		if child is HSlider:
			child.value = child.get_meta("default_value")


func bind_flight(helicopter: CharacterBody3D) -> void:
	if helicopter == _helicopter:
		return
	_helicopter = helicopter
	for grid in _flight_sections:
		for child in grid.get_children():
			if child is HSlider:
				_flight_defaults[child.name] = _helicopter.get(child.name)
	_refresh_flight()


func _apply_balanced() -> void:
	for property in _flight_defaults:
		_helicopter.set(property, _flight_defaults[property])
	_refresh_flight()
	mark_changed()


func _set_shake_controls(enabled: bool, intensity: float, rotor: float = DEFAULT_ROTOR_PERCENT, sway: float = 0.0) -> void:
	_shake_enabled.set_pressed_no_signal(enabled)
	_shake.get_node("intensity").set_value_no_signal(intensity)
	_shake.get_node("rotor").set_value_no_signal(rotor)
	_shake.get_node("sway").set_value_no_signal(sway)
	_update_shake()


func _update_shake() -> void:
	for key in ["intensity", "rotor", "sway"]:
		var slider: HSlider = _shake.get_node(key)
		slider.editable = _shake_enabled.button_pressed
		_shake.get_node(key + "_value").text = str(int(slider.value)) + "%"
	shake_changed.emit(
		_shake.get_node("intensity").value / 100.0 if _shake_enabled.button_pressed else 0.0,
		_shake.get_node("rotor").value / 100.0,
		_shake.get_node("sway").value / 100.0
	)
	mark_changed()


func _reset_group(grid: GridContainer) -> void:
	for child in grid.get_children():
		if child is HSlider:
			_helicopter.set(child.name, _flight_defaults[child.name])
	_refresh_flight()
	mark_changed()


func _flight_value(property: StringName, value: float, to_display: bool) -> float:
	match property:
		&"hybrid_roll_response", &"hybrid_pitch_response":
			return TILT_TIME_FACTOR / value
		&"yaw_response":
			# One exponential time constant, displayed in milliseconds.
			return 1000.0 / value
		&"acceleration_bank", &"moving_bank", &"acceleration_pitch", &"speed_pitch", &"hybrid_braking_pitch":
			return rad_to_deg(value) if to_display else deg_to_rad(value)
	return value


func _refresh_flight() -> void:
	for grid in _flight_sections:
		for child in grid.get_children():
			if child is HSlider:
				var value := _flight_value(child.name, _helicopter.get(child.name), true)
				child.set_value_no_signal(value)
				var readout: Label = grid.get_node(child.name + "_value")
				readout.text = str(snappedf(value, 0.01)) + readout.get_meta("unit")
	speed_changed.emit(_helicopter.get(&"hybrid_max_speed"))


func mark_changed() -> void:
	$Stack/Header/Hint.text = "Unsaved changes"


func save_settings(presets: Array[Preset], index: int, locked: bool, behind: bool) -> void:
	var config := ConfigFile.new()
	config.set_value("camera", "preset", index)
	config.set_value("camera", "lock", locked)
	config.set_value("camera", "behind", behind)
	config.set_value("shake", "sway", _shake.get_node("sway").value)
	config.set_value("shake", "rotor", _shake.get_node("rotor").value)
	config.set_value("shake", "enabled", _shake_enabled.button_pressed)
	config.set_value("shake", "intensity", _shake.get_node("intensity").value)
	for child in _orbit.get_children():
		if child is HSlider:
			config.set_value("orbit", child.name, child.value)
	# Store exact runtime values, including defaults between slider steps.
	for i in presets.size():
		for child in _controls.get_children():
			if child is HSlider:
				config.set_value(CAMERA_SECTIONS[i], child.name, presets[i].get(child.name))
	for grid in _flight_sections:
		for child in grid.get_children():
			if child is HSlider:
				config.set_value(_flight_sections[grid], child.name, _helicopter.get(child.name))
	var result := config.save(SETTINGS_PATH)
	$Stack/Header/Hint.text = "Saved locally" if result == OK else "Save failed. Try again."
	if result != OK:
		push_warning("Flight settings save failed. " + error_string(result))


func load_settings(presets: Array[Preset]) -> ConfigFile:
	var config := ConfigFile.new()
	if not FileAccess.file_exists(SETTINGS_PATH):
		return config
	if config.load(SETTINGS_PATH) != OK:
		$Stack/Header/Hint.text = "Load failed"
		return ConfigFile.new()
	var enabled: Variant = config.get_value("shake", "enabled", true)
	var intensity: Variant = config.get_value("shake", "intensity", 100.0)
	if enabled is bool and _in_range(intensity, 0.0, 200.0):
		var rotor: Variant = config.get_value("shake", "rotor", DEFAULT_ROTOR_PERCENT)
		var sway: Variant = config.get_value("shake", "sway", 0.0)
		_set_shake_controls(enabled, intensity,
			rotor if _in_range(rotor, 0.0, 200.0) else DEFAULT_ROTOR_PERCENT,
			sway if _in_range(sway, 0.0, 100.0) else 0.0)
	for child in _orbit.get_children():
		if child is HSlider:
			var saved: Variant = config.get_value("orbit", child.name, child.get_meta("default_value"))
			if _in_range(saved, child.min_value, child.max_value):
				child.value = saved
	for i in presets.size():
		for child in _controls.get_children():
			if child is HSlider:
				var value: Variant = config.get_value(CAMERA_SECTIONS[i], child.name, presets[i].get(child.name))
				if _in_range(value, child.min_value, child.max_value):
					presets[i].set(child.name, value)
	for grid in _flight_sections:
		for child in grid.get_children():
			if child is HSlider:
				var section := _flight_sections[grid]
				var raw: Variant = config.get_value(section, child.name, _flight_defaults[child.name])
				var a := _flight_value(child.name, child.min_value, false)
				var b := _flight_value(child.name, child.max_value, false)
				if _in_range(raw, minf(a, b), maxf(a, b)):
					_helicopter.set(child.name, raw)
	_refresh_flight()
	$Stack/Header/Hint.text = "Loaded locally"
	return config


func _in_range(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and value >= low - 0.000001 and value <= high + 0.000001


func _add_slider(
	property: StringName, title: String, low: float, high: float, step: float,
	unit: String, grid: GridContainer = null, default_value: float = 1.0
) -> void:
	if grid == null:
		grid = _controls
	var label := Label.new()
	label.name = property + "_label"
	label.text = title
	grid.add_child(label)
	var slider := HSlider.new()
	slider.name = property
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(108, 22)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(slider)
	var readout := Label.new()
	readout.name = property + "_value"
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.custom_minimum_size.x = 66
	readout.add_theme_color_override("font_color", Color("91edd0"))
	readout.set_meta("unit", unit)
	grid.add_child(readout)
	if grid == _orbit or grid == _shake:
		slider.set_meta("default_value", default_value)
		slider.set_value_no_signal(default_value)
		readout.text = str(snappedf(default_value, 0.01)) + unit
	slider.value_changed.connect(func(value: float) -> void:
		mark_changed()
		readout.text = str(snappedf(value, 0.01)) + unit
		if grid == _shake:
			_update_shake()
		elif grid == _orbit:
			orbit_changed.emit(property, value)
		elif grid != _controls:
			_helicopter.set(property, _flight_value(property, value, false))
			if property == &"hybrid_max_speed":
				speed_changed.emit(value)
		else:
			setting_changed.emit(property, value)
	)


func refresh(index: int, locked: bool, behind: bool, settings: Preset) -> void:
	$Stack/Behind.set_pressed_no_signal(behind)
	_original.set_pressed_no_signal(index == 0)
	_dynamic.set_pressed_no_signal(index == 1)
	_lock.set_pressed_no_signal(locked)
	for child in _controls.get_children():
		if child is HSlider:
			var value: float = settings.get(child.name)
			child.set_value_no_signal(value)
			var readout: Label = _controls.get_node(child.name + "_value")
			readout.text = str(snappedf(value, 0.01)) + readout.get_meta("unit")
			var smooth_only := child.name in [&"look_ahead", &"follow_lag"]
			var speed_only := child.name in [&"speed_distance", &"speed_fov"]
			var enabled := index == 1 or not (speed_only or (locked and smooth_only))
			child.visible = enabled
			readout.visible = enabled
			_controls.get_node(child.name + "_label").visible = enabled
	_show_page()
