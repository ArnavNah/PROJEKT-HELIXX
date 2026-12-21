extends Node3D

const TRACER_SHADER := preload("res://assets/materials/tracer_round.gdshader")
const ORDNANCE_FLASH_SHADER := preload("res://assets/materials/ordnance_flash.gdshader")
const SHOCKWAVE_SHADER := preload("res://assets/materials/shockwave_ring.gdshader")

const INITIAL_TRACERS := 24
const MAX_TRACERS := 88
const SPARK_POOL_SIZE := 10
const FLASH_POOL_SIZE := 14
const RING_POOL_SIZE := 12

@export_group("Visual Tuning")
@export_range(0.5, 4.0, 0.05) var global_tracer_thickness_mult := 1.0
@export_range(0.5, 3.0, 0.05) var global_tracer_length_mult := 1.0
@export_range(0.5, 3.0, 0.05) var global_impact_scale_mult := 1.0
## Fraction of cosmetic tracer flight at which non-lethal impact sparks/flash pop (separates muzzle & hit).
@export_range(0.0, 1.0, 0.05) var impact_arrival_fraction := 0.72

class CosmeticTracer:
	var root: Node3D
	var body: MeshInstance3D
	var head: MeshInstance3D
	var start: Vector3
	var end: Vector3
	var normal: Vector3
	var rim_color: Color
	var age := 0.0
	var duration := 0.075
	var hot := false
	var thickness_scale := 2.15
	var length_scale := 1.5
	var impact_scale := 1.5
	var impact_ring := false
	var impact_pending := false

class ImpactBurstSlot:
	var node: MeshInstance3D
	var mat: ShaderMaterial
	var age := 1.0
	var duration := 0.1
	var base_scale := 1.0


var active_tracers: int:
	get:
		return _active.size()

var _active: Array[CosmeticTracer] = []
var _free_tracers: Array[CosmeticTracer] = []
var _tracer_materials: Dictionary = {}
var _head_materials: Dictionary = {}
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

var _streak_mesh: CylinderMesh
var _head_mesh: CylinderMesh


func _ready() -> void:
	add_to_group(&"combat_vfx")
	_build_pools()


func _build_pools() -> void:
	# Unit-height 6-sided tapered shell trail calibrated to 0.08 m baseline diameter (top_radius = 0.042).
	_streak_mesh = CylinderMesh.new()
	_streak_mesh.top_radius = 0.042
	_streak_mesh.bottom_radius = 0.007
	_streak_mesh.height = 1.0
	_streak_mesh.radial_segments = 6
	_streak_mesh.rings = 0

	# Distinct pointed bright projectile head fitting inside the normalized [-0.5, +0.5] streak bounds.
	_head_mesh = CylinderMesh.new()
	_head_mesh.top_radius = 0.012
	_head_mesh.bottom_radius = 0.050
	_head_mesh.height = 0.24
	_head_mesh.radial_segments = 6
	_head_mesh.rings = 0

	for i in INITIAL_TRACERS:
		_free_tracers.append(_create_tracer())

	# Hard-edged high-contrast angular shrapnel shards (white-hot -> gold -> deep fiery orange).
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.vertex_color_use_as_albedo = true
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.15, 0.78, 0.15)
	spark_mesh.material = spark_mat
	var embers := Gradient.new()
	embers.offsets = PackedFloat32Array([0.0, 0.32, 0.72, 1.0])
	embers.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 0.84, 0.18, 1.0),
		Color(1.0, 0.34, 0.05, 1.0),
		Color(0.28, 0.08, 0.02, 1.0),
	])

	for i in SPARK_POOL_SIZE:
		var sp := CPUParticles3D.new()
		sp.top_level = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.emitting = false
		sp.one_shot = true
		sp.explosiveness = 1.0
		sp.amount = 9
		sp.lifetime = 0.17
		sp.mesh = spark_mesh
		sp.particle_flag_align_y = true
		sp.spread = 84.0
		sp.gravity = Vector3(0.0, -14.0, 0.0)
		sp.initial_velocity_min = 8.5
		sp.initial_velocity_max = 21.0
		sp.scale_amount_min = 0.7
		sp.scale_amount_max = 1.35
		sp.color_ramp = embers
		add_child(sp)
		_sparks.append(sp)

	# Hard-edged ordnance starburst impact flashes (~1.5x scaled for clear gray-terrain readability).
	var flash_quad := QuadMesh.new()
	flash_quad.size = Vector2(2.8, 2.8)
	for i in FLASH_POOL_SIZE:
		var mat := ShaderMaterial.new()
		mat.shader = ORDNANCE_FLASH_SHADER
		mat.set_shader_parameter(&"core_color", Color(1.0, 1.0, 0.96, 1.0))
		mat.set_shader_parameter(&"rim_color", Color(1.0, 0.42, 0.06, 1.0))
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
		slot.duration = 0.105
		_flashes.append(slot)

	# Expanding crisp shockwave blast rings on hot / heavy rounds.
	var ring_quad := QuadMesh.new()
	ring_quad.size = Vector2(4.0, 4.0)
	for i in RING_POOL_SIZE:
		var rmat := ShaderMaterial.new()
		rmat.shader = SHOCKWAVE_SHADER
		rmat.set_shader_parameter(&"core_color", Color(1.0, 1.0, 0.95, 1.0))
		rmat.set_shader_parameter(&"rim_color", Color(1.0, 0.48, 0.08, 1.0))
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
		rslot.duration = 0.14
		_rings.append(rslot)


