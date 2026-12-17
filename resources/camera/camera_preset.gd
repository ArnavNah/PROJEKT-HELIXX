extends Resource

@export var preset_name: String
## Exponential response of the predicted tracking point.
@export_range(0.1, 40.0, 0.1, "suffix:1/s") var follow_lag := 12.0
## Seconds of actual horizontal travel included in the tracking point.
@export_range(0.0, 1.0, 0.01, "suffix:s") var look_ahead := 0.22
## Upper bound on prediction during jinks.
@export_range(0.0, 30.0, 0.1, "suffix:m") var max_look_ahead := 9.0
## Horizontal orbit radius at rest, measured before obstruction handling.
@export_range(1.0, 100.0, 0.0001, "suffix:m") var base_distance := 30.0
## Extra horizontal radius at the controller's normal speed limit.
@export_range(0.0, 50.0, 0.1, "suffix:m") var speed_distance := 9.0
## Height above the tracking point per metre of horizontal orbit radius.
@export_range(0.05, 2.0, 0.0001) var height_ratio := 0.42
## Response to speed changes, independent of preset switching time.
@export_range(0.1, 20.0, 0.1, "suffix:1/s") var distance_response := 6.0
## Vertical field of view at rest.
@export_range(1.0, 120.0, 0.5, "degrees") var base_fov := 62.0
## Additional vertical field of view at normal maximum speed.
@export_range(0.0, 45.0, 0.5, "degrees") var speed_fov := 13.0
## Response of the vertical field of view to horizontal speed.
@export_range(0.1, 20.0, 0.1, "suffix:1/s") var fov_response := 3.0
## Raise the aiming point to frame the helicopter lower on screen.
@export_range(0.0, 10.0, 0.1, "suffix:m") var target_height_offset := 2.0
