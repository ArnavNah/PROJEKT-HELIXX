extends Node3D

const ORDNANCE_FLASH_SHADER := preload("res://assets/materials/ordnance_flash.gdshader")
const SHOCKWAVE_SHADER := preload("res://assets/materials/shockwave_ring.gdshader")

const INITIAL_TRACERS := 20
const MAX_TRACERS := 72
const SPARK_POOL_SIZE := 6
const FLASH_POOL_SIZE := 10
const RING_POOL_SIZE := 8

class CosmeticTracer:
	var root: Node3D
	var body: MeshInstance3D
	var head: MeshInstance3D
	var start: Vector3
	var end: Vector3
	var age := 0.0
	var duration := 0.05
	var hot := false
	var thickness_scale := 1.0

class ImpactBurstSlot:
	var node: MeshInstance3D
	var mat: ShaderMaterial
	var age := 1.0
	var duration := 0.095
	var base_scale := 1.0


var active_tracers: int:
	get:
		return _active.size()

var _active: Array[CosmeticTracer] = []
var _free_tracers: Array[CosmeticTracer] = []
var _materials: Dictionary = {}
var _sparks: Array[CPUParticles3D] = []
var _flashes: Array[ImpactBurstSlot] = []
var _rings: Array[ImpactBurstSlot] = []
var _spark_cursor := 0
var _flash_cursor := 0
var _ring_cursor := 0

var _peak_tracers := 0
var _peak_flashes := 0
var _peak_rings := 0
var _tracer_exhaustions := 0
var _flash_exhaustions := 0
var _ring_exhaustions := 0
var _spark_exhaustions := 0

var _streak_mesh: BoxMesh
var _head_mesh: BoxMesh


func _ready() -> void:
	add_to_group(&"combat_vfx")
	_build_pools()


func _build_pools() -> void:
	_streak_mesh = BoxMesh.new()
	_streak_mesh.size = Vector3(0.115, 0.115, 1.0)
	_head_mesh = BoxMesh.new()
	_head_mesh.size = Vector3(0.16, 0.16, 0.45)

	for i in INITIAL_TRACERS:
		_free_tracers.append(_create_tracer())

	# Hard-edged unshaded angular shrapnel shards (white-hot -> fiery orange).
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.vertex_color_use_as_albedo = true
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.11, 0.56, 0.11)
	spark_mesh.material = spark_mat
	var embers := Gradient.new()
	embers.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	embers.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 0.78, 0.18, 1.0),
		Color(1.0, 0.25, 0.04, 1.0),
	])

	for i in SPARK_POOL_SIZE:
		var sp := CPUParticles3D.new()
		sp.top_level = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.emitting = false
		sp.one_shot = true
		sp.explosiveness = 1.0
		sp.amount = 8
		sp.lifetime = 0.15
		sp.mesh = spark_mesh
		sp.particle_flag_align_y = true
		sp.spread = 82.0
		sp.gravity = Vector3(0.0, -14.0, 0.0)
		sp.initial_velocity_min = 7.0
		sp.initial_velocity_max = 18.0
		sp.scale_amount_min = 0.65
		sp.scale_amount_max = 1.25
		sp.color_ramp = embers
		add_child(sp)
		_sparks.append(sp)

	# Hard-edged ordnance starburst impact flashes (white-hot core + amber/orange rim).
	var flash_quad := QuadMesh.new()
	flash_quad.size = Vector2(2.6, 2.6)
	for i in FLASH_POOL_SIZE:
		var mat := ShaderMaterial.new()
		mat.shader = ORDNANCE_FLASH_SHADER
		mat.set_shader_parameter(&"core_color", Color(1.0, 1.0, 1.0, 1.0))
		mat.set_shader_parameter(&"rim_color", Color(1.0, 0.45, 0.08, 1.0))
		mat.set_shader_parameter(&"spikes", 4.0)
		var g := MeshInstance3D.new()
		g.top_level = true
		g.visible = false
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.mesh = flash_quad
		g.material_override = mat
		add_child(g)
		var slot := ImpactBurstSlot.new()
		slot.node = g
		slot.mat = mat
		slot.duration = 0.095
		_flashes.append(slot)

	# Expanding crisp shockwave blast rings on hot / heavy rounds.
	var ring_quad := QuadMesh.new()
	ring_quad.size = Vector2(3.6, 3.6)
	for i in RING_POOL_SIZE:
		var rmat := ShaderMaterial.new()
		rmat.shader = SHOCKWAVE_SHADER
		rmat.set_shader_parameter(&"core_color", Color(1.0, 1.0, 1.0, 1.0))
		rmat.set_shader_parameter(&"rim_color", Color(1.0, 0.56, 0.1, 1.0))
		rmat.set_shader_parameter(&"ring_width", 0.16)
		rmat.set_shader_parameter(&"billboard", true)
		var rn := MeshInstance3D.new()
		rn.top_level = true
		rn.visible = false
		rn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rn.mesh = ring_quad
		rn.material_override = rmat
		add_child(rn)
		var rslot := ImpactBurstSlot.new()
		rslot.node = rn
		rslot.mat = rmat
		rslot.duration = 0.135
		_rings.append(rslot)


