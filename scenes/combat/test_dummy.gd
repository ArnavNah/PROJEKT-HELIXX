extends CombatTarget

@export_range(1.0, 60.0, 0.5, "suffix:s") var reset_delay := 10.0

var _flash_left := 0.0
var _jiggle := 0.0
var _flash_mat: StandardMaterial3D
var _flash_nodes: Array[MeshInstance3D] = []
var _saved_overrides: Array[Material] = []

@onready var _plate: Node3D = $Plate
@onready var _plate_rest_pos: Vector3 = _plate.position
@onready var _plate_rest_rot: Vector3 = _plate.rotation


func _ready() -> void:
	super()
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	for path: NodePath in [^"Plate/Post", ^"Plate/Face", ^"Plate/Face/Ring", ^"Plate/Face/Center", ^"Plate/Face/Bullseye"]:
		var node := get_node_or_null(path) as MeshInstance3D
		if node != null:
			_flash_nodes.append(node)
			_saved_overrides.append(node.material_override)
	damaged.connect(_on_damaged)
	destroyed.connect(_on_destroyed)
	$Respawn.timeout.connect(_restore)
	set_process(false)


func _on_damaged(_amount: int, _hit_point: Vector3, _lethal: bool) -> void:
	_flash_left = 0.075
	_jiggle = 1.0
	for node in _flash_nodes:
		node.material_override = _flash_mat
	set_process(true)


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_clear_flash()
	if _jiggle > 0.001:
		_jiggle *= exp(-26.0 * delta)
		_plate.position = _plate_rest_pos + Vector3(0.0, 0.0, 0.16 * _jiggle)
		_plate.rotation = _plate_rest_rot + Vector3(-0.14 * _jiggle, 0.0, 0.0)
	else:
		_jiggle = 0.0
		_plate.position = _plate_rest_pos
		_plate.rotation = _plate_rest_rot
		if _flash_left <= 0.0:
			set_process(false)


func _clear_flash() -> void:
	for i in _flash_nodes.size():
		_flash_nodes[i].material_override = _saved_overrides[i]


func _on_destroyed(world_pos: Vector3) -> void:
	_clear_flash()
	_flash_left = 0.0
	_jiggle = 0.0
	set_process(false)
	get_tree().call_group(&"battle_aftermath", &"spawn_destruction", world_pos, world_pos.y - 1.5, 1.0)
	var drop := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(_plate, "scale", Vector3(1.0, 0.04, 1.0), 0.18)
	drop.tween_callback(_plate.hide)
	$Respawn.start(reset_delay)


func _restore() -> void:
	_plate.position = _plate_rest_pos
	_plate.rotation = _plate_rest_rot
	_plate.scale = Vector3.ONE
	_plate.show()
	restore_full_health()
