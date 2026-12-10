extends Node

const CameraController := preload("res://scenes/camera/camera_controller.gd")
const HelicopterController := preload("res://scenes/player/helicopter_controller.gd")

enum FlightProfile { DYNAMIC_STRIKE, MODERN_ARCADE }

@export var helicopter_spawn_height_m: float = 6.0
@export var flight_profile: FlightProfile = FlightProfile.DYNAMIC_STRIKE

@onready var player_spawn: Marker3D = $TestArena/SpawnPoints/PlayerSpawn
@onready var helicopter: HelicopterController = $Helicopter
@onready var camera_rig: CameraController = $CameraRig


func _ready() -> void:
	var dynamic_strike := flight_profile == FlightProfile.DYNAMIC_STRIKE
	helicopter.manual_heading = dynamic_strike
	helicopter.global_position = player_spawn.global_position + Vector3.UP * helicopter_spawn_height_m
	helicopter.reset_physics_interpolation()
	camera_rig.start_tracking($Helicopter/CameraTarget, helicopter, dynamic_strike)
