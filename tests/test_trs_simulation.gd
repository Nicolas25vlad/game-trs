extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data: Variant = load("res://game/trs_data.gd").new()
	var match_script := load("res://game/trs_match.gd")
	var clubs: Array = data.load_catalog().get("clubs", [])
	var state: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	_check(state.has_method("step"), "match exposes source fixed-step simulation")
	if not state.has_method("step"):
		quit(1)
		return
	_check(state.has_method("clock_text"), "match exposes source HUD clock")
	if state.has_method("clock_text"):
		_check(state.clock_text() == "00:00", "source HUD clock starts at zero")
	_check(state.time == 0.0 and state.steps == 0, "match begins before simulation advancement")
	state.step()
	var taker: Dictionary = _player_by_id(state.teams[0]["players"], "br-flamengo-13")
	_check(state.steps == 1 and is_equal_approx(state.time, 1.0 / 60.0), "one simulation call advances exactly one 60 Hz tick")
	_check(state.phase == "kickoff" and state.restart["ready"] and state.ball["frozen"], "kickoff phase places a ready, frozen ball")
	_check(Vector2(taker.x - taker.px, taker.z - taker.pz).length() < 0.01, "kickoff movement starts from rest")
	var start := Vector2(taker.x, taker.z)
	for _tick in range(59):
		state.step()
	var midfielder: Dictionary = _player_by_id(state.teams[0]["players"], "br-flamengo-13")
	_check(state.steps == 60 and state.phase == "play", "AI takes kickoff at the source-defined delay")
	_check(state.ball.owner == null and not state.ball.frozen and state.intended != null and Vector2(state.ball.x, state.ball.z).length() > 0.1, "AI kickoff sends the ball into play")
	_check(start.distance_to(Vector2(midfielder.x, midfielder.z)) < 6.0 and midfielder.sp < 9.4, "opening movement stays inside a physical running envelope")
	_check(state.clock_text() == "00:09", "match clock advances at the source rate through kickoff")
	for tick in range(180):
		state.step()
		if state.ball.owner != null:
			break
	_check(state.ball.owner != null and state.stats[0].passOk == 1, "a teammate can meet the AI kickoff without a forced attachment")
	var goal_state: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	goal_state.ball["x"] = goal_state.P["L"] + 0.2
	goal_state.ball["y"] = 1.0
	goal_state.ball["z"] = 0.0
	goal_state.ball["cross"] = null
	goal_state.ball["lastTeam"] = 0
	goal_state.check_ball()
	_check(goal_state.score == [1, 0] and goal_state.phase == "goal" and goal_state.lastGoal["team"] == 0, "goal-line crossing updates the attacking score and match phase")
	var throw_state: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	throw_state.ball["x"] = 0.0
	throw_state.ball["y"] = TRSMatch.BALL_RADIUS
	throw_state.ball["z"] = throw_state.P["W"] + 0.2
	throw_state.ball["cross"] = null
	throw_state.ball["lastTeam"] = 0
	throw_state.check_ball()
	_check(throw_state.phase == "dead" and throw_state.pendingRestart["type"] == "throw" and throw_state.pendingRestart["team"] == 1, "sideline crossing assigns the opposite team a throw-in")
	var human_state: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var controller: Dictionary = human_state.add_human({"id": "local", "side": "home"})
	for tick in range(60):
		human_state.set_command("local", {"mx": 1.0, "mz": 0.0, "pass": tick == 1})
		human_state.step()
	var selected: Dictionary = controller["player"]
	_check(human_state.phase == "play" and human_state.intended != null and selected == human_state.intended.to, "kickoff switches to the intended receiver")
	_check(selected.vx > 4.0 and absf(selected.vz) < 0.1, "human directional input overrides the run to the pass")
	_check(human_state.ball.owner == null and Vector2(human_state.ball.x, human_state.ball.z).length() > 3.0, "a missed pass continues independently")
	var teammate: Dictionary = human_state.teams[0].players[7]
	human_state.controlled(controller, teammate)
	human_state.ball.owner = teammate
	human_state.ai.tactics(0)
	_check(human_state.ai.team_state[0].supporters.size() == 4 and not human_state.ai.team_state[0].supporters.has(teammate),
		"CPU teammates offer four passing lanes around the human carrier")
	human_state.controlled(controller, selected)
	human_state.ai = null
	human_state.intended = null
	for player: Dictionary in human_state.all_players():
		if player != selected:
			player.off = true
	selected.x = 0.0
	selected.z = 0.0
	selected.f = 0.0
	selected.vx = 0.0
	selected.vz = 0.0
	selected.sp = 0.0
	human_state.ball.merge({"x": 0.4, "z": 0.0, "vx": 0.0, "vz": 0.0, "owner": selected}, true)
	human_state.set_command("local", {"mx": 1.0, "walk": true})
	human_state.step()
	_check(selected.vx > 0.0, "the first input tick moves the controlled player")
	for tick in range(35):
		human_state.step()
	_check(selected.sp > 1.3 and selected.sp < 1.9, "digital walking allows close control without a partial stick")
	human_state.set_command("local", {"mx": 0.2, "sprint": true})
	for tick in range(40):
		human_state.step()
	_check(selected.sp > 0.8 and selected.sp < 2.0, "partial stick still controls pace with sprint held")
	human_state.set_command("local", {"mx": 1.0, "sprint": true})
	var touches := 0
	var coasting_ticks := 0
	var max_step := 0.0
	for tick in range(150):
		var old_touch: float = human_state.ball.get("lastTouchT", -1.0)
		var last_speed: float = human_state.ball.vx
		human_state.step()
		max_step = maxf(max_step, absf(human_state.ball.x - human_state.ball.px))
		if human_state.ball.get("lastTouchT", -1.0) != old_touch:
			touches += 1
		elif human_state.ball.vx > 0.0 and human_state.ball.vx < last_speed:
			coasting_ticks += 1
	_check(selected.sp > 7.0 and human_state.ball.owner == selected and human_state.ball.x > selected.x, "an uncontested straight sprint keeps the ball playable")
	_check(touches >= 4 and touches < 20 and coasting_ticks > 90 and max_step < 0.2, "sprint touches are discrete, with independent travel and no teleport")
	human_state.set_command("local", {"mx": -1.0, "sprint": true})
	for tick in range(40):
		human_state.step()
	_check(human_state.ball.owner == null and human_state.ball.x > selected.x + 1.0, "a sudden sprint reversal leaves the overrun ball loose (gap %.2f m, ball speed %.2f m/s)" % [human_state.ball.x - selected.x, human_state.ball.vx])
	human_state.set_command("local", {"mx": 1.0, "sprint": true})
	var recovery_gap := INF
	# Faster reversal opens more space. The runner must catch the still-rolling ball, not recall it.
	for tick in range(150):
		human_state.step()
		if human_state.ball.owner == selected:
			recovery_gap = Vector2(human_state.ball.x - selected.x, human_state.ball.z - selected.z).length()
			break
	_check(recovery_gap <= TRSPhysics.FOOT_REACH and human_state.ball.vx > 0.0, "chasing down the loose ball regains control within foot reach")
	human_state.set_command("local", {"mx": 0.6})
	for tick in range(65):
		human_state.step()
	for tick in range(36):
		human_state.set_command("local", {"mx": 0.6 * cos(tick * PI / 72.0), "mz": 0.6 * sin(tick * PI / 72.0)})
		human_state.step()
	human_state.set_command("local", {})
	for tick in range(40):
		human_state.step()
	_check(selected.sp == 0.0 and human_state.ball.owner == selected and Vector2(human_state.ball.vx, human_state.ball.vz).length() < 0.1, "controlled dribble can round a corner and trap without becoming loose")
	human_state.set_command("local", {"shoot": true})
	for tick in range(24):
		human_state.step()
	_check(human_state.chargeUI != null and human_state.chargeUI.v > 0.35 and human_state.stats[0].shots == 0, "human power builds while the shot is held")
	human_state.set_command("local", {"mx": 1.0, "mz": -0.6})
	human_state.step()
	_check(human_state.ball.owner == null and human_state.stats[0].shots == 1 and human_state.ball.vx > 10.0 and human_state.ball.vz < 0.0, "release converts the charged shot into a single directed strike")
	var kickoff_state: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var restarting: Dictionary = kickoff_state.add_human({"id": "home", "side": "home"})
	kickoff_state.controlled(restarting, kickoff_state.teams[0].players[3])
	kickoff_state.setup_kickoff(0, true)
	_check(restarting.player == kickoff_state.restart.taker, "returning to centre gives kickoff back to the human team")
	kickoff_state.set_command("home", {"pass": true})
	kickoff_state.step()
	kickoff_state.set_command("home", {})
	kickoff_state.step()
	_check(kickoff_state.phase == "play" and kickoff_state.stats[0].passes == 1, "a quick press on the first kickoff tick is not lost")
	_check(kickoff_state.intended.to != null and kickoff_state.intended.to.team == 0, "a tapped kickoff finds a teammate")

	var goal: TRSMatch = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"seed": 11})
	goal.add_human({"id": "local", "side": "home"})
	goal.add_human({"id": "rival", "side": "away"})
	for choices: Array in [["sprint", "pass", "griddy"], ["sprint", "shoot", "siuuu"], ["sprint", "cross", "arms_wide"], ["sprint", "through", "knee_slide"], ["support", "pass", "shush"], ["support", "shoot", "punch_air"]]:
		goal.set_command("local", {})
		goal.set_command("rival", {})
		goal.ball.last = goal.teams[0].players[9]
		goal.score_goal(0)
		goal.step()
		var combination := {choices[0]: true, choices[1]: true}
		goal.set_command("rival", combination)
		goal.step()
		_check(not goal.ai.cel.chosen, "only a scoring controller can select " + choices[2])
		goal.set_command("local", combination)
		goal.step()
		_check(goal.ai.cel.chosen and goal.ai.cel.clip == choices[2], "select " + choices[2])
		goal.set_command("local", {"pause": true})
		goal.step()
		_check(goal.phase == "kickoff" and goal.restart.team == 1 and goal.ai.cel == null, "skip returns control to the conceding side")
	# A distant taker must actually run back, even beyond the normal restart timeout.
	var taker_back: Dictionary = goal.restart.taker
	taker_back.x = 49.0
	taker_back.z = 16.0
	goal.set_command("local", {})
	goal.set_command("rival", {})
	var largest_jump := 0.0
	for tick in range(720):
		goal.step()
		largest_jump = maxf(largest_jump, Vector2(taker_back.x - taker_back.px, taker_back.z - taker_back.pz).length())
		if goal.restart.ready:
			break
	_check(goal.restart.ready and largest_jump < 0.18 and goal.ball.frozen, "return to the centre spot never snaps the taker across the pitch")
	# The kicker can be ready long before the last runner clears the circle.
	var late_runner: Dictionary = goal.humans[0].player
	late_runner.x = 24.0
	late_runner.z = 0.0
	goal.setup_kickoff(1, false)
	goal.step()
	_check(not goal.restart.ready, "a nearby taker cannot restart into retreating opponents")
	for tick in range(480):
		goal.step()
		if goal.restart.ready:
			break
	var legal: bool = goal.restart.ready
	for opponent: Dictionary in goal.on_pitch(0):
		legal = legal and opponent.x <= 0.0 and Vector2(opponent.x, opponent.z).length() >= goal.P.arcR
	_check(legal, "conceding team gets the entire centre circle at the restart")

	print("TRS simulation tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _club(clubs: Array, identifier: String) -> Dictionary:
	for club: Dictionary in clubs:
		if club.get("id") == identifier:
			return club
	return {}

func _player_by_id(players: Array, identifier: String) -> Dictionary:
	for player: Dictionary in players:
		if player.get("id") == identifier:
			return player
	return {}

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
