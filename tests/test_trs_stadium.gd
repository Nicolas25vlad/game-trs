extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var stadium := load("res://game/trs_stadium.gd") as Script
	_check(stadium != null and stadium.can_instantiate(), "standalone stadium loads")
	if failed == 0:
		var clubs: Array = TRSData.new().load_catalog()["clubs"]
		for mode in ["pro", "germinare"]:
			var state := TRSMatch.new(clubs[0], clubs[1], {"mode": mode, "seed": 17})
			var view := Node3D.new()
			root.add_child(view)
			stadium.new().build(view, state)
			# MultiMesh updates reach the rendering thread at the end of the frame.
			await process_frame
			_check_pitch(view, state.P)
			view.free()
	print("TRS stadium tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed else 0)

func _check_pitch(view: Node3D, pitch: Dictionary) -> void:
	var field := view.get_node("Field") as Node3D
	var sun := view.get_node("ArenaSun") as DirectionalLight3D
	_check(sun.shadow_enabled and sun.global_basis.z.y > 0.5, "key light casts shadows down onto the pitch")
	var lines := (field.get_node("FieldMarkings") as MeshInstance3D).mesh.get_aabb()
	var turf := (field.get_node("PlayingSurface") as MeshInstance3D).mesh.get_aabb()
	_check(absf(lines.position.x + pitch.L) < 0.1 and absf(lines.end.x - pitch.L) < 0.1 and absf(lines.position.z + pitch.W) < 0.1 and absf(lines.end.z - pitch.W) < 0.1, "touchlines and goal lines match physics")
	_check(turf.end.x > pitch.L + pitch.netDepth and turf.end.z > pitch.W + 1.2 and turf.end.z < pitch.W + 8.0, "grass covers goals and assistant referees without oversizing the small venue")
	var posts: Array[Vector3] = []
	for child in field.get_children():
		if child is MeshInstance3D and child.mesh is CylinderMesh and is_equal_approx(child.mesh.height, pitch.goalH) and is_equal_approx(child.mesh.top_radius, 0.06):
			posts.append(child.position)
	for side: float in [-1, 1]:
		var goal_x: float = side * pitch.L
		var net := field.get_node("GoalNet%d" % int(side)) as MeshInstance3D
		var bounds := net.transform * net.mesh.get_aabb()
		_check(is_equal_approx(bounds.get_center().x, goal_x + side * pitch.netDepth * 0.5) and bounds.size.is_equal_approx(Vector3(pitch.netDepth, pitch.goalH, 2.0 * pitch.goalHalfW)), "net spans the simulated goal volume, including the back stop")
		for z: float in [-pitch.goalHalfW, pitch.goalHalfW]:
			_check(posts.has(Vector3(goal_x, pitch.goalH * 0.5, z)), "post center and radius match the collision cylinder")
	var crowd := (field.get_node("Crowd") as MultiMeshInstance3D).multimesh
	var extents := crowd.custom_aabb.end
	_check(extents.x > pitch.L and extents.x < pitch.L + 20 and extents.z > pitch.W and extents.z < pitch.W + (16 if pitch.small else 36), "grandstands wrap this mode's playing area")
	_check(crowd.instance_count > 0 and crowd.instance_count < (1500 if pitch.small else 10000), "crowd density stays within the venue budget")
	if not pitch.small:
		_check(crowd.custom_aabb.position.y >= 1.2 and extents.y <= 21 and extents.z <= 70, "top tier, including cheering fans, stays inside the arena roof")
	# The dummy renderer doesn't retain MultiMesh instance buffers.
	if DisplayServer.get_name() != "headless":
		var red_home := 0
		var red_away := [0, 0]
		for i in crowd.instance_count:
			var shirt := crowd.get_instance_color(i)
			if shirt.r > 3.0 * shirt.g:
				var seat := crowd.get_instance_transform(i).origin
				if seat.x <= 0:
					red_home += 1
				elif absf(seat.x) < pitch.L:
					red_away[int(seat.z > 0)] += 1
		_check(red_away.min() > crowd.instance_count * 0.05 and red_home == 0, "Flamengo red stays in the away sections on both touchlines")
	var surfaces := 0
	for mesh: MeshInstance3D in field.find_children("*", "MeshInstance3D", true, false):
		surfaces += mesh.mesh.get_surface_count()
	for batch: MultiMeshInstance3D in field.find_children("*", "MultiMeshInstance3D", true, false):
		surfaces += batch.multimesh.mesh.get_surface_count()
	_check(surfaces < 64, "stadium batches stands, netting and spectators instead of drawing each part")
	print("stadium: %s, %d spectators, %d mesh surfaces" % ["germinare" if pitch.small else "pro", crowd.instance_count, surfaces])

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
