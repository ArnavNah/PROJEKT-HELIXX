extends Control

const BG_DARK := Color(0.025, 0.048, 0.064, 0.84)
const MINT := Color(0.55, 0.96, 0.8)
const MINT_DIM := Color(0.36, 0.72, 0.6, 0.45)
const AMBER := Color(1.0, 0.78, 0.32)
const RED := Color(1.0, 0.32, 0.2)
const INK := Color(0.02, 0.035, 0.05, 0.92)

const RADAR_RADIUS := 70.0
const RADAR_RANGE_M := 165.0

class Footprint:
	var center: Vector2
	var half_size: Vector2
	var yaw: float

var _helicopter: CharacterBody3D
var _camera_rig: Node3D
var _nose_gun: Node3D
var _footprints: Array[Footprint] = []
var _radar_targets: Array[CombatTarget] = []
var _targets_dirty := true
var _sweep_angle := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	get_tree().node_added.connect(_on_node_changed)
	get_tree().node_removed.connect(_on_node_changed)


func _on_node_changed(node: Node) -> void:
	# The benchmark spawns and removes targets in batches. Rebuild once at draw time.
	if node is CombatTarget:
		_targets_dirty = true


func bind(helicopter: CharacterBody3D, camera_rig: Node3D, arena: Node3D) -> void:
	_helicopter = helicopter
	_camera_rig = camera_rig
	_nose_gun = helicopter.get_node_or_null(^"VisualRoot/WeaponMounts/NoseMount/NoseGun")
	_footprints.clear()
	if arena != null:
		_collect_footprints(arena)


func _collect_footprints(root: Node) -> void:
	for child in root.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var size: Vector3 = (child.shape as BoxShape3D).size
			# Skip the 1 km terrain plane and tiny non-building shapes.
			if size.x < 400.0 and size.z < 400.0 and size.y >= 2.0:
				var fp := Footprint.new()
				var xf := (child as Node3D).global_transform
				fp.center = Vector2(xf.origin.x, xf.origin.z)
				fp.half_size = Vector2(size.x * 0.5, size.z * 0.5)
				fp.yaw = xf.basis.get_euler().y
				_footprints.append(fp)
		_collect_footprints(child)


func _process(delta: float) -> void:
	if not is_instance_valid(_helicopter):
		return
	_sweep_angle = fmod(_sweep_angle + delta * 2.1, TAU)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_helicopter):
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x < 100.0 or viewport_size.y < 100.0:
		return
	var cam := get_viewport().get_camera_3d()
	var body := _helicopter.get_global_transform_interpolated()
	_draw_radar(Vector2(24.0 + RADAR_RADIUS, viewport_size.y - 44.0 - RADAR_RADIUS), cam, body)
	_draw_altitude_ladder(Vector2(viewport_size.x - 42.0, viewport_size.y * 0.46))
	if cam != null:
		_draw_jink_near_craft(cam, body.origin)


func _camera_yaw(cam: Camera3D) -> float:
	if cam != null:
		var right := cam.get_camera_transform().basis.x
		return atan2(-right.z, right.x)
	if is_instance_valid(_camera_rig) and "movement_yaw" in _camera_rig:
		return _camera_rig.movement_yaw
	return _helicopter.global_rotation.y


