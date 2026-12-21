extends Node3D

const GLOW_TEX := preload("res://assets/textures/kenney_particles/light_01.png")

@export var pulse_period := 1.45

var _time := 0.0
var _port: MeshInstance3D
var _starboard: MeshInstance3D
var _tail: MeshInstance3D
var _port_mat: StandardMaterial3D
var _starboard_mat: StandardMaterial3D
var _tail_mat: StandardMaterial3D


func _ready() -> void:
	_port_mat = _make_material(Color(1.0, 0.18, 0.12, 0.9))
	_starboard_mat = _make_material(Color(0.2, 1.0, 0.56, 0.9))
	_tail_mat = _make_material(Color(1.0, 0.96, 0.88, 0.95))
	_port = _add_strobe("PortStrobe", Vector3(-2.95, -0.06, 0.52), _port_mat, 0.62)
	_starboard = _add_strobe("StarboardStrobe", Vector3(2.95, -0.06, 0.52), _starboard_mat, 0.62)
	_tail = _add_strobe("TailStrobe", Vector3(0.0, 1.54, 5.75), _tail_mat, 0.72)


func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = color
	mat.albedo_texture = GLOW_TEX
	return mat


func _add_strobe(node_name: String, pos: Vector3, mat: StandardMaterial3D, size: float) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = node_name
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh = mesh
	add_child(node)
	return node


func _process(delta: float) -> void:
	_time = fmod(_time + delta, maxf(pulse_period, 0.2))
	# Crisp aviation double-flash rhythm on wings; offset single flash on tail beacon.
	var wing_flash := _double_pulse(_time)
	var tail_flash := _single_pulse(fmod(_time + pulse_period * 0.5, pulse_period))
	var wing_scale := lerpf(0.65, 1.35, wing_flash)
	var tail_scale := lerpf(0.42, 1.45, tail_flash)
	_port.scale = Vector3.ONE * wing_scale
	_starboard.scale = Vector3.ONE * wing_scale
	_tail.scale = Vector3.ONE * tail_scale
	_port_mat.albedo_color.a = lerpf(0.45, 0.98, wing_flash)
	_starboard_mat.albedo_color.a = lerpf(0.45, 0.98, wing_flash)
	_tail_mat.albedo_color.a = lerpf(0.2, 0.98, tail_flash)


func _double_pulse(t: float) -> float:
	var a := 1.0 - smoothstep(0.0, 0.08, absf(t - 0.08))
	var b := 1.0 - smoothstep(0.0, 0.08, absf(t - 0.24))
	return maxf(a, b)


func _single_pulse(t: float) -> float:
	return 1.0 - smoothstep(0.0, 0.09, absf(t - 0.09))
