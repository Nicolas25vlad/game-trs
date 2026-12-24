extends RefCounted
class_name TRSData

const UINT32_MASK: int = 0xffffffff
const UINT32_SCALE: float = 4294967296.0
const ATTR_KEYS: Array[String] = [
	"pace", "accel", "stamina", "strength", "agility", "balance", "jumping",
	"finishing", "heading", "composure", "passing", "vision", "dribbling",
	"ballControl", "marking", "tackling", "positioning", "aggression",
	"gkReflexes", "gkPositioning", "gkPenalties", "gkKicking"
]
const GROUP_OF := {
	"FIX": "CB", "ALD": "W", "ALE": "W", "PIV": "ST", "GOL": "GK",
	"ZAG": "CB", "LD": "FB", "LE": "FB", "ALA-D": "FB", "ALA-E": "FB",
	"VOL": "DM", "MC": "CM", "MEI": "AM", "PD": "W", "PE": "W",
	"MD": "W", "ME": "W", "ATA": "ST", "SA": "ST"
}
const FORMATIONS := {
	"4-3-3": [["GOL", -50.0, 0.0], ["LD", -32.0, 21.0], ["ZAG", -38.0, 7.0], ["ZAG", -38.0, -7.0], ["LE", -32.0, -21.0], ["VOL", -25.0, 0.0], ["MC", -15.0, 11.0], ["MEI", -11.0, -10.0], ["PD", 1.0, 23.0], ["ATA", 5.0, 0.0], ["PE", 1.0, -23.0]],
	"4-4-2": [["GOL", -50.0, 0.0], ["LD", -32.0, 21.0], ["ZAG", -38.0, 7.0], ["ZAG", -38.0, -7.0], ["LE", -32.0, -21.0], ["VOL", -21.0, 6.0], ["MC", -21.0, -6.0], ["SA", 2.0, -6.0], ["MD", -13.0, 22.0], ["ATA", 3.0, 6.0], ["ME", -13.0, -22.0]],
	"4-2-3-1": [["GOL", -50.0, 0.0], ["LD", -32.0, 21.0], ["ZAG", -38.0, 7.0], ["ZAG", -38.0, -7.0], ["LE", -32.0, -21.0], ["VOL", -23.0, 6.0], ["VOL", -23.0, -6.0], ["MEI", -7.0, 0.0], ["PD", -3.0, 21.0], ["ATA", 7.0, 0.0], ["PE", -3.0, -21.0]],
	"3-5-2": [["GOL", -50.0, 0.0], ["ZAG", -36.0, 13.0], ["ZAG", -39.0, 0.0], ["ZAG", -36.0, -13.0], ["ALA-E", -17.0, -26.0], ["VOL", -25.0, 0.0], ["MC", -14.0, 11.0], ["MEI", -12.0, -9.0], ["ALA-D", -17.0, 26.0], ["ATA", 4.0, 5.0], ["SA", 3.0, -6.0]],
	"5-3-2": [["GOL", -50.0, 0.0], ["ALA-D", -29.0, 25.0], ["ZAG", -38.0, 10.0], ["ZAG", -40.0, 0.0], ["ZAG", -38.0, -10.0], ["VOL", -23.0, 0.0], ["MC", -17.0, 12.0], ["MC", -17.0, -12.0], ["ALA-E", -29.0, -25.0], ["ATA", 2.0, 5.0], ["SA", 1.0, -6.0]]
}
const TACTIC_DEFAULT: Dictionary = {
	"formation": "4-3-3", "mentality": "balanced", "pressing": "mid", "marking": "zonal",
	"width": "normal", "tempo": "normal", "style": "balanced"
}
const WEIGHTS := {
	"GK": {"gkReflexes": 0.26, "gkPositioning": 0.24, "gkPenalties": 0.08, "gkKicking": 0.10, "jumping": 0.08, "agility": 0.10, "composure": 0.08, "balance": 0.06},
	"CB": {"marking": 0.18, "tackling": 0.18, "positioning": 0.14, "heading": 0.14, "strength": 0.12, "jumping": 0.06, "pace": 0.06, "passing": 0.06, "composure": 0.06},
	"FB": {"pace": 0.14, "accel": 0.08, "tackling": 0.14, "marking": 0.12, "stamina": 0.10, "passing": 0.12, "positioning": 0.10, "dribbling": 0.08, "agility": 0.06, "ballControl": 0.06},
	"DM": {"tackling": 0.14, "marking": 0.12, "positioning": 0.12, "passing": 0.16, "vision": 0.08, "stamina": 0.10, "strength": 0.10, "ballControl": 0.10, "composure": 0.08},
	"CM": {"passing": 0.20, "vision": 0.14, "ballControl": 0.14, "stamina": 0.10, "dribbling": 0.08, "positioning": 0.08, "tackling": 0.08, "composure": 0.08, "finishing": 0.05, "agility": 0.05},
	"AM": {"vision": 0.18, "passing": 0.16, "dribbling": 0.16, "ballControl": 0.14, "finishing": 0.10, "agility": 0.08, "composure": 0.08, "accel": 0.05, "positioning": 0.05},
	"W": {"pace": 0.16, "accel": 0.12, "dribbling": 0.18, "ballControl": 0.12, "passing": 0.10, "finishing": 0.10, "agility": 0.10, "balance": 0.06, "vision": 0.06},
	"ST": {"finishing": 0.24, "positioning": 0.14, "heading": 0.10, "ballControl": 0.10, "composure": 0.10, "pace": 0.08, "accel": 0.06, "strength": 0.08, "dribbling": 0.06, "jumping": 0.04}
}
const PROFILE := {
	"GK": {"pace": -28, "accel": -22, "finishing": -55, "heading": -40, "dribbling": -45, "marking": -45, "tackling": -48, "vision": -25, "passing": -20, "ballControl": -22, "positioning": -30, "aggression": -20},
	"CB": {"finishing": -30, "dribbling": -18, "vision": -14, "agility": -8, "gkReflexes": -60, "gkPositioning": -60, "gkPenalties": -60, "gkKicking": -55, "accel": -6},
	"FB": {"finishing": -24, "heading": -10, "gkReflexes": -60, "gkPositioning": -60, "gkPenalties": -60, "gkKicking": -55, "strength": -6},
	"DM": {"finishing": -16, "pace": -6, "dribbling": -8, "gkReflexes": -60, "gkPositioning": -60, "gkPenalties": -60, "gkKicking": -55},
	"CM": {"heading": -10, "marking": -8, "gkReflexes": -60, "gkPositioning": -60, "gkPenalties": -60, "gkKicking": -55, "strength": -4},
	"AM": {"marking": -24, "tackling": -24, "heading": -14, "strength": -10, "gkReflexes": -60, "gkPositioning": -60, "gkPenalties": -60, "gkKicking": -55},
	"W": {"marking": -26, "tackling": -26, "heading": -12, "strength": -10, "gkReflexes": -60, "gkPositioning": -60, "gkPenalties": -60, "gkKicking": -55},
	"ST": {"marking": -30, "tackling": -30, "passing": -6, "vision": -8, "gkReflexes": -60, "gkPositioning": -60, "gkPenalties": -60, "gkKicking": -55}
}
const PERSONALITIES: Array[String] = ["showman", "passionate", "humble", "cool", "funny", "leader"]
const SKINS: Array[String] = ["#f4c8a8", "#dba47a", "#8b5239", "#f1d0ac", "#be855e", "#5e3726", "#e8b48d", "#a8714c"]
const GIVEN: Array[String] = ["Gabriel", "Rafael", "Lucas", "Guilherme", "Pedro", "Matheus", "Joao", "Enzo", "Thiago", "Andre", "Vinicius", "Caio", "Bruno", "Igor", "Daniel", "Felipe", "Gustavo", "Davi", "Renan", "Leo", "Carlos", "Nicolas", "Eduardo", "Samuel", "Vitor", "Alan", "Diego", "Miguel", "Yuri", "Arthur", "Tomas", "Henrique", "Bernardo", "Wesley", "Roberto", "Marcos", "Antonio", "Emanuel", "Alex", "Cesar", "Luis"]
const SURNAMES: Array[String] = ["Costa", "Martins", "Almeida", "Carvalho", "Oliveira", "Mendes", "Rocha", "Barbosa", "Silva", "Ribeiro", "Santos", "Azevedo", "Vieira", "Moreira", "Cunha", "Freitas", "Nogueira", "Ferreira", "Lima", "Pereira", "Cardoso", "Castro", "Campos", "Tavares", "Monteiro", "Teixeira", "Neves", "Vargas", "Lopes", "Batista", "Sales"]
const SLOTS_433: Array[String] = ["GOL", "LD", "ZAG", "ZAG", "LE", "VOL", "MC", "MEI", "PD", "ATA", "PE"]
const XI_ORDER: Array[int] = [0, 2, 3, 1, 4, 5, 6, 7, 9, 8, 10]
const COMPATIBILITY := {
	"GOL": ["GOL"], "LD": ["LD", "ZAG", "LE"], "LE": ["LE", "ZAG", "LD"],
	"ZAG": ["ZAG", "LD", "LE", "VOL"], "VOL": ["VOL", "MC", "ZAG"],
	"MC": ["MC", "VOL", "MEI"], "MEI": ["MEI", "MC", "PD", "PE"],
	"PD": ["PD", "PE", "ATA", "MEI"], "PE": ["PE", "PD", "ATA", "MEI"],
	"ATA": ["ATA", "PD", "PE", "MEI"]
}
const BASE_COUNTRIES: Array[Dictionary] = [
	{"id": "MD", "name": "Clubes personalizados", "flag": "⭐", "continent": "XX"},
	{"id": "ENG", "name": "Inglaterra", "flag": "🏴", "continent": "EU"},
	{"id": "ESP", "name": "Espanha", "flag": "🇪🇸", "continent": "EU"},
	{"id": "ITA", "name": "Itália", "flag": "🇮🇹", "continent": "EU"},
	{"id": "GER", "name": "Alemanha", "flag": "🇩🇪", "continent": "EU"},
	{"id": "FRA", "name": "França", "flag": "🇫🇷", "continent": "EU"},
	{"id": "POR", "name": "Portugal", "flag": "🇵🇹", "continent": "EU"},
	{"id": "NED", "name": "Países Baixos", "flag": "🇳🇱", "continent": "EU"},
	{"id": "ARG", "name": "Argentina", "flag": "🇦🇷", "continent": "SA"},
	{"id": "URU", "name": "Uruguai", "flag": "🇺🇾", "continent": "SA"},
	{"id": "CHI", "name": "Chile", "flag": "🇨🇱", "continent": "SA"},
	{"id": "COL", "name": "Colômbia", "flag": "🇨🇴", "continent": "SA"},
	{"id": "USA", "name": "Estados Unidos / Canadá", "flag": "🇺🇸", "continent": "NA"},
	{"id": "MEX", "name": "México", "flag": "🇲🇽", "continent": "NA"},
	{"id": "JPN", "name": "Japão", "flag": "🇯🇵", "continent": "AS"},
	{"id": "KSA", "name": "Arábia Saudita", "flag": "🇸🇦", "continent": "AS"}
]
const BASE_LEAGUES: Array[Dictionary] = [
	{"id": "meus-clubes", "country": "MD", "name": "Clubes personalizados", "tier": 1, "custom": true},
	{"id": "eng-1", "country": "ENG", "name": "Premier League", "tier": 1},
	{"id": "eng-2", "country": "ENG", "name": "Championship", "tier": 2},
	{"id": "esp-1", "country": "ESP", "name": "La Liga", "tier": 1},
	{"id": "esp-2", "country": "ESP", "name": "Segunda División", "tier": 2},
	{"id": "ita-1", "country": "ITA", "name": "Serie A", "tier": 1},
	{"id": "ger-1", "country": "GER", "name": "Bundesliga", "tier": 1},
	{"id": "fra-1", "country": "FRA", "name": "Ligue 1", "tier": 1},
	{"id": "por-1", "country": "POR", "name": "Primeira Liga", "tier": 1},
	{"id": "ned-1", "country": "NED", "name": "Eredivisie", "tier": 1},
	{"id": "arg-1", "country": "ARG", "name": "Primera División", "tier": 1},
	{"id": "uru-1", "country": "URU", "name": "Primera División", "tier": 1},
	{"id": "chi-1", "country": "CHI", "name": "Primera División", "tier": 1},
	{"id": "col-1", "country": "COL", "name": "Primera A", "tier": 1},
	{"id": "mls", "country": "USA", "name": "MLS", "tier": 1},
	{"id": "mex-1", "country": "MEX", "name": "Liga MX", "tier": 1},
	{"id": "jpn-1", "country": "JPN", "name": "J1 League", "tier": 1},
	{"id": "ksa-1", "country": "KSA", "name": "Saudi Pro League", "tier": 1}
]
const CONTINENTS: Array[Dictionary] = [
	{"id": "SA", "name": "América do Sul"}, {"id": "EU", "name": "Europa"},
	{"id": "NA", "name": "América do Norte"}, {"id": "AS", "name": "Ásia"},
	{"id": "XX", "name": "Personalizados"}
]

