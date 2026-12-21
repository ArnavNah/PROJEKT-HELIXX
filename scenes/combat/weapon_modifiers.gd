class_name WeaponModifiers
extends RefCounted

## Run-level weapon upgrade multipliers applied over immutable WeaponData base stats.
var damage_mult := 1.0
var damage_flat := 0
var fire_rate_mult := 1.0
var reach_mult := 1.0
var arc_bonus_deg := 0.0
var tracking_mult := 1.0


func reset() -> void:
	damage_mult = 1.0
	damage_flat = 0
	fire_rate_mult = 1.0
	reach_mult = 1.0
	arc_bonus_deg = 0.0
	tracking_mult = 1.0


func effective_damage(data: WeaponData) -> int:
	return maxi(1, int(round((float(data.damage) + float(damage_flat)) * maxf(damage_mult, 0.05))))


func effective_fire_rate(data: WeaponData, external_mult: float = 1.0) -> float:
	return maxf(0.25, data.fire_rate * maxf(fire_rate_mult, 0.1) * maxf(external_mult, 0.1))


func effective_reach(data: WeaponData) -> float:
	return maxf(5.0, data.reach * maxf(reach_mult, 0.2))


func effective_arc(data: WeaponData) -> float:
	return clampf(data.firing_arc + arc_bonus_deg, 10.0, 360.0)


func effective_tracking(data: WeaponData) -> float:
	return maxf(30.0, data.tracking_speed * maxf(tracking_mult, 0.2))
