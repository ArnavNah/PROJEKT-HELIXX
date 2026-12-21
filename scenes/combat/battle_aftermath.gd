extends Node3D

const SMOKE_TEX := preload("res://assets/textures/kenney_particles/smoke_07.png")
const ORDNANCE_FLASH_SHADER := preload("res://assets/materials/ordnance_flash.gdshader")
const SHOCKWAVE_SHADER := preload("res://assets/materials/shockwave_ring.gdshader")

const DEBRIS_POOL_SIZE := 6
const SCORCH_POOL_SIZE := 24
const SCORCH_LIFETIME := 14.0
const WORLD_MASK := 1

@export_range(2.0, 25.0, 0.5, "suffix:m") var max_scorch_drop_m := 9.0

class ScorchSlot:
	var mesh: MeshInstance3D
	var mat: StandardMaterial3D
	var age := SCORCH_LIFETIME

class BlastSlot:
	var star: MeshInstance3D
	var star_mat: ShaderMaterial
	var ring: MeshInstance3D
	var ring_mat: ShaderMaterial
	var age := 1.0
	var star_duration := 0.21
	var ring_duration := 0.30
	var base_scale := 1.0


var _debris_pool: Array[CPUParticles3D] = []
var _smoke_pool: Array[CPUParticles3D] = []
var _spark_pool: Array[CPUParticles3D] = []
var _blast_pool: Array[BlastSlot] = []
var _scorch_pool: Array[ScorchSlot] = []
var _debris_cursor := 0
var _scorch_cursor := 0
var _peak_blasts := 0
var _blast_exhaustions := 0
var _peak_scorches := 0
var _scorch_exhaustions := 0
var _scorch_query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	add_to_group(&"battle_aftermath")
	_scorch_query.collision_mask = WORLD_MASK
	_scorch_query.collide_with_bodies = true
	_scorch_query.collide_with_areas = false
	_scorch_query.hit_from_inside = false
	_build_pools()


