extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var crowd_script: Script = load("res://game/trs_crowd.gd")
	_check(crowd_script != null, "crowd module is loadable")
	if crowd_script == null:
		_finish()
		return
	var builder: Object = crowd_script.new()
	var parent := Node3D.new()
	root.add_child(parent)
	var no_rows: Array[Dictionary] = []
	var empty := builder.create_rows(parent, no_rows, 4) as MultiMeshInstance3D
	_check(empty != null and empty.multimesh.instance_count == 0, "empty rows return an empty batch")
	_check(parent.get_child_count() == 1, "empty crowd still has one batch node")
	parent.free()

	var rows: Array[Dictionary] = [{
		"start": Vector3(2.0, 1.0, 3.0),
		"direction": Vector3.RIGHT,
		"facing": Vector3(0.0, 0.0, -1.0),
		"count": 5,
		"spacing": 0.8,
	}, {
		"start": Vector3(-1.0, 2.0, -3.0),
		"direction": Vector3.FORWARD,
		"facing": Vector3.RIGHT,
		"count": 0,
		"spacing": 0.9,
	}, {
		"start": Vector3.ZERO,
		"direction": Vector3.RIGHT,
		"facing": Vector3.FORWARD,
		"count": -2,
		"spacing": 1.0,
	}]
	var first_parent := Node3D.new()
	var same_parent := Node3D.new()
	var different_parent := Node3D.new()
	root.add_child(first_parent)
	root.add_child(same_parent)
	root.add_child(different_parent)
	var first := builder.create_rows(first_parent, rows, 23).multimesh as MultiMesh
	var same := builder.create_rows(same_parent, rows, 23).multimesh as MultiMesh
	var different := builder.create_rows(different_parent, rows, 24).multimesh as MultiMesh
	_check(first.instance_count == 5, "zero and negative row counts create no instances")
	_check(first_parent.get_child_count() == 1, "all spectators share one batch node")
	_check(first.mesh != null and first.mesh.get_surface_count() > 0, "batch contains a low-poly silhouette mesh")
	var arrays: Array = first.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var outward_normals := true
	for triangle in range(0, vertices.size(), 3):
		var face_normal := (vertices[triangle + 1] - vertices[triangle]).cross(vertices[triangle + 2] - vertices[triangle])
		if face_normal.length_squared() > 0.000001 and face_normal.dot(normals[triangle] + normals[triangle + 1] + normals[triangle + 2]) >= 0.0:
			outward_normals = false
			break
	_check(outward_normals, "silhouette winding matches generated outward normals")
	var facing_rng := RandomNumberGenerator.new()
	facing_rng.seed = 1
	var side_facing: Transform3D = builder._sample_transform(Vector3.ZERO, Vector3.FORWARD, Vector3.RIGHT, 1.0, 0, facing_rng)
	_check((-side_facing.basis.z).dot(Vector3.RIGHT) > 0.95, "local forward points along non-default pitch facing")

	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var same_rng := RandomNumberGenerator.new()
	same_rng.seed = 23
	var different_rng := RandomNumberGenerator.new()
	different_rng.seed = 24
	var deterministic := true
	var different_seed_changes := false
	var positions_stay_in_rows := true
	var faces_pitch := true
	for index in 5:
		var transform: Transform3D = builder._sample_transform(rows[0]["start"], rows[0]["direction"], rows[0]["facing"], rows[0]["spacing"], index, rng)
		var same_transform: Transform3D = builder._sample_transform(rows[0]["start"], rows[0]["direction"], rows[0]["facing"], rows[0]["spacing"], index, same_rng)
		var different_transform: Transform3D = builder._sample_transform(rows[0]["start"], rows[0]["direction"], rows[0]["facing"], rows[0]["spacing"], index, different_rng)
		var color: Color = builder._sample_color(rng)
		var same_color: Color = builder._sample_color(same_rng)
		var different_color: Color = builder._sample_color(different_rng)
		deterministic = deterministic and transform.is_equal_approx(same_transform) and color.is_equal_approx(same_color)
		different_seed_changes = different_seed_changes or not transform.is_equal_approx(different_transform) or not color.is_equal_approx(different_color)
		var expected: Vector3 = rows[0]["start"] + rows[0]["direction"] * float(index) * float(rows[0]["spacing"])
		positions_stay_in_rows = positions_stay_in_rows and transform.origin.is_equal_approx(expected)
		faces_pitch = faces_pitch and transform.basis.z.normalized().dot(-rows[0]["facing"]) > 0.95
	_check(deterministic, "same rows and seed produce identical transforms and colors")
	_check(different_seed_changes, "different seed changes pose or clothing color")
	_check(positions_stay_in_rows, "spectators remain within the supplied row positions")
	_check(faces_pitch, "spectator local forward faces toward the pitch")
	first_parent.free()
	same_parent.free()
	different_parent.free()
	_finish()

func _finish() -> void:
	print("TRS crowd tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
