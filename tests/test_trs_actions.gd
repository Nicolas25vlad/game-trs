extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data_script := load("res://game/trs_data.gd")
	var modes_script := load("res://game/trs_modes.gd")
	var match_script := load("res://game/trs_match.gd")
	_check(data_script != null and modes_script != null and match_script != null, "match action dependencies load")
	if data_script == null or modes_script == null or match_script == null:
		quit(1)
		return
	var data: Variant = data_script.new()
	var clubs: Array = data.load_catalog().get("clubs", [])
	var home := _club(clubs, "br-flamengo")
	var away := _club(clubs, "br-corinthians")
	var match_state: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(match_state.has_method("pass_ball"), "native match exposes source pass action")
	if not match_state.has_method("pass_ball"):
		quit(1)
		return

	var passer: Dictionary = match_state.teams[0].players[9]
	var receiver: Dictionary = match_state.teams[0].players[8]
	passer["x"] = -18.0
	passer["z"] = 4.0
	passer["f"] = 0.0
	passer["vx"] = 1.2
	passer["vz"] = 0.3
	receiver["x"] = -2.0
	receiver["z"] = 8.0
	receiver["vx"] = 1.2
	receiver["vz"] = -0.4
	match_state.ball["owner"] = passer
	match_state.ball["x"] = -17.6
	match_state.ball["z"] = 4.0
	match_state.ball["y"] = 0.11
	var sent: bool = match_state.pass_ball(passer, {"kind": "ground", "to": receiver, "x": -2.0, "z": 8.0, "power": 0.55})
	_check(sent and match_state.ball["owner"] == null, "owned ball becomes a free ball on pass")
	_check(is_equal_approx(match_state.ball["vx"], 12.066567508400539) and is_equal_approx(match_state.ball["vz"], 3.0494664628384642), "fixed-seed ground-pass trajectory matches official source")
	_check(match_state.ball["lastKick"]["by"] == passer["id"] and match_state.ball["lastTeam"] == 0, "pass attribution matches source")
	_check(match_state.stats[0]["passes"] == 1 and passer["st"]["passes"] == 1, "team and player pass statistics increment once")
	_check(match_state.intended["from"] == passer and match_state.intended["to"] == receiver and match_state.intended["x"] == -2.0, "intended receiver and target are retained")
	_check(passer["act"]["clip"] == "pass" and passer["lock"] == 0.22 and passer["touchCool"] == 0.28, "pass action timing matches source")

	var shot_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(shot_match.has_method("shoot_ball"), "native match exposes source shot action")
	if not shot_match.has_method("shoot_ball"):
		quit(1)
		return
	var shooter: Dictionary = shot_match.teams[0].players[9]
	shooter["x"] = -18.0
	shooter["z"] = 4.0
	shooter["f"] = 0.0
	shot_match.ball["owner"] = shooter
	shot_match.ball["x"] = -17.6
	shot_match.ball["z"] = 4.0
	shot_match.ball["y"] = 0.11
	var shot: bool = shot_match.shoot_ball(shooter, {"kind": "shot", "power": 0.65, "dirx": 1.0, "dirz": 0.6})
	_check(shot and shot_match.ball["owner"] == null, "shot releases ball from possession")
	_check(is_equal_approx(shot_match.ball["vx"], 23.540273808404592) and is_equal_approx(shot_match.ball["vz"], -1.2264264614484033), "fixed-seed shot trajectory matches official source")
	_check(is_equal_approx(shot_match.ball["vy"], 15.520306432871582) and is_equal_approx(shot_match.ball["topspin"], 1.69), "shot elevation and topspin match official source")
	_check(shot_match.ball["lastKick"]["shot"] and is_equal_approx(shot_match.ball["lastKick"]["xg"], 0.01), "shot metadata and expected-goal value are recorded")
	_check(shot_match.stats[0]["shots"] == 1 and shooter["act"]["clip"] == "shot_power", "shot statistics and animation state update")

	var untouched: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var unowned: Dictionary = untouched.teams[0].players[9]
	untouched.ball["vx"] = 3.0
	_check(not untouched.pass_ball(unowned, {"kind": "ground", "x": 8.0, "z": 0.0}), "player without possession cannot pass")
	_check(untouched.ball["vx"] == 3.0 and untouched.stats[0]["passes"] == 0, "rejected pass leaves match state unchanged")

	print("TRS action tests: %d passed, %d failed" % [checks - failed, failed])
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