func _build_pools() -> void:
	var debris_mat := StandardMaterial3D.new()
	debris_mat.vertex_color_use_as_albedo = true
	debris_mat.roughness = 0.85
	var debris_mesh := BoxMesh.new()
	debris_mesh.size = Vector3(0.34, 0.14, 0.44)
	debris_mesh.material = debris_mat
	var debris_ramp := Gradient.new()
	debris_ramp.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	debris_ramp.colors = PackedColorArray([
		Color(1.0, 0.92, 0.45, 1.0),
		Color(0.3, 0.23, 0.18, 1.0),
		Color(0.14, 0.15, 0.16, 1.0),
	])

	# Chunky faceted low-poly military ordnance fireball -> charcoal-olive smoke puffs.
	var puff_mat := StandardMaterial3D.new()
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.vertex_color_use_as_albedo = true
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.85
	puff_mesh.height = 1.65
	puff_mesh.radial_segments = 6
	puff_mesh.rings = 3
	puff_mesh.material = puff_mat
	var puff_ramp := Gradient.new()
	puff_ramp.offsets = PackedFloat32Array([0.0, 0.14, 0.38, 1.0])
	puff_ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 0.95, 1.0),
		Color(1.0, 0.56, 0.1, 1.0),
		Color(0.24, 0.24, 0.21, 1.0),
		Color(0.14, 0.16, 0.15, 1.0),
	])
	var puff_scale := Curve.new()
	puff_scale.add_point(Vector2(0.0, 0.45))
	puff_scale.add_point(Vector2(0.22, 1.15))
	puff_scale.add_point(Vector2(0.75, 0.85))
	puff_scale.add_point(Vector2(1.0, 0.02))

	# High-contrast radial ordnance shrapnel streaks.
	var shrapnel_mat := StandardMaterial3D.new()
	shrapnel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shrapnel_mat.vertex_color_use_as_albedo = true
	var shrapnel_mesh := BoxMesh.new()
	shrapnel_mesh.size = Vector3(0.14, 0.95, 0.14)
	shrapnel_mesh.material = shrapnel_mat
	var shrapnel_ramp := Gradient.new()
	shrapnel_ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	shrapnel_ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 0.72, 0.14, 1.0),
		Color(1.0, 0.24, 0.04, 1.0),
	])

	var star_quad := QuadMesh.new()
	star_quad.size = Vector2(8.8, 8.8)
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(11.5, 11.5)

	for i in DEBRIS_POOL_SIZE:
		var d := CPUParticles3D.new()
		d.top_level = true
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.emitting = false
		d.one_shot = true
		d.explosiveness = 0.96
		d.amount = 14
		d.lifetime = 0.85
		d.mesh = debris_mesh
		d.direction = Vector3.UP
		d.spread = 70.0
		d.gravity = Vector3(0.0, -24.0, 0.0)
		d.initial_velocity_min = 7.0
		d.initial_velocity_max = 17.5
		d.angular_velocity_min = -360.0
		d.angular_velocity_max = 360.0
		d.scale_amount_min = 0.55
		d.scale_amount_max = 1.25
		d.color_ramp = debris_ramp
		add_child(d)
		_debris_pool.append(d)

		var s := CPUParticles3D.new()
		s.top_level = true
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.emitting = false
		s.one_shot = true
		s.explosiveness = 0.72
		s.amount = 11
		s.lifetime = 1.45
		s.mesh = puff_mesh
		s.direction = Vector3.UP
		s.spread = 55.0
		s.gravity = Vector3(0.0, 2.8, 0.0)
		s.initial_velocity_min = 2.0
		s.initial_velocity_max = 6.2
		s.damping_min = 2.5
		s.damping_max = 4.5
		s.angular_velocity_min = -90.0
		s.angular_velocity_max = 90.0
		s.scale_amount_min = 0.65
		s.scale_amount_max = 1.35
		s.scale_amount_curve = puff_scale
		s.color_ramp = puff_ramp
		add_child(s)
		_smoke_pool.append(s)

		var sp := CPUParticles3D.new()
		sp.top_level = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.emitting = false
		sp.one_shot = true
		sp.explosiveness = 1.0
		sp.amount = 16
		sp.lifetime = 0.24
		sp.mesh = shrapnel_mesh
		sp.particle_flag_align_y = true
		sp.direction = Vector3.UP
		sp.spread = 115.0
		sp.gravity = Vector3(0.0, -14.0, 0.0)
		sp.initial_velocity_min = 12.0
		sp.initial_velocity_max = 26.0
		sp.scale_amount_min = 0.65
		sp.scale_amount_max = 1.25
		sp.color_ramp = shrapnel_ramp
		add_child(sp)
		_spark_pool.append(sp)

		var smat := ShaderMaterial.new()
		smat.shader = ORDNANCE_FLASH_SHADER
		smat.set_shader_parameter(&"core_color", Color(1.0, 1.0, 1.0, 1.0))
		smat.set_shader_parameter(&"rim_color", Color(1.0, 0.36, 0.06, 1.0))
		smat.set_shader_parameter(&"spikes", 6.0)
		var star := MeshInstance3D.new()
		star.top_level = true
		star.visible = false
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.mesh = star_quad
		star.material_override = smat
		add_child(star)

		var rmat := ShaderMaterial.new()
		rmat.shader = SHOCKWAVE_SHADER
		rmat.set_shader_parameter(&"core_color", Color(1.0, 1.0, 1.0, 1.0))
		rmat.set_shader_parameter(&"rim_color", Color(1.0, 0.5, 0.08, 1.0))
		rmat.set_shader_parameter(&"ring_width", 0.14)
		rmat.set_shader_parameter(&"billboard", false)
		var ring := MeshInstance3D.new()
		ring.top_level = true
		ring.visible = false
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.mesh = ring_plane
		ring.material_override = rmat
		add_child(ring)

		var bslot := BlastSlot.new()
		bslot.star = star
		bslot.star_mat = smat
		bslot.ring = ring
		bslot.ring_mat = rmat
		_blast_pool.append(bslot)

	for i in SCORCH_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_texture = SMOKE_TEX
		mat.albedo_color = Color(0.06, 0.065, 0.07, 0.0)
		var plane := PlaneMesh.new()
		plane.size = Vector2(5.8, 5.8)
		plane.material = mat
		var node := MeshInstance3D.new()
		node.top_level = true
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.mesh = plane
		add_child(node)
		var slot := ScorchSlot.new()
		slot.mesh = node
		slot.mat = mat
		_scorch_pool.append(slot)


func reset_pool_stats() -> void:
	_peak_blasts = 0
	_blast_exhaustions = 0
	_peak_scorches = 0
	_scorch_exhaustions = 0


func get_pool_stats() -> Dictionary:
	return {
		"blasts_peak": _peak_blasts,
		"blasts_cap": DEBRIS_POOL_SIZE,
		"blasts_exhaust": _blast_exhaustions,
		"scorches_peak": _peak_scorches,
		"scorches_cap": SCORCH_POOL_SIZE,
		"scorches_exhaust": _scorch_exhaustions,
	}