class SeededRandom:
	var state: int

	func _init(seed: int) -> void:
		state = seed & 0xffffffff
		if state == 0:
			state = 1

	func next_float() -> float:
		state = (state + 0x6d2b79f5) & 0xffffffff
		var value := state
		value = _imul(value ^ (value >> 15), value | 1)
		value = (value ^ ((value + _imul(value ^ (value >> 7), value | 61)) & 0xffffffff)) & 0xffffffff
		value = (value ^ (value >> 14)) & 0xffffffff
		return float(value) / 4294967296.0

	func gaussian() -> float:
		var u := 0.0
		var v := 0.0
		while u == 0.0:
			u = next_float()
		while v == 0.0:
			v = next_float()
		return sqrt(-2.0 * log(u)) * cos(2.0 * PI * v)

	func pick(values: Array) -> Variant:
		return values[floori(next_float() * values.size())]

	func _imul(a: int, b: int) -> int:
		return (a * b) & 0xffffffff

func load_catalog(path: String = "res://data/catalog_br_2026.json") -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to open TRS catalog: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Invalid TRS catalog JSON: " + path)
		return {}
	var source: Dictionary = parsed
	var countries: Array[Dictionary] = []
	for entry: Dictionary in source.get("countries", []):
		if entry.get("id") == "MD":
			continue
		var country: Dictionary = entry.duplicate(true)
		country["continent"] = country.get("continent", "SA" if country.get("id") == "BR" else "XX")
		countries.append(country)
	countries.append_array(BASE_COUNTRIES.duplicate(true))
	var leagues: Array[Dictionary] = []
	for league: Dictionary in source.get("leagues", []):
		leagues.append(league.duplicate(true))
	leagues.append_array(BASE_LEAGUES.duplicate(true))
	var clubs: Array[Dictionary] = []
	for row: Dictionary in source.get("clubs", []):
		clubs.append(_expand_club(row))
	return {
		"clubs": clubs,
		"countries": countries,
		"leagues": leagues,
		"continents": CONTINENTS.duplicate(true),
		"meta": {
			"generated": source.get("generated"),
			"referenceDate": source.get("referenceDate"),
			"notice": source.get("notice"),
			"stats": source.get("stats", {}).duplicate(true)
		}
	}