func _create_tracer() -> CosmeticTracer:
	var t := CosmeticTracer.new()
	t.root = Node3D.new()
	t.root.top_level = true
	t.root.visible = false
	# Total projectile + tapered tail strictly spans local Z [-0.50 (nose tip), +0.50 (tail tip)].
	t.body = MeshInstance3D.new()
	t.body.position = Vector3(0.0, 0.0, 0.11)
	t.body.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	t.body.scale = Vector3(1.0, 0.78, 1.0)
	t.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.body.mesh = _streak_mesh
	t.root.add_child(t.body)
	t.head = MeshInstance3D.new()
	t.head.position = Vector3(0.0, 0.0, -0.38)
	t.head.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	t.head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.head.mesh = _head_mesh
	t.root.add_child(t.head)
	add_child(t.root)
	return t


func _tracer_material(outer: Color, core: Color) -> ShaderMaterial:
	var key := "%d_%d" % [outer.to_rgba32(), core.to_rgba32()]
	if _tracer_materials.has(key):
		return _tracer_materials[key]
	var mat := ShaderMaterial.new()
	mat.shader = TRACER_SHADER
	mat.set_shader_parameter(&"core_color", core)
	mat.set_shader_parameter(&"outer_color", outer)
	mat.set_shader_parameter(&"tail_color", outer.lerp(Color(1.0, 0.2, 0.02, 1.0), 0.65))
	_tracer_materials[key] = mat
	return mat


