extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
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

	print("TRS scene tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
