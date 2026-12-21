class_name MuzzleFlash
extends Node3D

@export_group("Muzzle Flash Tuning")
@export_range(0.5, 3.0, 0.05) var size_multiplier := 1.0
@export_range(0.5, 2.0, 0.05) var duration_multiplier := 1.0

@onready var _core_bulb: MeshInstance3D = get_node_or_null(^"CoreBulb")
@onready var _starburst: MeshInstance3D = get_node_or_null(^"Starburst")
@onready var _lance_pivot: Node3D = get_node_or_null(^"LancePivot")
@onready var _inner_cone: MeshInstance3D = get_node_or_null(^"LancePivot/InnerCone")
@onready var _spikes_root: Node3D = get_node_or_null(^"Spikes")

var _star_mat: ShaderMaterial
var _spikes: Array[Node3D] = []
var _spike_weights := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var _active := false
var _age := 0.0
var _duration := 0.062
var _base_scale := 2.15
var _lance_len_mult := 1.0
var _lance_rad_mult := 1.0
var _star_scale_mult := 1.0
var _last_variant := -1


func _ready() -> void:
	hide()
	# Duplicate the starburst ShaderMaterial per weapon instance so hardpoints never share uniforms.
	if _starburst != null:
		var src_mat: Material = _starburst.material_override
		if src_mat == null and _starburst.mesh != null:
			src_mat = _starburst.mesh.surface_get_material(0)
		if src_mat is ShaderMaterial:
			_star_mat = src_mat.duplicate() as ShaderMaterial
			_starburst.material_override = _star_mat
	if _spikes_root != null:
		for name_key: StringName in [&"Left", &"Right", &"Top", &"Bottom"]:
			var sp := _spikes_root.get_node_or_null(NodePath(name_key)) as Node3D
			if sp != null:
				_spikes.append(sp)


func trigger(base_scale: float, duration: float, rim_color: Color, hot: bool) -> void:
	_active = true
	_age = 0.0
	_duration = maxf(duration * duration_multiplier, 0.032)

	var variant := _pick_variant(hot)
	_last_variant = variant

	var shot_jitter := randf_range(0.88, 1.14)
	_base_scale = base_scale * size_multiplier * shot_jitter * (1.18 if hot else 1.0)
	scale = Vector3.ONE * _base_scale

	# Configure 4 subtle low-poly shape variations with randomized roll & spike asymmetry.
	var star_spikes := 4.0
	match variant:
		0:
			# Twin horizontal compensator V-blast + long forward flame lance.
			rotation = Vector3(0.0, 0.0, randf_range(-0.32, 0.32))
			_lance_len_mult = randf_range(1.10, 1.24)
			_lance_rad_mult = randf_range(0.92, 1.04)
			_star_scale_mult = 0.96
			star_spikes = 4.0
			_set_spike_weights(1.18, 1.18, 0.44, 0.44)
		1:
			# Balanced 4-way X-cross blast + stout bright flame cone.
			rotation = Vector3(0.0, 0.0, randf_range(0.0, TAU))
			_lance_len_mult = randf_range(0.86, 1.00)
			_lance_rad_mult = randf_range(1.06, 1.20)
			_star_scale_mult = 1.06
			star_spikes = 4.0
			_set_spike_weights(0.96, 0.96, 0.94, 0.94)
		2:
			# Asymmetric jagged 3-spike combat burst.
			rotation = Vector3(0.0, 0.0, randf_range(0.0, TAU))
			_lance_len_mult = randf_range(0.98, 1.14)
			_lance_rad_mult = randf_range(0.95, 1.10)
			_star_scale_mult = 1.02
			star_spikes = 5.0
			if randf() < 0.5:
				_set_spike_weights(1.22, 0.80, 1.06, 0.0)
			else:
				_set_spike_weights(0.82, 1.24, 0.0, 1.08)
		_:
			# Heavy crown / overpressure flare (extra wide starburst + splayed 4 spikes).
			rotation = Vector3(0.0, 0.0, randf_range(0.0, TAU))
			_lance_len_mult = randf_range(0.82, 0.96)
			_lance_rad_mult = randf_range(1.16, 1.30)
			_star_scale_mult = 1.22 if hot else 1.14
			star_spikes = 6.0
			_set_spike_weights(1.18, 1.18, 1.12, 1.12)

	if _star_mat != null:
		_star_mat.set_shader_parameter(&"rim_color", rim_color)
		_star_mat.set_shader_parameter(&"spikes", star_spikes)
		_star_mat.set_shader_parameter(&"spin", randf_range(0.0, TAU))
		_star_mat.set_shader_parameter(&"progress", 0.0)

	_apply_stage(0.0)
	show()
	reset_physics_interpolation()


