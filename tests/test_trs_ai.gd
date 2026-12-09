extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data: Variant = load("res://game/trs_data.gd").new()
	var match_script := load("res://game/trs_match.gd")
	var ai_script := load("res://game/trs_ai.gd")
	_check(ai_script != null, "native TRS tactical AI loads")
	if ai_script == null:
		quit(1)
		return
	var clubs: Array = data.load_catalog().get("clubs", [])
	var match_state: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	_check(match_state.ai != null and match_state.ai.world == match_state, "match owns AI without a strong reference cycle")
	var ai: Variant = ai_script.new(match_state)
	_check(ai.has_method("think") and ai.has_method("support_spot"), "AI exposes individual shape and support decisions")
	if not ai.has_method("think") or not ai.has_method("support_spot"):
		quit(1)
		return
	_check(ai.has_method("decide") and ai.has_method("carrier_step") and ai.has_method("lane_risk"), "AI exposes carrier scoring and execution")
	if not ai.has_method("decide") or not ai.has_method("carrier_step") or not ai.has_method("lane_risk"):
		quit(1)
		return
	var ball_owner: Dictionary = match_state.teams[0].players[5]
	ball_owner["x"] = 2.0
	ball_owner["z"] = 3.0
	ball_owner["vx"] = 1.5
	ball_owner["vz"] = -0.5
	match_state.ball["owner"] = ball_owner
	var prediction: Array = ai.predict()
	_check(prediction.size() == 21 and prediction[10]["t"] == 1.5, "owned-ball prediction uses source 0.15-second horizon")
	_check(is_equal_approx(prediction[10]["x"], 4.25) and is_equal_approx(prediction[10]["z"], 2.25), "owned-ball prediction follows carrier velocity")
	_check(ai.predict() == prediction, "prediction cache reuses same simulation timestamp")
	ai.tactics(0)
	var shape: Dictionary = ai.shape(match_state.teams[0].players[6])
	_check(shape.has("x") and shape.has("z") and ai.team_state[0]["ballRel"] == match_state.ball["x"], "tactical block and formation shape update for attacking direction")

	var kickoff_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var kickoff_ai: Variant = ai_script.new(kickoff_match)
	var midfielder: Dictionary = kickoff_match.teams[0].players[6]
	kickoff_ai.think(midfielder)
	_check(is_equal_approx(midfielder["ai"]["tx"], -19.6) and midfielder["ai"]["tz"] == 11.0, "kickoff AI respects source formation and halfway constraints")
	_check(midfielder["ai"]["speed"] == "jog" and midfielder["ai"]["thought"], "individual AI records source decision cadence")
	_check(kickoff_ai.has_method("keeper") and kickoff_ai.has_method("keeper_react") and kickoff_ai.has_method("save_step"), "AI exposes keeper positioning and planned saves")
	if not kickoff_ai.has_method("keeper") or not kickoff_ai.has_method("keeper_react") or not kickoff_ai.has_method("save_step"):
		quit(1)
		return
	var goalkeeper: Dictionary = kickoff_match.goalkeeper(0)
	kickoff_ai.keeper(goalkeeper)
	_check(is_equal_approx(goalkeeper["ai"]["tx"], kickoff_match.own_goal_x(0) + kickoff_match.teams[0]["dir"]), "goalkeeper uses source restart staging point")
	var set_piece_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var set_piece_ai: Variant = ai_script.new(set_piece_match)
	var corner: Dictionary = {"type": "corner", "team": 0, "x": 54.0, "z": 34.0, "taker": set_piece_match.teams[0].players[6]}
	set_piece_ai.set_piece(corner)
	_check(is_equal_approx(set_piece_match.goalkeeper(0)["ai"]["setTarget"]["x"], -42.0), "corner setup preserves source attacking keeper retreat")
	_check(is_equal_approx(set_piece_match.goalkeeper(1)["ai"]["setTarget"]["x"], 53.6), "corner setup stages defending goalkeeper on the line")
	var corner_runner: Dictionary = _player_by_id(set_piece_match.teams[0]["players"], "br-flamengo-7")
	var runner_target: Variant = corner_runner["ai"].get("setTarget") if not corner_runner.is_empty() else null
	_check(runner_target != null and is_equal_approx(runner_target["x"], 10.8) and runner_target["z"] == -8.0, "corner runner matches source player-rank target")
	_check(set_piece_ai.has_method("update"), "AI exposes fixed-tick orchestration")
	set_piece_ai.update(1.0 / 60.0)

	var carrier_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var carrier_ai: Variant = ai_script.new(carrier_match)
	var carrier: Dictionary = carrier_match.teams[0].players[6]
	carrier["x"] = 35.0
	carrier["z"] = 0.0
	carrier["f"] = 0.0
	carrier_match.ball["owner"] = carrier
	carrier_match.ball["x"] = 35.0
	carrier_match.ball["z"] = 0.0
	for defender: Dictionary in carrier_match.teams[1]["players"]:
		if not defender["gk"]:
			defender["x"] = -40.0
			defender["z"] = 30.0
	carrier_ai.tactics(0)
	carrier_ai.tactics(1)
	carrier_ai.decide(carrier)
	_check(carrier["ai"]["drib"]["dx"] == 1.0 and carrier["ai"]["drib"]["speed"] == "sprint", "fixed-seed carrier utility selects source forward dribble")
	var header_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var header_player: Dictionary = header_match.teams[0].players[5]
	header_player["x"] = -45.0
	header_player["z"] = 5.0
	header_player["f"] = 0.0
	header_match.ball["x"] = -45.0
	header_match.ball["y"] = 1.3
	header_match.ball["z"] = 5.0
	header_match.touch_ball(header_player)
	_check(header_match.ball["vz"] > 0.0 and header_match.ball["lastKick"]["kind"] == "header", "high defensive contact uses source AI clearance choice")

	print("TRS AI tests: %d passed, %d failed" % [checks - failed, failed])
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
