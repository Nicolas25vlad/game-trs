extends RefCounted
class_name TRSTournament

const SAVE_VERSION := 1
const DEFAULT_PATH := "user://trs_tournaments.json"
const GROUP_NAMES := "ABCDEFGHIJKLMNOP"

var _path: String
var _tournaments: Array[Dictionary] = []
var _history: Array[Dictionary] = []

func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	_load()

func list_tournaments() -> Array[Dictionary]:
	var rows: Array[Dictionary] = _tournaments.duplicate(true)
	rows.reverse()
	return rows

func get_tournament(id: String) -> Dictionary:
	for tournament: Dictionary in _tournaments:
		if str(tournament.get("id", "")) == id:
			return tournament.duplicate(true)
	return {}

func history() -> Array[Dictionary]:
	return _history.duplicate(true)

func create(options: Dictionary) -> Dictionary:
	var teams: Array = options.get("teams", []).filter(func(team: Variant) -> bool: return team is Dictionary)
	var ids: Array[String] = []
	for team: Dictionary in teams:
		ids.append(str(team.get("id", "")))
	if teams.size() < 2:
		return {"error": "Escolha pelo menos 2 equipes."}
	if ids.has("") or ids.size() != _unique_count(ids):
		return {"error": "Há equipes repetidas."}
	var format := "groups" if options.get("format") == "groups" else "knockout"
	if format == "groups" and (teams.size() < 8 or teams.size() % 4 != 0):
		return {"error": "Fase de grupos precisa de 8, 12, 16… equipes (múltiplo de 4)."}
	var name := str(options.get("name", "Copa MATCHDAY"))
	var seed := int(options.get("seed", 0))
	if seed == 0:
		seed = int(Time.get_unix_time_from_system()) ^ _hash_str(name)
	var tournament_id := "cup-%d-%d" % [seed & 0xffffffff, Time.get_ticks_usec()]
	var mode := "germinare" if options.get("mode") == "germinare" else "pro"
	var tournament := {
		"id": tournament_id,
		"name": name.substr(0, 40) if not name.is_empty() else "Copa MATCHDAY",
		"created": Time.get_datetime_string_from_system(true, true),
		"mode": mode,
		"format": format,
		"teams": teams.duplicate(true),
		"rules": {
			"extraTime": false if mode == "germinare" else options.get("extraTime", true),
			"shootout": options.get("shootout", true),
			"germTiebreak": options.get("germTiebreak", "penalties"),
			"germ": options.get("germ", {"minutes": 5, "goalsToWin": 2}).duplicate(true),
			"goalLimit": options.get("goalLimit", 2),
			"pace": options.get("pace", "normal")
		},
		"draw": options.get("draw", "random"),
		"seed": seed,
		"userTeam": options.get("userTeam", ""),
		"finalStadium": options.get("finalStadium", ""),
		"matches": {}, "rounds": [], "groups": [], "stage": "", "seq": 0,
		"champion": null, "runnerUp": null, "players": {}, "log": []
	}
	var order: Array[String] = ids.duplicate()
	var random := TRSData.SeededRandom.new(seed)
	if tournament["draw"] == "seeded":
		order.sort_custom(func(a: String, b: String) -> bool:
			return _team_overall(tournament, b) > _team_overall(tournament, a)
		)
	else:
		for index in range(order.size() - 1, 0, -1):
			var other := floori(random.next_float() * float(index + 1))
			var value := order[index]
			order[index] = order[other]
			order[other] = value
	if format == "groups":
		_build_groups(tournament, order, random)
		tournament["stage"] = "groups"
	else:
		_build_knockout(tournament, order)
		tournament["stage"] = "knockout"
	_tournaments.append(tournament)
	_save()
	return tournament

func team(tournament: Dictionary, id: String) -> Dictionary:
	for entry: Dictionary in tournament.get("teams", []):
		if str(entry.get("id", "")) == id:
			return entry
	return {}

func playable(tournament: Dictionary) -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	for match_id: String in tournament.get("matches", {}):
		var match_data: Dictionary = tournament["matches"][match_id]
		if match_data.get("status") == "pending" and match_data.get("home") and match_data.get("away"):
			output.append(match_data)
	return output

func next_match(tournament: Dictionary) -> Dictionary:
	var matches := playable(tournament)
	matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var round_a := _round_order(str(a.get("round", "")))
		var round_b := _round_order(str(b.get("round", "")))
		if round_a != round_b:
			return round_a < round_b
		return int(str(a.get("id", "m0")).substr(1)) < int(str(b.get("id", "m0")).substr(1))
	)
	return matches[0] if not matches.is_empty() else {}

