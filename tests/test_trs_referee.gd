extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data: Variant = load("res://game/trs_data.gd").new()
	var match_script := load("res://game/trs_match.gd")
	_check(match_script != null, "referee match dependencies load")
	if match_script == null:
		quit(1)
		return
	var clubs: Array = data.load_catalog().get("clubs", [])
	var home := _club(clubs, "br-flamengo")
	var away := _club(clubs, "br-corinthians")
	var match_state: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(match_state.has_method("foul"), "native match exposes source foul decision")
	_check(match_state.has_method("give_card"), "native match exposes source card transition")
	if not match_state.has_method("foul") or not match_state.has_method("give_card"):
		quit(1)
		return

	var offender: Dictionary = match_state.teams[1].players[2]
	var victim: Dictionary = match_state.teams[0].players[9]
	offender["x"] = 45.0
	offender["z"] = 0.0
	victim["x"] = 46.0
	victim["z"] = 0.0
	match_state.foul(offender, victim, {"kind": "tackle", "sev": 0.4})
	_check(match_state.stats[1]["fouls"] == 1 and offender["st"]["fouls"] == 1, "foul statistics increment for offender")
	_check(victim["down"] == 1.1 and victim["lock"] == 1.1, "foul applies source fall and recovery timing")
	_check(match_state.phase == "dead" and match_state.pendingRestart["type"] == "penalty" and match_state.pendingRestart["team"] == 0, "foul in defending area awards penalty to victim team")

	var advantage_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 17})
	var advantage_offender: Dictionary = advantage_match.teams[1].players[2]
	var advantage_victim: Dictionary = advantage_match.teams[0].players[9]
	var ball_carrier: Dictionary = advantage_match.teams[0].players[8]
	advantage_victim["x"] = 0.0
	advantage_victim["z"] = 0.0
	advantage_match.ball["x"] = 0.0
	advantage_match.ball["owner"] = ball_carrier
	advantage_match.foul(advantage_offender, advantage_victim, {"kind": "tackle", "sev": 0.4})
	_check(advantage_match.advantage["offTeam"] == 1 and advantage_match.phase == "kickoff", "promising possession retains advantage instead of stopping")
	_check(advantage_match.events.back()["type"] == "advantage" and advantage_match.pendingRestart == null, "advantage event does not schedule a restart")

	var card_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 12})
	var booked: Dictionary = card_match.teams[0].players[5]
	card_match.give_card(booked, "yellow")
	_check(booked["yellow"] == 1 and not booked["off"], "first yellow leaves player on pitch")
	card_match.give_card(booked, "yellow")
	_check(booked["red"] and booked["off"] and card_match.on_pitch(0).size() == 10, "second yellow dismisses player")
	_check(card_match.stats[0]["yellow"] == 2 and card_match.stats[0]["red"] == 1, "yellow and red match statistics are updated")
	_check(card_match.events.back()["type"] == "card" and card_match.events.back()["second"], "second-yellow event is distinguished")

	print("TRS referee tests: %d passed, %d failed" % [checks - failed, failed])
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
