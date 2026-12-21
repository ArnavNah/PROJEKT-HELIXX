extends StaticBody3D

## The body origin is the aim point. Layer 3 participates in gun rays only.
signal destroyed

@export_range(1, 10000) var max_health := 192
var health: int


func _ready() -> void:
	health = max_health
	add_to_group(&"gun_targets")


func take_hit(damage: int) -> int:
	if health <= 0 or damage <= 0:
		return 0
	var dealt := mini(health, damage)
	health -= dealt
	if health == 0:
		destroyed.emit()
	return dealt
