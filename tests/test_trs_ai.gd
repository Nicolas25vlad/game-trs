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
	_check(carrier_match.stats[0].shots == 1 and carrier_match.ball.vx > 0.0, "the CPU takes a clear central shooting opportunity")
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

	for mode: String in ["pro", "germinare"]:
		var game: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"mode": mode, "seed": 4242, "difficulty": "star"})
		game.phase = "play"
		game.restart = null
		game.time = 3.0
		game.ball["frozen"] = false
		var team := 1 if mode == "germinare" else 0
		_check_defense(game, team)
		_check_support(game, team)
		_check_keeper(game, team)

	print("TRS AI tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _place(player: Dictionary, x: float, z: float) -> void:
	player["x"] = x
	player["z"] = z
	player["vx"] = 0.0
	player["vz"] = 0.0

func _check_defense(game: Variant, team: int) -> void:
	var side: float = game.teams[team]["dir"]
	var scale: float = game.P["L"] / 54.0
	var defenders: Array = game.teams[team]["players"]
	var rivals: Array = game.teams[1 - team]["players"]
	for player: Dictionary in game.all_players():
		player["off"] = player["slot"] > 3
	var carrier: Dictionary = rivals[1]
	_place(carrier, -side * 29 * scale, -9 * scale)
	_place(defenders[1], -side * 31 * scale, -9 * scale)
	_place(defenders[2], -side * 35 * scale, 4 * scale)
	_place(defenders[3], -side * 37 * scale, 0.0)
	defenders[3]["human"] = "local"
	defenders[3]["ai"]["want"] = {"vx": side, "vz": 1.0}
	var striker: Dictionary = rivals[2]
	_place(striker, -side * 37 * scale, scale)
	striker["vx"] = -side * 5
	_place(rivals[3], -side * 42 * scale, 28 * scale)
	game.ball.merge({"owner": carrier, "x": carrier["x"], "z": carrier["z"], "lastTeam": 1 - team}, true)
	for flying in [false, true]:
		if flying:
			game.time += 0.25
			game.ball["owner"] = null
			game.ball["vz"] = 3.0
			game.intended = {"team": 1 - team, "to": striker}
		game.ai.tactics(team)
		for player: Dictionary in defenders.slice(1, 4):
			game.ai.think(player)
		var marker: Dictionary = defenders[2]["ai"]
		_check(side * (striker["x"] - marker["tx"]) > 1.0 and absf(marker["tz"] - striker["z"]) < 2.0, "free defender tracks central run goal-side, including in flight: %s/%s" % [team, flying])
		_check(defenders[3]["ai"]["want"] == {"vx": side, "vz": 1.0}, "marking never steals the human defender's movement")
	game.intended = null
	defenders[3]["human"] = null

func _check_support(game: Variant, team: int) -> void:
	var side: float = game.teams[team]["dir"]
	var scale: float = game.P["L"] / 54.0
	var players: Array = game.teams[team]["players"]
	var rivals: Array = game.teams[1 - team]["players"]
	var carrier: Dictionary = players[1]
	_place(carrier, 0, 0)
	game.ball.merge({"owner": carrier, "x": 0.0, "z": 0.0, "vz": 0.0, "lastTeam": team}, true)
	game.time += 0.25
	for opponent: Dictionary in game.on_pitch(1 - team):
		_place(opponent, side * 20 * scale, 22 * scale)
	for slot in [2, 3]:
		_place(players[slot], side * 3 * scale, 2 * scale)
		players[slot]["group"] = "CM"
	_place(rivals[1], side * 5 * scale, 0)
	game.ai.tactics(team)
	game.ai.think(players[2])
	game.ai.think(players[3])
	var a := Vector2(players[2]["ai"]["tx"], players[2]["ai"]["tz"])
	var b := Vector2(players[3]["ai"]["tx"], players[3]["ai"]["tz"])
	_check(a.distance_to(b) > 5 * scale and a.normalized().dot(b.normalized()) < 0.8, "nearby teammates open different passing lanes")
	_check(minf(a.x * side, b.x * side) < 0 and maxf(a.x * side, b.x * side) > 0, "support offers both a reset and a forward outlet")
	var blocker: Dictionary = rivals[1]
	_place(blocker, side * 9 * scale, 4.2 * scale)
	blocker["vz"] = -6.0
	var closing: float = game.ai.lane_risk(carrier, side * 14 * scale, 0.0, "ground", team)
	blocker["vz"] = 6.0
	_check(closing > game.ai.lane_risk(carrier, side * 14 * scale, 0.0, "ground", team), "closing the passing lane poses more risk than moving away")
	var runner: Dictionary = players[2]
	runner["group"] = "ST"
	game.ai.call_support(carrier, true)
	game.ai.think(runner)
	_check(runner["ai"]["speed"] == "sprint" and side * (runner["ai"]["tx"] - runner["x"]) > 2 * scale and (not game.offsideOn or side * runner["ai"]["tx"] <= 20 * scale), "called attacker runs into space from midfield and stays onside before release")
	game.ball.merge({"owner": null, "lastTouchT": game.time}, true)
	game.intended = {"team": team, "to": players[3]}
	game.time += 1.3
	game.ai.update(1.0 / 60.0)
	game.ai.think(runner)
	_check(runner["ai"]["speed"] == "sprint" and side * (runner["ai"]["tx"] - runner["x"]) > 2 * scale, "off-ball runner keeps stretching play while a teammate receives")
	game.intended = null
	game.ball["owner"] = blocker
	game.time += 1.0 / 60.0
	blocker["ai"]["decideAt"] = game.time + 0.25
	blocker["ai"]["lastDecide"] = game.time
	game.ai.update(1.0 / 60.0)
	_check(runner["ai"]["run"] <= game.time, "turnover cancels the old attacking run")

func _check_keeper(game: Variant, team: int) -> void:
	var keeper: Dictionary = game.goalkeeper(team)
	var side: float = game.teams[team]["dir"]
	var goal: float = game.own_goal_x(team)
	var scale: float = game.P["L"] / 54.0
	var carrier: Dictionary = game.teams[1 - team]["players"][1]
	var ball: Dictionary = game.ball
	var ai: Dictionary = keeper["ai"]
	_place(keeper, goal + side * 1.5 * scale, 0)
	_place(carrier, keeper["x"] + side * 1.1, 0)
	ball.merge({"owner": carrier, "x": carrier["x"] + side * 1.0, "z": 0.0, "lastTeam": 1 - team}, true)
	game.ai.keeper(keeper)
	_check(keeper["lock"] <= game.time and ball["owner"] == carrier, "a rush requires ball contact, not just a nearby carrier")
	_place(carrier, goal + side * 17 * scale, 0)
	carrier["vz"] = 6.0
	ball.merge({"owner": carrier, "x": carrier["x"], "z": 0.0, "lastTeam": 1 - team}, true)
	game.ai.keeper(keeper)
	_check(ai["tz"] > 0.08 and ai["tz"] < game.P["goalHalfW"], "keeper shades toward the carrier's next shooting angle")
	ball.merge({"owner": null, "x": goal + side * 14 * scale, "z": 1.1 * scale, "vx": -side * 12.0}, true)
	game.time += 0.25
	game.ai.keeper(keeper)
	_check(ai["speed"] == "sprint" and side * (ai["tx"] - goal) > 0 and side * (ai["tx"] - ball["x"]) < 0, "keeper meets a fast through ball inside the area")
	ball.merge({"x": goal + side * 15 * scale, "vx": side * 8.0}, true)
	game.time += 0.25
	game.ai.keeper(keeper)
	_check(side * (ai["tx"] - goal) < game.P["boxDepth"] and ai["speed"] != "sprint", "keeper does not chase a ball escaping the box")
	var start_x: float = keeper["x"]
	var kick := {"shot": true, "t": game.time, "team": 1 - team, "by": carrier["id"]}
	ball.merge({"lastKick": kick, "x": start_x + side * 12.0, "z": 0.0, "vx": -side * 18.0, "vz": 3.4 * scale}, true)
	game.ai.keeper(keeper)
	_check(game.save == null and keeper["lock"] <= game.time, "shot does not trigger an instant save")
	game.time += 0.3
	game.ai.keeper(keeper)
	_check(keeper["lock"] <= game.time and ai["tz"] > 1.5 * scale and keeper["x"] == start_x and keeper["z"] == 0, "keeper shuffles toward the projected shot before committing")
	for frame in range(48):
		game.time += 1.0 / 60.0
		game._physics.move_player(keeper, ball, game.P, game.time)
		game.ball_step()
		game.ai.keeper(keeper)
		if game.save != null:
			break
	_check(game.save != null and game.save["k"] == kick and keeper["z"] > 0.0, "keeper reaches toward the shot and times a save attempt")
	game.time += 2.0
	game.save = null
	_place(keeper, goal + side * 4 * scale, 0)
	ball.merge({"lastKick": {"shot": true, "t": game.time - 0.3, "team": 1 - team, "by": carrier["id"]}, "x": goal + side * 6 * scale, "z": 0.0, "vx": -side * 16.0, "vz": 16.0}, true)
	game.ai.keeper(keeper)
	_check(game.save == null and keeper["lock"] <= game.time, "keeper reads a wide trajectory past the post, not just across keeper depth")
	ball.merge({"lastKick": {"shot": true, "t": game.time - 0.25, "team": 1 - team, "by": carrier["id"]},
		"x": keeper.x + side * 2.0, "y": 0.11, "z": keeper.z, "vx": -side * 13.0, "vy": 0.0, "vz": 0.0}, true)
	game.ai.prediction_time = -INF
	var saves_before: int = game.stats[team].saves
	for frame in 18:
		game.ai.keeper(keeper)
		game.time += TRSMatch.DT
		game.ball_step()
		game.ai.save_step()
		if game.stats[team].saves > saves_before:
			break
	_check(game.stats[team].saves > saves_before, "a routine shot produces a real save, not just a keeper animation")
	ball.owner = null
	game.gkHolding = null
	game.stats[team].saves = saves_before
	ball["z"] = 3.0
	_try_catch(game, keeper)
	_check(ball["owner"] == null, "a nominal save cannot catch a ball three metres away")
	_place(keeper, goal + side * (game.P["boxDepth"] + 0.5), 0.0)
	_place(ball, keeper["x"], 0.0)
	_try_catch(game, keeper)
	_check(ball["owner"] == null, "even a close shot cannot be caught outside the area")
	game.pens = {"active": true}
	game.teams[team]["dir"] = 1
	_place(keeper, game.P["L"] - 0.3, 0.0)
	_place(ball, game.P["L"] - 1.0, 0.0)
	_try_catch(game, keeper)
	_check(ball["owner"] == keeper and game.stats[team]["saves"] == 1, "shootout catches use the shared positive end regardless of team direction")

func _try_catch(game: Variant, keeper: Dictionary) -> void:
	game.plan_save(keeper, true, 0, 0)
	game.save["catch"] = true
	game.ai.save_step()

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
