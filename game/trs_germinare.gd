extends RefCounted
class_name TRSGerminare

const SAVE_VERSION := 1
const SAVE_PATH := "user://matchday-v05-squads.json"
const KITS: Array[Array] = [
	["school", "Camiseta Germinare (branca)", "#f4f5f2", "#1f2b45", "#2b5bb5"],
	["bib_orange", "Colete laranja", "#ff7a1a", "#ffffff", "#1d1d1d"],
	["bib_green", "Colete verde", "#3fc35a", "#ffffff", "#1d1d1d"],
	["bib_blue", "Colete azul", "#2c6ee8", "#ffffff", "#1d1d1d"],
	["bib_yellow", "Colete amarelo", "#ffd21f", "#1d1d1d", "#1d1d1d"],
	["dark", "Moletom escuro", "#23272e", "#f2f2f2", "#c9ff52"],
]
const FORMATION_DEFAULT := "1-2-1"

var _data := TRSData.new()

func blank(name: String = "Meu time", kit_id: String = "school", squad_id: String = "") -> Dictionary:
	var identifier := squad_id
	if identifier.is_empty():
		identifier = "sq-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	return {
		"id": identifier,
		"name": name if not name.is_empty() else "Meu time",
		"short": "",
		"kit": kit_id if str(_kit(kit_id)[0]) == kit_id else "school",
		"formation": FORMATION_DEFAULT,
		"picks": [null, null, null, null, null],
		"tactics": {"mentality": "balanced", "pressing": "high"},
	}

func validate(squad: Dictionary, opponent: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	var picks: Array = squad.get("picks", [])
	var player_ids: Array[String] = []
	for pick: Variant in picks:
		if pick is Dictionary and not str(pick.get("playerId", "")).is_empty():
			player_ids.append(str(pick["playerId"]))
	if player_ids.size() != 5:
		errors.append("Escolha 5 jogadores (1 goleiro + 4 de linha).")
	var unique_ids := {}
	for player_id: String in player_ids:
		if unique_ids.has(player_id):
			errors.append("O mesmo jogador foi escolhido duas vezes.")
			break
		unique_ids[player_id] = true
	if not opponent.is_empty():
		var opponent_ids := {}
		for pick: Variant in opponent.get("picks", []):
			if pick is Dictionary:
				opponent_ids[str(pick.get("playerId", ""))] = true
		for player_id: String in player_ids:
			if opponent_ids.has(player_id):
				errors.append("Um jogador já está no time adversário.")
				break
	return errors

func to_club(squad: Dictionary, clubs: Array[Dictionary], side: String = "x") -> Dictionary:
	var formation := str(squad.get("formation", FORMATION_DEFAULT))
	var slots: Array[Dictionary] = _data.formation_slots(formation, TRSModes.FORMATIONS_G)
	var picks: Array = squad.get("picks", [])
	var players: Array[Dictionary] = []
	for index in range(mini(picks.size(), slots.size())):
		var pick: Variant = picks[index]
		if not pick is Dictionary:
			continue
		var source := _find_player(clubs, str(pick.get("clubId", "")), str(pick.get("playerId", "")))
		if source.is_empty():
			continue
		var player: Dictionary = source["player"].duplicate(true)
		player["origin"] = {
			"clubId": source["club"]["id"],
			"clubName": source["club"]["name"],
			"clubShort": source["club"]["short"],
			"position": player.get("position", ""),
			"rating": player.get("rating", 0),
		}
		player["position"] = str(slots[index]["pos"])
		player["rating"] = _data.compute_overall(player.get("attrs", {}), str(player["position"]))
		players.append(player)

	var kit_id := str(squad.get("kit", "school"))
	var palette: Array = _kit(kit_id)
	var kit := kit_for(kit_id)
	var keeper_kit := make_goalkeeper_kit()
	var team_name := str(squad.get("name", "Time"))
	var short_name := str(squad.get("short", ""))
	if short_name.is_empty():
		short_name = _initials(team_name)
	var tactics: Dictionary = TRSData.TACTIC_DEFAULT.duplicate(true)
	tactics["formation"] = formation
	tactics.merge(squad.get("tactics", {}), true)
	var empty_bench: Array[Dictionary] = []
	return {
		"id": "sq-%s-%s" % [str(squad.get("id", "")), side],
		"name": team_name if not team_name.is_empty() else "Time",
		"short": short_name.left(3).to_upper(),
		"city": "Germinare",
		"primary": palette[2],
		"secondary": palette[3],
		"keeper": "#ffb21f",
		"crest": squad.get("crest"),
		"kits": {"home": kit, "away": kit.duplicate(true), "third": kit.duplicate(true), "gk": keeper_kit},
		"tactics": tactics,
		"players": players,
		"bench": empty_bench,
		"stadiumName": "Quadra do Germinare",
		"squad": true,
	}

func overall(squad: Dictionary, clubs: Array[Dictionary]) -> int:
	var total := 0
	var count := 0
	for pick: Variant in squad.get("picks", []):
		if not pick is Dictionary:
			continue
		var source := _find_player(clubs, str(pick.get("clubId", "")), str(pick.get("playerId", "")))
		if source.is_empty():
			continue
		total += int(source["player"].get("rating", 0))
		count += 1
	return roundi(float(total) / float(count)) if count > 0 else 0

func from_club(club: Dictionary) -> Dictionary:
	var all_players: Array = club.get("players", []).duplicate()
	all_players.append_array(club.get("bench", []))
	var goalkeeper: Dictionary = {}
	for player: Dictionary in all_players:
		if _data.group_of(str(player.get("position", ""))) == "GK" and (goalkeeper.is_empty() or int(player.get("rating", 0)) > int(goalkeeper.get("rating", 0))):
			goalkeeper = player
	if goalkeeper.is_empty() and not all_players.is_empty():
		goalkeeper = all_players[0]
	var outfield: Array[Dictionary] = []
	for player: Dictionary in all_players:
		if player != goalkeeper:
			outfield.append(player)
	outfield.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("rating", 0)) > int(b.get("rating", 0)))
	var squad := blank(str(club.get("name", "Meu time")), "school")
	squad["short"] = str(club.get("short", ""))
	squad["crest"] = club.get("crest")
	var picks: Array[Variant] = [{"clubId": club.get("id", ""), "playerId": goalkeeper.get("id", "")}]
	for index in range(mini(4, outfield.size())):
		picks.append({"clubId": club.get("id", ""), "playerId": outfield[index].get("id", "")})
	squad["picks"] = picks
	var converted := to_club(squad, [club], "x")
	converted["id"] = club.get("id", "")
	converted["kits"] = club.get("kits", {}).duplicate(true)
	converted["primary"] = club.get("primary", "#ffffff")
	converted["secondary"] = club.get("secondary", "#111111")
	return converted

