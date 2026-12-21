class_name CombatTarget
extends Area3D

## Composable hurtbox component on physics layer 3. Works on static props, moving drones, and enemies.
signal damaged(amount: int, hit_point: Vector3, lethal: bool)
signal destroyed(world_pos: Vector3)

@export_range(1, 10000) var max_health := 192
@export_range(0.3, 12.0, 0.05, "suffix:m") var lock_radius := 1.25
@export_range(0.1, 10.0, 0.1) var priority_weight := 1.0

var health: int
## A benchmark respawn reuses this hurtbox before take_hit returns.
var destructions := 0


func _ready() -> void:
	monitoring = false
	monitorable = true
	collision_layer = 4
	collision_mask = 0
	health = max_health
	add_to_group(&"gun_targets")


func is_targetable() -> bool:
	return health > 0 and monitorable and collision_layer != 0 and is_visible_in_tree()


func set_targetable(enabled: bool) -> void:
	monitorable = enabled
	collision_layer = 4 if enabled else 0


func restore_full_health() -> void:
	health = max_health
	set_targetable(true)


func take_hit(damage: int, hit_point: Vector3 = Vector3.INF) -> int:
	if health <= 0 or damage <= 0:
		return 0
	var dealt := mini(health, damage)
	health -= dealt
	var lethal := health == 0
	if lethal:
		destructions += 1
	var point := hit_point if hit_point.is_finite() else global_position
	damaged.emit(dealt, point, lethal)
	if lethal:
		set_targetable(false)
		destroyed.emit(global_position)
	return dealt
