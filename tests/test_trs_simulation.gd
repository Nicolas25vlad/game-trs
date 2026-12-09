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
	_check(absf(taker["x"] + 13.797798359130713) < 0.00001 and absf(taker["z"] - 10.999555261193349) < 0.00001, "fixed-seed first-step position matches official World.step fixture")
	for _tick in range(59):
		state.step()
	var midfielder: Dictionary = _player_by_id(state.teams[0]["players"], "br-flamengo-13")
	_check(state.steps == 60 and state.phase == "play", "AI takes kickoff at the source-defined delay")
	_check(absf(state.ball["x"] + 0.26104283933382233) < 0.0001 and absf(state.ball["z"] - 0.6358299032652523) < 0.0001, "one-second free-ball trajectory matches official World.step fixture")
	_check(absf(midfielder["x"] + 10.617428736615992) < 0.0001 and absf(midfielder["z"] - 10.357669387095623) < 0.0001, "one-second player movement matches official World.step fixture")
	_check(state.clock_text() == "00:09", "match clock advances at the source rate through kickoff")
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
	_check(human_state.phase == "play" and selected["id"] == "br-flamengo-19", "human restart command releases the kickoff and follows automatic player switching")
	_check(absf(selected["x"] - 1.9937449764092587) < 0.0001 and absf(selected["z"] - 5.819666021147319) < 0.0001, "human directional input matches official player displacement")
	_check(absf(human_state.ball["x"] + 1.343131326460018) < 0.0001 and absf(human_state.ball["z"] - 5.200509943873738) < 0.0001, "human kickoff pass follows the official ball trajectory")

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
