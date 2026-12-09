extends RefCounted
class_name TRSMatch

const DT: float = 1.0 / 60.0
const GRAVITY: float = 9.81
const BALL_RADIUS: float = 0.11
const RECORD_SECONDS: float = 14.0
const PITCH_PRO: Dictionary = {
	"L": 54.0, "W": 34.0, "boxDepth": 16.5, "boxHalfW": 20.16, "sixDepth": 5.5,
	"sixHalfW": 9.16, "penSpot": 11.0, "goalHalfW": 3.66, "goalH": 2.44,
	"arcR": 9.15, "wallDist": 9.15, "netDepth": 1.7, "small": false
}
const PROFILE_PRO: Dictionary = {
	"id": "pro", "offside": true, "penalties": true, "restart": "throw",
	"addedTime": true, "cards": true, "corners": true
}
const DIFFICULTY: Dictionary = {
	"beginner": {"label": "Iniciante", "noise": 0.55, "react": 0.42, "pos": 0.55, "exec": 1.45, "press": 0.55, "gk": 0.82, "tackleSkill": 0.7},
	"amateur": {"label": "Amador", "noise": 0.38, "react": 0.32, "pos": 0.75, "exec": 1.2, "press": 0.75, "gk": 0.9, "tackleSkill": 0.85},
	"pro": {"label": "Profissional", "noise": 0.24, "react": 0.24, "pos": 0.9, "exec": 1.0, "press": 0.95, "gk": 1.0, "tackleSkill": 1.0},
	"star": {"label": "Craque", "noise": 0.14, "react": 0.18, "pos": 1.0, "exec": 0.88, "press": 1.08, "gk": 1.06, "tackleSkill": 1.1},
	"legend": {"label": "Lendário", "noise": 0.07, "react": 0.13, "pos": 1.06, "exec": 0.78, "press": 1.18, "gk": 1.12, "tackleSkill": 1.2}
}
const DURATIONS: Array[int] = [4, 6, 10, 15, 20, 45, 90]
const STAT_TEMPLATE: Dictionary = {
	"poss": 0.0, "shots": 0, "onTarget": 0, "xg": 0.0, "passes": 0, "passOk": 0,
	"tackles": 0, "tackleOk": 0, "fouls": 0, "yellow": 0, "red": 0, "corners": 0,
	"offsides": 0, "saves": 0, "subs": 0, "goals": 0, "throwins": 0
}
const PHYS: Dictionary = {
	"SUB_STEP": 0.08, "SUB_MAX": 12, "AIR_DRAG": 0.0075, "ROLL_DEC": 2.35,
	"ROLL_DEC_V": 0.035, "SPIN_REF": 20.0, "SPIN_DECAY_AIR": 0.6,
	"SPIN_DECAY_GROUND": 2.0, "GROUND_SPIN": 0.25, "BOUNCE": 0.52,
	"BOUNCE_MIN_VY": 1.4, "BOUNCE_FRICTION": 0.86, "POST_RESTITUTION": 0.6,
	"BODY_R": 0.3, "BACK_SPEED": 0.58
}

var opts: Dictionary
var seed: int
var rng: TRSData.SeededRandom
var mode: Dictionary
var P: Dictionary
var prof: Dictionary
var small := false
var offsideOn := true
var kickIn := false
var diff: Dictionary
var time := 0.0
var steps := 0
var clock := 0.0
var periods: Array[Dictionary] = []
var pi := 0
var added: Dictionary = {}
var stoppage := 0.0
var minutes := 0.0
var clockRate := 0.0
var realLen := 0.0
var teams: Array[Dictionary] = []
var ball: Dictionary
var score: Array[int] = [0, 0]
var pens: Variant = null
var events: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var feed: Array = []
var stats: Array[Dictionary] = []
var humans: Array[Dictionary] = []
var phase := "pre"
var restart: Variant = null
var stopT := 0.0
var offsideSnap: Variant = null
var advantage: Variant = null
var pendingCards: Array = []
var ref: Dictionary
var ars: Array[Dictionary] = []
var intended: Variant = null
var goalLock := 0.0
var lastGoal: Variant = null
var endReason: Variant = null
var done := false
var highlights: Array = []
var rec: Dictionary
var ai: Variant = null
var gkHolding: Variant = null
var gkHoldT := 0.0

var _data := TRSData.new()
var _modes := TRSModes.new()