func group_of(position: String) -> String:
	return GROUP_OF.get(position, "CM")
func formation_slots(formation: String, game_formations: Dictionary = {}) -> Array[Dictionary]:
	var definitions: Array = FORMATIONS.get(formation, game_formations.get(formation, FORMATIONS["4-3-3"]))
	var slots: Array[Dictionary] = []
	for slot: Array in definitions:
		slots.append({"pos": slot[0], "x": slot[1], "z": slot[2], "group": group_of(slot[0])})
	return slots

func matchday_bench(bench: Array[Dictionary]) -> Array[Dictionary]:
	var available: Array[Dictionary] = []
	for player: Dictionary in bench:
		if not player.get("placeholder", false):
			available.append(player)
	available = _stable_rating_sort(available)
	var goalkeeper_index := -1
	for index in range(available.size()):
		if group_of(str(available[index].get("position", ""))) == "GK":
			goalkeeper_index = index
			break
	var output: Array[Dictionary] = []
	if goalkeeper_index >= 0:
		output.append(available[goalkeeper_index])
	for index in range(available.size()):
		if index == goalkeeper_index:
			continue
		if output.size() >= 12:
			break
		output.append(available[index])
	return output


func compute_overall(attributes: Dictionary, position: String) -> int:
	var weights: Dictionary = WEIGHTS[group_of(position)]
	var score := 0.0
	var total := 0.0
	for key: String in weights:
		score += float(attributes.get(key, 0) if attributes.get(key, 0) else 50) * weights[key]
		total += weights[key]
	return clampi(roundi(score / total), 1, 99)

