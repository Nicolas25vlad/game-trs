extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed: PackedScene = load("res://game/trs_match.tscn")
	_check(packed != null, "native match scene is loadable")
	if packed == null:
		quit(1)
		return
	var view: Node = packed.instantiate()
	root.add_child(view)
	await process_frame
	_check(view.get("match_state") is TRSMatch, "scene initializes the source match world")
	_check(view.get_node_or_null("Field") is Node3D, "scene creates the pitch environment")
	_check(view.get_node_or_null("Actors") != null and view.get_node("Actors").get_child_count() == 25, "scene creates all players and officials")
	var state: TRSMatch = view.get("match_state")
	var first_player: Dictionary = state.teams[0]["players"][0]
	var actor_nodes: Dictionary = view.get("actor_nodes")
	var actor_visual: Node3D = actor_nodes[first_player["id"]]
	var model: Node3D = actor_visual.get_node("ProceduralTRSCharacter") as Node3D
	_check(model.get_node_or_null("PosePitch/PoseRoll/Chest/LeftShoulder/LeftElbow") is Node3D, "upper-body controls follow the source shoulder/elbow hierarchy")
	_check(model.get_node_or_null("PosePitch/PoseRoll/LeftHip/LeftKnee/LeftAnkle") is Node3D, "lower-body controls follow the source hip/knee/ankle hierarchy")
	var initial_steps: int = state.steps
	view._physics_process(TRSMatch.DT)
	_check(state.steps == initial_steps + 1, "scene advances one simulation tick per physics callback")
	var camera: Camera3D = view.get_node_or_null("BroadcastCamera")
	_check(camera != null and camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "render-updated broadcast camera disables physics interpolation")
	_check(view.has_method("_head_mesh"), "scene exposes source-compatible procedural head geometry")
	if view.has_method("_head_mesh"):
		var round_head: Mesh = view.call("_head_mesh", "round")
		var long_head: Mesh = view.call("_head_mesh", "long")
		_check(round_head != null and long_head != null and long_head.get_aabb().size.y > round_head.get_aabb().size.y, "appearance head shape changes the source superellipsoid silhouette")
	_check(view.has_method("_limb_mesh"), "scene exposes source-compatible tapered limb geometry")
	if view.has_method("_limb_mesh"):
		var limb: Mesh = view.call("_limb_mesh", 0.74)
		_check(limb != null and absf(limb.get_aabb().size.y - 1.0) < 0.0001, "tapered limb mesh preserves the original unit vertical span")
	_check(view.get_node_or_null("Ball") is Node3D, "scene displays the match ball")
	Input.action_press("move_right")
	var command: Dictionary = view.call("_read_local_command")
	_check(absf(command["mx"] - 1.0) < 0.0001 and absf(command["mz"]) < 0.0001, "keyboard movement maps through the broadcast camera basis")
	Input.action_release("move_right")
	Input.action_press("pass")
	command = view.call("_read_local_command")
	_check(command["pass"], "keyboard pass action reaches the logical match command")
	Input.action_release("pass")

	var animation: Variant = load("res://game/trs_animation.gd").new()
	var expected_pose: Array[float] = []
	expected_pose.resize(27)
	first_player["sp"] = 4.2
	first_player["dist"] = 17.8
	first_player["turn"] = -1.2
	animation.locomotion(expected_pose, 4.2, 17.8, state.time, animation.seed_for(str(first_player["id"])), -1.2)
	view.call("_sync_actors", 0.0)
	var left_hip: Node3D = model.get_node("PosePitch/PoseRoll/LeftHip") as Node3D
	_check(absf(left_hip.rotation.x + expected_pose[16]) < 0.00001, "rendered leg rotation applies the source locomotion pose")
	var action: Dictionary = {"clip": "pass", "t0": state.time - 0.2, "t1": state.time + 0.6, "p": {}}
	first_player["act"] = action
	var expected_action_pose: Array[float] = []
	expected_action_pose.resize(27)
	animation.locomotion(expected_action_pose, 4.2, 17.8, state.time, animation.seed_for(str(first_player["id"])), -1.2)
	animation.apply_action(expected_action_pose, action, state.time)
	view.call("_sync_actors", 0.0)
	var right_hip: Node3D = model.get_node("PosePitch/PoseRoll/RightHip") as Node3D
	_check(absf(right_hip.rotation.x + expected_action_pose[20]) < 0.00001, "match action state applies the source kick clip to the rig")
	var facial_mouth: MeshInstance3D = model.get_node_or_null("PosePitch/PoseRoll/Chest/NeckRoot/Head/Mouth") as MeshInstance3D
	var facial_eye: MeshInstance3D = model.get_node_or_null("PosePitch/PoseRoll/Chest/NeckRoot/Head/EyeLeft/White") as MeshInstance3D
	var facial_brow: Node3D = model.get_node_or_null("PosePitch/PoseRoll/Chest/NeckRoot/Head/EyebrowLeft") as Node3D
	_check(facial_mouth != null and facial_eye != null and facial_brow != null, "source face rig includes animated eyes, brows, and mouth")
	var actor_rigs: Dictionary = view.get("actor_rigs")
	var face_rig: Dictionary = actor_rigs[first_player["id"]]
	_check(face_rig.has("face_pose") and face_rig.has("face_parts"), "scene retains reusable facial pose and source feature bindings")
	if facial_mouth != null and facial_eye != null and face_rig.has("face_pose") and face_rig.has("face_parts"):
		var emotion_time: float = float(state.time)
		first_player["emos"] = [{"e": "pain", "t0": emotion_time - 0.175, "t1": emotion_time + 0.825, "k": 1.0}]
		var expected_face: Array[float] = []
		expected_face.resize(8)
		animation.face(expected_face, first_player["emos"], emotion_time, "concentrated")
		view.call("_sync_actors", 0.0)
		_check(absf(float(face_rig["face_pose"][3]) - expected_face[3]) < 0.00001, "live actor emotion blends through the source face formula")
		var mouth_radius: float = float(face_rig["face_parts"]["radius"])
		_check(absf(facial_mouth.scale.y - mouth_radius * (0.018 + 0.17 * expected_face[3])) < 0.00001, "mouth opening changes the source mouth geometry")
		_check(absf((facial_brow.position.y - float(face_rig["face_parts"]["brow_y"])) - expected_face[0] * mouth_radius * 0.1) < 0.00001, "emotion shifts eyebrows by the source pose amount")

	var appearance_proportions: Dictionary = view.call("_proportions", {})
	var hair_styles: Array[String] = ["short", "medium", "long", "shaved", "bald", "mohawk", "curly", "kinky", "wavy", "straight", "afro", "braids", "dreads", "bun", "ponytail", "quiff", "fringe", "spiky", "parted", "fade", "cap", "unknown"]
	var hair_part_counts: Array[int] = [1, 4, 4, 1, 0, 7, 12, 15, 4, 4, 2, 9, 11, 2, 3, 2, 2, 10, 2, 2, 2, 1]
	_check(view.has_method("_add_source_hair_parts"), "scene exposes all source procedural hairstyle variants")
	if view.has_method("_add_source_hair_parts"):
		for index in hair_styles.size():
			var hair_head := Node3D.new()
			view.call("_add_source_hair_parts", hair_head, appearance_proportions, {"hairStyle": hair_styles[index]}, Color("#30241e"), Color("#dcb08c"))
			_check(hair_head.get_child_count() == hair_part_counts[index], "hair style " + hair_styles[index] + " creates the source component count")
			for feature: Node in hair_head.get_children():
				_check(feature is MeshInstance3D and (feature as MeshInstance3D).mesh != null, "hair style " + hair_styles[index] + " uses renderable source geometry")
			hair_head.free()
	var beard_styles: Array[String] = ["none", "short", "full", "long", "goatee", "thinMustache", "thickMustache", "mustacheGoatee", "sideburns", "stubble"]
	var beard_part_counts: Array[int] = [0, 1, 2, 3, 1, 1, 1, 2, 2, 1]
	_check(view.has_method("_add_source_beard_parts"), "scene exposes all source procedural beard variants")
	if view.has_method("_add_source_beard_parts"):
		for index in beard_styles.size():
			var beard_head := Node3D.new()
			view.call("_add_source_beard_parts", beard_head, appearance_proportions, {"beardStyle": beard_styles[index]}, Color("#30241e"), Color("#dcb08c"))
			_check(beard_head.get_child_count() == beard_part_counts[index], "beard style " + beard_styles[index] + " creates the source component count")
			for feature: Node in beard_head.get_children():
				_check(feature is MeshInstance3D and (feature as MeshInstance3D).mesh != null, "beard style " + beard_styles[index] + " uses renderable source geometry")
			beard_head.free()

	var kit_patterns: Array[String] = ["plain", "stripes", "pinstripes", "hoops", "diagonal", "sash", "band", "gradient", "half", "thirds", "quarters", "checker", "chevron", "diamonds", "triangles", "waves"]
	var source_kit: Dictionary = {"primary": "#c9ff52", "secondary": "#ffffff", "accent": "#ffe8a0", "pattern": "plain", "patternSize": 15}
	_check(view.has_method("_source_kit_texture"), "scene exposes source-compatible procedural kit textures")
	if view.has_method("_source_kit_texture"):
		var plain_texture: ImageTexture = view.call("_source_kit_texture", source_kit) as ImageTexture
		_check(plain_texture != null, "source kit painter produces a native texture")
		if plain_texture != null:
			var plain_pixels: PackedByteArray = plain_texture.get_image().get_data()
			for pattern: String in kit_patterns:
				var patterned_kit: Dictionary = source_kit.duplicate()
				patterned_kit["pattern"] = pattern
				var pattern_texture: ImageTexture = view.call("_source_kit_texture", patterned_kit) as ImageTexture
				_check(pattern_texture != null and (pattern == "plain" or pattern_texture.get_image().get_data() != plain_pixels), "source kit pattern " + pattern + " paints distinct texture pixels")
	var torso_mesh_instance: MeshInstance3D = model.get_node_or_null("PosePitch/PoseRoll/Chest/Torso") as MeshInstance3D
	var torso_material: StandardMaterial3D = torso_mesh_instance.material_override as StandardMaterial3D if torso_mesh_instance != null else null
	_check(torso_material != null and torso_material.albedo_texture != null, "match players render their selected source kit texture")
	var sleeve_mesh_instance: MeshInstance3D = model.get_node_or_null("PosePitch/PoseRoll/Chest/LeftShoulder/Sleeve") as MeshInstance3D
	var sleeve_material: StandardMaterial3D = sleeve_mesh_instance.material_override as StandardMaterial3D if sleeve_mesh_instance != null else null
	_check(sleeve_material != null and sleeve_material.albedo_texture != null, "match sleeves use the selected source kit texture")
	if sleeve_mesh_instance != null and sleeve_mesh_instance.mesh is ArrayMesh:
		var sleeve_arrays: Array = (sleeve_mesh_instance.mesh as ArrayMesh).surface_get_arrays(0)
		var uv_data: Variant = sleeve_arrays[Mesh.ARRAY_TEX_UV]
		var sleeve_uvs: PackedVector2Array = uv_data if uv_data is PackedVector2Array else PackedVector2Array()
		_check(not sleeve_uvs.is_empty() and absf(sleeve_uvs[0].y - 320.0 / 512.0) < 0.0001, "sleeve UVs use the source atlas sleeve region")
	if view.has_method("_source_kit_texture"):
		var sleeve_image: Image = (view.call("_source_kit_texture", source_kit) as ImageTexture).get_image()
		_check(sleeve_image.get_pixel(16, 330).a > 0.99, "source kit painter fills both sleeve atlas regions")

	var shorts_mesh_instance: MeshInstance3D = model.get_node_or_null("PosePitch/PoseRoll/Shorts") as MeshInstance3D
	var shorts_material: StandardMaterial3D = shorts_mesh_instance.material_override as StandardMaterial3D if shorts_mesh_instance != null else null
	_check(shorts_mesh_instance != null and shorts_mesh_instance.mesh is ArrayMesh and shorts_material != null and shorts_material.albedo_texture != null, "match shorts use the source shell geometry and selected kit texture")
	if shorts_mesh_instance != null and shorts_mesh_instance.mesh is ArrayMesh:
		var shorts_arrays: Array = (shorts_mesh_instance.mesh as ArrayMesh).surface_get_arrays(0)
		var shorts_uv_data: Variant = shorts_arrays[Mesh.ARRAY_TEX_UV]
		var shorts_uvs: PackedVector2Array = shorts_uv_data if shorts_uv_data is PackedVector2Array else PackedVector2Array()
		_check(not shorts_uvs.is_empty() and absf(shorts_uvs[0].x - 0.5) < 0.0001 and absf(shorts_uvs[0].y - 320.0 / 512.0) < 0.0001, "shorts UVs use the source atlas half-panel region")
		_check(shorts_uvs.size() > 55 and absf(shorts_uvs[55].x - 0.75) < 0.0001, "shorts back-panel UVs use the right atlas half")
	var shin_mesh_instance: MeshInstance3D = model.get_node_or_null("PosePitch/PoseRoll/LeftHip/LeftKnee/Shin") as MeshInstance3D
	var shin_material: StandardMaterial3D = shin_mesh_instance.material_override as StandardMaterial3D if shin_mesh_instance != null else null
	_check(shin_material != null and shin_material.albedo_texture != null, "match socks use the selected source kit texture")
	if shin_mesh_instance != null and shin_mesh_instance.mesh is ArrayMesh:
		var socks_arrays: Array = (shin_mesh_instance.mesh as ArrayMesh).surface_get_arrays(0)
		var socks_uv_data: Variant = socks_arrays[Mesh.ARRAY_TEX_UV]
		var socks_uvs: PackedVector2Array = socks_uv_data if socks_uv_data is PackedVector2Array else PackedVector2Array()
		_check(not socks_uvs.is_empty() and absf(socks_uvs[0].y - 416.0 / 512.0) < 0.0001, "sock UVs use the source atlas sock region")
	if view.has_method("_source_kit_texture"):
		var shorts_socks_image: Image = (view.call("_source_kit_texture", source_kit) as ImageTexture).get_image()
		_check(shorts_socks_image.get_pixel(260, 330).a > 0.99 and shorts_socks_image.get_pixel(16, 436).a > 0.99, "source kit painter fills shorts and sock atlas regions")


	print("TRS scene tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:

	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
