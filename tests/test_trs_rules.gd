extends SceneTree

var checks := 0
var failed := 0

const PRO_PITCH := {
	"L": 54.0, "W": 34.0, "boxDepth": 16.5, "boxHalfW": 20.16, "sixDepth": 5.5,
	"sixHalfW": 9.16, "penSpot": 11.0, "goalHalfW": 3.66, "goalH": 2.44
}
const PRO_PROFILE := {"offside": true, "restart": "throw", "addedTime": true}

func _initialize() -> void:
	var script := load("res://game/trs_rules.gd")
	_check(script != null, "native rules module exists")
	if script == null:
		quit(1)
		return
	var rules: Variant = script.new()
	var foul: Dictionary = rules.classify_foul({"x": 30.0, "z": 5.0, "offence": "trip"}, PRO_PITCH)
	_check(foul.get("restart") == "direct_free_kick" and foul.get("inBox") == false and foul.get("dangerous") == true, "direct foul outside area matches source")
	foul = rules.classify_foul({"x": 44.0, "z": -6.0, "offence": "trip"}, PRO_PITCH)
	_check(foul.get("restart") == "penalty" and foul.get("spot") == [43.0, 0.0], "direct foul in box yields source penalty spot")
	_check(rules.classify_foul({"x": 37.5, "z": 20.16, "offence": "push"}, PRO_PITCH).get("restart") == "penalty", "penalty-area lines count as inside")
	foul = rules.classify_foul({"x": 50.0, "z": 2.0, "offence": "dangerous_play", "contact": false}, PRO_PITCH)
	_check(foul.get("restart") == "indirect_free_kick" and foul.get("spot")[0] == 48.5, "indirect foul in goal area moves to six-yard line")
	_check(rules.classify_foul({"x": -10.0, "z": 0.0, "offence": "trip"}, PRO_PITCH).get("dangerous") == false, "distant foul is not marked dangerous")

	_check(rules.is_offside({"receiverX": 40.0, "ballX": 20.0, "defXs": [52.0, 38.0, 36.0], "involved": true}, PRO_PROFILE), "receiver beyond ball and second defender is offside")
	_check(not rules.is_offside({"receiverX": 38.0, "ballX": 20.0, "defXs": [52.0, 38.0], "involved": true}, PRO_PROFILE), "same line is onside")
	_check(not rules.is_offside({"receiverX": -2.0, "ballX": -20.0, "defXs": [52.0, -5.0], "involved": true}, PRO_PROFILE), "own-half player is onside")
	_check(not rules.is_offside({"receiverX": 40.0, "ballX": 42.0, "defXs": [52.0, 30.0], "involved": true}, PRO_PROFILE), "player behind ball is onside")
	_check(not rules.is_offside({"receiverX": 45.0, "ballX": 20.0, "defXs": [52.0, 30.0], "involved": false}, PRO_PROFILE), "uninvolved player is not penalized")
	for restart: String in ["throw_in", "goal_kick", "corner"]:
		_check(not rules.is_offside({"receiverX": 45.0, "ballX": 20.0, "defXs": [52.0, 30.0], "involved": true, "restart": restart}, PRO_PROFILE), "restart exempts offside: " + restart)
	_check(not rules.is_offside({"receiverX": 45.0, "ballX": 20.0, "defXs": [52.0, 30.0], "involved": true}, {"offside": false}), "mode can disable offside")
	_check(rules.is_offside({"receiverX": 25.0, "ballX": 0.0, "defXs": [], "involved": true}, PRO_PROFILE, 20.0), "empty defender line uses Germinare field length")

	_check(rules.foul_card({"severity": "reckless"}).get("card") == "yellow", "reckless foul yields yellow")
	var card: Dictionary = rules.foul_card({"severity": "reckless", "existingYellows": 1})
	_check(card.get("card") == "red" and card.get("secondYellow") == true, "second yellow becomes red")
	_check(rules.foul_card({"severity": "excessive"}).get("card") == "red", "excessive force yields direct red")
	_check(rules.foul_card({"severity": "careless", "dogso": true, "restart": "direct_free_kick"}).get("card") == "red", "DOGSO outside penalty yields red")
	_check(rules.foul_card({"severity": "careless", "dogso": true, "restart": "penalty", "attemptToPlayBall": true, "offence": "trip"}).get("card") == "yellow", "DOGSO penalty with ball challenge yields yellow")
	_check(rules.foul_card({"severity": "careless", "dogso": true, "restart": "penalty", "attemptToPlayBall": false, "offence": "hold"}).get("card") == "red", "DOGSO penalty for holding yields red")
	_check(rules.foul_card({"severity": "careless"}).get("card") == null, "careless foul alone yields no card")
	_check(rules.advantage({"restart": "direct_free_kick", "severity": "careless", "keepsPossession": true, "promising": true}), "promising attack keeps advantage")
	_check(not rules.advantage({"restart": "penalty", "keepsPossession": true, "promising": true}), "penalty is not played as advantage")
	_check(not rules.advantage({"restart": "direct_free_kick", "severity": "excessive", "keepsPossession": true, "promising": true}), "excessive foul stops play")

	var out: Dictionary = rules.ball_out({"x": 55.0, "z": 12.0, "lastTouch": "def"}, PRO_PITCH, PRO_PROFILE)
	_check(out.get("type") == "corner" and out.get("team") == "att" and out.get("spot") == [54.0, 34.0], "defender touch over goal line yields corner")
	_check(rules.ball_out({"x": 55.0, "z": -12.0, "lastTouch": "att"}, PRO_PITCH, PRO_PROFILE).get("type") == "goal_kick", "attacker touch over goal line yields goal kick")
	out = rules.ball_out({"x": 10.0, "z": -35.0, "lastTouch": "att"}, PRO_PITCH, PRO_PROFILE)
	_check(out.get("type") == "throw_in" and out.get("team") == "def" and out.get("spot")[1] == -34.0, "sideline out gives throw to opponent")
	_check(rules.ball_out({"x": 54.3, "z": 1.0, "y": 1.0, "lastTouch": "att"}, PRO_PITCH, PRO_PROFILE).get("type") == "goal", "ball crossing inside goal frame counts")
	var small_pitch: Dictionary = PRO_PITCH.duplicate(true)
	small_pitch["L"] = 20.0
	small_pitch["W"] = 12.5
	small_pitch["goalH"] = 2.0
	_check(rules.ball_out({"x": 20.1, "z": 0.0, "y": 2.0, "lastTouch": "att"}, small_pitch, PRO_PROFILE).get("type") == "goal_kick", "small mode goal-height limit is used")

	_check(not rules.goal_valid({"offside": true}).get("valid"), "offside invalidates goal")
	_check(not rules.goal_valid({"attackerFoul": true}).get("valid"), "attacker foul invalidates goal")
	_check(rules.goal_valid({}).get("valid"), "clean goal remains valid")
	_check(rules.added_time({}, "second", PRO_PROFILE) >= 120, "second-half minimum added time matches source")
	_check(rules.added_time({"goal": 3, "sub": 6, "card": 4, "penalty": 1}, "second", PRO_PROFILE) <= 540, "added time is capped at source maximum")
	_check(rules.added_time({"goal": 5}, "et1", PRO_PROFILE) == 120, "extra-time added time follows source threshold")
	_check(rules.added_time({"goal": 5}, "second", {"addedTime": false}) == 0, "mode can disable added time")
	_check(rules.can_substitute({"subsUsed": 4, "bench": [{"used": false}]}, {"maxSubs": 5}), "substitution under limit is allowed")
	_check(not rules.can_substitute({"subsUsed": 5, "bench": [{"used": false}]}, {"maxSubs": 5}), "substitution at limit is rejected")

	print("TRS rules tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
