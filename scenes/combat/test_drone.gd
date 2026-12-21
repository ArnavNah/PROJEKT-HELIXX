extends Node3D

@export_range(4.0, 80.0, 1.0, "suffix:m") var patrol_radius := 18.0
@export_range(0.1, 3.0, 0.05, "suffix:rad/s") var angular_speed := 0.65
@export var figure_eight := true
@export_range(0.0, 6.0, 0.25, "suffix:m") var bob_height := 1.6
@export_range(0.0, 6.28, 0.1) var start_phase := 0.0
@export_range(0.5, 60.0, 0.5, "suffix:s") var reset_delay := 8.0
@export_range(1, 5000) var max_health := 144
@export var benchmark_mode := false

var _anchor := Vector3.ZERO
var _phase := 0.0
var _alive := true
var _flash_left := 0.0
var _jiggle := 0.0
var _flash_mat: StandardMaterial3D
var _flash_nodes: Array[MeshInstance3D] = []
var _saved_overrides: Array[Material] = []

@onready var _hurtbox: CombatTarget = $Hurtbox
@onready var _visual: Node3D = $Visual
@onready var _rotor: Node3D = $Visual/Rotor
@onready var _respawn: Timer = $Respawn


func _ready() -> void:
	_anchor = global_position
	_phase = start_phase
	_hurtbox.max_health = max_health
	_hurtbox.health = max_health
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	for child in _visual.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			_flash_nodes.append(mi)
			_saved_overrides.append(mi.material_override)
	_hurtbox.damaged.connect(_on_damaged)
	_hurtbox.destroyed.connect(_on_destroyed)
	_respawn.timeout.connect(_restore)
	global_position = _sample_position(_phase)
	reset_physics_interpolation()


func _sample_position(p: float) -> Vector3:
	var x := cos(p) * patrol_radius
	var z := sin(p * (2.0 if figure_eight else 1.0)) * patrol_radius * (0.62 if figure_eight else 1.0)
	var y := sin(p * 1.5) * bob_height
	return _anchor + Vector3(x, y, z)


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	var prev := global_position
	_phase = fmod(_phase + angular_speed * delta, TAU * 2.0)
	var next := _sample_position(_phase)
	global_position = next
	var vel := (next - prev) / maxf(delta, 0.0001)
	var horiz := Vector3(vel.x, 0.0, vel.z)
	if horiz.length_squared() > 0.25:
		var yaw := atan2(-horiz.x, -horiz.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-10.0 * delta))
	if _rotor != null:
		_rotor.rotate_y(24.0 * delta)
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_clear_flash()
	if _jiggle > 0.001:
		_jiggle *= exp(-22.0 * delta)
		_visual.position = Vector3(0.0, 0.14 * _jiggle, 0.22 * _jiggle)
		_visual.rotation.x = -0.18 * _jiggle
	else:
		_jiggle = 0.0
		_visual.position = Vector3.ZERO
		_visual.rotation.x = -clampf(horiz.length() / 40.0, 0.0, 0.25)


func _on_damaged(_amount: int, _hit_point: Vector3, _lethal: bool) -> void:
	_flash_left = 0.075
	_jiggle = 1.0
	for node in _flash_nodes:
		node.material_override = _flash_mat


func _clear_flash() -> void:
	for i in _flash_nodes.size():
		_flash_nodes[i].material_override = _saved_overrides[i]


func _on_destroyed(world_pos: Vector3) -> void:
	_clear_flash()
	_flash_left = 0.0
	_jiggle = 0.0
	get_tree().call_group(&"battle_aftermath", &"spawn_destruction", world_pos, 0.0, 0.95)
	if benchmark_mode:
		# Maintain consistent active benchmark population while preserving full kill VFX.
		_phase = fmod(_phase + 1.85, TAU * 2.0)
		_restore()
		return
	_alive = false
	_visual.hide()
	_respawn.start(reset_delay)


func _restore() -> void:
	_alive = true
	_visual.position = Vector3.ZERO
	_visual.rotation = Vector3.ZERO
	_visual.show()
	global_position = _sample_position(_phase)
	reset_physics_interpolation()
	_hurtbox.restore_full_health()
