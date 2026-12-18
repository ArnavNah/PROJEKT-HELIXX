extends PanelContainer

signal preset_selected(index: int)
signal lock_changed(enabled: bool)
signal behind_changed(enabled: bool)
signal setting_changed(property: StringName, value: float)
signal reset_requested
signal close_requested

const Preset := preload("res://resources/camera/camera_preset.gd")

@onready var _original: Button = $Stack/Presets/Original
@onready var _dynamic: Button = $Stack/Presets/Dynamic
@onready var _lock: CheckButton = $Stack/Lock
@onready var _controls: GridContainer = $Stack/Controls


func _ready() -> void:
	if not OS.is_debug_build():
		return
	_original.pressed.connect(preset_selected.emit.bind(0))
	_dynamic.pressed.connect(preset_selected.emit.bind(1))
	_lock.toggled.connect(lock_changed.emit)
	$Stack/Behind.toggled.connect(behind_changed.emit)
	$Stack/Actions/Reset.pressed.connect(reset_requested.emit)
	$Stack/Actions/Close.pressed.connect(close_requested.emit)
	_add_slider(&"base_fov", "Base FOV", 35, 90, 1, "°")
	_add_slider(&"base_distance", "Orbit", 15, 60, 0.5, " m")
	_add_slider(&"height_ratio", "Height ratio", 0.2, 1.5, 0.01, "")
	_add_slider(&"target_height_offset", "Aim height", 0, 8, 0.1, " m")
	_add_slider(&"follow_lag", "Follow rate", 1, 30, 1, "/s")
	_add_slider(&"look_ahead", "Look-ahead", 0, 0.5, 0.01, " s")
	_add_slider(&"speed_fov", "Speed FOV", 0, 30, 1, "°")
	_add_slider(&"speed_distance", "Speed orbit", 0, 20, 0.5, " m")


func _add_slider(property: StringName, title: String, low: float, high: float, step: float, unit: String) -> void:
	var label := Label.new()
	label.name = property + "_label"
	label.text = title
	_controls.add_child(label)
	var slider := HSlider.new()
	slider.name = property
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(124, 28)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.add_child(slider)
	var readout := Label.new()
	readout.name = property + "_value"
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.custom_minimum_size.x = 64
	readout.set_meta("unit", unit)
	_controls.add_child(readout)
	slider.value_changed.connect(func(value: float) -> void:
		readout.text = str(snappedf(value, 0.01)) + unit
		setting_changed.emit(property, value)
	)


func refresh(index: int, locked: bool, behind: bool, settings: Preset) -> void:
	$Stack/Behind.set_pressed_no_signal(behind)
	_original.set_pressed_no_signal(index == 0)
	_dynamic.set_pressed_no_signal(index == 1)
	_lock.visible = index == 0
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
	reset_size()
