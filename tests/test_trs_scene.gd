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
	_check(view.has_method("configure_launch"), "match view accepts the selected teams and mode from the native menu")
	if view.has_method("configure_launch"):
		var no_humans: Array[Dictionary] = []
		view.call("configure_launch", "br-corinthians", "br-palmeiras", "pro", no_humans, 7.0)
	root.add_child(view)
	await process_frame
	_check(view.get("match_state") is TRSMatch, "scene initializes the source match world")
	_check(view.get_node_or_null("Field") is Node3D, "scene creates the pitch environment")
	var field := view.get_node("Field") as Node3D
	var crowd := field.get_node_or_null("Crowd") as MultiMeshInstance3D
	_check(crowd != null and crowd.multimesh != null and crowd.multimesh.instance_count > 0, "arena uses one populated crowd batch")
	if crowd != null and crowd.multimesh != null:
		var crowd_count := crowd.multimesh.instance_count
		var crowd_bounds := crowd.multimesh.custom_aabb
		_check(crowd_count >= 1000 and crowd_count < 10000, "crowd instance count stays within the expected stadium budget")
		_check(crowd.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "crowd does not cast shadows")
		_check(crowd_bounds.position.x >= -74.0 and crowd_bounds.end.x <= 74.0 and crowd_bounds.position.y >= 1.2 and crowd_bounds.end.y <= 21.0 and absf(crowd_bounds.position.z) <= 70.0 and absf(crowd_bounds.end.z) <= 70.0, "crowd batch bounds stay within the stands")
	var expected_towers: Array[Vector3] = [
		Vector3(-70.0, 0.0, -50.0), Vector3(-70.0, 0.0, 50.0),
		Vector3(70.0, 0.0, -50.0), Vector3(70.0, 0.0, 50.0),
	]
	var found_towers: Array[Vector3] = []
	for child: Node in field.get_children():
		if child.name.begins_with("FloodlightTower_") and child is Node3D:
			var tower := child as Node3D
			found_towers.append(tower.position)
			_check(tower.get_child_count() == 1 and tower.get_child(0) is Node3D, "each floodlight tower wrapper instances the imported GLB")
			_check(not tower.find_children("*", "MeshInstance3D", true, false).is_empty(), "each floodlight tower contains imported mesh geometry")
	_check(found_towers.size() == expected_towers.size(), "arena has exactly four instanced floodlight towers")
	for expected_position: Vector3 in expected_towers:
		_check(found_towers.has(expected_position), "floodlight tower is at " + str(expected_position))
	_check(view.get_node_or_null("Actors") != null and view.get_node("Actors").get_child_count() == 25, "scene creates all players and officials")
	var state: TRSMatch = view.get("match_state")
	_check(state.teams[0]["club"]["id"] == "br-corinthians" and state.teams[1]["club"]["id"] == "br-palmeiras", "match world uses the clubs selected in the menu")
	_check(is_equal_approx(state.minutes, 7.0), "match world uses the selected duration")
	_check(view.get("human_controllers").is_empty(), "watch flow creates no human controller")
	var first_player: Dictionary = state.teams[0]["players"][0]
	var actor_nodes: Dictionary = view.get("actor_nodes")
	var actor_visual: Node3D = actor_nodes[first_player["id"]]
	var skeleton := actor_visual.get_node("Football/Skeleton3D") as Skeleton3D
	var body := skeleton.get_node("Athlete") as MeshInstance3D
	var face := actor_visual.get_node("Head/Face") as MeshInstance3D
	_check(body.skin != null and body.skin.get_bind_count() == skeleton.get_bone_count(), "every bone participates in the imported character skin")
	_check(face.position.is_zero_approx() and face.global_position.y > 1.45 and face.global_position.y < 1.95, "face follows the neck above the shirt")
	var teammate := actor_nodes[state.teams[0].players[1].id] as Node3D
	var other_body := teammate.get_node("Football/Skeleton3D/Athlete") as MeshInstance3D
	_check(body.mesh == other_body.mesh and skeleton != other_body.get_parent(), "teammates share geometry but have independent skeletons")
	var kit_surface := (body.mesh as ArrayMesh).surface_find_by_name("Kit")
	var boot_surface := (body.mesh as ArrayMesh).surface_find_by_name("Boot")
	var kit := body.get_active_material(kit_surface) as StandardMaterial3D
	var boot := body.get_active_material(boot_surface) as StandardMaterial3D
	_check(boot.albedo_color.is_equal_approx(Color(first_player.data.appearance.bootColor)), "boots use the player palette")
	_check(kit.albedo_texture != null and kit.albedo_texture != other_body.get_active_material(kit_surface).albedo_texture, "keeper and outfielder use their own uniforms")
	var regions := {}
	for uv: Vector2 in body.mesh.surface_get_arrays(kit_surface)[Mesh.ARRAY_TEX_UV]:
		if uv.y < 0.625:
			regions["front" if uv.x < 0.5 else "back"] = true
		elif uv.x >= 0.5:
			regions["shorts"] = true
		elif uv.y < 0.8125:
			regions["sleeve"] = true
		else:
			regions["socks"] = true
	_check(regions.size() == 5, "skin carries both shirt panels, sleeves, shorts and socks in the TRS atlas")
	var initial_steps: int = state.steps
	view._physics_process(TRSMatch.DT)
	_check(state.steps == initial_steps + 1, "scene advances one simulation tick per physics callback")
	var camera: Camera3D = view.get_node_or_null("BroadcastCamera")
	_check(camera != null and camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "render-updated broadcast camera disables physics interpolation")
	_check(view.get_node("MatchAudio").get_child(0).playing, "stadium sound starts on the simulation tick")
	_check(view.get_node_or_null("Ball") is Node3D, "scene displays the match ball")
	Input.action_press("move_right")
	var command: Dictionary = view.call("_read_local_command")
	_check(absf(command["mx"] - 1.0) < 0.0001 and absf(command["mz"]) < 0.0001, "keyboard movement maps through the broadcast camera basis")
	Input.action_release("move_right")
	Input.action_press("pass")
	command = view.call("_read_local_command")
	_check(command["pass"], "keyboard pass action reaches the logical match command")
	Input.action_release("pass")

	view.call("_sync_actors", 1.0)
	var right := skeleton.find_bone("Thigh_R")
	var rest := skeleton.get_bone_pose_rotation(right)
	var kicks := {}
	for clip in ["pass", "shot_power", "skill_turn", "volley"]:
		first_player.act = {"clip": clip, "t0": state.time - 0.21, "t1": state.time + 0.42, "p": {}}
		view.call("_sync_actors", 1.0)
		var rotation := skeleton.get_bone_pose_rotation(right)
		_check(rotation.is_normalized() and absf(rest.dot(rotation)) < 0.9999, clip + " moves the striking leg")
		kicks[rotation] = true
	_check(kicks.size() == 4, "passes, shots, skills and volleys have distinct motions")
	first_player.act.t1 = state.time
	first_player.emos = [{"e": "pain", "t0": state.time - 0.175, "t1": state.time + 0.825, "k": 1.0}]
	view.call("_sync_actors", 1.0)
	_check(absf(rest.dot(skeleton.get_bone_pose_rotation(right))) > 0.99999, "completed action returns to the planted pose")
	_check(is_equal_approx(face.get("blend_shapes/Open"), 0.31) and face.get("blend_shapes/Smile") < 0.0, "pain changes the mouth geometry in the live rig")
	first_player.act = null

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
	var atlas: Image = (view.call("_source_kit_texture", source_kit) as ImageTexture).get_image()
	_check(atlas.get_pixel(16, 330).a > 0.99 and atlas.get_pixel(260, 330).a > 0.99 and atlas.get_pixel(16, 436).a > 0.99, "kit painter fills sleeve, shorts and sock atlas regions")
	view.queue_free()
	await process_frame
	var multiplayer_view: Node = packed.instantiate()
	var multiplayer_assignments: Array[Dictionary] = [
		{"id": "keyboard-1", "side": "home", "device": "keyboard-1"},
		{"id": "keyboard-2", "side": "away", "device": "keyboard-2"}
	]
	multiplayer_view.call("configure_launch", "br-corinthians", "br-palmeiras", "pro", multiplayer_assignments, 7.0)
	var launch_humans: Variant = multiplayer_view.get("launch_humans")
	var multiplayer_ready: bool = false
	if launch_humans is Array:
		multiplayer_ready = (launch_humans as Array).size() == 2
	_check(multiplayer_ready, "multiplayer launch accepts every selected local device")
	if not multiplayer_ready:
		multiplayer_view.free()
		print("TRS scene test stopped before multiplayer simulation")
		quit(1)
		return
	root.add_child(multiplayer_view)
	await process_frame
	var human_controllers: Array = multiplayer_view.get("human_controllers")
	_check(human_controllers.size() == 2, "multiplayer launch creates one controller for each assigned keyboard")
	var multiplayer_state: TRSMatch = multiplayer_view.get("match_state")
	_check(multiplayer_state.humans.size() == 2 and multiplayer_state.humans[0]["ti"] == 0 and multiplayer_state.humans[1]["ti"] == 1, "assigned home and away devices control their selected teams")
	multiplayer_view.call("_sync_actors", 1.0)
	for controller: Dictionary in multiplayer_state.humans:
		var marker: MeshInstance3D = multiplayer_view.control_markers[controller.id]
		var selected: Node3D = multiplayer_view.actor_nodes[controller.player.id]
		_check(marker.is_visible_in_tree() and marker.global_position.y > 1.9 and marker.global_position.distance_to(selected.global_position) < 2.5, "each local controller can find its current player above the lineup")
	var right_key := InputEventKey.new()
	right_key.keycode = KEY_RIGHT
	right_key.physical_keycode = KEY_RIGHT
	right_key.pressed = true
	Input.parse_input_event(right_key)
	await process_frame
	var second_command: Dictionary = multiplayer_view.call("_read_local_command", "keyboard-2")
	_check(absf(second_command["mx"] - 1.0) < 0.0001, "second keyboard arrows drive its assigned match controller")
	right_key.pressed = false
	Input.parse_input_event(right_key)
	multiplayer_view.set_physics_process(false)
	multiplayer_view.set_process(false)
	var hero: Dictionary = multiplayer_state.humans[0].player
	multiplayer_state.ball.last = hero
	multiplayer_state.score_goal(0)
	Input.action_press("sprint")
	Input.action_press("shoot")
	multiplayer_view._physics_process(TRSMatch.DT)
	Input.action_release("shoot")
	Input.action_release("sprint")
	for tick in range(275):
		multiplayer_view._physics_process(TRSMatch.DT)
	multiplayer_view._process(TRSMatch.DT)
	var lens: Camera3D = multiplayer_view.camera
	var focus := Vector3(hero.x, 1.0, hero.z)
	_check(multiplayer_state.ai.cel.clip == "siuuu" and not multiplayer_view.control_markers[multiplayer_state.humans[0].id].visible, "keyboard combination enters celebration without an overhead pointer")
	_check(lens.position.y < 2.0 and (-lens.basis.z).dot(lens.position.direction_to(focus)) > 0.99, "pitch-side camera follows the moving scorer, not the ball")
	Input.action_press("pause")
	multiplayer_view._physics_process(TRSMatch.DT)
	Input.action_release("pause")
	multiplayer_view._process(TRSMatch.DT)
	_check(multiplayer_state.phase == "kickoff" and lens.position.z > 35.0 and absf(lens.position.x) < 1.0, "skip cuts to the centre-circle camera")
	multiplayer_view.queue_free()
	await process_frame

	var small_view: Node = packed.instantiate()
	var small_humans: Array[Dictionary] = []
	small_view.call("configure_launch", "br-corinthians", "br-palmeiras", "germinare", small_humans, 5.0)
	root.add_child(small_view)
	await process_frame
	var small_state: TRSMatch = small_view.get("match_state")
	var markings := small_view.get_node("Field/FieldMarkings") as MeshInstance3D
	var marking_bounds := markings.mesh.get_aabb()
	_check(absf(marking_bounds.size.x - 2.0 * float(small_state.P["L"])) < 0.2 and absf(marking_bounds.size.z - 2.0 * float(small_state.P["W"])) < 0.2, "Germinare markings match the simulated pitch boundaries")
	var goal_posts := 0
	for child: Node in small_view.get_node("Field").get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is CylinderMesh:
			var post := child as MeshInstance3D
			var cylinder := post.mesh as CylinderMesh
			if absf(absf(post.position.x) - float(small_state.P["L"])) < 0.001 and absf(absf(post.position.z) - float(small_state.P["goalHalfW"])) < 0.001 and absf(cylinder.height - float(small_state.P["goalH"])) < 0.001:
				goal_posts += 1
	_check(goal_posts == 4, "Germinare goalposts match the simulated goal dimensions")
	var small_camera := small_view.get_node("BroadcastCamera") as Camera3D
	_check(small_camera.position.z < 30.0, "Germinare broadcast camera frames the smaller pitch")
	var bed := small_view.get_node("MatchAudio").get_child(0) as AudioStreamPlayer
	var playback: WeakRef = weakref(bed.get_stream_playback()) if bed.playing else null
	small_view.queue_free()
	await process_frame
	var deadline := Time.get_ticks_msec() + 1000
	while playback != null and playback.get_ref() != null and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(playback == null or playback.get_ref() == null, "leaving the scene releases the looping crowd")

	print("TRS scene tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:

	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
