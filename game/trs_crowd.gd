extends RefCounted
class_name TRSCrowd

const CLOTHING_COLORS: Array[Color] = [
	Color("#215a92"), Color("#2d6aa6"), Color("#f2bd3a"),
	Color("#d9e0e4"), Color("#343a40"), Color("#b94c45"),
]

# Geometry uses Y-up and local -Z as forward, aligned to the row's horizontal facing vector.
static func create_rows(parent: Node3D, rows: Array[Dictionary], seed: int = 1) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var total := 0
	var bounds_min := Vector3(INF, INF, INF)
	var bounds_max := Vector3(-INF, -INF, -INF)
	for row: Dictionary in rows:
		var count := maxi(0, int(row["count"]))
		total += count
		if count == 0:
			continue
		var start: Vector3 = row["start"]
		var direction: Vector3 = row["direction"]
		direction.y = 0.0
		direction = direction.normalized()
		var end := start + direction * float(row["spacing"]) * float(count - 1)
		bounds_min = bounds_min.min(start).min(end)
		bounds_max = bounds_max.max(start).max(end)

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _silhouette_mesh()
	multimesh.instance_count = total
	if total > 0:
		# Include swaying heads and raised arms in the culling bounds.
		multimesh.custom_aabb = AABB(bounds_min - Vector3(0.65, 0.0, 0.65), bounds_max - bounds_min + Vector3(1.3, 1.65, 1.3))
	var batch := MultiMeshInstance3D.new()
	batch.name = "Crowd"
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.multimesh = multimesh
	parent.add_child(batch)

	var instance_index := 0
	for row: Dictionary in rows:
		var start: Vector3 = row["start"]
		var direction: Vector3 = row["direction"]
		direction.y = 0.0
		direction = direction.normalized()
		var facing: Vector3 = row["facing"]
		facing.y = 0.0
		facing = facing.normalized()
		var count := maxi(0, int(row["count"]))
		var spacing := float(row["spacing"])
		var colors: Array = row.get("colors", CLOTHING_COLORS)
		for seat in count:
			multimesh.set_instance_transform(instance_index, _sample_transform(start, direction, facing, spacing, seat, rng))
			multimesh.set_instance_color(instance_index, _sample_color(rng, colors).srgb_to_linear())
			instance_index += 1
	return batch

static func _sample_transform(start: Vector3, direction: Vector3, facing: Vector3, spacing: float, seat: int, rng: RandomNumberGenerator) -> Transform3D:
	var yaw := atan2(-facing.x, -facing.z) + rng.randf_range(-0.26, 0.26)
	var height := rng.randf_range(0.84, 1.06)
	return Transform3D(
		Basis(Vector3.UP, yaw).scaled(Vector3(1.0, height, 1.0)),
		start + direction * spacing * float(seat)
	)

static func _sample_color(rng: RandomNumberGenerator, colors: Array = CLOTHING_COLORS) -> Color:
	var clothes: Color = colors[rng.randi_range(0, colors.size() - 1)]
	return clothes.darkened(rng.randf_range(0.0, 0.21))

static func _silhouette_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The shader reads the part index from UV.x: jersey, trousers, arms, head.
	_append_box(surface, Vector3(0, 0.77, 0), Vector3(0.33, 0.55, 0.23), 0, 0.79)
	_append_box(surface, Vector3(0, 0.25, 0), Vector3(0.26, 0.50, 0.17), 1, 0.81)
	_append_box(surface, Vector3(-0.207, 0.76, 0), Vector3(0.105, 0.46, 0.15), 2, 0.82)
	_append_box(surface, Vector3(0.207, 0.76, 0), Vector3(0.105, 0.46, 0.15), 2, 0.82)
	# Taper the jaw and crown instead of repeating square heads across the lower stand.
	surface.set_uv(Vector2(3, 0))
	for i in 6:
		var a := Vector3(cos(i * TAU / 6), 0.0, sin(i * TAU / 6))
		var b := Vector3(cos((i + 1) * TAU / 6), 0.0, sin((i + 1) * TAU / 6))
		var chin := Vector3(0, 0.98, -0.055)
		var crown := Vector3(0, 1.345, -0.01)
		var center := Vector3(0, 1.18, -0.014)
		var lower_a := center + a * 0.114 - Vector3.UP * 0.065
		var lower_b := center + b * 0.114 - Vector3.UP * 0.065
		var upper_a := center + a * 0.124 + Vector3.UP * 0.076
		var upper_b := center + b * 0.124 + Vector3.UP * 0.076
		for vertex: Vector3 in [chin, lower_b, lower_a, lower_a, lower_b, upper_a, upper_a, lower_b, upper_b, upper_a, upper_b, crown]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var mesh := surface.commit() as ArrayMesh
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/stadium/crowd.gdshader")
	mesh.surface_set_material(0, material)
	return mesh

static func _append_box(surface: SurfaceTool, center: Vector3, size: Vector3, part: int, taper: float) -> void:
	surface.set_uv(Vector2(part, 0))
	var half := size * 0.5
	var base := half * taper
	var corners: Array[Vector3] = [
		center + Vector3(-base.x, -half.y, -base.z), center + Vector3(base.x, -half.y, -base.z),
		center + Vector3(half.x, half.y, -half.z), center + Vector3(-half.x, half.y, -half.z),
		center + Vector3(-base.x, -half.y, base.z), center + Vector3(base.x, -half.y, base.z),
		center + Vector3(half.x, half.y, half.z), center + Vector3(-half.x, half.y, half.z),
	]
	var faces: Array[PackedInt32Array] = [
		PackedInt32Array([0, 1, 2, 0, 2, 3]), PackedInt32Array([4, 6, 5, 4, 7, 6]),
		PackedInt32Array([0, 5, 1, 0, 4, 5]), PackedInt32Array([3, 6, 7, 3, 2, 6]),
		PackedInt32Array([0, 7, 4, 0, 3, 7]), PackedInt32Array([1, 6, 2, 1, 5, 6]),
	]
	for face: PackedInt32Array in faces:
		for index: int in face:
			surface.add_vertex(corners[index])
