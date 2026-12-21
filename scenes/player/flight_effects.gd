extends Node3D

const GHOST_POOL_SIZE := 5
const GHOST_LIFETIME := 0.28

class GhostSlot:
	var root: Node3D
	var mat: StandardMaterial3D
	var age := GHOST_LIFETIME
	var base_color := Color(0.45, 0.98, 0.84, 0.5)


@export_range(5.0, 20.0, 0.5, "suffix:m") var wash_height := 12.0

var _ghosts: Array[GhostSlot] = []
var _ghost_cursor := 0
var _jink_trail_left := 0.0
var _jink_spawn_timer := 0.0

@onready var _dust: CPUParticles3D = $Dust
@onready var _sparks: CPUParticles3D = $Sparks
@onready var _flash: CPUParticles3D = $Flash
@onready var _damage_smoke: CPUParticles3D = $DamageSmoke
@onready var _damage_sparks: CPUParticles3D = $DamageSparks


func _ready() -> void:
	# Emit away from the hub. World-space particles stay behind as the aircraft moves.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in 32:
		var outward := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 32.0)
		points.append(outward * 2.6)
		normals.append((outward + Vector3.UP * 0.16).normalized())
	_dust.emission_points = points
	_dust.emission_normals = normals
	_setup_ghost_pool()


func _setup_ghost_pool() -> void:
	var fuselage := BoxMesh.new()
	fuselage.size = Vector3(1.5, 1.0, 5.2)
	var wings := BoxMesh.new()
	wings.size = Vector3(5.6, 0.24, 1.35)
	var tail := BoxMesh.new()
	tail.size = Vector3(0.42, 0.55, 4.6)

	for i in GHOST_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_color = Color(0.45, 0.98, 0.84, 0.0)

		var root := Node3D.new()
		root.top_level = true
		root.visible = false
		var m1 := MeshInstance3D.new()
		m1.mesh = fuselage
		m1.material_override = mat
		m1.position = Vector3(0.0, 0.0, -0.7)
		m1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m1)

		var m2 := MeshInstance3D.new()
		m2.mesh = wings
		m2.material_override = mat
		m2.position = Vector3(0.0, -0.1, 0.1)
		m2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m2)

		var m3 := MeshInstance3D.new()
		m3.mesh = tail
		m3.material_override = mat
		m3.position = Vector3(0.0, 0.35, 3.6)
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m3)

		add_child(root)
		var slot := GhostSlot.new()
		slot.root = root
		slot.mat = mat
		_ghosts.append(slot)


func update_dust(ground: RayCast3D, body_height: float) -> void:
	if not ground.is_colliding() or ground.get_collision_normal().y < 0.85:
		_dust.emitting = false
		return
	var point := ground.get_collision_point()
	var strength := 1.0 - smoothstep(4.0, wash_height, body_height - point.y)
	var was_emitting := _dust.emitting
	_dust.emitting = strength > 0.01
	if _dust.emitting:
		var next_position := point + Vector3.UP * 0.18
		var jumped := not was_emitting or _dust.global_position.distance_squared_to(next_position) > 9.0
		_dust.global_position = next_position
		if jumped:
			_dust.reset_physics_interpolation()
		_dust.scale_amount_max = 1.7 * sqrt(strength)
		_dust.scale_amount_min = _dust.scale_amount_max * 0.45


func start_jink_trail(visual_root: Node3D, roll_duration: float) -> void:
	_jink_trail_left = roll_duration * 0.85
	_jink_spawn_timer = 0.0
	_spawn_ghost(visual_root.global_transform, Color(0.45, 0.98, 0.84, 0.42))


func pulse_perfect_jink(visual_root: Node3D) -> void:
	_spawn_ghost(visual_root.global_transform, Color(1.0, 0.85, 0.32, 0.65))


func _spawn_ghost(pose: Transform3D, color: Color) -> void:
	var slot := _ghosts[_ghost_cursor]
	_ghost_cursor = (_ghost_cursor + 1) % GHOST_POOL_SIZE
	slot.age = 0.0
	slot.base_color = color
	slot.mat.albedo_color = color
	slot.root.global_transform = pose
	slot.root.reset_physics_interpolation()
	slot.root.show()


func update_damage_and_ghosts(delta: float, visual_root: Node3D, health_ratio: float) -> void:
	if _jink_trail_left > 0.0:
		_jink_trail_left = maxf(0.0, _jink_trail_left - delta)
		_jink_spawn_timer -= delta
		if _jink_spawn_timer <= 0.0:
			_spawn_ghost(visual_root.global_transform, Color(0.45, 0.98, 0.84, 0.38))
			_jink_spawn_timer = 0.095
	for slot in _ghosts:
		if not slot.root.visible:
			continue
		slot.age += delta
		if slot.age >= GHOST_LIFETIME:
			slot.root.hide()
		else:
			var t := 1.0 - (slot.age / GHOST_LIFETIME)
			slot.mat.albedo_color = Color(slot.base_color.r, slot.base_color.g, slot.base_color.b, slot.base_color.a * t * t)

	# Visual damage states (ready for Phase 3 enemy damage): light smoke <= 55%, dark smoke + sparks <= 28%.
	var smoking := health_ratio <= 0.55
	var critical := health_ratio <= 0.28
	var engine_pos := visual_root.global_transform * Vector3(0.0, 0.65, 0.9)
	if smoking:
		var was := _damage_smoke.emitting
		_damage_smoke.global_position = engine_pos
		if not was:
			_damage_smoke.reset_physics_interpolation()
		_damage_smoke.emitting = true
		_damage_smoke.color = Color(0.18, 0.19, 0.2, 0.85) if critical else Color(0.55, 0.58, 0.6, 0.55)
		_damage_smoke.scale_amount_max = 1.65 if critical else 1.05
	else:
		_damage_smoke.emitting = false
	if critical:
		var was_sp := _damage_sparks.emitting
		_damage_sparks.global_position = engine_pos
		if not was_sp:
			_damage_sparks.reset_physics_interpolation()
		_damage_sparks.emitting = true
	else:
		_damage_sparks.emitting = false


func spark(point: Vector3, normal: Vector3, severity: float) -> void:
	_sparks.global_position = point + normal * 0.08
	_sparks.reset_physics_interpolation()
	_flash.global_position = point + normal * 0.2
	_flash.reset_physics_interpolation()
	_flash.restart()
	_sparks.direction = normal
	_sparks.initial_velocity_max = lerpf(8.0, 17.0, clampf(severity, 0.0, 1.0))
	_sparks.restart()
