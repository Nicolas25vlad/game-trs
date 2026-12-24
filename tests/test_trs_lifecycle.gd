extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data: Variant = load("res://game/trs_data.gd").new()
	var match_script := load("res://game/trs_match.gd")
	var clubs: Array = data.load_catalog().get("clubs", [])
	var home := _club(clubs, "br-flamengo")
	var away := _club(clubs, "br-corinthians")
	var lifecycle_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var required_methods := ["period_end", "update_clock", "end_period", "resume", "finish", "winner", "kickoff_after_goal", "start_shootout", "next_penalty", "shootout_step"]
	for method_name: String in required_methods:
		_check(lifecycle_match.has_method(method_name), "native match exposes " + method_name)
	for method_name: String in required_methods:
		if not lifecycle_match.has_method(method_name):
			quit(1)
			return

	var first_half: Dictionary = lifecycle_match.period()
	var clock_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var first_period: Dictionary = clock_match.period()
	clock_match.clock = first_period["start"] + first_period["len"] - 60.0
	clock_match.stoppage = 60.0
	var old_clock: float = clock_match.clock
	clock_match.update_clock(true)
	_check(is_equal_approx(clock_match.clock, old_clock + clock_match.clockRate / 60.0), "match clock advances by fixed-step game time")
	_check(clock_match.added["first"] >= 60 and clock_match.added["first"] <= 360 and clock_match.events.back()["type"] == "added", "late-period stoppage time is bounded and announced")

	lifecycle_match.end_period()
	_check(lifecycle_match.phase == "break" and lifecycle_match.breakKind == "half" and lifecycle_match.pi == 1, "first half transitions to regular-time break")
	lifecycle_match.resume()
	_check(lifecycle_match.phase == "kickoff" and lifecycle_match.restart["team"] == 1, "second half restarts with the other kickoff team")
	_check(lifecycle_match.teams[0]["dir"] == -1 and lifecycle_match.teams[1]["dir"] == 1 and lifecycle_match.clock == lifecycle_match.period()["start"], "halftime swaps attack direction and resets clock")
	_check(first_half["id"] == "first", "period state uses source first-half descriptor")

	lifecycle_match.phase = "goal"
	lifecycle_match.lastGoal = {"team": 1, "x": 54.0}
	lifecycle_match.kickoff_after_goal()
	_check(lifecycle_match.phase == "kickoff" and lifecycle_match.restart["team"] == 0, "goal restarts with conceding team")

	var knockout_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242, "knockout": {"shootout": true}})
	knockout_match.start_shootout()
	_check(knockout_match.phase == "restart" and knockout_match.pens["active"] and knockout_match.pens["first"] == 1, "shootout setup follows seeded first-kicker selection")
	_check(knockout_match.restart["taker"]["id"] == "br-corinthians-31" and knockout_match.teams[0]["dir"] == 1 and knockout_match.teams[1]["dir"] == 1, "shootout chooses source penalty taker and common goal")
	_check(knockout_match.ball["frozen"] and knockout_match.ball["x"] == 43.0, "shootout positions and freezes penalty ball")
	knockout_match.pens["kickT"] = 0.1
	knockout_match.time = 0.2
	knockout_match.pensGoalFlag = true
	knockout_match.shootout_step()
	_check(knockout_match.pens["away"] == 1 and knockout_match.pens["list"].back()["ok"], "scored shootout kick updates the correct side")
	_check(knockout_match.pens["next"] == 1 and knockout_match.pens["kickT"] == 0.0, "shootout advances to the next kick")

	var finished: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	finished.score[0] = 2
	finished.score[1] = 1
	finished.finish("time")
	_check(finished.done and finished.phase == "fulltime" and finished.endReason == "time", "fulltime closes match with source end reason")
	_check(finished.winner() == "home" and finished.events.back()["type"] == "fulltime", "fulltime event and match winner are exposed")

	print("TRS lifecycle tests: %d passed, %d failed" % [checks - failed, failed])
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
