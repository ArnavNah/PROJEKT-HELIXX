extends "res://scenes/combat/gun_target.gd"

@export_range(1.0, 60.0, 0.5, "suffix:s") var reset_delay := 10.0

@onready var _plate: Node3D = $Plate
@onready var _layer := collision_layer


func _ready() -> void:
	super()
	destroyed.connect(_on_destroyed)
	$Respawn.timeout.connect(_restore)


func _on_destroyed() -> void:
	collision_layer = 0
	var drop := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(_plate, "scale", Vector3(1.0, 0.04, 1.0), 0.18)
	drop.tween_callback(_plate.hide)
	$Respawn.start(reset_delay)


func _restore() -> void:
	_plate.scale = Vector3.ONE
	_plate.show()
	health = max_health
	collision_layer = _layer