func _generate_attributes(target: int, position: String, seed: int) -> Dictionary:
	var random := SeededRandom.new(seed)
	var group := group_of(position)
	var profile: Dictionary = PROFILE.get(group, {})
	var attributes: Dictionary = {}
	for key: String in ATTR_KEYS:
		attributes[key] = clampi(roundi(target + int(profile.get(key, 0)) + random.gaussian() * 5.5), 15, 99)
	attributes["aggression"] = clampi(roundi(55.0 + random.gaussian() * 14.0 + (8.0 if group in ["CB", "DM"] else 0.0)), 20, 95)
	_fit_attributes(attributes, position, target)
	return attributes

func _fit_attributes(attributes: Dictionary, position: String, target: int) -> void:
	var weights: Dictionary = WEIGHTS[group_of(position)]
	for _iteration in range(6):
		var difference := target - compute_overall(attributes, position)
		if difference == 0:
			break
		for key: String in weights:
			attributes[key] = clampi(roundi(float(attributes.get(key, 50)) + difference), 15, 99)

func _hash_str(text: String) -> int:
	var value := 2166136261
	for index in range(text.length()):
		value = (value ^ text.unicode_at(index)) & 0xffffffff
		value = (value * 16777619) & 0xffffffff
	return value

func _default_appearance(index: int) -> Dictionary:
	var hair_colors: Array[String] = ["#27211d", "#482b23", "#171d26", "#80562d"]
	var hair_styles: Array[String] = ["short", "spiky", "curly", "afro", "mohawk", "long", "fade", "bald"]
	var beard_styles: Array[String] = ["none", "stubble", "none", "short", "none", "goatee"]
	var boot_colors: Array[String] = ["#14202b", "#f4f4f4", "#ff5a36", "#22c3ff", "#ffd23f"]
	return {
		"skin": SKINS[index % 5], "hairColor": hair_colors[index % 4], "beardColor": hair_colors[index % 4],
		"eyeColor": ["#533928", "#402d22", "#87522b", "#245486", "#635f38"][index % 5],
		"mouthColor": "#9a5048", "hairStyle": hair_styles[index % 8],
		"beardStyle": beard_styles[index % 6], "headShape": ["round", "square", "long", "oval", "heart", "wide"][index / 3 % 6],
		"bodyShape": ["normal", "slim", "normal", "strong"][index / 5 % 4], "expression": "auto",
		"height": 1.0, "headSize": 1.12, "headWidth": 1.0, "jaw": 0.9 + index % 7 * 0.04,
		"chin": 0.86 + index % 4 * 0.09, "nose": 0.82 + index % 5 * 0.09,
		"ears": 1.0, "eyeSize": 1.0, "brows": 1.0, "hairVolume": 1.0, "bodyWidth": 1.0,
		"shoulders": 1.0, "torso": 1.0, "belly": 0.0, "armLength": 1.0, "forearm": 1.0,
		"hands": 1.0, "legLength": 1.0, "legThick": 1.0, "feet": 1.0, "headband": "",
		"wristbands": "", "thermal": "", "bootColor": boot_colors[index % 5], "bootColor2": "#ffffff",
		"bootSize": 40 + (index % 6)
	}