func _init(home: Dictionary, away: Dictionary, options: Dictionary = {}) -> void:
	opts = options.duplicate(true)
	seed = int(opts.get("seed", 0)) & 0xffffffff
	if seed == 0:
		var seed_source := RandomNumberGenerator.new()
		seed_source.randomize()
		seed = seed_source.randi_range(1, 999999999)
	rng = TRSData.SeededRandom.new(seed)
	mode = _modes.resolve(str(opts.get("mode", "pro")), {"germinare": opts.get("germ", {})})
	P = PITCH_PRO.duplicate(true)
	if mode.get("pitch") is Dictionary:
		P.merge(mode["pitch"], true)
	small = bool(P.get("small", false))
	prof = PROFILE_PRO.duplicate(true)
	if mode.get("rules") is Dictionary:
		prof.merge(mode["rules"], true)
	offsideOn = bool(mode.get("rules", {}).get("offside", true))
	kickIn = mode.get("rules", {}).get("restart") == "kick"
	var default_difficulty: String = str(opts.get("difficulty", "pro"))
	diff = {
		"home": DIFFICULTY.get(str(opts.get("difficultyHome", default_difficulty)), DIFFICULTY["pro"]).duplicate(true),
		"away": DIFFICULTY.get(str(opts.get("difficultyAway", default_difficulty)), DIFFICULTY["pro"]).duplicate(true)
	}
	var knockout: Variant = opts.get("knockout")
	for period_data: Dictionary in _modes.periods(mode):
		if not period_data.get("extra", false):
			periods.append(period_data)
		elif knockout is Dictionary:
			var include_period := bool(knockout.get("golden", false)) if period_data.get("golden", false) else bool(knockout.get("extraTime", false)) and not bool(knockout.get("golden", false))
			if include_period:
				periods.append(period_data)
	var real_minutes: float = float(opts.get("minutes", 0.0))
	if real_minutes == 0.0:
		real_minutes = 5.0 if small else 10.0
	minutes = real_minutes
	var regulation_seconds: float = float(mode["periodLen"] * mode["periods"])
	clockRate = regulation_seconds / (real_minutes * 60.0)
	realLen = real_minutes * 60.0
	teams = [make_team(home, "home", 0), make_team(away, "away", 1)]
	teams[0]["dir"] = 1
	teams[1]["dir"] = -1
	ball = {
		"x": 0.0, "y": BALL_RADIUS, "z": 0.0, "vx": 0.0, "vy": 0.0, "vz": 0.0,
		"spin": 0.0, "topspin": 0.0, "owner": null, "last": null, "lastTeam": -1,
		"lastKick": null, "heading": 0.0, "roll": 0.0, "px": 0.0, "py": BALL_RADIUS,
		"pz": 0.0, "inNet": false, "frozen": false
	}
	score = [0, 0]
	pens = null
	events = []
	fx = []
	feed = []
	stats = [STAT_TEMPLATE.duplicate(true), STAT_TEMPLATE.duplicate(true)]
	humans = []
	phase = "pre"
	restart = null
	stopT = 0.0
	offsideSnap = null
	advantage = null
	pendingCards = []
	ref = make_official("ref", 0.0, 8.0)
	ars = [make_official("ar1", -P.L * 0.5, -(P.W + 1.2)), make_official("ar2", P.L * 0.5, P.W + 1.2)]
	intended = null
	goalLock = 0.0
	lastGoal = null
	endReason = null
	done = false
	highlights = []
	gkHolding = null
	gkHoldT = 0.0
	rec_init()
	setup_kickoff(0, true)