func _create_tracer() -> CosmeticTracer:
	var t := CosmeticTracer.new()
	t.root = Node3D.new()
	t.root.top_level = true
	t.root.visible = false
	t.body = MeshInstance3D.new()
	t.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.body.mesh = _streak_mesh
	t.root.add_child(t.body)
	t.head = MeshInstance3D.new()
	t.head.position = Vector3(0.0, 0.0, -0.275)
	t.head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.head.mesh = _head_mesh
	t.root.add_child(t.head)
	add_child(t.root)
	return t


func _unshaded_material(color: Color) -> StandardMaterial3D:
	var key := color.to_rgba32()
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	_materials[key] = mat
	return mat


func reset_pool_stats() -> void:
	_peak_tracers = _active.size()
	_peak_flashes = 0
	_peak_rings = 0
	_tracer_exhaustions = 0
	_flash_exhaustions = 0
	_ring_exhaustions = 0
	_spark_exhaustions = 0


func get_pool_stats() -> Dictionary:
	return {
		"tracers_peak": _peak_tracers,
		"tracers_cap": MAX_TRACERS,
		"tracers_exhaust": _tracer_exhaustions,
		"flashes_peak": _peak_flashes,
		"flashes_cap": FLASH_POOL_SIZE,
		"flashes_exhaust": _flash_exhaustions,
		"rings_peak": _peak_rings,
		"rings_cap": RING_POOL_SIZE,
		"rings_exhaust": _ring_exhaustions,
		"sparks_exhaust": _spark_exhaustions,
	}


## Spawn a purely cosmetic moving tracer + pooled hard-edged ordnance impact flash/sparks.
func spawn_shot(
	origin: Vector3,
	point: Vector3,
	normal: Vector3,
	color: Color,
	hot_color: Color,
	speed: float,
	scale_mult: float,
	hot: bool,
	spawn_impact: bool = true
) -> void:
	var tracer: CosmeticTracer = null
	if not _free_tracers.is_empty():
		tracer = _free_tracers.pop_back()
	elif _active.size() < MAX_TRACERS:
		tracer = _create_tracer()
	else:
		_tracer_exhaustions += 1
		tracer = _active.pop_front()
	tracer.start = origin
	tracer.end = point
	tracer.age = 0.0
	tracer.hot = hot
	tracer.thickness_scale = scale_mult
	tracer.duration = clampf(origin.distance_to(point) / maxf(speed, 100.0), 0.04, 0.075)
	tracer.body.material_override = _unshaded_material(hot_color if hot else color)
	tracer.head.material_override = _unshaded_material(hot_color)
	_place_streak(tracer, 0.0)
	tracer.root.reset_physics_interpolation()
	tracer.root.show()
	_active.append(tracer)
	_peak_tracers = maxi(_peak_tracers, _active.size())

	if spawn_impact:
		spawn_hit_spark(point, normal, hot, color, scale_mult)