func advance(delta: float) -> void:
	if not _active:
		return
	_age += delta
	if _age >= _duration:
		_active = false
		hide()
		return
	_apply_stage(clampf(_age / _duration, 0.0, 1.0))


func _pick_variant(hot: bool) -> int:
	if hot and _last_variant != 3 and randf() < 0.45:
		return 3
	if _last_variant < 0:
		return randi() % 4
	return (_last_variant + randi_range(1, 3)) % 4


func _set_spike_weights(w0: float, w1: float, w2: float, w3: float) -> void:
	_spike_weights[0] = w0 * randf_range(0.86, 1.14) if w0 > 0.0 else 0.0
	_spike_weights[1] = w1 * randf_range(0.86, 1.14) if w1 > 0.0 else 0.0
	_spike_weights[2] = w2 * randf_range(0.86, 1.14) if w2 > 0.0 else 0.0
	_spike_weights[3] = w3 * randf_range(0.86, 1.14) if w3 > 0.0 else 0.0


func _apply_stage(t: float) -> void:
	# Stage 1 (t = 0.00..0.46): Immediate bright white-yellow core bulb at muzzle opening.
	if _core_bulb != null:
		if t < 0.46:
			var core_s: float
			if t < 0.16:
				core_s = lerpf(0.95, 1.35, t / 0.16)
			else:
				core_s = lerpf(1.35, 0.08, (t - 0.16) / 0.30)
			_core_bulb.scale = Vector3(core_s, core_s, core_s * 1.15)
			_core_bulb.visible = true
		else:
			_core_bulb.visible = false

	# Stage 2 (t = 0.00..0.88): Rapid expanding angular starburst, then snappy contraction.
	if _starburst != null:
		if t < 0.88:
			var star_s: float
			if t < 0.24:
				star_s = lerpf(0.48, 1.18, t / 0.24)
			elif t < 0.58:
				star_s = lerpf(1.18, 0.96, (t - 0.24) / 0.34)
			else:
				star_s = lerpf(0.96, 0.18, (t - 0.58) / 0.30)
			_starburst.scale = Vector3.ONE * (star_s * _star_scale_mult)
			if _star_mat != null:
				_star_mat.set_shader_parameter(&"progress", clampf(t / 0.88, 0.0, 1.0))
			_starburst.visible = true
		else:
			_starburst.visible = false

	# Stage 3 -> 4: Orange outer flame lance jets out, then contracts sharply to nothing.
	if _lance_pivot != null:
		var len_s: float
		var rad_s: float
		if t < 0.22:
			var u := t / 0.22
			len_s = lerpf(0.44, 1.14, u)
			rad_s = lerpf(0.76, 1.14, u)
		elif t < 0.66:
			var u := (t - 0.22) / 0.44
			len_s = lerpf(1.14, 1.00, u)
			rad_s = lerpf(1.14, 0.84, u)
		else:
			var u := (t - 0.66) / 0.34
			len_s = lerpf(1.00, 0.16, u)
			rad_s = lerpf(0.84, 0.10, u)
		_lance_pivot.scale = Vector3(rad_s * _lance_rad_mult, rad_s * _lance_rad_mult, len_s * _lance_len_mult)

	if _inner_cone != null:
		if t < 0.72:
			var inner_s := 1.0 if t < 0.42 else lerpf(1.0, 0.15, (t - 0.42) / 0.30)
			_inner_cone.scale = Vector3(inner_s, inner_s, inner_s)
			_inner_cone.visible = true
		else:
			_inner_cone.visible = false

	# Stage 3 -> 4: Short directional orange muzzle-brake spikes flare and contract.
	var spike_len: float
	var spike_rad: float
	if t < 0.32:
		var u := clampf((t - 0.04) / 0.28, 0.0, 1.0)
		spike_len = lerpf(0.28, 1.18, u)
		spike_rad = lerpf(0.65, 1.10, u)
	elif t < 0.70:
		var u := (t - 0.32) / 0.38
		spike_len = lerpf(1.18, 0.90, u)
		spike_rad = lerpf(1.10, 0.78, u)
	else:
		var u := (t - 0.70) / 0.30
		spike_len = lerpf(0.90, 0.12, u)
		spike_rad = lerpf(0.78, 0.10, u)

	for i: int in _spikes.size():
		var w := _spike_weights[i] if i < _spike_weights.size() else 0.0
		var sp := _spikes[i]
		if w <= 0.01:
			sp.visible = false
			continue
		sp.visible = true
		sp.scale = Vector3(spike_rad * clampf(w, 0.6, 1.2), spike_rad * clampf(w, 0.6, 1.2), spike_len * w)
