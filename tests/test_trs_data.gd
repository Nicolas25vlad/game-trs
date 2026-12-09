extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var script := load("res://game/trs_data.gd")
	_check(script != null, "native catalog loader exists")
	if script == null:
		quit(1)
		return

	var data: Variant = script.new()
	var catalog: Dictionary = data.load_catalog("res://data/catalog_br_2026.json")
	_check(catalog.get("clubs", []).size() == 40, "all source clubs load")
	_check(catalog.get("countries", []).size() == 17, "source and built-in countries load")
	var expanded_players := 0
	var every_club_has_xi := true
	var fictional_club: Dictionary = {}
	for candidate: Dictionary in catalog.get("clubs", []):
		expanded_players += candidate.get("players", []).size() + candidate.get("bench", []).size()
		every_club_has_xi = every_club_has_xi and candidate.get("players", []).size() == 11
		if candidate.get("fictional", false) and fictional_club.is_empty():
			fictional_club = candidate
	_check(every_club_has_xi, "each club expands to eleven starters")
	_check(expanded_players == 1168, "real rosters and fictional rosters retain source size")
	_check(fictional_club.get("id") == "br-nata", "fictional source club resolves")
	if not fictional_club.is_empty():
		var fictional_goalkeeper: Dictionary = fictional_club["players"][0]
		_check(fictional_goalkeeper.get("name") == "Cesar Cunha" and fictional_goalkeeper.get("rating") == 67, "fictional roster generation matches source")
		_check(fictional_goalkeeper.get("appearance", {}).get("skin") == "#be855e", "fictional appearance seed matches source")
		_check(fictional_club.get("bench", []).size() == 7, "fictional substitutes are generated")

	var club: Dictionary = {}
	for candidate: Dictionary in catalog.get("clubs", []):
		if candidate.get("id") == "br-corinthians":
			club = candidate
			break
	_check(not club.is_empty(), "Corinthians resolves by source ID")
	if not club.is_empty():
		_check(club.get("short") == "COR", "club identity is preserved")
		var players: Array = club.get("players", [])
		_check(players.size() == 11, "source catalog expands to an XI")
		_check(club.get("bench", []).size() == 23, "unselected source roster remains on bench")
		if not players.is_empty():
			var goalkeeper: Dictionary = players[0]
			_check(goalkeeper.get("id") == "br-corinthians-1", "source lineup choice is stable")
			_check(goalkeeper.get("position") == "GOL", "formation role is preserved")
			_check(goalkeeper.get("rating") == 79, "overall rating matches source generation")
			_check(goalkeeper.get("personality") == "funny" and goalkeeper.get("foot") == "R", "seeded player traits match source")
			_check(goalkeeper.get("attrs") == {
				"pace": 47, "accel": 48, "stamina": 80, "strength": 82, "agility": 80,
				"balance": 85, "jumping": 82, "finishing": 25, "heading": 46, "composure": 76,
				"passing": 64, "vision": 43, "dribbling": 38, "ballControl": 52, "marking": 35,
				"tackling": 28, "positioning": 44, "aggression": 48, "gkReflexes": 85,
				"gkPositioning": 76, "gkPenalties": 73, "gkKicking": 74
			}, "seeded goalkeeper attributes match source")

	var pro_slots: Array[Dictionary] = data.formation_slots("4-3-3")
	_check(pro_slots.size() == 11 and pro_slots[0].get("x") == -50.0, "field formation slots match source")
	var small_slots: Array[Dictionary] = data.formation_slots("1-2-1", {
		"1-2-1": [["GOL", -18.3, 0.0], ["FIX", -11.0, 0.0], ["ALD", -4.5, 6.4], ["ALE", -4.5, -6.4], ["PIV", 4.5, 0.0]]
	})
	_check(small_slots.size() == 5 and small_slots[4].get("pos") == "PIV", "Germinare formation slots match source")
	if not club.is_empty():
		var match_bench: Array[Dictionary] = data.matchday_bench(club.get("bench", []))
		_check(match_bench.size() == 12, "matchday substitutes are limited to source rule")
		_check(data.group_of(match_bench[0].get("position", "")) == "GK", "matchday bench retains a goalkeeper")

	print("TRS catalog tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