func spawn_destruction(world_pos: Vector3, ground_y: float = 0.0, blast_scale: float = 1.0) -> void:
	var idx := _debris_cursor
	_debris_cursor = (_debris_cursor + 1) % DEBRIS_POOL_SIZE
	var d := _debris_pool[idx]
	d.global_position = world_pos
	d.scale = Vector3.ONE * blast_scale
	d.reset_physics_interpolation()
	d.restart()

	var s := _smoke_pool[idx]
	s.global_position = world_pos
	s.scale = Vector3.ONE * blast_scale
	s.reset_physics_interpolation()
	s.restart()

	var sp := _spark_pool[idx]
	sp.global_position = world_pos
	sp.scale = Vector3.ONE * blast_scale
	sp.reset_physics_interpolation()
	sp.restart()

	var blast := _blast_pool[idx]
	if blast.star.visible or blast.ring.visible:
		_blast_exhaustions += 1
	blast.age = 0.0
	blast.base_scale = blast_scale
	blast.star_mat.set_shader_parameter(&"spin", randf_range(0.0, TAU))
	blast.star_mat.set_shader_parameter(&"progress", 0.0)
	blast.star.global_position = world_pos
	blast.star.scale = Vector3.ONE * blast_scale
	blast.star.reset_physics_interpolation()
	blast.star.show()

	var surface_hit := _find_scorch_surface(world_pos)
	var ring_y := world_pos.y
	if not surface_hit.is_empty():
		ring_y = maxf(surface_hit.position.y + 0.18, world_pos.y)
	elif ground_y > -1000.0 and absf(world_pos.y - ground_y) <= max_scorch_drop_m:
		ring_y = maxf(ground_y + 0.18, world_pos.y)

	blast.ring_mat.set_shader_parameter(&"progress", 0.0)
	blast.ring.global_position = Vector3(world_pos.x, ring_y, world_pos.z)
	blast.ring.rotation = Vector3(0.0, randf_range(0.0, TAU), 0.0)
	blast.ring.scale = Vector3.ONE * blast_scale
	blast.ring.reset_physics_interpolation()
	blast.ring.show()

	# Place ground/rooftop scorch only when a real upward-facing world surface sits directly beneath.
	# High-altitude airborne kills skip ground scorches while preserving full explosion, debris & smoke.
	if not surface_hit.is_empty():
		var hit_pos: Vector3 = surface_hit.position
		var hit_normal: Vector3 = surface_hit.normal
		var slot := _scorch_pool[_scorch_cursor]
		_scorch_cursor = (_scorch_cursor + 1) % SCORCH_POOL_SIZE
		if slot.mesh.visible:
			_scorch_exhaustions += 1
		slot.age = 0.0
		slot.mat.albedo_color = Color(0.06, 0.065, 0.07, 0.78)
		slot.mesh.global_position = hit_pos + hit_normal * 0.065
		slot.mesh.global_basis = _align_up(hit_normal).rotated(hit_normal, randf_range(0.0, TAU))
		slot.mesh.scale = Vector3.ONE * (blast_scale * randf_range(0.85, 1.2))
		slot.mesh.reset_physics_interpolation()
		slot.mesh.show()

	var active_blasts := 0
	for b in _blast_pool:
		if b.star.visible or b.ring.visible:
			active_blasts += 1
	_peak_blasts = maxi(_peak_blasts, active_blasts)
	var active_scorches := 0
	for sc in _scorch_pool:
		if sc.mesh.visible:
			active_scorches += 1
	_peak_scorches = maxi(_peak_scorches, active_scorches)


func _find_scorch_surface(world_pos: Vector3) -> Dictionary:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return {}
	_scorch_query.from = world_pos + Vector3.UP * 0.5
	_scorch_query.to = world_pos + Vector3.DOWN * max_scorch_drop_m
	var hit := world.direct_space_state.intersect_ray(_scorch_query)
	if hit.is_empty():
		return {}
	if (hit.normal as Vector3).y < 0.7:
		return {}
	return hit


func _align_up(normal: Vector3) -> Basis:
	var up := normal.normalized()
	if up.y > 0.999:
		return Basis.IDENTITY
	var ref := Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT
	var right := ref.cross(up).normalized()
	var back := right.cross(up).normalized()
	return Basis(right, up, back)


func _process(delta: float) -> void:
	for blast in _blast_pool:
		if not blast.star.visible and not blast.ring.visible:
			continue
		blast.age += delta
		if blast.star.visible:
			if blast.age >= blast.star_duration:
				blast.star.hide()
			else:
				var st := blast.age / blast.star_duration
				blast.star_mat.set_shader_parameter(&"progress", st)
				blast.star.scale = Vector3.ONE * (blast.base_scale * lerpf(1.22, 0.78, st))
		if blast.ring.visible:
			if blast.age >= blast.ring_duration:
				blast.ring.hide()
			else:
				var rt := blast.age / blast.ring_duration
				blast.ring_mat.set_shader_parameter(&"progress", rt)

	for slot in _scorch_pool:
		if not slot.mesh.visible:
			continue
		slot.age += delta
		if slot.age >= SCORCH_LIFETIME:
			slot.mesh.hide()
		else:
			var fade := 1.0 - smoothstep(SCORCH_LIFETIME * 0.55, SCORCH_LIFETIME, slot.age)
			slot.mat.albedo_color.a = 0.78 * fade
