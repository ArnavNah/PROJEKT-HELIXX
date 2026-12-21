extends Resource

@export_range(1, 200) var damage := 8
@export_range(1.0, 40.0, 0.5, "suffix:shots/s") var fire_rate := 12.0
@export_range(5.0, 200.0, 1.0, "suffix:m") var reach := 65.0
@export_range(10.0, 180.0, 1.0, "degrees") var firing_arc := 180.0
@export_range(30.0, 720.0, 5.0, "suffix:°/s") var tracking_speed := 300.0
@export_range(0.0, 0.5, 0.05) var switch_margin := 0.15
@export_range(0.0, 0.6, 0.01, "suffix:s") var lock_hold := 0.24
@export_range(0.1, 5.0, 0.1, "degrees") var aim_tolerance := 2.0