func _expand_player(row: Dictionary, club: Dictionary, index: int) -> Dictionary:
	var seed := _hash_str(str(row.get("id", "")))
	var position := str(row.get("position", "MC"))
	var attributes := _generate_attributes(int(row.get("rating", 50)), position, seed)
	var random := SeededRandom.new(seed)
	var appearance := _default_appearance(seed % 97)
	appearance["height"] = roundf((0.94 + random.next_float() * 0.14) * 100.0) / 100.0
	return {
		"id": row.get("id", ""), "number": row.get("number", 0), "position": position,
		"name": row.get("name", ""), "shirtName": row.get("shirt", row.get("name", "")),
		"rating": compute_overall(attributes, position), "photo": null, "appearance": appearance,
		"attrs": attributes, "personality": PERSONALITIES[seed % PERSONALITIES.size()],
		"foot": "L" if random.next_float() < 0.22 else "R",
		"age": row.get("age"), "nationality": row.get("nationality"),
		"est": {"rating": true, "attrs": true, "foot": true, "height": true,
			"number": bool(row.get("numberEstimated", false)), "position": bool(row.get("positionEstimated", false))},
		"unverified": bool(row.get("unverified", false)), "placeholder": bool(row.get("placeholder", false)),
		"clubId": club.get("id", "")
	}