func make_team(club: Dictionary, side: String, team_index: int) -> Dictionary:
	var tactics: Dictionary = TRSData.TACTIC_DEFAULT.duplicate(true)
	tactics.merge(club.get("tactics", {}), true)
	var player_count: int = int(mode.get("players", 11))
	var formation: String
	if small and TRSModes.FORMATIONS_G.has(tactics.get("formation", "")):
		formation = str(tactics["formation"])
	elif not small and TRSData.FORMATIONS.has(tactics.get("formation", "")):
		formation = str(tactics["formation"])
	else:
		formation = "1-2-1" if small else "4-3-3"
	tactics["formation"] = formation
	var slots: Array[Dictionary] = _data.formation_slots(formation, TRSModes.FORMATIONS_G)
	var team := {
		"idx": team_index, "side": side, "club": club, "tactics": tactics, "slots": slots,
		"players": [], "bench": [], "subsUsed": 0, "dir": 1, "human": [], "captain": null,
		"takers": club.get("takers", {}), "instructions": club.get("instructions", {}), "sentOff": 0
	}
	var players: Array = club.get("players", [])
	for index in range(mini(player_count, players.size())):
		team["players"].append(make_player(players[index], team, index))
	var match_bench: Array[Dictionary] = _data.matchday_bench(club.get("bench", []))
	for player_data: Dictionary in match_bench:
		team["bench"].append({"data": player_data, "used": false})
	var captain: Variant = null
	if club.get("captain"):
		for player: Dictionary in team["players"]:
			if player["id"] == club["captain"]:
				captain = player
				break
	if captain == null:
		for player: Dictionary in team["players"]:
			if player["data"].get("personality") == "leader" and player["group"] != "GK":
				captain = player
				break
	if captain == null and team["players"].size() > 1:
		captain = team["players"][1]
		for player: Dictionary in team["players"].slice(2):
			if float(player["data"].get("rating", 0)) > float(captain["data"].get("rating", 0)):
				captain = player
	elif captain == null and not team["players"].is_empty():
		captain = team["players"][0]
	if captain != null:
		team["captain"] = captain["id"]
	return team

func make_player(data: Dictionary, team: Dictionary, slot: int) -> Dictionary:
	var slot_data: Dictionary = team["slots"][slot] if slot < team["slots"].size() else team["slots"].back()
	var attributes: Dictionary = {}
	for key: String in TRSData.ATTR_KEYS:
		var value: Variant = data.get("attrs", {}).get(key, 0)
		attributes[key] = clampf(float(value if value else 50) / 100.0, 0.05, 0.99)
	var position: String = "GOL" if slot == 0 else str(slot_data["pos"])
	var goalkeeper := slot == 0
	var player := {
		"id": data["id"], "data": data, "team": team["idx"], "side": team["side"],
		"slot": slot, "pos": position, "group": _data.group_of(position), "gk": goalkeeper,
		"a": attributes, "num": data["number"], "name": data["name"], "ovr": data["rating"],
		"x": 0.0, "z": 0.0, "px": 0.0, "pz": 0.0, "vx": 0.0, "vz": 0.0,
		"f": 0.0, "pf": 0.0, "sp": 0.0, "dist": 0.0, "turn": 0.0, "stamina": 1.0,
		"act": null, "acts": [], "emos": [], "lock": 0.0, "down": 0.0, "beaten": 0.0,
		"cool": 0.0, "tackleCool": 0.0, "touchCool": 0.0, "yellow": 0, "red": false,
		"off": false, "human": null, "cmd": null, "pending": null,
		"ai": {"tx": 0.0, "tz": 0.0, "role": "shape", "next": 0.0, "want": null, "run": 0.0, "mark": null},
		"st": {"goals": 0, "assists": 0, "shots": 0, "onT": 0, "passes": 0, "passOk": 0,
			"keyPasses": 0, "tackles": 0, "saves": 0, "fouls": 0, "dribbles": 0, "inter": 0, "rating": 6.0},
		"view": null
	}
	player["instr"] = team.get("instructions", {}).get(data["id"], "")
	player["view"] = {"id": player["id"], "side": team["side"], "kind": "keeper" if goalkeeper else "player",
		"info": {"data": data, "energy": 1.0}, "emos": player["emos"], "slot": slot}
	return player

func make_official(identifier: String, x: float, z: float) -> Dictionary:
	var official := {
		"id": identifier, "x": x, "z": z, "px": x, "pz": z, "vx": 0.0, "vz": 0.0,
		"f": 0.0, "pf": 0.0, "sp": 0.0, "dist": 0.0, "act": null, "emos": [],
		"off": false, "official": true
	}
	official["view"] = {"id": identifier, "side": "ref", "kind": "ref" if identifier == "ref" else "ar",
		"info": {}, "emos": official["emos"]}
	return official

func all_players() -> Array[Dictionary]:
	var players: Array[Dictionary] = []
	for team: Dictionary in teams:
		players.append_array(team["players"])
	return players

func on_pitch(team_index: int) -> Array[Dictionary]:
	var players: Array[Dictionary] = []
	for player: Dictionary in teams[team_index]["players"]:
		if not player["off"]:
			players.append(player)
	return players

func opponent(team_index: int) -> int:
	return 1 - team_index

func goal_x(team_index: int) -> float:
	return float(teams[team_index]["dir"]) * P["L"]

