extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data: Variant = load("res://game/trs_data.gd").new()
	var match_script := load("res://game/trs_match.gd")
	var clubs: Array = data.load_catalog().get("clubs", [])
	var match_state: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	_check(match_state.has_method("begin_restart"), "native match exposes restart setup")
	_check(match_state.has_method("place_ball"), "native match exposes restart ball placement")
	if not match_state.has_method("begin_restart") or not match_state.has_method("place_ball"):
		quit(1)
		return

	var corner := {"type": "corner", "team": 0, "x": 52.0, "z": 32.0}
	match_state.begin_restart(corner)
	_check(match_state.phase == "restart" and match_state.restart == corner, "corner enters restart phase and becomes active")
	_check(is_equal_approx(corner["tx"], 52.3) and is_equal_approx(corner["tz"], 32.3), "corner taker approach point matches source")
	_check(corner["taker"]["id"] == "br-flamengo-13" and match_state.ball["owner"] == null and match_state.ball["frozen"], "corner chooses source taker and freezes ball")
	match_state.place_ball(corner)
	_check(match_state.ball["x"] == 52.0 and match_state.ball["z"] == 32.0 and match_state.ball["y"] == 0.11, "corner ball placement matches source coordinates")

	var penalty_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var penalty := {"type": "penalty", "team": 1, "x": 0.0, "z": 0.0}
	penalty_match.begin_restart(penalty)
	_check(penalty["x"] == -43.0 and penalty["tx"] == -41.4 and penalty["face"] == PI, "penalty spot and approach match source orientation")
	_check(penalty["taker"]["id"] == "br-corinthians-31" and penalty_match.events.back()["type"] == "penalty", "penalty selects source taker and emits event")

	var throw_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var throw_in := {"type": "throw", "team": 0, "x": 12.0, "z": -34.0}
	throw_match.begin_restart(throw_in)
	throw_match.place_ball(throw_in)
	_check(throw_match.ball["x"] == 12.0 and throw_match.ball["z"] == -33.98 and throw_match.ball["y"] == 2.0, "throw ball uses source touchline and height")

	var kick_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	_check(kick_match.has_method("take_restart") and kick_match.has_method("penalty_kick"), "native match exposes restart execution and penalties")
	if not kick_match.has_method("take_restart") or not kick_match.has_method("penalty_kick"):
		quit(1)
		return
	var penalty_kick := {"type": "penalty", "team": 0, "x": 0.0, "z": 0.0}
	kick_match.begin_restart(penalty_kick)
	penalty_kick["ready"] = true
	var penalty_taker: Dictionary = penalty_kick["taker"]
	var penalty_keeper: Dictionary = kick_match.teams[1].players[0]
	_check(kick_match.take_restart({"dirx": 1.0, "dirz": 1.0, "power": 0.65}), "ready penalty restart executes")
	_check(is_equal_approx(kick_match.ball["vx"], 22.638288305941586) and is_equal_approx(kick_match.ball["vy"], 3.3437076731028994), "penalty trajectory matches official seeded source")
	_check(kick_match.ball["lastKick"]["penalty"] and penalty_taker["act"]["clip"] == "penalty_kick", "penalty kick metadata and taker action are recorded")
	_check(kick_match.save["gk"] == penalty_keeper and not kick_match.save["ok"] and is_equal_approx(kick_match.save["t"], 0.44703026409218105), "keeper dive schedules source save timing")
	_check(penalty_keeper["ai"]["penDive"]["side"] == -1 and penalty_keeper["act"]["clip"] == "gk_dive", "keeper guesses penalty side and dives")

	var throw_execution: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var active_throw := {"type": "throw", "team": 0, "x": 12.0, "z": -34.0}
	throw_execution.begin_restart(active_throw)
	active_throw["ready"] = true
	_check(throw_execution.take_restart({"dirx": 1.0, "dirz": 0.0}), "ready throw-in executes")
	_check(throw_execution.ball.frozen and active_throw.taker.act.clip == "throw_in", "lateral starts with a visible wind-up and a stationary ball")
	throw_execution.time = active_throw.throwRelease
	throw_execution.phase_step()
	_check(not throw_execution.ball.frozen and absf(throw_execution.ball.vx) > 1.0 and throw_execution.ball.y == 2.0, "the lateral releases at hand height when the wind-up ends")

	var free_kick_match: Variant = match_script.new(_club(clubs, "br-flamengo"), _club(clubs, "br-corinthians"), {"minutes": 10, "seed": 4242})
	var free_kick := {"type": "freekick", "team": 0, "x": 35.0, "z": 5.0, "direct": true}
	free_kick_match.begin_restart(free_kick)
	free_kick["ready"] = true
	_check(free_kick["shootable"] and free_kick_match.take_restart({"kind": "shot", "dirx": 1.0, "dirz": 0.0, "power": 0.65}), "shootable direct free kick can be taken as a shot")
	_check(is_equal_approx(free_kick_match.ball["vx"], 23.659386612188047) and free_kick_match.ball["lastKick"]["shot"], "direct free-kick shot matches source action")
	_check(free_kick["taker"]["act"]["clip"] == "freekick", "free-kick release action is preserved")
	print("TRS restart tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _club(clubs: Array, identifier: String) -> Dictionary:
	for club: Dictionary in clubs:
		if club.get("id") == identifier:
			return club

	return {}

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