func load_squads(path: String = SAVE_PATH) -> Array[Dictionary]:
	if not FileAccess.file_exists(path):
		return []
	var parser := JSON.new()
	var error := parser.parse(FileAccess.get_file_as_string(path))
	if error != OK or not parser.data is Dictionary:
		return _load_backup(path)
	var saved: Dictionary = parser.data
	if int(saved.get("version", -1)) != SAVE_VERSION or not saved.get("squads", []) is Array:
		return _load_backup(path)
	var output: Array[Dictionary] = []
	for squad: Variant in saved["squads"]:
		if squad is Dictionary and squad.get("picks", []) is Array:
			output.append(squad)
	return output

func save_squads(squads: Array[Dictionary], path: String = SAVE_PATH) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if not file.store_string(JSON.stringify({"version": SAVE_VERSION, "squads": squads})):
		file.close()
		return ERR_FILE_CANT_WRITE
	file.close()
	var absolute_path := ProjectSettings.globalize_path(path)
	var backup_path := absolute_path + ".bak"
	if FileAccess.file_exists(absolute_path):
		if FileAccess.file_exists(backup_path):
			var remove_error := DirAccess.remove_absolute(backup_path)
			if remove_error != OK:
				return remove_error
		var backup_error := DirAccess.rename_absolute(absolute_path, backup_path)
		if backup_error != OK:
			return backup_error
	var rename_error := DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), absolute_path)
	if rename_error != OK and FileAccess.file_exists(backup_path):
		DirAccess.rename_absolute(backup_path, absolute_path)
	return rename_error

func _load_backup(path: String) -> Array[Dictionary]:
	var backup_path := ProjectSettings.globalize_path(path) + ".bak"
	if not FileAccess.file_exists(backup_path):
		return []
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(backup_path)) != OK or not parser.data is Dictionary:
		return []
	var saved: Dictionary = parser.data
	if int(saved.get("version", -1)) != SAVE_VERSION or not saved.get("squads", []) is Array:
		return []
	var output: Array[Dictionary] = []
	for squad: Variant in saved["squads"]:
		if squad is Dictionary and squad.get("picks", []) is Array:
			output.append(squad)
	return output

func _find_player(clubs: Array[Dictionary], club_id: String, player_id: String) -> Dictionary:
	for club: Dictionary in clubs:
		if str(club.get("id", "")) != club_id:
			continue
		var players: Array = club.get("players", []) + club.get("bench", [])
		for player: Dictionary in players:
			if str(player.get("id", "")) == player_id:
				return {"player": player, "club": club}
	return {}

func kit_for(kit_id: String) -> Dictionary:
	var palette: Array = _kit(kit_id)
	var kit := _make_kit(str(palette[2]), str(palette[3]), str(palette[4]))
	kit["pattern"] = "plain"
	kit["collar"] = "polo" if str(palette[0]) == "school" else "v"
	kit["shortsColor"] = "#1f2b45" if str(palette[0]) == "school" else "#1d1d1d"
	kit["socksColor"] = "#f4f5f2" if str(palette[0]) == "school" else "#ffffff"
	kit["numberColor"] = str(palette[3])
	kit["showName"] = false
	return kit

func make_goalkeeper_kit() -> Dictionary:
	var kit := _make_kit("#ffb21f", "#1d2733", "#ffffff")
	kit["sleeves"] = "long"
	kit["pattern"] = "plain"
	return kit

func _kit(kit_id: String) -> Array:
	for kit: Array in KITS:
		if str(kit[0]) == kit_id:
			return kit
	return KITS[0]

func _make_kit(primary: String, secondary: String, accent: String) -> Dictionary:
	return _data._default_kit(primary, secondary, accent)

func _initials(name: String) -> String:
	var initials := ""
	for part: String in name.split(" ", false):
		if not part.is_empty():
			initials += part.left(1)
	return initials if not initials.is_empty() else "TM"