func own_goal_x(team_index: int) -> float:
	return -float(teams[team_index]["dir"]) * P["L"]

func relative_x(team_index: int, x: float) -> float:
	return float(teams[team_index]["dir"]) * x

func goalkeeper(team_index: int) -> Variant:
	for player: Dictionary in teams[team_index]["players"]:
		if player["gk"] and not player["off"]:
			return player
	return null

func kickoff_spot(player: Dictionary, x: float, z: float, kickoff_team: int) -> Dictionary:
	var team: Dictionary = teams[player["team"]]
	var relative_x_value: float = minf(float(team["dir"]) * x, -0.5)
	x = float(team["dir"]) * relative_x_value
	if player["team"] != kickoff_team:
		var radius: float = float(P.get("arcR", 9.15)) + 0.3
		var distance := Vector2(x, z).length()
		if distance < radius:
			if distance < 0.01:
				x = float(team["dir"]) * -radius
				z = 0.0
			else:
				x *= radius / distance
				z *= radius / distance
	return {"x": x, "z": z}

func setup_kickoff(team_index: int, teleport: bool) -> void:
	var kickoff_direction: float = float(teams[team_index]["dir"])
	restart = {"type": "kickoff", "team": team_index, "x": 0.0, "z": 0.0,
		"tx": -kickoff_direction * 0.35, "tz": 0.0, "face": 0.0 if kickoff_direction > 0.0 else PI,
		"ready": false, "t": time}
	phase = "kickoff"
	goalLock = 0.0
	ball["x"] = 0.0
	ball["z"] = 0.0
	ball["y"] = BALL_RADIUS
	ball["vx"] = 0.0
	ball["vy"] = 0.0
	ball["vz"] = 0.0
	ball["owner"] = null
	ball["inNet"] = false
	ball["spin"] = 0.0
	ball["last"] = null
	ball["lastTeam"] = -1
	intended = null
	offsideSnap = null
	gkHolding = null
	for team: Dictionary in teams:
		for player: Dictionary in team["players"]:
			if player["off"]:
				continue
			var slot: Dictionary = team["slots"][player["slot"]] if player["slot"] < team["slots"].size() else team["slots"][0]
			var x: float = float(slot["x"]) * 0.92
			var z: float = float(slot["z"])
			if x > -1.2:
				x = -1.2 - float((player["slot"] * 37) % 10) * 0.03
			var position := kickoff_spot(player, float(team["dir"]) * x, float(team["dir"]) * z, team_index)
			player["ai"]["tx"] = position["x"]
			player["ai"]["tz"] = position["z"]
			player["ai"]["want"] = null
			player["lock"] = 0.0
			player["down"] = 0.0
			player["pending"] = null
			player["sliding"] = null
			if teleport:
				player["x"] = position["x"]
				player["px"] = position["x"]
				player["z"] = position["z"]
				player["pz"] = position["z"]
				player["vx"] = 0.0
				player["vz"] = 0.0
				player["f"] = 0.0 if team["dir"] > 0 else PI
				player["pf"] = player["f"]
		var forwards: Array[Dictionary] = []
		for player: Dictionary in on_pitch(team["idx"]):
			if not player["gk"]:
				forwards.append(player)
		forwards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return absf(a["x"]) + absf(a["z"]) < absf(b["x"]) + absf(b["z"]))
		if team["idx"] == team_index:
			var taker: Variant = forwards[0] if not forwards.is_empty() else null
			var support: Variant = forwards[1] if forwards.size() > 1 else null
			if taker != null:
				restart["taker"] = taker
				taker["ai"]["tx"] = -float(team["dir"]) * 0.35
				taker["ai"]["tz"] = 0.0
				if teleport:
					taker["x"] = taker["ai"]["tx"]
					taker["z"] = 0.0
			if support != null:
				support["ai"]["tx"] = -float(team["dir"]) * 1.6
				support["ai"]["tz"] = 2.0 if small else 6.0
				if teleport:
					support["x"] = support["ai"]["tx"]
					support["z"] = support["ai"]["tz"]
	ref["x"] = -6.0
	ref["px"] = -6.0
	ref["z"] = -8.0
	ref["pz"] = -8.0
	event("kickoff", {"team": team_index})

func period() -> Variant:
	return periods[pi] if pi < periods.size() else null