func _pick_xi(players: Array[Dictionary]) -> Dictionary:
	var pool := players.duplicate()
	var chosen: Array = []
	chosen.resize(11)
	for slot_index: int in XI_ORDER:
		var slot: String = SLOTS_433[slot_index]
		var best_index := -1
		var best_score := -1.0
		var compatible: Array = COMPATIBILITY[slot]
		for index in range(pool.size()):
			var player: Dictionary = pool[index]
			var compatibility_index: int = compatible.find(player.get("position", ""))
			if compatibility_index < 0:
				continue
			var score := float(compute_overall(player["attrs"], slot) - compatibility_index * 2 - (20 if player.get("placeholder", false) else 0))
			if score > best_score:
				best_score = score
				best_index = index
		if best_index < 0:
			best_index = 0
		var selected: Dictionary = pool.pop_at(best_index)
		chosen[slot_index] = selected
	for index in range(chosen.size()):
		var player: Dictionary = chosen[index]
		player["position"] = SLOTS_433[index]
		player["rating"] = compute_overall(player["attrs"], player["position"])
	return {"xi": chosen, "rest": _stable_rating_sort(pool)}

func _stable_rating_sort(players: Array[Dictionary]) -> Array[Dictionary]:
	var sorted := players.duplicate()
	for index in range(1, sorted.size()):
		var player: Dictionary = sorted[index]
		var cursor := index - 1
		while cursor >= 0 and int(sorted[cursor].get("rating", 0)) < int(player.get("rating", 0)):
			sorted[cursor + 1] = sorted[cursor]
			cursor -= 1
		sorted[cursor + 1] = player
	return sorted

func _expand_club(row: Dictionary) -> Dictionary:
	var colors: Array = row.get("colors", ["#ffffff", "#111111", "#c9c9c9"])
	var club: Dictionary
	if row.get("fictional", false):
		var seed := (_hash_str(str(row.get("id", ""))) % 900) + 40
		var players := _make_roster(seed, int(row.get("strength", 70)))
		for index in range(players.size()):
			players[index]["id"] = str(row["id"]) + "-p" + str(index)
		var bench := _make_bench(seed, int(row.get("strength", 70)), _player_numbers(players))
		for index in range(bench.size()):
			bench[index]["id"] = str(row["id"]) + "-b" + str(index)
		club = {"id": row["id"], "name": row["name"], "short": row["short"], "city": row.get("city", ""),
			"primary": colors[0], "secondary": colors[1], "keeper": "#ffb21f", "crest": null,
			"players": players, "bench": bench, "pattern": row.get("pattern", "plain")}
	else:
		var players: Array[Dictionary] = []
		for index in range(row.get("players", []).size()):
			players.append(_expand_player(row["players"][index], row, index))
		var selection := _pick_xi(players)
		club = {"id": row["id"], "name": row["name"], "short": row["short"], "city": row.get("city", ""),
			"primary": colors[0], "secondary": colors[1], "keeper": "#ffb21f", "crest": null,
			"players": selection["xi"], "bench": selection["rest"]}
	club["country"] = row.get("country")
	club["state"] = row.get("state")
	club["uf"] = row.get("uf")
	club["league"] = row.get("league")
	club["stadiumName"] = row.get("stadium")
	club["real"] = bool(row.get("real", false))
	club["fictional"] = bool(row.get("fictional", false))
	club["source"] = row.get("source", "")
	club["updated"] = row.get("updated")
	club["partial"] = bool(row.get("partial", false))
	club["builtin"] = true
	var home := _default_kit(colors[0], colors[1], colors[2])
	home["pattern"] = row.get("pattern", "plain")
	home["shortsColor"] = colors[1] if colors[0] == "#ffffff" else colors[0]
	home["socksColor"] = colors[0]
	var away_primary: String = "#ffffff" if colors[1] == "#111111" else colors[1]
	var away := _default_kit(away_primary, colors[0], colors[2])
	away["shortsColor"] = colors[1]
	away["socksColor"] = colors[1]
	club["kits"] = {"home": home, "away": away, "third": null, "gk": null}
	club["tactics"] = {"formation": "4-3-3", "mentality": "balanced", "pressing": "mid", "marking": "zonal", "width": "normal", "tempo": "normal", "style": "balanced"}
	club["kits"]["third"] = _default_kit(colors[0], colors[1], colors[2])
	club["kits"]["gk"] = _default_kit(club["keeper"], "#1d2733", "#ffe8a0")
	if not club.get("stadiumName"):
		club["stadiumName"] = "Arena MATCHDAY"
	club["schemaVersion"] = 5
	return club