func standings(tournament: Dictionary, group: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: String in group.get("teams", []):
		rows.append({"id": id, "p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "gd": 0, "pts": 0, "pos": 0})
	for match_id: String in group.get("matches", []):
		var match_data: Dictionary = tournament.get("matches", {}).get(match_id, {})
		if match_data.get("status") != "done":
			continue
		var result: Dictionary = match_data.get("result", {})
		var home := _standing_row(rows, str(match_data.get("home", "")))
		var away := _standing_row(rows, str(match_data.get("away", "")))
		if home.is_empty() or away.is_empty():
			continue
		var home_goals := int(result.get("hs", 0))
		var away_goals := int(result.get("as", 0))
		home["p"] += 1
		away["p"] += 1
		home["gf"] += home_goals
		home["ga"] += away_goals
		away["gf"] += away_goals
		away["ga"] += home_goals
		if home_goals > away_goals:
			home["w"] += 1
			home["pts"] += 3
			away["l"] += 1
		elif home_goals < away_goals:
			away["w"] += 1
			away["pts"] += 3
			home["l"] += 1
		else:
			home["d"] += 1
			away["d"] += 1
			home["pts"] += 1
			away["pts"] += 1
	for row: Dictionary in rows:
		row["gd"] = int(row["gf"]) - int(row["ga"])
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["pts"] != b["pts"]: return int(a["pts"]) > int(b["pts"])
		if a["gd"] != b["gd"]: return int(a["gd"]) > int(b["gd"])
		if a["gf"] != b["gf"]: return int(a["gf"]) > int(b["gf"])
		var head_to_head := _head_to_head(tournament, group, str(a["id"]), str(b["id"]))
		if head_to_head != 0: return head_to_head > 0
		return _lot_draw(tournament, str(group.get("name", "")), str(a["id"])) > _lot_draw(tournament, str(group.get("name", "")), str(b["id"]))
	)
	for index in range(rows.size()):
		rows[index]["pos"] = index + 1
	return rows

func record_result(tournament: Dictionary, match_id: String, result: Dictionary) -> Dictionary:
	var matches: Dictionary = tournament.get("matches", {})
	if not matches.has(match_id):
		return {"error": "Partida não encontrada."}
	var match_data: Dictionary = matches[match_id]
	if match_data.get("status") == "done":
		return tournament
	if not match_data.get("home") or not match_data.get("away"):
		return {"error": "Partida ainda não tem participantes definidos."}
	if not match_data.get("group") and result.get("winner") not in ["home", "away"]:
		return {"error": "Partida eliminatória sem vencedor."}
	match_data["status"] = "done"
	match_data["result"] = result.duplicate(true)
	if not match_data.get("group"):
		var winner := str(match_data["home"] if result["winner"] == "home" else match_data["away"])
		match_data["winnerId"] = winner
		var next: Variant = match_data.get("next")
		if next is Dictionary:
			var destination: Dictionary = matches.get(str(next.get("match", "")), {})
			if not destination.is_empty():
				destination[str(next.get("slot", "home"))] = winner
		if match_id == str(tournament.get("finalId", "")):
			tournament["champion"] = winner
			tournament["runnerUp"] = str(match_data["away"] if winner == str(match_data["home"]) else match_data["home"])
			tournament["stage"] = "done"
			tournament["finishedAt"] = Time.get_datetime_string_from_system(true, true)
			_archive(tournament)
	elif tournament.get("stage") == "groups" and _groups_done(tournament):
		_start_knockout_from_groups(tournament)
	_save_tournament(tournament)
	return tournament

func simulate_match(tournament: Dictionary, match_id: String, home_club: Dictionary, away_club: Dictionary) -> Dictionary:
	var matches: Dictionary = tournament.get("matches", {})
	if not matches.has(match_id):
		return {"error": "Partida não encontrada."}
	var match_data: Dictionary = matches[match_id]
	if match_data.get("status") == "done":
		return tournament
	if home_club.is_empty() or away_club.is_empty():
		return {"error": "Equipe não encontrada."}
	var rules: Dictionary = tournament.get("rules", {})
	var mode := str(tournament.get("mode", "pro"))
	var seed := (int(tournament.get("seed", 0)) ^ _hash_str(match_id)) & TRSData.UINT32_MASK
	var settings := {"mode": mode, "difficulty": "pro", "seed": seed}
	if mode == "germinare":
		var germ_rules: Dictionary = rules.get("germ", {}).duplicate(true)
		settings["germ"] = germ_rules
		settings["minutes"] = float(germ_rules.get("minutes", 5))
	if not match_data.get("group"):
		var golden := mode == "germinare" and str(rules.get("germTiebreak", "penalties")) == "golden_goal"
		settings["knockout"] = {
			"extraTime": false if mode == "germinare" else bool(rules.get("extraTime", true)),
			"golden": golden,
			"shootout": bool(rules.get("shootout", true))
		}
	var simulated := TRSMatch.new(home_club, away_club, settings)
	var steps := 0
	while not simulated.done and steps < 200000:
		if simulated.phase == "break":
			simulated.resume()
		else:
			simulated.step()
		steps += 1
	if not simulated.done:
		return {"error": "A simulação excedeu o limite de passos."}
	var result := {
		"hs": int(simulated.score[0]), "as": int(simulated.score[1]),
		"winner": simulated.winner(), "endReason": simulated.endReason, "seed": simulated.seed
	}
	if simulated.pens is Dictionary and simulated.pens.get("decided", false):
		result["pens"] = {"h": int(simulated.pens.get("home", 0)), "a": int(simulated.pens.get("away", 0))}
	var home_stats: Dictionary = simulated.stats[0]
	var away_stats: Dictionary = simulated.stats[1]
	result["stats"] = {
		"shots": [int(home_stats.get("shots", 0)), int(away_stats.get("shots", 0))],
		"poss": [roundi(float(home_stats.get("poss", 0.0))), roundi(float(away_stats.get("poss", 0.0)))],
		"xg": [snappedf(float(home_stats.get("xg", 0.0)), 0.01), snappedf(float(away_stats.get("xg", 0.0)), 0.01)]
	}
	return record_result(tournament, match_id, result)

func remove(id: String) -> bool:
	for index in range(_tournaments.size()):
		if str(_tournaments[index].get("id", "")) == id:
			_tournaments.remove_at(index)
			return _save()
	return false

func _build_knockout(tournament: Dictionary, order: Array[String]) -> void:
	var count := order.size()
	var bracket_size := _power_of_two_floor(count)
	var preliminary_count := count - bracket_size
	var byes: Array[String] = order.slice(0, bracket_size - preliminary_count)
	var play_in: Array[String] = order.slice(bracket_size - preliminary_count)
	var first_slots: Array[Dictionary] = []
	if preliminary_count > 0:
		var preliminary := {"id": "r0", "name": _round_name(0, true), "matches": []}
		tournament["rounds"].append(preliminary)
		for index in range(preliminary_count):
			var match_data := _new_match(tournament, {"round": "r0", "home": play_in[index], "away": play_in[play_in.size() - 1 - index], "label": "Preliminar %d" % (index + 1)})
			preliminary["matches"].append(match_data["id"])
	for index in range(maxi(byes.size(), preliminary_count)):
		if index < byes.size(): first_slots.append({"team": byes[index]})
		if index < preliminary_count: first_slots.append({"from": tournament["rounds"][0]["matches"][index]})
	var pairs: Array[Array] = []
	for index in range(bracket_size / 2):
		pairs.append([first_slots[index], first_slots[bracket_size - 1 - index]])
	var team_count := bracket_size
	var round_index := 1
	var current_round := {"id": "r%d" % round_index, "name": _round_name(team_count, false), "matches": []}
	tournament["rounds"].append(current_round)
	var previous_matches: Array[String] = []
	for pair: Array in pairs:
		var home_slot: Dictionary = pair[0]
		var away_slot: Dictionary = pair[1]
		var match_data := _new_match(tournament, {
			"round": current_round["id"], "home": home_slot.get("team"), "away": away_slot.get("team"),
			"feeds": [home_slot.get("from"), away_slot.get("from")]
		})
		current_round["matches"].append(match_data["id"])
		previous_matches.append(match_data["id"])
		_link_feed(tournament, home_slot, match_data["id"], "home")
		_link_feed(tournament, away_slot, match_data["id"], "away")
	while previous_matches.size() > 1:
		team_count /= 2
		round_index += 1
		var next_round := {"id": "r%d" % round_index, "name": _round_name(team_count, false), "matches": []}
		tournament["rounds"].append(next_round)
		var next_matches: Array[String] = []
		for index in range(0, previous_matches.size(), 2):
			var match_data := _new_match(tournament, {"round": next_round["id"], "feeds": [previous_matches[index], previous_matches[index + 1]]})
			next_round["matches"].append(match_data["id"])
			next_matches.append(match_data["id"])
			matches_link(tournament, previous_matches[index], match_data["id"], "home")
			matches_link(tournament, previous_matches[index + 1], match_data["id"], "away")
		previous_matches = next_matches
	tournament["finalId"] = previous_matches[0]

func _build_groups(tournament: Dictionary, order: Array[String], random: TRSData.SeededRandom) -> void:
	var sorted := order.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return _team_overall(tournament, b) > _team_overall(tournament, a))
	var group_count := sorted.size() / 4
	var pots: Array[Array] = []
	for pot_index in range(4):
		var pot: Array[String] = sorted.slice(pot_index * group_count, (pot_index + 1) * group_count)
		for index in range(pot.size() - 1, 0, -1):
			var other := floori(random.next_float() * float(index + 1))
			var value := pot[index]
			pot[index] = pot[other]
			pot[other] = value
		pots.append(pot)
	var schedule: Array[Array] = [[0, 1], [2, 3], [0, 2], [3, 1], [3, 0], [1, 2]]
	for group_index in range(group_count):
		var ids: Array[String] = []
		for pot: Array in pots: ids.append(str(pot[group_index]))
		var group := {"name": GROUP_NAMES.substr(group_index, 1), "teams": ids, "matches": []}
		for match_index in range(schedule.size()):
			var pair: Array = schedule[match_index]
			var match_data := _new_match(tournament, {
				"round": "g%d" % (floori(match_index / 2.0) + 1), "group": group["name"],
				"home": ids[pair[0]], "away": ids[pair[1]],
				"label": "Grupo %s · %dª rodada" % [group["name"], floori(match_index / 2.0) + 1]
			})
			group["matches"].append(match_data["id"])
		tournament["groups"].append(group)

func _start_knockout_from_groups(tournament: Dictionary) -> void:
	var firsts: Array[String] = []
	var seconds: Array[String] = []
	for group: Dictionary in tournament["groups"]:
		var table := standings(tournament, group)
		firsts.append(str(table[0]["id"]))
		seconds.append(str(table[1]["id"]))
	var order: Array[String] = firsts.duplicate()
	for index in range(seconds.size()): order.append(seconds[(index + 1) % seconds.size()])
	if _power_of_two_floor(order.size()) == order.size():
		var pairs: Array[String] = []
		for index in range(firsts.size()):
			pairs.append(firsts[index])
			pairs.append(seconds[(index + 1) % seconds.size()])
		var bracket_order: Array[String] = []
		bracket_order.resize(pairs.size())
		for index in range(pairs.size() / 2):
			bracket_order[index] = pairs[index * 2]
			bracket_order[pairs.size() - 1 - index] = pairs[index * 2 + 1]
		order = bracket_order
	_build_knockout(tournament, order)
	tournament["stage"] = "knockout"
	var qualified: Array[String] = firsts.duplicate()
	qualified.append_array(seconds)
	tournament["log"].append({"at": Time.get_datetime_string_from_system(true, true), "text": "Classificados: " + ", ".join(qualified)})

func _new_match(tournament: Dictionary, options: Dictionary) -> Dictionary:
	tournament["seq"] = int(tournament.get("seq", 0)) + 1
	var id := "m%d" % int(tournament["seq"])
	var match_data := {
		"id": id, "round": options.get("round", ""), "group": options.get("group"),
		"home": options.get("home"), "away": options.get("away"), "status": "pending",
		"result": null, "next": null, "feeds": options.get("feeds"), "label": options.get("label", "")
	}
	tournament["matches"][id] = match_data
	return match_data

func _link_feed(tournament: Dictionary, slot: Dictionary, match_id: String, target_slot: String) -> void:
	if slot.has("from"):
		matches_link(tournament, str(slot["from"]), match_id, target_slot)

func matches_link(tournament: Dictionary, from_id: String, match_id: String, slot: String) -> void:
	tournament["matches"][from_id]["next"] = {"match": match_id, "slot": slot}

func _groups_done(tournament: Dictionary) -> bool:
	for group: Dictionary in tournament.get("groups", []):
		for match_id: String in group.get("matches", []):
			if tournament["matches"][match_id].get("status") != "done": return false
	return not tournament.get("groups", []).is_empty()

func _archive(tournament: Dictionary) -> void:
	for entry: Dictionary in _history:
		if entry.get("id") == tournament.get("id"): return
	var done: Array[Dictionary] = []
	var goals := 0
	for match_data: Dictionary in tournament["matches"].values():
		if match_data.get("status") == "done":
			done.append(match_data)
			goals += int(match_data.get("result", {}).get("hs", 0)) + int(match_data.get("result", {}).get("as", 0))
	var champion := team(tournament, str(tournament["champion"]))
	var runner_up := team(tournament, str(tournament["runnerUp"]))
	_history.push_front({
		"id": tournament["id"], "name": tournament["name"], "mode": tournament["mode"],
		"format": tournament["format"], "size": tournament["teams"].size(), "date": tournament["finishedAt"],
		"champion": champion, "runnerUp": runner_up, "topScorer": null, "bestPlayer": null,
		"stats": {"matches": done.size(), "goals": goals, "avg": snappedf(float(goals) / maxf(1.0, float(done.size())), 0.01)},
		"participants": tournament["teams"].map(func(entry: Dictionary) -> String: return str(entry.get("short", "")))
	})
	if _history.size() > 100: _history.resize(100)

func _save_tournament(tournament: Dictionary) -> void:
	for index in range(_tournaments.size()):
		if _tournaments[index].get("id") == tournament.get("id"):
			_tournaments[index] = tournament.duplicate(true)
			_save()
			return

func _load() -> void:
	for suffix: String in ["", ".bak"]:
		var candidate := _path + suffix
		if not FileAccess.file_exists(candidate): continue
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(candidate)) != OK: continue
		var data: Variant = parser.data
		if not data is Dictionary or int(data.get("version", -1)) > SAVE_VERSION: continue
		_tournaments.clear()
		_history.clear()
		for item: Variant in data.get("tournaments", []):
			if item is Dictionary: _tournaments.append(item)
		for item: Variant in data.get("history", []):
			if item is Dictionary: _history.append(item)
		return