func spawn_hit_spark(
	point: Vector3,
	normal: Vector3,
	hot: bool = false,
	rim_color: Color = Color(1.0, 0.45, 0.08, 1.0),
	scale_mult: float = 1.0
) -> void:
	var hit_point := point + normal * 0.08
	var sp := _sparks[_spark_cursor]
	_spark_cursor = (_spark_cursor + 1) % _sparks.size()
	if sp.emitting:
		_spark_exhaustions += 1
	sp.global_position = hit_point
	sp.reset_physics_interpolation()
	sp.direction = normal
	sp.restart()

	var fl := _flashes[_flash_cursor]
	_flash_cursor = (_flash_cursor + 1) % _flashes.size()
	if fl.node.visible:
		_flash_exhaustions += 1
	fl.age = 0.0
	fl.duration = 0.105 if hot else 0.08
	fl.base_scale = (1.32 if hot else 0.92) * scale_mult
	fl.mat.set_shader_parameter(&"rim_color", rim_color)
	fl.mat.set_shader_parameter(&"spin", randf_range(0.0, TAU))
	fl.mat.set_shader_parameter(&"progress", 0.0)
	fl.node.global_position = hit_point
	fl.node.scale = Vector3.ONE * fl.base_scale
	fl.node.reset_physics_interpolation()
	fl.node.show()
	var active_fl := 0
	for item in _flashes:
		if item.node.visible:
			active_fl += 1
	_peak_flashes = maxi(_peak_flashes, active_fl)

	if hot or scale_mult > 1.15:
		var rg := _rings[_ring_cursor]
		_ring_cursor = (_ring_cursor + 1) % _rings.size()
		if rg.node.visible:
			_ring_exhaustions += 1
		rg.age = 0.0
		rg.duration = 0.135
		rg.base_scale = (1.15 if hot else 0.9) * scale_mult
		rg.mat.set_shader_parameter(&"rim_color", rim_color)
		rg.mat.set_shader_parameter(&"progress", 0.0)
		rg.node.global_position = hit_point
		rg.node.scale = Vector3.ONE * rg.base_scale
		rg.node.reset_physics_interpolation()
		rg.node.show()
		var active_rg := 0
		for item in _rings:
			if item.node.visible:
				active_rg += 1
		_peak_rings = maxi(_peak_rings, active_rg)


func _physics_process(delta: float) -> void:
	for fl in _flashes:
		if not fl.node.visible:
			continue
		fl.age += delta
		if fl.age >= fl.duration:
			fl.node.hide()
		else:
			var t := fl.age / fl.duration
			fl.mat.set_shader_parameter(&"progress", t)
			fl.node.scale = Vector3.ONE * (fl.base_scale * lerpf(1.15, 0.72, t))

	for rg in _rings:
		if not rg.node.visible:
			continue
		rg.age += delta
		if rg.age >= rg.duration:
			rg.node.hide()
		else:
			var t := rg.age / rg.duration
			rg.mat.set_shader_parameter(&"progress", t)

	var i := 0
	while i < _active.size():
		var t := _active[i]
		t.age += delta
		if t.age < t.duration:
			_place_streak(t, minf(1.0, (t.age + delta * 0.5) / t.duration))
			i += 1
			continue
		t.root.hide()
		_free_tracers.append(t)
		_active.remove_at(i)


func _place_streak(t: CosmeticTracer, progress: float) -> void:
	var travel := t.end - t.start
	var length_m := travel.length()
	if length_m < 0.001:
		t.root.global_position = t.end
		return
	var streak := minf(4.8 if t.hot else 3.4, length_m * (0.28 if t.hot else 0.21))
	var thickness := (1.35 if t.hot else 0.92) * t.thickness_scale
	var up := Vector3.BACK if absf(travel.y) > 0.999 * length_m else Vector3.UP
	var axis := Basis.looking_at(travel, up)
	axis.x *= thickness
	axis.y *= thickness
	axis.z *= streak
	var along := lerpf(streak * 0.5, length_m - streak * 0.5, progress)
	t.root.global_transform = Transform3D(axis, t.start + travel.normalized() * along)
