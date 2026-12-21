extends Node

const CameraController := preload("res://scenes/camera/camera_controller.gd")
const HelicopterController := preload("res://scenes/player/helicopter_controller.gd")

enum FlightProfile { DYNAMIC_STRIKE, MODERN_ARCADE, HYBRID_ARCADE }

@export var helicopter_spawn_height_m: float = 9.0
@export var flight_profile: FlightProfile = FlightProfile.HYBRID_ARCADE

@onready var player_spawn: Marker3D = $TestArena/SpawnPoints/PlayerSpawn
@onready var helicopter: HelicopterController = $Helicopter
@onready var camera_rig: CameraController = $CameraRig
@onready var hybrid_camera: HelicopterController.HybridCamera = $HybridCameraRig
@onready var tactical_hud: Control = $TacticalHud/Display


func _ready() -> void:
	var dynamic_strike := flight_profile == FlightProfile.DYNAMIC_STRIKE
	helicopter.manual_heading = dynamic_strike
	helicopter.global_position = player_spawn.global_position + Vector3.UP * helicopter_spawn_height_m
	helicopter.reset_physics_interpolation()
	if flight_profile == FlightProfile.HYBRID_ARCADE:
		camera_rig.set_physics_process(false)
		helicopter.hybrid_camera = hybrid_camera
		helicopter.axis_lock_linear_y = false
		hybrid_camera.start_tracking(
			$Helicopter/CameraTarget, helicopter, helicopter.hybrid_max_speed, helicopter.global_rotation.y
		)
		helicopter.jinked.connect(hybrid_camera.play_jink_shake)
		helicopter.hard_impact.connect(hybrid_camera.play_impact_shake)
		tactical_hud.bind(helicopter, hybrid_camera, $TestArena)
	else:
		camera_rig.start_tracking($Helicopter/CameraTarget, helicopter, dynamic_strike)
		tactical_hud.bind(helicopter, camera_rig, $TestArena)
