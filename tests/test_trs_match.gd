extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data_script := load("res://game/trs_data.gd")
	var modes_script := load("res://game/trs_modes.gd")
	var match_script := load("res://game/trs_match.gd")
	_check(data_script != null and modes_script != null and match_script != null, "native match state exists")
	if data_script == null or modes_script == null or match_script == null:
		quit(1)
		return
	var data: Variant = data_script.new()
	var catalog: Dictionary = data.load_catalog()
	var home: Dictionary = _club(catalog.get("clubs", []), "br-flamengo")
	var away: Dictionary = _club(catalog.get("clubs", []), "br-corinthians")
	_check(not home.is_empty() and not away.is_empty(), "source match teams resolve")
	if home.is_empty() or away.is_empty():
		quit(1)
		return

	var match_state: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(match_state.phase == "kickoff" and match_state.time == 0.0, "match starts in kickoff state")
	_check(match_state.P.L == 54.0 and match_state.P.W == 34.0, "field dimensions match pro rules")
	_check(match_state.periods.size() == 2 and match_state.clockRate == 9.0, "regulation periods and real-time clock rate match source")
	_check(match_state.teams[0].players.size() == 11 and match_state.teams[0].bench.size() == 12, "matchday squad size matches source")
	_check(match_state.teams[0].captain == "br-flamengo-21" and match_state.teams[1].captain == "br-corinthians-11", "captain selection matches source")
	_check(match_state.teams[0].players[0].id == "br-flamengo-1" and match_state.teams[0].players[0].a["pace"] == 0.56, "runtime player attributes are normalized")
	_check(match_state.teams[0].players[0].x == -46.0 and match_state.teams[1].players[0].x == 46.0, "teams begin on opposite sides")
	_check(match_state.restart.taker.id == "br-flamengo-27" and match_state.restart.tx == -0.35, "source kickoff taker and spot are selected")
	_check(match_state.ball.y == 0.11 and match_state.events[0].get("type") == "kickoff", "initial ball and kickoff event match source")

	var extra_time: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242, "knockout": {"extraTime": true}})
	_check(extra_time.periods.size() == 4 and extra_time.periods[2].get("id") == "et1", "knockout setup includes extra time")
	var small: Variant = match_script.new(home, away, {"minutes": 4, "seed": 11, "mode": "germinare", "germ": {"minutes": 4, "goalsToWin": 2}})
	_check(small.mode.get("id") == "germinare" and small.P.L == 20.0 and small.offsideOn == false, "Germinare match rules and field are isolated")
	_check(small.teams[0].players.size() == 5, "Germinare match limits each squad to five players")
	_check(small.teams[0].tactics.get("formation") == "1-2-1", "Germinare selects its source default formation")
	_check(is_equal_approx(small.teams[0].players[0].x, -16.836) and small.restart.taker.id == "br-flamengo-4", "Germinare kickoff placement and taker match source")

	print("TRS match tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _club(clubs: Array, id: String) -> Dictionary:
	for club: Dictionary in clubs:
		if club.get("id") == id:
			return club
	return {}

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