func _head_material(color: Color) -> StandardMaterial3D:
	var key := color.to_rgba32()
	if _head_materials.has(key):
		return _head_materials[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	_head_materials[key] = mat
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


## Spawn a purely cosmetic large tapered tracer + pooled high-contrast ordnance impact.
## Instant hitscan damage has already been applied by WeaponHardpoint.
func spawn_shot(
	origin: Vector3,
	point: Vector3,
	normal: Vector3,
	data: WeaponData,
	hot: bool,
	lethal: bool = false
) -> void:
	var tracer: CosmeticTracer = null
	if not _free_tracers.is_empty():
		tracer = _free_tracers.pop_back()
	elif _active.size() < MAX_TRACERS:
		tracer = _create_tracer()
	else:
		_tracer_exhaustions += 1
		tracer = _active.pop_front()
		if tracer.impact_pending:
			tracer.impact_pending = false
			spawn_hit_spark(tracer.end, tracer.normal, tracer.hot, tracer.rim_color, tracer.impact_scale, tracer.impact_ring)

	var dist := origin.distance_to(point)
	var min_dur := maxf(data.tracer_min_duration, 0.03)
	var max_dur := maxf(data.tracer_max_duration, min_dur)
	tracer.start = origin
	tracer.end = point
	tracer.normal = normal
	tracer.rim_color = data.tracer_color
	tracer.age = 0.0
	tracer.hot = hot
	tracer.thickness_scale = data.tracer_scale * data.tracer_thickness_scale * global_tracer_thickness_mult
	tracer.length_scale = data.tracer_length_scale * global_tracer_length_mult
	tracer.impact_scale = data.impact_scale * global_impact_scale_mult
	tracer.impact_ring = hot or data.impact_ring_every_shot
	tracer.duration = clampf(dist / maxf(data.tracer_speed, 100.0), min_dur, max_dur)

	var outer_col := data.tracer_color.lerp(data.tracer_hot_color, 0.25) if hot else data.tracer_color
	tracer.body.material_override = _tracer_material(outer_col, Color(1.0, 1.0, 0.96, 1.0))
	tracer.head.material_override = _head_material(Color.WHITE if hot else data.tracer_hot_color)

	_place_streak(tracer, 0.0)
	tracer.root.reset_physics_interpolation()
	tracer.root.show()
	_active.append(tracer)
	_peak_tracers = maxi(_peak_tracers, _active.size())

	# Separate muzzle flash and cosmetic impact cleanly on non-lethal hits; keep lethal blasts instant.
	if lethal or impact_arrival_fraction <= 0.01:
		tracer.impact_pending = false
		spawn_hit_spark(point, normal, hot, data.tracer_color, tracer.impact_scale, tracer.impact_ring)
	else:
		tracer.impact_pending = true


func spawn_hit_spark(
	point: Vector3,
	normal: Vector3,
	hot: bool = false,
	rim_color: Color = Color(1.0, 0.45, 0.08, 1.0),
	impact_scale: float = 1.5,
	with_ring: bool = false
) -> void:
	var hit_point := point + normal * 0.1
	var sp := _sparks[_spark_cursor]
	_spark_cursor = (_spark_cursor + 1) % _sparks.size()
	if sp.emitting:
		_spark_exhaustions += 1
	sp.global_position = hit_point
	sp.scale = Vector3.ONE * clampf(impact_scale * 0.82, 0.85, 2.2)
	sp.reset_physics_interpolation()
	sp.direction = normal
	sp.restart()

	var fl := _flashes[_flash_cursor]
	_flash_cursor = (_flash_cursor + 1) % _flashes.size()
	if fl.node.visible:
		_flash_exhaustions += 1
	fl.age = 0.0
	fl.duration = 0.115 if hot else 0.088
	fl.base_scale = (1.18 if hot else 0.9) * impact_scale
	fl.mat.set_shader_parameter(&"rim_color", rim_color)
	fl.mat.set_shader_parameter(&"spikes", 6.0 if hot else 4.0)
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

	if with_ring or hot:
		var rg := _rings[_ring_cursor]
		_ring_cursor = (_ring_cursor + 1) % _rings.size()
		if rg.node.visible:
			_ring_exhaustions += 1
		rg.age = 0.0
		rg.duration = 0.14
		rg.base_scale = (1.08 if hot else 0.88) * impact_scale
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
			fl.node.scale = Vector3.ONE * (fl.base_scale * lerpf(1.2, 0.72, t))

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
		var progress := clampf(t.age / maxf(t.duration, 0.001), 0.0, 1.0)
		if t.impact_pending and progress >= impact_arrival_fraction:
			t.impact_pending = false
			spawn_hit_spark(t.end, t.normal, t.hot, t.rim_color, t.impact_scale, t.impact_ring)
		if t.age < t.duration:
			_place_streak(t, minf(1.0, (t.age + delta * 0.5) / t.duration))
			i += 1
			continue
		if t.impact_pending:
			t.impact_pending = false
			spawn_hit_spark(t.end, t.normal, t.hot, t.rim_color, t.impact_scale, t.impact_ring)
		t.root.hide()
		_free_tracers.append(t)
		_active.remove_at(i)


func _place_streak(t: CosmeticTracer, progress: float) -> void:
	var travel := t.end - t.start
	var length_m := travel.length()
	if length_m < 0.001:
		t.root.global_position = t.end
		return
	var base_len := (5.4 if t.hot else 3.8) * t.length_scale
	var max_frac := 0.45 if t.hot else 0.38
	var streak := clampf(minf(base_len, length_m * max_frac), 0.45, length_m)
	var thickness := (1.22 if t.hot else 1.0) * t.thickness_scale
	var up := Vector3.BACK if absf(travel.y) > 0.999 * length_m else Vector3.UP
	var axis := Basis.looking_at(travel, up)
	axis.x *= thickness
	axis.y *= thickness
	axis.z *= streak
	# Nose tip starts emerging at muzzle and finishes flush on the impact point without overshooting.
	var half_s := streak * 0.5
	var along := lerpf(minf(half_s, length_m * 0.5), maxf(length_m - half_s, length_m * 0.5), progress)
	t.root.global_transform = Transform3D(axis, t.start + travel.normalized() * along)