func _save() -> bool:
	var data := {"version": SAVE_VERSION, "tournaments": _tournaments, "history": _history}
	var temp_path := _path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null: return false
	var written := file.store_string(JSON.stringify(data))
	file.close()
	if not written: return false
	var absolute_path := ProjectSettings.globalize_path(_path)
	var absolute_temp := ProjectSettings.globalize_path(temp_path)
	var backup_path := absolute_path + ".bak"
	if FileAccess.file_exists(absolute_path):
		if FileAccess.file_exists(backup_path): DirAccess.remove_absolute(backup_path)
		var move_old := DirAccess.rename_absolute(absolute_path, backup_path)
		if move_old != OK: return false
	var move_new := DirAccess.rename_absolute(absolute_temp, absolute_path)
	if move_new != OK:
		if FileAccess.file_exists(backup_path): DirAccess.rename_absolute(backup_path, absolute_path)
		return false
	return true

func _standing_row(rows: Array[Dictionary], id: String) -> Dictionary:
	for row: Dictionary in rows:
		if str(row["id"]) == id: return row
	return {}

func _head_to_head(tournament: Dictionary, group: Dictionary, a: String, b: String) -> int:
	var points := 0
	for match_id: String in group.get("matches", []):
		var match_data: Dictionary = tournament["matches"][match_id]
		if match_data.get("status") != "done": continue
		var result: Dictionary = match_data["result"]
		if match_data.get("home") == a and match_data.get("away") == b:
			points += 3 if int(result["hs"]) > int(result["as"]) else 1 if int(result["hs"]) == int(result["as"]) else 0
		elif match_data.get("home") == b and match_data.get("away") == a:
			points -= 3 if int(result["as"]) > int(result["hs"]) else 1 if int(result["as"]) == int(result["hs"]) else 0
	return points