func _default_kit(primary: String, secondary: String, accent: String) -> Dictionary:
	return {
		"primary": primary, "secondary": secondary, "accent": accent, "pattern": "plain",
		"patternSize": 15, "collar": "round", "sleeves": "short", "sleeveColor": "main",
		"cuffs": true, "shoulders": "none", "sides": "none", "sleeveDetail": "none",
		"numberColor": "", "numberFont": "block", "showName": true, "showCrest": true, "stitch": true,
		"shortsColor": secondary, "shortsColor2": primary, "shortsPattern": "side",
		"socksColor": primary, "socksColor2": secondary, "socksPattern": "top",
		"sponsors": [], "art": null, "paint": null
	}

func _player_numbers(players: Array[Dictionary]) -> Array[int]:
	var numbers: Array[int] = []
	for player: Dictionary in players:
		numbers.append(int(player.get("number", 0)))
	return numbers

func _make_player(seed: String, index: int, position: String, number: int, rating: int, name: String) -> Dictionary:
	var player_seed := _hash_str(seed + ":" + str(index))
	var random := SeededRandom.new(player_seed)
	var attributes := _generate_attributes(rating, position, player_seed)
	return {
		"id": "p-" + seed + "-" + str(index), "number": number, "position": position,
		"name": name, "rating": compute_overall(attributes, position), "photo": null,
		"appearance": _default_appearance(index + player_seed % 7), "attrs": attributes,
		"personality": random.pick(PERSONALITIES), "foot": "L" if random.next_float() < 0.22 else "R"
	}

func _make_roster(seed: int, rating: int) -> Array[Dictionary]:
	var positions: Array[String] = ["GOL", "LD", "ZAG", "ZAG", "LE", "VOL", "MC", "MEI", "PD", "ATA", "PE"]
	var numbers: Array[int] = [1, 2, 3, 4, 6, 5, 8, 10, 7, 9, 11]
	var players: Array[Dictionary] = []
	for index in range(11):
		var name := GIVEN[(seed * 8 + index * 7) % GIVEN.size()] + " " + SURNAMES[(seed * 4 + index * 9) % SURNAMES.size()]
		var player_rating := clampi(rating + ((index * 7 + seed * 3) % 13) - 6, 55, 97)
		var player := _make_player("c" + str(seed), index, positions[index], numbers[index], player_rating, name)
		player["appearance"] = _default_appearance(index + seed)
		players.append(player)
	return players

func _make_bench(seed: int, rating: int, used_numbers: Array[int]) -> Array[Dictionary]:
	var used := {}
	for number: int in used_numbers:
		used[number] = true
	var next_number := 12
	var positions: Array[String] = ["GOL", "ZAG", "LD", "VOL", "MC", "PD", "ATA"]
	var bench: Array[Dictionary] = []
	for index in range(positions.size()):
		while used.has(next_number):
			next_number += 1
		used[next_number] = true
		var name := GIVEN[(seed * 5 + index * 11 + 3) % GIVEN.size()] + " " + SURNAMES[(seed * 7 + index * 5 + 2) % SURNAMES.size()]
		var player_rating := clampi(rating - 4 + ((index * 5 + seed) % 7) - 3, 50, 95)
		var number := next_number if positions[index] == "GOL" and used.has(12) else 12 if positions[index] == "GOL" else next_number
		bench.append(_make_player("b" + str(seed), index, positions[index], number, player_rating, name))
	return bench
