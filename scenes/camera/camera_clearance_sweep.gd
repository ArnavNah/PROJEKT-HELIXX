extends RefCounted

var _query := PhysicsShapeQueryParameters3D.new()


func configure(radius: float, collision_mask: int, excluded_body: RID) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	_query.shape = sphere
	_query.collision_mask = collision_mask
	_query.exclude = [excluded_body]


func clear_fraction(space: PhysicsDirectSpaceState3D, anchor: Vector3, motion: Vector3) -> float:
	_query.transform = Transform3D(Basis.IDENTITY, anchor)
	_query.motion = motion
	return space.cast_motion(_query)[0]


func is_clear(space: PhysicsDirectSpaceState3D, position: Vector3) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, position)
	_query.motion = Vector3.ZERO
	return space.intersect_shape(_query, 1).is_empty()