func _lot_draw(tournament: Dictionary, group_name: String, team_id: String) -> float:
	var random := TRSData.SeededRandom.new((int(tournament.get("seed", 1)) ^ _hash_str(group_name + team_id)) & 0xffffffff)
	return random.next_float()

func _team_overall(tournament: Dictionary, id: String) -> int:
	return int(team(tournament, id).get("ovr", 0))

func _unique_count(values: Array[String]) -> int:
	var unique := {}
	for value: String in values: unique[value] = true
	return unique.size()

func _round_order(round_id: String) -> int:
	var prefix := round_id.substr(0, 1)
	var number := int(round_id.substr(1)) if round_id.length() > 1 else 0
	return number if prefix == "g" else 100 + number

func _round_name(team_count: int, preliminary: bool) -> String:
	if preliminary: return "Fase preliminar"
	return {2: "Final", 4: "Semifinal", 8: "Quartas de final", 16: "Oitavas de final", 32: "16-avos de final", 64: "32-avos de final"}.get(team_count, "%d equipes" % team_count)

func _power_of_two_floor(value: int) -> int:
	var power := 1
	while power * 2 <= value: power *= 2
	return power

func _hash_str(value: String) -> int:
	var hash_value := 2166136261
	for index in range(value.length()):
		hash_value = ((hash_value ^ value.unicode_at(index)) * 16777619) & 0xffffffff
	return hash_value
