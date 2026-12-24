extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 12
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	var view := TRSMatchView.new()
	view.configure_launch("br-flamengo", "br-corinthians", "pro", [{"device": "keyboard-1", "side": "home"}, {"device": "pad-12", "side": "away"}])
	root.add_child(view)
	view.set_physics_process(false)
	view.set_process(false)
	var world := view.match_state
	world.rng = TRSData.SeededRandom.new(171)
	_key(KEY_J, true)
	_key(KEY_J, false)
	view._physics_process(TRSMatch.DT)
	view._physics_process(TRSMatch.DT)
	_check(world.phase == "play" and world.stats[0].passes == 1, "a sub-tick tap starts play exactly once")
	var pad: Dictionary = world.humans[1].player
	_axis(JOY_AXIS_LEFT_Y, 0.1)
	view._physics_process(TRSMatch.DT)
	_check(pad.intent == Vector2.ZERO, "centre drift does not move the defender")
	_axis(JOY_AXIS_LEFT_Y, -0.36)
	view._physics_process(TRSMatch.DT)
	_check(pad.intent.y < -1.0 and pad.intent.y > -2.1, "a partial forward stick walks toward the far touchline")
	_axis(JOY_AXIS_LEFT_Y, 1.0)
	view._physics_process(TRSMatch.DT)
	_check(pad.intent.y > 5.0, "pushing down drives back toward the camera")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_axis(JOY_AXIS_RIGHT_X, -1.0)
	view._physics_process(TRSMatch.DT)
	var flick: Variant = world.humans[1].cmd.rs
	_check(flick != null and flick.x < -0.9 and absf(flick.z) < 0.1, "right stick reaches the skill controller in field space")
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_key(KEY_CTRL, true)
	_key(KEY_D, true)
	view._physics_process(TRSMatch.DT)
	var runner: Dictionary = world.humans[0].player
	_check(runner.intent.x > 1.2 and runner.intent.x < 2.0, "Ctrl selects close steps with the first keyboard")
	_key(KEY_CTRL, false)
	_key(KEY_D, false)
	var before_pause := world.time
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	view._physics_process(TRSMatch.DT)
	_check(view._pause_panel.visible and world.time == before_pause, "pause freezes the simulation")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	view._physics_process(TRSMatch.DT)
	_check(not view._pause_panel.visible and world.time > before_pause, "resume advances the simulation again")
	world.ball.owner = null
	world.ball.frozen = false
	world.ball.x = 0.0
	world.ball.z = 0.0
	world.ball.y = 2.0
	world.ball.vx = 8.0
	world.ball.vy = -2.0
	world.ai.prediction_time = -INF
	view._update_landing_marker()
	_check(view._landing_marker.visible and view._landing_marker.position.x > 0.0, "an airborne ball shows its projected landing ahead")
	world.ball.last = runner
	world.score_goal(0)
	var clock := world.clock
	_key(KEY_SHIFT, true)
	_key(KEY_I, true)
	view._physics_process(TRSMatch.DT)
	_key(KEY_I, false)
	_key(KEY_SHIFT, false)
	_check(world.ai.cel.clip == "knee_slide" and world.ai.cel.chosen, "Shift + I selects the knee slide")
	var start := Vector2(float(runner.x), float(runner.z))
	_key(KEY_D, true)
	for tick in 35:
		view._physics_process(TRSMatch.DT)
	_key(KEY_D, false)
	_check(Vector2(runner.x, runner.z).distance_to(start) > 0.5, "movement remains available during the goal choice window")
	for tick in 115:
		view._physics_process(TRSMatch.DT)
	view._process(TRSMatch.DT)
	_check(world.clock == clock and view.camera.position.y > 8.0 and runner.act == null, "the broadcast stays overhead during the choice window")
	for tick in 100:
		view._physics_process(TRSMatch.DT)
	view._process(TRSMatch.DT)
	_check(world.clock == clock and view.camera.position.y < 2.0 and runner.act.clip == "knee_slide", "the camera cuts to pitch level after the choice window")
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	view._physics_process(TRSMatch.DT)
	view._process(TRSMatch.DT)
	_check(world.phase == "kickoff" and view.camera.position.y > 8.0 and world.stats[0].passes == 1, "Enter skips without a phantom pass")
	view.free()
	print("TRS input playtest: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
