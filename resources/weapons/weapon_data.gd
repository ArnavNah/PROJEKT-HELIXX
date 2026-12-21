class_name WeaponData
extends Resource

enum MountKind { NOSE, WING }

@export var id: StringName = &"weapon"
@export var display_name := "Weapon"
@export var mount_kind: MountKind = MountKind.NOSE

@export_group("Ballistics & Targeting")
@export_range(1, 500) var damage := 8
@export_range(0.5, 60.0, 0.5, "suffix:shots/s") var fire_rate := 12.0
@export_range(5.0, 200.0, 1.0, "suffix:m") var reach := 65.0
@export_range(10.0, 360.0, 1.0, "degrees") var firing_arc := 180.0
@export_range(30.0, 720.0, 5.0, "suffix:°/s") var tracking_speed := 420.0
@export_range(0.0, 0.5, 0.05) var switch_margin := 0.2
@export_range(0.0, 0.6, 0.01, "suffix:s") var lock_hold := 0.24
@export_range(0.1, 15.0, 0.1, "degrees") var aim_tolerance := 2.0
## Cosmetic visual impact-point spread only; does not reduce guaranteed hitscan accuracy.
@export_range(0.0, 5.0, 0.05, "degrees") var cosmetic_dispersion_deg := 0.65
@export_range(-85.0, 0.0, 1.0, "degrees") var min_pitch_deg := -75.0
@export_range(0.0, 75.0, 1.0, "degrees") var max_pitch_deg := 25.0

@export_group("Cosmetic VFX")
@export var tracer_color := Color(1.0, 0.56, 0.075, 1.0)
@export var tracer_hot_color := Color(1.0, 0.98, 0.73, 1.0)
@export_range(100.0, 1400.0, 10.0, "suffix:m/s") var tracer_speed := 620.0
@export_range(0.3, 3.0, 0.05) var tracer_scale := 1.0
@export_range(1, 10) var hot_cadence := 3
@export_range(0.0, 0.4, 0.01, "suffix:m") var recoil_distance := 0.11
@export var eject_shells := true

@export_group("Loadout Trade-offs")
## Fractional flight speed delta when equipped (e.g. -0.05 = -5% top speed).
@export_range(-0.4, 0.4, 0.01) var flight_speed_modifier := 0.0


# Backward compatibility for any .tres still referencing the older dispersion_deg key.
func _set(property: StringName, value: Variant) -> bool:
	if property == &"dispersion_deg" and (value is float or value is int):
		cosmetic_dispersion_deg = float(value)
		return true
	return false


func _get(property: StringName) -> Variant:
	if property == &"dispersion_deg":
		return cosmetic_dispersion_deg
	return null