func minute_text() -> String:
	var current: Variant = period()
	if current == null:
		return ""
	var period_end: float = float(current["start"] + current["len"])
	if clock > period_end:
		return str(floori(period_end / 60.0)) + "+" + str(maxi(1, ceili((clock - period_end) / 60.0)))
	return str(maxi(1, ceili(clock / 60.0)))

func event(event_type: String, details: Dictionary = {}) -> Dictionary:
	var current: Variant = period()
	var item := {"type": event_type, "t": time, "clock": clock,
		"period": str(current["id"]) if current != null else "", "minute": minute_text()}
	item.merge(details, true)
	events.append(item)
	if events.size() > 600:
		events.pop_front()
	return item

func empty_command() -> Dictionary:
	return {"mx": 0.0, "mz": 0.0, "sprint": false, "pass": false, "shoot": false,
		"cross": false, "through": false, "tackle": false, "press": false, "switch": false,
		"skill": false, "support": false, "shield": false, "gkRush": false, "pause": false, "rs": null}

func add_human(config: Dictionary) -> Dictionary:
	var team_index := 0 if config.get("side") == "home" else 1
	var identifier: String = str(config.get("id", ""))
	var human := {
		"id": identifier, "ti": team_index, "name": config.get("name", identifier), "player": null,
		"cmd": empty_command(), "prev": empty_command(), "hold": {}, "power": 0.0,
		"charging": null, "device": config.get("device", identifier),
		"autoSwitch": config.get("autoSwitch", true), "passAssist": config.get("passAssist", true),
		"shotAssist": config.get("shotAssist", true)
	}
	humans.append(human)
	teams[team_index]["human"].append(identifier)
	pick_player_for(human, true)
	return human

func human(identifier: String) -> Variant:
	for candidate: Dictionary in humans:
		if candidate["id"] == identifier:
			return candidate
	return null

func set_command(identifier: String, command: Dictionary) -> void:
	var player_controller: Variant = human(identifier)
	if player_controller != null:
		player_controller["cmd"] = command

func clear_commands(identifier: String) -> void:
	var player_controller: Variant = human(identifier)
	if player_controller != null:
		player_controller["cmd"] = empty_command()
		player_controller["charging"] = null

func controlled(controller: Dictionary, player: Variant) -> void:
	if controller["player"] == player:
		return
	if player != null and player.get("human") and player["human"] != controller["id"]:
		return
	if controller["player"] != null:
		controller["player"]["human"] = null
	controller["player"] = player
	if player != null:
		player["human"] = controller["id"]
		player["ai"]["want"] = null

func pick_player_for(controller: Dictionary, force: bool, direction_x: float = 0.0, direction_z: float = 0.0) -> void:
	var team_index: int = controller["ti"]
	var own: Variant = ball["owner"] if ball["owner"] != null and ball["owner"]["team"] == team_index else null
	var candidates: Array[Dictionary] = []
	for player: Dictionary in on_pitch(team_index):
		if not player.get("human") or player["human"] == controller["id"]:
			candidates.append(player)
	if candidates.is_empty():
		return
	if own != null and (not own.get("human") or own["human"] == controller["id"]) and not own["gk"]:
		controlled(controller, own)
		return
	var field_players: Array[Dictionary] = []
	for player: Dictionary in candidates:
		if not player["gk"]:
			field_players.append(player)
	if not field_players.is_empty():
		candidates = field_players
	var best: Variant = null
	var best_score := INF
	for player: Dictionary in candidates:
		if player == controller["player"] and not force:
			continue
		var score_value := Vector2(player["x"] - ball["x"], player["z"] - ball["z"]).length()
		if direction_x != 0.0 or direction_z != 0.0:
			var offset := Vector2(player["x"] - ball["x"], player["z"] - ball["z"])
			score_value -= offset.dot(Vector2(direction_x, direction_z)) / maxf(offset.length(), 1.0) * 6.0
		if player["down"] > time:
			score_value += 8.0
		if score_value < best_score:
			best_score = score_value
			best = player
	if best != null:
		controlled(controller, best)

func rec_init() -> void:
	var capacity := roundi(RECORD_SECONDS / DT)
	var ball_buffer := PackedFloat32Array()
	ball_buffer.resize(capacity * 6)
	var time_buffer := PackedFloat64Array()
	time_buffer.resize(capacity)
	var acts: Array = []
	acts.resize(capacity)
	rec = {"N": capacity, "i": 0, "count": 0, "actors": [], "ball": ball_buffer,
		"pos": null, "acts": acts, "time": time_buffer}
