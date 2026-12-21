extends MeshInstance3D

## Reusable ground impact ring + optional incoming laser line for enemy rockets and AA bursts.
signal expired

const SEGMENTS := 32

var _mesh := ImmediateMesh.new()
var _center := Vector3.ZERO
var _origin := Vector3.INF
var _radius := 4.0
var _duration := 1.0
var _elapsed := 0.0
var _active := false


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	material_override = mat
	mesh = _mesh
	set_process(false)


func start_telegraph(
	target_pos: Vector3, radius: float, duration: float, laser_origin: Vector3 = Vector3.INF
) -> void:
	_center = target_pos + Vector3(0.0, 0.11, 0.0)
	_origin = laser_origin
	_radius = maxf(radius, 0.5)
	_duration = maxf(duration, 0.05)
	_elapsed = 0.0
	_active = true
	show()
	set_process(true)
	_redraw(0.0)


func cancel_telegraph() -> void:
	_active = false
	_mesh.clear_surfaces()
	hide()
	set_process(false)


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed >= _duration:
		cancel_telegraph()
		expired.emit()
		return
	_redraw(clampf(_elapsed / _duration, 0.0, 1.0))


func _redraw(t: float) -> void:
	_mesh.clear_surfaces()
	var pulse := 0.5 + 0.5 * sin(t * TAU * 4.0)
	var danger := Color(1.0, 0.24, 0.14).lerp(Color(1.0, 0.72, 0.2), pulse * (1.0 - t * 0.5))

	# Outer crisp danger perimeter ring.
	var outer_inner := maxf(_radius - 0.22, 0.1)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	_mesh.surface_set_color(Color(danger, lerpf(0.65, 0.98, t)))
	for i in range(SEGMENTS + 1):
		var a := TAU * float(i) / float(SEGMENTS)
		var dir := Vector3(cos(a), 0.0, sin(a))
		_mesh.surface_add_vertex(_center + dir * outer_inner)
		_mesh.surface_add_vertex(_center + dir * _radius)
	_mesh.surface_end()

	# Expanding fill ring showing exact impact countdown.
	var fill_r := _radius * t
	if fill_r > 0.05:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		_mesh.surface_set_color(Color(danger, 0.18 + 0.22 * t))
		for i in range(SEGMENTS + 1):
			var a := TAU * float(i) / float(SEGMENTS)
			var dir := Vector3(cos(a), 0.0, sin(a))
			_mesh.surface_add_vertex(_center)
			_mesh.surface_add_vertex(_center + dir * fill_r)
		_mesh.surface_end()

	# Optional incoming laser sightline.
	if _origin.is_finite():
		_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		_mesh.surface_set_color(Color(danger, 0.85))
		_mesh.surface_add_vertex(_origin)
		_mesh.surface_set_color(Color(danger, 0.35))
		_mesh.surface_add_vertex(_center)
		_mesh.surface_end()