func _draw_radar(center: Vector2, cam: Camera3D, body: Transform3D) -> void:
	var cam_yaw := _camera_yaw(cam)
	# In the XZ plane, rotating by camera yaw maps camera-forward to radar up.
	var radar := Transform2D(cam_yaw, Vector2.ZERO).scaled(Vector2.ONE * (RADAR_RADIUS / RADAR_RANGE_M))
	var heli_pos := body.origin
	var heli_xz := Vector2(heli_pos.x, heli_pos.z)

	# Radar housing.
	draw_circle(center, RADAR_RADIUS + 3.0, INK)
	draw_circle(center, RADAR_RADIUS, BG_DARK)
	draw_arc(center, RADAR_RADIUS, 0.0, TAU, 48, MINT_DIM, 1.5, true)
	draw_arc(center, RADAR_RADIUS * (65.0 / RADAR_RANGE_M), 0.0, TAU, 36, Color(MINT, 0.22), 1.0, true)
	draw_line(center + Vector2(-RADAR_RADIUS, 0), center + Vector2(RADAR_RADIUS, 0), Color(MINT, 0.12), 1.0)
	draw_line(center + Vector2(0, -RADAR_RADIUS), center + Vector2(0, RADAR_RADIUS), Color(MINT, 0.12), 1.0)

	# Rotating scanner sweep wedge.
	var sweep_dir := Vector2(cos(_sweep_angle), sin(_sweep_angle))
	draw_line(center, center + sweep_dir * (RADAR_RADIUS - 2.0), Color(MINT, 0.38), 1.5)

	# Static building footprints inside radar range.
	var max_dist_sq := (RADAR_RANGE_M + 40.0) * (RADAR_RANGE_M + 40.0)
	for fp in _footprints:
		if fp.center.distance_squared_to(heli_xz) > max_dist_sq:
			continue
		var p := radar.basis_xform(fp.center - heli_xz)
		if p.length() > RADAR_RADIUS - 3.0:
			continue
		var hx := fp.half_size.x * (RADAR_RADIUS / RADAR_RANGE_M)
		var hz := fp.half_size.y * (RADAR_RADIUS / RADAR_RANGE_M)
		var rot := -(fp.yaw - cam_yaw)
		var rc := cos(rot)
		var rs := sin(rot)
		var poly := PackedVector2Array()
		for corner: Vector2 in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
			var pt := center + p + Vector2(corner.x * rc - corner.y * rs, corner.x * rs + corner.y * rc)
			var delta := pt - center
			if delta.length() > RADAR_RADIUS - 2.0:
				pt = center + delta.normalized() * (RADAR_RADIUS - 2.0)
			poly.append(pt)
		draw_colored_polygon(poly, Color(0.45, 0.62, 0.66, 0.34))

	# Nose-gun forward arc wedge.
	var heading_rel := -angle_difference(cam_yaw, body.basis.get_euler().y)
	var fwd := Vector2(sin(heading_rel), -cos(heading_rel))
	var cone_r := RADAR_RADIUS * (65.0 / RADAR_RANGE_M)
	draw_line(center, center + fwd.rotated(-PI * 0.5) * cone_r, Color(MINT, 0.16), 1.0)
	draw_line(center, center + fwd.rotated(PI * 0.5) * cone_r, Color(MINT, 0.16), 1.0)

	# Active gun targets & locked target highlight.
	var locked: Node = _nose_gun.get_locked_target() if is_instance_valid(_nose_gun) and _nose_gun.has_method(&"get_locked_target") else null
	if _targets_dirty:
		_radar_targets.clear()
		for node in get_tree().get_nodes_in_group(&"gun_targets"):
			if node is CombatTarget:
				_radar_targets.append(node)
		_targets_dirty = false
	for node in _radar_targets:
		if not is_instance_valid(node) or not node.is_targetable():
			continue
		var tp := node.get_global_transform_interpolated().origin
		var blip := radar.basis_xform(Vector2(tp.x, tp.z) - heli_xz)
		var clamped := blip.length() > RADAR_RADIUS - 5.0
		if clamped:
			blip = blip.normalized() * (RADAR_RADIUS - 5.0)
		var pos := center + blip
		if node == locked:
			draw_circle(pos, 4.2, INK)
			draw_circle(pos, 3.0, MINT)
		else:
			draw_circle(pos, 3.2, INK)
			draw_circle(pos, 2.2, AMBER if clamped else RED)

	# North tick on the radar bezel.
	var north_dir := Vector2(sin(cam_yaw), -cos(cam_yaw))
	var north_pos := center + north_dir * (RADAR_RADIUS + 8.0)
	draw_string(_font, north_pos + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, AMBER)

	# Player chevron at center.
	var right_v := Vector2(-fwd.y, fwd.x)
	var craft := PackedVector2Array([
		center + fwd * 7.5,
		center - fwd * 5.0 + right_v * 5.0,
		center - fwd * 2.5,
		center - fwd * 5.0 - right_v * 5.0,
	])
	draw_colored_polygon(craft, MINT)

	# Jink charge arc hugging the outer right rim of the radar.
	var jink_ratio: float = _helicopter.jink_ready_ratio() if _helicopter.has_method(&"jink_ready_ratio") else 1.0
	var invuln: bool = _helicopter.is_invulnerable() if _helicopter.has_method(&"is_invulnerable") else false
	var arc_r := RADAR_RADIUS + 7.5
	draw_arc(center, arc_r, -PI * 0.35, PI * 0.35, 24, Color(MINT, 0.16), 3.0, true)
	var arc_color := Color.WHITE if invuln else (MINT if jink_ratio >= 0.999 else AMBER)
	var fill_end := lerpf(PI * 0.35, -PI * 0.35, jink_ratio)
	draw_arc(center, arc_r, fill_end, PI * 0.35, 24, arc_color, 3.0, true)

	# Speed & status footer under the radar.
	var hspeed := Vector2(_helicopter.velocity.x, _helicopter.velocity.z).length()
	var ge_weight: float = _helicopter.ground_effect_weight if "ground_effect_weight" in _helicopter else 0.0
	var perfect_jink: bool = _helicopter.is_perfect_jink_active() if _helicopter.has_method(&"is_perfect_jink_active") else false
	var footer_y := center.y + RADAR_RADIUS + 20.0
	var speed_text := "SPD %02.0f m/s" % hspeed
	draw_string_outline(_font, Vector2(center.x - RADAR_RADIUS, footer_y), speed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, INK)
	draw_string(_font, Vector2(center.x - RADAR_RADIUS, footer_y), speed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MINT)
	if perfect_jink:
		draw_string_outline(_font, Vector2(center.x + 6.0, footer_y), "ROF+", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, INK)
		draw_string(_font, Vector2(center.x + 6.0, footer_y), "ROF+", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, AMBER)
	elif ge_weight > 0.2:
		draw_string_outline(_font, Vector2(center.x + 6.0, footer_y), "LOW+", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, INK)
		draw_string(_font, Vector2(center.x + 6.0, footer_y), "LOW+", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, AMBER)
	elif jink_ratio >= 0.999:
		draw_string_outline(_font, Vector2(center.x + 6.0, footer_y), "JINK", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, INK)
		draw_string(_font, Vector2(center.x + 6.0, footer_y), "JINK", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(MINT, 0.8))


