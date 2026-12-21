extends MeshInstance3D

## Short world-space strips traced by the stub wings during a maneuver.
@export var right_tip := Vector3(2.94, -0.1, 0.55)
@export_range(0.05, 0.5, 0.01, "suffix:s") var lifetime := 0.22
@export_range(0.0, 0.6, 0.01, "suffix:m") var width := 0.24

var _strip := ImmediateMesh.new()
var _poses: Array[Transform3D] = []
var _strengths: Array[float] = []


func _ready() -> void:
	mesh = _strip


func advance(delta: float, pose: Transform3D, strength: float) -> void:
	if strength < 0.01 and _poses.is_empty():
		return
	_strip.clear_surfaces()
	_poses.push_front(pose)
	_strengths.push_front(strength)
	var max_poses := maxi(2, ceili(lifetime / maxf(delta, 0.0001)))
	while _poses.size() > max_poses:
		_poses.pop_back()
		_strengths.pop_back()
	if _strengths.max() < 0.01:
		_poses.clear()
		_strengths.clear()
		return
	var camera := get_viewport().get_camera_3d()
	if not camera or _poses.size() < 2:
		return
	for side in [-1.0, 1.0]:
		var tip := right_tip * Vector3(side, 1.0, 1.0)
		_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var across := camera.global_basis.x
		for i in _poses.size():
			var point := _poses[i] * tip
			var next := _poses[mini(i + 1, _poses.size() - 1)] * tip
			var normal := (next - point).cross(camera.global_basis.z)
			if not normal.is_zero_approx():
				# Keep the strip from twisting when a wing reverses on screen.
				across = normal.normalized() if normal.dot(across) >= 0.0 else -normal.normalized()
			var fade := maxf(0.0, _strengths[i] * (1.0 - i * delta / lifetime))
			var edge := across * width * 0.5 * sqrt(fade)
			_strip.surface_set_color(Color(0.78, 0.93, 1.0, 0.72 * fade))
			_strip.surface_add_vertex(point - edge)
			_strip.surface_add_vertex(point + edge)
		_strip.surface_end()