func _draw_altitude_ladder(center: Vector2) -> void:
	var half_h := 72.0
	var top := center.y - half_h
	var bottom := center.y + half_h
	var agl: float = _helicopter.altitude_agl if "altitude_agl" in _helicopter else _helicopter.global_position.y
	var ge_weight: float = _helicopter.ground_effect_weight if "ground_effect_weight" in _helicopter else 0.0
	var min_alt: float = _helicopter.min_altitude if "min_altitude" in _helicopter else 4.0
	var max_alt: float = _helicopter.max_altitude if "max_altitude" in _helicopter else 75.0
	var ge_h: float = _helicopter.ground_effect_height if "ground_effect_height" in _helicopter else 8.5

	# Slim vertical tape backdrop.
	draw_rect(Rect2(center.x - 16.0, top - 8.0, 42.0, half_h * 2.0 + 16.0), BG_DARK)
	draw_line(Vector2(center.x - 16.0, top - 8.0), Vector2(center.x - 16.0, bottom + 8.0), MINT_DIM, 1.5)

	# Low-altitude ground-effect band at the bottom of the ladder.
	var ge_ratio := clampf((ge_h - min_alt) / maxf(max_alt - min_alt, 1.0), 0.0, 1.0)
	var ge_top := lerpf(bottom, top, ge_ratio)
	draw_rect(Rect2(center.x - 14.0, ge_top, 6.0, bottom - ge_top), Color(AMBER, 0.42 if ge_weight > 0.1 else 0.2))

	# Tick marks every 10 m.
	for meter: int in [10, 20, 30, 40, 50, 60, 70]:
		var frac := clampf((float(meter) - min_alt) / maxf(max_alt - min_alt, 1.0), 0.0, 1.0)
		var y := lerpf(bottom, top, frac)
		var major: bool = (meter % 20) == 0
		draw_line(Vector2(center.x - 14.0, y), Vector2(center.x - (4.0 if major else 8.0), y), Color(MINT, 0.55 if major else 0.3), 1.0)
		if major:
			draw_string(_font, Vector2(center.x, y + 4.0), str(meter), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(MINT, 0.6))

	# Current altitude pointer + numeric readout.
	var alt_frac := clampf((agl - min_alt) / maxf(max_alt - min_alt, 1.0), 0.0, 1.0)
	var py := lerpf(bottom, top, alt_frac)
	var ptr_color := AMBER if ge_weight > 0.2 else MINT
	var pointer := PackedVector2Array([
		Vector2(center.x - 16.0, py),
		Vector2(center.x - 24.0, py - 5.0),
		Vector2(center.x - 24.0, py + 5.0),
	])
	draw_colored_polygon(pointer, ptr_color)
	var alt_str := "%02.0fm" % agl
	draw_string_outline(_font, Vector2(center.x - 14.0, top - 14.0), "ALT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, INK)
	draw_string(_font, Vector2(center.x - 14.0, top - 14.0), "ALT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(MINT, 0.8))
	draw_string_outline(_font, Vector2(center.x - 16.0, bottom + 22.0), alt_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, INK)
	draw_string(_font, Vector2(center.x - 16.0, bottom + 22.0), alt_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ptr_color)


func _draw_jink_near_craft(cam: Camera3D, world_pt: Vector3) -> void:
	if not _helicopter.has_method(&"jink_ready_ratio"):
		return
	var ratio: float = _helicopter.jink_ready_ratio()
	var invuln: bool = _helicopter.is_invulnerable()
	if ratio >= 0.999 and not invuln:
		return
	var view := cam.get_camera_transform()
	if (view.origin - world_pt).dot(view.basis.z) < cam.near:
		return
	var screen := cam.unproject_position(world_pt)
	var r := 36.0
	draw_arc(screen, r, -PI * 0.78, -PI * 0.22, 18, Color(INK, 0.65), 4.5, true)
	var color := Color.WHITE if invuln else AMBER
	draw_arc(screen, r, -PI * 0.78, lerpf(-PI * 0.78, -PI * 0.22, ratio), 18, color, 2.5, true)
