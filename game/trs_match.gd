extends RefCounted
class_name TRSMatch

const DT: float = 1.0 / 60.0
const GRAVITY: float = 9.81
const BALL_RADIUS: float = 0.11
const RECORD_SECONDS: float = 14.0
const STRIKES := ["pass", "shoot", "cross", "through"]
const GOAL_CHOICE_SECONDS := 4.0
const GOAL_CHOICES := {
	"sprint": {"pass": "griddy", "shoot": "siuuu", "cross": "arms_wide", "through": "knee_slide"},
	"support": {"pass": "shush", "shoot": "punch_air"}
}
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
var pendingRestart: Variant = null
var stopT := 0.0
var offsideSnap: Variant = null
var advantage: Variant = null
var pendingCards: Array = []
var ref: Dictionary
var ars: Array[Dictionary] = []
var intended: Variant = null
var goalLock := 0.0
var wall: Variant = null
var lastGoal: Variant = null
var endReason: Variant = null
var done := false
var breakKind: Variant = null
var waitReplay := false
var skip_goal := false
var pensGoalFlag := false
var shootoutWait := 0.0
var highlights: Array = []
var chargeUI: Variant = null
var aimHint: Variant = null
var rec: Dictionary
var ai: Variant = null
var gkHolding: Variant = null
var save: Variant = null
var gkHoldT := 0.0

var _data := TRSData.new()
var _modes := TRSModes.new()
var _physics := TRSPhysics.new()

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
	ai = TRSAI.new(self)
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
		"intent": Vector2.ZERO, "touchT": -1.0, "nextTouchT": 0.0, "touchFoot": -1.0,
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
		# Even a runner stopping on the near edge of the target must clear the circle.
		var radius: float = float(P.arcR) + TRSPhysics.TARGET_TOLERANCE + 0.1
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
		"ready": false, "t": time, "returning": not teleport}
	phase = "kickoff"
	goalLock = 0.0
	ball.frozen = not teleport
	ball.px = 0.0
	ball.pz = 0.0
	ball.py = BALL_RADIUS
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
			player.ai.face = null
			player.ai.speed = "run" if teleport else "sprint"
			player.act = null
			player["lock"] = 0.0
			player["down"] = 0.0
			player["pending"] = null
			player["sliding"] = null
			player["touchCool"] = 0.0
			player["nextTouchT"] = 0.0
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
	if teleport:
		ref["x"] = -6.0
		ref["px"] = -6.0
		ref["z"] = -8.0
		ref["pz"] = -8.0
	_control_restart_taker(restart)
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

func clock_text() -> String:
	if phase == "shootout" or (pens != null and pens.get("active", false)):
		return "PÊNALTIS"
	var current: Variant = period()
	if current == null:
		return "00:00"
	var period_end: float = float(current["start"] + current["len"])
	var seconds := floori(minf(clock, period_end))
	return "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]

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
		controller["player"]["ai"]["want"] = null
		controller["player"]["ai"]["thought"] = false
		if ai != null:
			ai.tactics_time = -INF
	controller["charging"] = null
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

func step() -> void:
	if done:
		return
	steps += 1
	time += DT
	var players := all_players()
	for player: Dictionary in players:
		player["px"] = player["x"]
		player["pz"] = player["z"]
		player["pf"] = player["f"]
	ball["px"] = ball["x"]
	ball["py"] = ball["y"]
	ball["pz"] = ball["z"]
	for official: Dictionary in [ref, ars[0], ars[1]]:
		official["px"] = official["x"]
		official["pz"] = official["z"]
		official["pf"] = official["f"]
	chargeUI = null
	for controller: Dictionary in humans:
		apply_human(controller)
	# Preserve the kickoff spots, including those of the supporting runner and human players.
	if ai != null and not (phase == "kickoff" and restart.returning):
		ai.update(DT)
	phase_step()
	for player: Dictionary in players:
		if not player["off"]:
			_physics.move_player(player, ball, P, time, DT, ball["owner"] == player)
	if phase == "play" or phase == "goal":
		_physics.resolve_bodies(players, time)
	move_officials()
	ball_step()
	if phase == "play":
		if ai != null:
			ai.save_step()
		contacts()
		slide_contacts()
		check_ball()
		if pens == null or not pens.get("active", false):
			update_clock()
			possession()
	elif phase in ["restart", "kickoff", "dead"] and pens == null and not (phase == "kickoff" and restart.returning and not restart.ready):
		update_clock(true)
	_physics.update_fatigue(players, realLen, DT)
	for player: Dictionary in players:
		player["view"]["info"]["energy"] = player["stamina"]
	for controller: Dictionary in humans:
		controller["prev"] = controller["cmd"].duplicate(true)
	rec_frame()

func _kickoff_clear() -> bool:
	for team: Dictionary in teams:
		for player: Dictionary in team.players:
			if player.off or player == restart.taker:
				continue
			if team.dir * player.x > 0.0:
				return false
			if team.idx != restart.team and Vector2(player.x, player.z).length() < P.arcR:
				return false
	return true

func phase_step() -> void:
	var now: float = time
	if phase == "dead":
		if pendingRestart != null and now - stopT > (1.6 if pendingRestart["type"] == "penalty" else 0.7):
			var next_restart: Dictionary = pendingRestart
			begin_restart(next_restart)
			pendingRestart = null
		return
	if phase == "goal":
		if skip_goal or (now - stopT > GOAL_CHOICE_SECONDS + float(opts.get("goalPause", 7.0)) and not waitReplay):
			kickoff_after_goal()
		return
	if phase not in ["restart", "kickoff"]:
		return
	if restart == null:
		return
	if restart.has("throwRelease"):
		if now >= restart.throwRelease:
			take_restart(restart.throwOptions)
		return
	var taker: Variant = restart["taker"]
	if taker == null or taker["off"]:
		assign_taker(restart)
		return
	var distance := Vector2(taker["x"] - restart["tx"], taker["z"] - restart["tz"]).length()
	if not restart["ready"]:
		# Return to centre under the same traction limits; the set-piece timeout would snap a distant runner.
		if restart.get("returning", false):
			var offset := Vector2(restart.tx - taker.x, restart.tz - taker.z)
			var approach := (offset * 5.0).limit_length(8.0)
			taker.ai.want = {"vx": approach.x, "vz": approach.y}
			if distance > 0.07 or not _kickoff_clear():
				return
			taker.ai.want = null
			taker.ai.face = restart.face
		elif distance >= 0.5 and now - restart["t"] <= 4.5:
			return
		else:
			taker["x"] = restart["tx"]
			taker["z"] = restart["tz"]
			taker["f"] = restart.get("face", taker["f"])
		taker["vx"] = 0.0
		taker["vz"] = 0.0
		restart["ready"] = true
		restart["readyT"] = now
		place_ball(restart)
	else:
		taker["ai"]["tx"] = restart["tx"]
		taker["ai"]["tz"] = restart["tz"]
		taker["ai"]["face"] = restart["face"]
		if not restart.get("returning", false):
			taker["f"] = restart["face"]
		if taker["human"] == null and ai != null:
			var delay: float = 2.0 if restart["type"] == "penalty" else 0.9 if restart["type"] == "kickoff" else 0.55 + random_value() * 0.5
			if now - restart["readyT"] > delay:
				ai.take_restart(taker, restart)
		elif taker["human"] != null and now - restart["readyT"] > 25.0 and ai != null:
			ai.take_restart(taker, restart)

func apply_human(controller: Dictionary) -> void:
	var player: Variant = controller["player"]
	var command: Dictionary = controller.get("cmd", empty_command())
	var previous: Dictionary = controller.get("prev", empty_command())
	var now: float = time
	var pressed := func(action: String) -> bool: return bool(command.get(action, false)) and not bool(previous.get(action, false))
	var released := func(action: String) -> bool: return not bool(command.get(action, false)) and bool(previous.get(action, false))
	if phase == "goal":
		if pressed.call("pause"):
			skip_goal = true
		if ai != null and ai.cel != null and controller.ti == ai.cel.team:
			for modifier: String in GOAL_CHOICES:
				if command.get(modifier, false):
					for button: String in GOAL_CHOICES[modifier]:
						if pressed.call(button):
							ai.choose_celebration(GOAL_CHOICES[modifier][button])
		if player != null and time - stopT < GOAL_CHOICE_SECONDS:
			var move := Vector2(command.get("mx", 0.0), command.get("mz", 0.0)).limit_length() * 5.0
			player.ai.want = {"vx": move.x, "vz": move.y}
		return
	if phase in ["break", "fulltime", "dead"]:
		if player != null:
			player["ai"]["want"] = null
		return
	if player == null or player["off"]:
		pick_player_for(controller, true)
		return
	var input := Vector2(command.get("mx", 0.0), command.get("mz", 0.0)).limit_length()
	var direction_x := input.x
	var direction_z := input.y
	var magnitude := input.length()
	var has_ball: bool = ball["owner"] == player
	var speeds: Dictionary = _physics.player_speeds(player["a"], player["stamina"])
	var aim := input if magnitude > 0.2 else Vector2.ZERO
	if controller.charging != null:
		if not aim.is_zero_approx():
			controller.charging.aim = aim
		else:
			aim = controller.charging.aim
	if pressed.call("switch") and not has_ball:
		pick_player_for(controller, false, direction_x if magnitude > 0.3 else 0.0, direction_z if magnitude > 0.3 else 0.0)
		return
	if phase in ["restart", "kickoff"] and restart != null and restart["taker"] == player:
		var restart_type: String = restart["type"]
		# Read the press before phase_step marks a newly arrived taker ready.
		for action: String in STRIKES:
			if pressed.call(action):
				controller.charging = {"k": action, "t0": now, "aim": aim}
		if not restart["ready"]:
			player["ai"]["want"] = null
			if controller.charging != null and released.call(controller.charging.k):
				controller.charging = null
			return
		player["ai"]["want"] = {"vx": 0.0, "vz": 0.0}
		var charge: Variant = controller.get("charging")
		if charge != null and released.call(charge["k"]):
			var kick := {"dirx": aim.x, "dirz": aim.y, "power": clampf(now - charge.t0, 0.0, 1.0)}
			match charge.k:
				"pass":
					kick.kind = "ground"
					kick.assist = controller.passAssist
				"shoot":
					kick.kind = "shot" if restart_type == "freekick" else "long"
					kick.placed = command.get("skill", false)
				"cross":
					kick.kind = "cross" if restart_type == "corner" else "long"
					kick.long = true
					kick.low = command.get("skill", false)
				"through":
					kick.kind = "through"
			take_restart(kick)
			controller["charging"] = null
		if restart_type in ["penalty", "freekick"]:
			aimHint = {"x": direction_x, "z": direction_z}
		return
	if phase != "play":
		player.ai.want = null if phase == "kickoff" and restart.returning else {"vx": direction_x * speeds.run, "vz": direction_z * speeds.run}
		return
	var incoming := ball_incoming(player)
	var top_speed: float = speeds.walk if command.get("walk", false) else speeds.sprint if command.get("sprint", false) else speeds.run
	var want := input * top_speed
	if command.get("shield", false) and has_ball:
		want = want.limit_length(2.2)
	if magnitude < 0.08 and ai != null and incoming:
		var intercept_point: Dictionary = ai.intercept(player)
		var offset := Vector2(intercept_point["x"] - player["x"], intercept_point["z"] - player["z"])
		if offset.length() > 0.3:
			want = offset.normalized() * minf(float(speeds["run"]), offset.length() * 3.0)
	var carrier: Variant = ball["owner"]
	if not has_ball and command.get("press", false) and carrier != null and carrier["team"] != player["team"]:
		var own_goal: float = own_goal_x(player["team"])
		var angle := atan2(-carrier["z"], own_goal - carrier["x"])
		var target := Vector2(carrier["x"] + cos(angle) * 1.25, carrier["z"] + sin(angle) * 1.25)
		var offset := target - Vector2(player["x"], player["z"])
		var maximum_speed: float = speeds["sprint"] if command.get("sprint", false) else speeds["run"]
		want = offset.normalized() * minf(maximum_speed, offset.length() * 3.0)
		player["ai"]["face"] = atan2(carrier["z"] - player["z"], carrier["x"] - player["x"])
	else:
		player["ai"]["face"] = null
	player["ai"]["want"] = {"vx": want.x, "vz": want.y}
	if command.get("shield", false) and has_ball:
		shield_player(player)
	if (pressed.call("gkRush") or pressed.call("through")) and not incoming and not has_ball and not (carrier != null and carrier["team"] == player["team"]):
		var keeper_player: Variant = goalkeeper(player["team"])
		if keeper_player != null and keeper_player["human"] == null:
			keeper_player["ai"]["rushUntil"] = now + 1.6
	if pressed.call("support") and ai != null:
		ai.call_support(player, has_ball)
	var queued: Variant = controller.get("tapShot")
	if queued != null and (queued.player != player or not has_ball):
		controller.erase("tapShot")
		queued = null
	if has_ball and controller.device.begins_with("pad-") and pressed.call("pass"):
		var charging: Variant = controller.get("charging")
		if (queued != null and now < queued.until) or (charging != null and charging.k in ["shoot", "cross"]):
			if dribble_skill(player, "fakeshot", direction_x, direction_z):
				controller.erase("tapShot")
				controller.charging = null
				return
	if queued != null and (now >= queued.until or pressed.call("shoot")):
		controller.erase("tapShot")
		if now < queued.until:
			queued.options.low = true
		shoot_ball(player, queued.options)
		return
	if has_ball or incoming:
		for action: String in STRIKES:
			if pressed.call(action):
				if command.get("skill", false) and has_ball:
					var skill_name := "nutmeg" if action == "pass" else "fakeshot" if action == "shoot" else "sombrero" if action == "cross" else "rainbow"
					dribble_skill(player, skill_name, direction_x, direction_z)
					controller["skillUsed"] = now
					controller["charging"] = null
					return
				controller.charging = {"k": action, "t0": now, "aim": aim, "shotModifier": command.get("shotModifier", "")}
		if has_ball and pressed.call("skill"):
			controller.skillPress = now
			controller.skillFacing = player.f
		if has_ball and released.call("skill") and now - float(controller.get("skillUsed", -1.0)) > 0.3 and now - float(controller.get("skillPress", -1.0)) < 0.35:
			var skill_name := "stepover" if player["sp"] > 2.5 else "bodyfeint"
			if magnitude > 0.3:
				var relative_direction: float = _angle_difference(atan2(direction_z, direction_x), controller.skillFacing)
				if absf(relative_direction) < 0.5:
					skill_name = "burst"
				elif absf(relative_direction) > 2.4:
					skill_name = "drag"
				elif absf(relative_direction) > 1.6:
					skill_name = "turn"
				else:
					skill_name = "elastico" if player["a"]["dribbling"] > 0.75 and player["sp"] > 3.0 else "cut"
			dribble_skill(player, skill_name, direction_x, direction_z)
		var right_stick: Variant = command.get("rs")
		var previous_right: Variant = controller.get("rsPrev")
		if right_stick != null and has_ball and Vector2(right_stick["x"], right_stick["z"]).length() > 0.75 and (previous_right == null or Vector2(previous_right["x"], previous_right["z"]).length() < 0.4):
			var relative_stick: float = _angle_difference(atan2(right_stick["z"], right_stick["x"]), player["f"])
			var right_skill := "burst" if absf(relative_stick) < 0.6 else "drag" if absf(relative_stick) > 2.5 else "stepover" if player["a"]["dribbling"] > 0.7 else "cut"
			dribble_skill(player, right_skill, right_stick["x"], right_stick["z"])
		controller["rsPrev"] = right_stick
		var charge: Variant = controller.get("charging")
		if charge == null:
			return
		var action: String = charge.k
		var modifier: String = command.get("shotModifier", "")
		if action == "shoot" and not modifier.is_empty():
			charge.shotModifier = modifier
		var power := clampf((now - charge.t0) / (0.70 if action == "shoot" else 0.55), 0.0, 1.0)
		if released.call(action):
			controller["charging"] = null
			var options := {"dirx": aim.x, "dirz": aim.y, "power": power, "assist": controller.shotAssist if action == "shoot" else controller.passAssist}
			var shot_kind: String = charge.shotModifier
			if shot_kind.is_empty():
				shot_kind = "placed" if command.get("skill", false) else "chip" if command.get("shield", false) else "shot"
			if not has_ball:
				if action == "shoot":
					options["shotKind"] = shot_kind
				var pending_kind := "shot" if action == "shoot" else action
				options["kind"] = pending_kind
				options["t"] = now
				player["pending"] = options
				return
			if action == "pass":
				pass_ball(player, options.merged({"kind": "ground", "oneTwo": command.get("support", false)}, true))
			elif action == "through":
				pass_ball(player, options.merged({"kind": "through"}, true))
			elif action == "cross":
				var is_wide: bool = absf(player["z"]) > P["W"] * 0.45 and relative_x(player["team"], player["x"]) > P["L"] * 0.35
				pass_ball(player, options.merged({"kind": "cross" if is_wide else "lob", "low": command.get("skill", false)}, true))
			else:
				options["kind"] = shot_kind
				if shot_kind != "chip" and controller.device.begins_with("pad-"):
					controller.tapShot = {"player": player, "options": options, "until": now + 0.14}
				else:
					shoot_ball(player, options)
		else:
			chargeUI = {"k": action, "v": power, "side": controller.ti}
	else:
		controller["charging"] = null
		if pressed.call("tackle") or pressed.call("cross"):
			tackle_player(player)
		if pressed.call("shoot"):
			slide_player(player)
		if pressed.call("pass") and player["team"] == ball["lastTeam"] and ball["owner"] == null:
			player["pending"] = {"kind": "pass", "t": now, "dirx": direction_x, "dirz": direction_z, "power": 0.5, "assist": true}


func ball_incoming(player: Dictionary) -> bool:
	return intended != null and intended.get("to") == player and ball["owner"] == null

func ball_step() -> void:
	ball["cross"] = null
	if ball["frozen"]:
		return
	var owner: Variant = ball["owner"]
	if owner != null:
		var previous_touch: float = owner.touchT
		_physics.dribble_ball(ball, owner, time, phase, gkHolding == owner, DT)
		if gkHolding == owner:
			ball["heading"] = owner["f"]
			return
		if owner.touchT != previous_touch:
			set_last(owner)
			fx_add("touch", {"power": owner.sp / 10.0})
	_physics.step_free_ball(ball, P, DT)

func move_officials() -> void:
	var ball_x: float = ball["x"]
	var ball_z: float = ball["z"]
	var target_x: float = clampf(ball_x - 3.2 * signf(ball_x if ball_x != 0.0 else 1.0), -P["L"] + 8.0, P["L"] - 8.0)
	var target_z: float = clampf(ball_z * 0.5 - 5.0 * signf(ball_z if ball_z != 0.0 else 1.0) + (-6.0 if ball_z > 0.0 else 6.0), -P["W"] + 4.0, P["W"] - 4.0)
	_go_to(ref, target_x, target_z, 6.0 if phase == "play" else 4.0)
	for index in range(2):
		var assistant: Dictionary = ars[index]
		var half: float = -1.0 if index == 0 else 1.0
		var line := offside_line(half)
		var assistant_target: float = clampf(line, -P["L"] if half < 0.0 else 0.0, 0.0 if half < 0.0 else P["L"])
		_go_to(assistant, assistant_target, assistant["z"], 6.5)
	for official: Dictionary in [ref, ars[0], ars[1]]:
		official["f"] = atan2(official["vz"], official["vx"]) if official["sp"] > 0.5 else atan2(ball_z - official["z"], ball_x - official["x"])
		var action: Variant = official.get("act")
		if action != null and time > action["t1"]:
			official["act"] = null

func offside_line(half: float) -> float:
	var defending_team := 1 if teams[0]["dir"] == half else 0
	var positions: Array[float] = []
	for defender: Dictionary in on_pitch(defending_team):
		positions.append(defender["x"] * half)
	positions.sort()
	positions.reverse()
	var second_last: float = positions[1] if positions.size() > 1 else 0.0
	return half * maxf(maxf(second_last, ball["x"] * half), 0.0)

func _go_to(official: Dictionary, target_x: float, target_z: float, maximum_speed: float) -> void:
	var dx: float = target_x - official["x"]
	var dz: float = target_z - official["z"]
	var distance := Vector2(dx, dz).length()
	var speed := 0.0 if distance < 0.4 else minf(maximum_speed, distance * 1.5)
	var wanted_x: float = dx / distance * speed if distance > 0.0 else 0.0
	var wanted_z: float = dz / distance * speed if distance > 0.0 else 0.0
	var blend := minf(1.0, DT * 3.0)
	official["vx"] += (wanted_x - official["vx"]) * blend
	official["vz"] += (wanted_z - official["vz"]) * blend
	official["x"] += official["vx"] * DT
	official["z"] += official["vz"] * DT
	official["sp"] = Vector2(official["vx"], official["vz"]).length()
	official["dist"] += official["sp"] * DT

func possession() -> void:
	var team_index: int = ball["owner"]["team"] if ball["owner"] != null else ball["lastTeam"]
	if team_index >= 0:
		stats[team_index]["poss"] += DT
	if gkHolding != null and ball["owner"] == gkHolding and time - gkHoldT > 6.0 and ai != null:
		ai.gk_distribute(gkHolding, true)

func slide_contacts() -> void:
	if gkHolding != null:
		return
	for player: Dictionary in all_players():
		var sliding: Variant = player.get("sliding")
		if sliding == null or sliding["hit"]:
			continue
		if time - sliding["t0"] > 0.7:
			player["sliding"] = null
			continue
		if time - sliding["t0"] < 0.08:
			continue
		var foot_x: float = player["x"] + cos(player["f"]) * 0.7
		var foot_z: float = player["z"] + sin(player["f"]) * 0.7
		var ball_distance := Vector2(ball["x"] - foot_x, ball["z"] - foot_z).length()
		var carrier: Variant = ball["owner"]
		var opponent_carrier: Variant = carrier if carrier != null and carrier["team"] != player["team"] else null
		var victim: Variant = opponent_carrier if opponent_carrier != null else nearest_opponent_within(player, 1.05)
		if ball_distance < 0.95 and ball["y"] < 0.6:
			sliding["hit"] = true
			if victim != null and Vector2(victim["x"] - foot_x, victim["z"] - foot_z).length() < 0.5 and random_value() < 0.25 + player["a"]["aggression"] * 0.2:
				foul(player, victim, {"kind": "slide", "sev": 0.5 + player["a"]["aggression"] * 0.3})
				return
			stats[player["team"]]["tackleOk"] += 1
			kick_loose(player, 6.0 + random_value() * 4.0, true)
			if opponent_carrier != null:
				opponent_carrier["lock"] = time + 0.5
				opponent_carrier["act"] = {"clip": "fall_slide", "t0": time, "t1": time + 1.1, "p": {}}
				opponent_carrier["down"] = time + 0.9
			return
		if victim != null and Vector2(victim["x"] - foot_x, victim["z"] - foot_z).length() < 0.55:
			sliding["hit"] = true
			var from_behind: bool = absf(_angle_difference(atan2(player["z"] - victim["z"], player["x"] - victim["x"]), victim["f"])) > 2.2
			foul(player, victim, {"kind": "slide", "sev": 0.7 + (0.35 if from_behind else 0.0) + player["a"]["aggression"] * 0.25})
			return

func check_ball() -> void:
	var length: float = P["L"]
	var width: float = P["W"]
	if pens != null and pens.get("active", false):
		var crossing: Dictionary = ball["cross"] if ball["cross"] != null else ball
		if absf(ball["x"]) > length + BALL_RADIUS and absf(crossing["z"]) < P["goalHalfW"] and crossing["y"] < P["goalH"] and not pensGoalFlag:
			pensGoalFlag = true
			ball["inNet"] = true
			fx_add("goal", {"side": teams[(pens["first"] + pens["next"]) % 2]["side"], "at": [ball["x"], ball["y"], ball["z"]]})
			fx_add("net", {"at": [ball["x"], ball["y"], ball["z"]]})
		return
	if advantage != null and time - advantage["t"] > 3.5:
		advantage = null
	if absf(ball["z"]) > width + BALL_RADIUS and absf(ball["x"]) <= length + BALL_RADIUS:
		var team_index := 0 if ball["lastTeam"] < 0 else opponent(ball["lastTeam"])
		stop_play({"type": "throw", "team": team_index, "x": clampf(ball["x"], -length + 0.5, length - 0.5), "z": signf(ball["z"]) * width, "reason": "Lateral (com os pés)" if kickIn else "Lateral"})
		return
	if absf(ball["x"]) <= length + BALL_RADIUS:
		return
	var end_sign := signf(ball["x"])
	var defending_team: int = 1 if teams[0]["dir"] == end_sign else 0
	var crossing: Dictionary = ball["cross"] if ball["cross"] != null else ball
	if absf(crossing["z"]) < P["goalHalfW"] and crossing["y"] < P["goalH"]:
		if not goalLock:
			score_goal(opponent(defending_team))
		return
	if ball["lastTeam"] == defending_team:
		stop_play({"type": "corner", "team": opponent(defending_team), "x": end_sign * length, "z": signf(ball["z"]) * width, "reason": "Escanteio"})
	else:
		stop_play({"type": "goalkick", "team": defending_team, "x": end_sign * (length - P.get("sixDepth", 5.5)), "z": signf(ball["z"] if ball["z"] != 0.0 else 1.0) * P.get("sixHalfW", 9.16) * 0.6, "reason": "Tiro de meta"})
	var last_kick: Variant = ball["lastKick"]
	if last_kick != null and last_kick.get("shot", false) and time - last_kick["t"] < 3.0:
		event("miss", {"team": last_kick["team"], "pid": last_kick["by"]})

func score_goal(team_index: int) -> void:
	ball["inNet"] = true
	score[team_index] += 1
	stats[team_index]["goals"] += 1
	var last_player: Variant = ball["last"]
	var own_goal: bool = last_player != null and last_player["team"] != team_index
	var scorer: Variant = last_player
	var assist: Variant = null
	if not own_goal and last_player != null:
		var previous_pass: Variant = last_player.get("lastPassFrom")
		if previous_pass != null and previous_pass["team"] == team_index and time - float(last_player.get("lastPassT", 0.0)) < 12.0:
			assist = previous_pass
	if scorer != null and not own_goal:
		scorer["st"]["goals"] += 1
		scorer["st"]["onT"] += 1
		stats[team_index]["onTarget"] += 1
	if assist != null:
		assist["st"]["assists"] += 1
	var score_event := event("goal", {"team": team_index, "pid": scorer["id"] if scorer != null else null, "own": own_goal, "assist": assist["id"] if assist != null else null, "score": score.duplicate()})
	lastGoal = {"team": team_index, "scorer": scorer, "own": own_goal, "assist": assist, "t": time, "ev": score_event, "x": ball["x"]}
	fx_add("goal", {"side": teams[team_index]["side"], "at": [ball["x"], ball["y"], ball["z"]]})
	fx_add("net", {"at": [ball["x"], ball["y"], ball["z"]]})
	fx_add("whistle")
	phase = "goal"
	stopT = time
	skip_goal = false
	for controller: Dictionary in humans:
		controller.charging = null
	ball["owner"] = null
	intended = null
	offsideSnap = null
	advantage = null
	pendingCards.clear()
	highlights.append({"type": "goal", "t": time, "ev": score_event})
	if ai != null:
		ai.celebrate(team_index, scorer if scorer != null and not own_goal else null)
	stoppage += 45.0

func rec_actors() -> Array:
	var key_parts: PackedStringArray = []
	for team: Dictionary in teams:
		var player_ids := PackedStringArray()
		for player: Dictionary in team["players"]:
			player_ids.append(str(player["id"]))
		key_parts.append(",".join(player_ids))
	var key := "|".join(key_parts)
	if rec.get("listKey") != key:
		var actors: Array = teams[0]["players"].duplicate()
		actors.append_array(teams[1]["players"])
		actors.append(ref)
		actors.append_array(ars)
		rec["actors"] = actors
		rec["listKey"] = key
		var positions := PackedFloat32Array()
		positions.resize(int(rec["N"]) * actors.size() * 5)
		rec["pos"] = positions
		rec["count"] = 0
	return rec["actors"]

func rec_frame() -> void:
	var actors := rec_actors()
	var index: int = rec["i"]
	var count: int = actors.size()
	var positions: PackedFloat32Array = rec["pos"]
	var actions: Array = []
	for actor_index in range(count):
		var actor: Dictionary = actors[actor_index]
		var offset := (index * count + actor_index) * 5
		positions[offset] = actor["x"]
		positions[offset + 1] = actor["z"]
		positions[offset + 2] = actor["f"]
		positions[offset + 3] = -1.0 if actor["off"] else actor["sp"]
		positions[offset + 4] = actor["dist"]
		actions.append(actor["act"])
	rec["pos"] = positions
	var ball_offset := index * 6
	rec["ball"][ball_offset] = ball["x"]
	rec["ball"][ball_offset + 1] = ball["y"]
	rec["ball"][ball_offset + 2] = ball["z"]
	rec["ball"][ball_offset + 3] = ball["heading"]
	rec["ball"][ball_offset + 4] = ball["roll"]
	rec["ball"][ball_offset + 5] = 0.0
	rec["acts"][index] = actions
	rec["time"][index] = time
	rec["i"] = (index + 1) % int(rec["N"])
	rec["count"] = mini(int(rec["N"]), int(rec["count"]) + 1)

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

func random_value() -> float:
	return rng.next_float()

func gaussian_value() -> float:
	return rng.gaussian()

func set_last(player: Dictionary) -> void:
	ball["last"] = player
	ball["lastTeam"] = player["team"]
	ball["lastTouchT"] = time

func nearest(team_index: int, x: float, z: float, exclude: Variant = null) -> Variant:
	var best: Variant = null
	var best_distance := INF
	for player: Dictionary in on_pitch(team_index):
		if player == exclude:
			continue
		var distance := Vector2(player["x"] - x, player["z"] - z).length()
		if distance < best_distance:
			best_distance = distance
			best = player
	return {"p": best, "d": best_distance} if best != null else null

func pressure_on(player: Dictionary) -> float:
	var rival: Variant = nearest(opponent(player["team"]), player["x"], player["z"])
	return clampf(1.0 - (float(rival["d"]) - 0.8) / 5.0, 0.0, 1.0) if rival != null else 0.0

func _execution_multiplier(player: Dictionary) -> float:
	if player.get("human") != null:
		return 1.0
	return float(diff[teams[player["team"]]["side"]]["exec"])

func _pass_time(kind: String, distance: float) -> float:
	return _physics.pass_time(kind, distance)

func _project_segment(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> Dictionary:
	var dx := bx - ax
	var dz := bz - az
	var length_squared := dx * dx + dz * dz
	var u := clampf(((px - ax) * dx + (pz - az) * dz) / (length_squared if length_squared != 0.0 else 1.0), 0.0, 1.0)
	var cx := ax + dx * u
	var cz := az + dz * u
	return {"u": u, "d": Vector2(px - cx, pz - cz).length()}

func _lane_risk(player: Dictionary, tx: float, tz: float, kind: String) -> float:
	var distance := Vector2(tx - player["x"], tz - player["z"]).length()
	var ground := kind == "ground" or kind == "through"
	var ground_pass: Dictionary = _physics.ground_pass(kind, distance) if ground else {}
	var flight_time: float = float(ground_pass["T"]) if ground else _physics.loft_time(kind, distance)
	var risk := 0.0
	for rival: Dictionary in on_pitch(opponent(player["team"])):
		var projection := _project_segment(rival["x"], rival["z"], player["x"], player["z"], tx, tz)
		if not ground and float(projection["u"]) < 0.82:
			continue
		var ball_time: float = (_physics.roll_time_to(float(ground_pass["v0"]), distance * float(projection["u"])) if ground else flight_time * float(projection["u"])) * 1.15
		var reach := 1.6 if rival["gk"] else 0.9
		var player_time: float = maxf(0.0, float(projection["d"]) - reach) / 6.8 + (0.15 if rival["gk"] else 0.25)
		var local_risk := clampf((ball_time - player_time) * 2.2 + 0.25, 0.0, 1.0)
		if float(rival["beaten"]) > time:
			local_risk *= 0.3
		risk = maxf(risk, local_risk)
	var nearest_rival: Variant = nearest(opponent(player["team"]), tx, tz)
	if nearest_rival != null and float(nearest_rival["d"]) < 2.5:
		risk = minf(1.0, risk + 0.18)
	return risk

func pass_target(player: Dictionary, direction: float, kind: String, assist: bool = true, power: Variant = null, wide: bool = false) -> Dictionary:
	var best: Variant = null
	var best_score := -INF
	var b := ball
	for teammate: Dictionary in on_pitch(player["team"]):
		if teammate == player:
			continue
		var dx: float = float(teammate["x"]) - b["x"]
		var dz: float = float(teammate["z"]) - b["z"]
		var distance := Vector2(dx, dz).length()
		if distance < 3.0:
			continue
		var angle := absf(_angle_difference(atan2(dz, dx), direction)) * (0.25 if wide else 1.0)
		if angle > (1.05 if assist else 0.45):
			continue
		var wanted_distance: float
		if kind == "through":
			wanted_distance = 24.0
		elif kind == "cross" or kind == "long" or kind == "lob":
			wanted_distance = 30.0
		elif power != null:
			wanted_distance = 8.0 + float(power) * 30.0
		else:
			wanted_distance = 14.0
		var free_space: Variant = nearest(opponent(player["team"]), teammate["x"], teammate["z"])
		var aim_weight := 28.0 if player.human != null and not wide else 16.0
		var score_value := -angle * aim_weight - absf(distance - wanted_distance) * 0.35 + (minf(float(free_space["d"]), 6.0) if free_space != null else 6.0) * 1.1 - (14.0 if teammate["gk"] else 0.0)
		score_value -= _lane_risk(player, teammate["x"], teammate["z"], kind) * 12.0
		if kind == "cross":
			score_value += 14.0 if in_box(teams[player["team"]]["dir"], teammate["x"], teammate["z"]) else -8.0
		if score_value > best_score:
			best_score = score_value
			best = teammate
	if best == null and assist and not wide and (phase != "play" or restart != null):
		return pass_target(player, direction, kind, assist, power, true)
	if best != null and assist:
		var lead: Dictionary = lead_point(player, best, kind) if kind == "through" else {"x": best["x"] + best["vx"] * 0.35, "z": best["z"] + best["vz"] * 0.35}
		return {"to": best, "x": lead["x"], "z": lead["z"]}
	var strength := clampf(float(power), 0.0, 1.0) if power != null else (0.4 if kind == "ground" else 0.5)
	var fallback_distance := lerpf(5.0, 38.0, strength) if kind == "ground" else lerpf(10.0, 38.0, strength) if kind == "through" else lerpf(18.0, 48.0, strength)
	return {"to": null, "x": b["x"] + cos(direction) * fallback_distance, "z": b["z"] + sin(direction) * fallback_distance}

func lead_point(player: Dictionary, receiver: Dictionary, kind: String) -> Dictionary:
	var direction: float = teams[receiver["team"]]["dir"]
	var distance := Vector2(receiver["x"] - ball["x"], receiver["z"] - ball["z"]).length()
	var flight_time := _pass_time(kind, distance)
	for _iteration: int in range(2):
		flight_time = _pass_time(kind, Vector2(receiver["x"] + receiver["vx"] * flight_time * 0.6 - ball["x"], receiver["z"] + receiver["vz"] * flight_time * 0.6 - ball["z"]).length())
	var lead_x: float = receiver["x"] + receiver["vx"] * flight_time * 0.6 + (direction * minf(7.0, 2.5 + receiver["a"]["pace"] * 5.0) * (0.5 if small else 1.0) if kind == "through" else 0.0)
	var lead_z: float = receiver["z"] + receiver["vz"] * flight_time * 0.6
	var limit: float = float(P["L"]) - (2.5 if small else 7.5)
	if direction * lead_x > limit:
		lead_x = direction * limit
	return {"x": clampf(lead_x, -P["L"] + 1.0, P["L"] - 1.0), "z": clampf(lead_z, -P["W"] + 1.5, P["W"] - 1.5)}

func in_box(end_sign: float, x: float, z: float) -> bool:
	return end_sign * x > P["L"] - P["boxDepth"] and absf(z) < P["boxHalfW"] and end_sign * x <= P["L"] + 0.3

func _angle_difference(a: float, b: float) -> float:
	return fposmod(a - b + PI * 3.0, TAU) - PI

func snap_offside(player: Dictionary, exempt: bool = false) -> void:
	if not offsideOn or exempt:
		offsideSnap = null
		return
	var direction: float = teams[player["team"]]["dir"]
	var defenders: Array[float] = []
	for defender: Dictionary in on_pitch(opponent(player["team"])):
		defenders.append(float(defender["x"]) * direction)
	defenders.sort()
	defenders.reverse()
	var second_last := defenders[1] if defenders.size() > 1 else -1e9
	var line := maxf(second_last, float(ball["x"]) * direction)
	var ids: Dictionary = {}
	for teammate: Dictionary in on_pitch(player["team"]):
		if teammate == player:
			continue
		var relative_position: float = float(teammate["x"]) * direction
		if relative_position > 0.0 and relative_position > line + 0.15:
			ids[teammate["id"]] = true
	offsideSnap = {"team": player["team"], "ids": ids, "from": player, "t": time, "x": ball["x"]} if not ids.is_empty() else null

func fx_add(effect_type: String, details: Dictionary = {}) -> void:
	var effect := {"type": effect_type, "t": time}
	effect.merge(details, true)
	fx.append(effect)
	if fx.size() > 80:
		fx.pop_front()

func _can_strike(player: Dictionary, options: Dictionary) -> bool:
	if player.off or player.down > time:
		return false
	if phase == "play" and restart != null and restart.ready and restart.taker == player and options.get("set", false):
		return true
	if ball.frozen or (ball.owner != player and not (ball.owner == null and options.get("first", false))):
		return false
	var offset := Vector2(ball.x - player.x, ball.z - player.z)
	return gkHolding == player or (ball.y <= 1.1 and offset.length_squared() <= TRSPhysics.FOOT_REACH * TRSPhysics.FOOT_REACH)

func pass_ball(player: Dictionary, options: Dictionary) -> bool:
	var now := time
	var y_from_hands := false
	if not _can_strike(player, options):
		return false
	var target_x: float = float(options["x"]) if options.has("x") else 0.0
	var target_z: float = float(options["z"]) if options.has("z") else 0.0
	var receiver: Variant = options.get("to")
	var kind: String = str(options.get("kind", "ground"))
	if receiver != null and (kind == "through" or not options.has("x")):
		var lead := lead_point(player, receiver, kind)
		target_x = lead["x"]
		target_z = lead["z"]
	elif not options.has("x"):
		var direction := atan2(float(options.get("dirz", 0.0)), float(options.get("dirx", 0.0))) if float(options.get("dirx", 0.0)) != 0.0 or float(options.get("dirz", 0.0)) != 0.0 else float(player["f"])
		var target := pass_target(player, direction, kind, options.get("assist", true), options.get("power"))
		receiver = target["to"]
		target_x = target["x"]
		target_z = target["z"]
	if gkHolding == player:
		gkHolding = null
		y_from_hands = true
	var distance := maxf(1.0, Vector2(target_x - ball["x"], target_z - ball["z"]).length())
	var pressure := pressure_on(player)
	var execution := _execution_multiplier(player)
	var body_angle := absf(_angle_difference(atan2(target_z - ball["z"], target_x - ball["x"]), player["f"]))
	var skill: float = (player["a"]["passing"] * 0.6 + player["a"]["vision"] * 0.1 + 0.3 * player["a"]["dribbling"]) if kind == "cross" else player["a"]["passing"] * 0.75 + player["a"]["vision"] * 0.25
	var error := ((1.0 - skill) * 0.085 + pressure * 0.05 + clampf(body_angle - 0.6, 0.0, 2.0) * 0.03 + (0.035 if options.get("first", false) else 0.0) + (0.02 if distance > 35.0 else 0.0)) * execution
	if player.human != null:
		error *= 0.55
	if options.get("throwIn", false):
		error *= 0.5
	var angle_initial := atan2(target_z - ball["z"], target_x - ball["x"]) + gaussian_value() * error
	var length_error := 1.0 + gaussian_value() * error * 0.9
	var horizontal_speed: float
	var vertical_speed := 0.0
	var angle := angle_initial
	var start_height: float = 2.0 if options.get("throwIn", false) else 1.2 if y_from_hands and kind == "ground" else ball.y if options.get("first", false) else BALL_RADIUS
	var spin := (gaussian_value() * 1.2 + float(options.get("curl", 0.0))) if kind == "cross" else 0.0
	if kind == "ground" or kind == "through":
		var firm: float = lerpf(0.6, 1.4, clampf(options.power, 0.0, 1.0)) if options.has("power") and not options.get("assistPower", false) else 1.0
		if player.human != null and receiver != null:
			# Assisted taps select a nearby runner, not a ball that dies halfway there.
			firm = maxf(firm, 0.96)
		horizontal_speed = minf(28.0, float(_physics.ground_pass(kind, distance * length_error, firm)["v0"]))
	else:
		var flight_time := _physics.loft_time(kind, distance)
		if options.has("power") and not options.get("assistPower", false):
			flight_time *= lerpf(1.15, 0.85, clampf(options.power, 0.0, 1.0))
		var loft := _physics.loft_for(ball["x"], start_height, ball["z"],
			ball["x"] + cos(angle_initial) * distance * length_error,
			ball["z"] + sin(angle_initial) * distance * length_error, flight_time, spin)
		horizontal_speed = loft["vh"]
		vertical_speed = loft["vy"]
		angle += _angle_difference(float(loft["ang"]), angle_initial)
		if kind == "cross" and options.get("low", false):
			vertical_speed *= 0.45
			horizontal_speed *= 1.12
	if options.get("throwIn", false):
		horizontal_speed = minf(horizontal_speed, 17.0 if options.get("long", false) else 13.0)
	ball["owner"] = null
	ball["y"] = start_height
	ball["vx"] = cos(angle) * horizontal_speed
	ball["vz"] = sin(angle) * horizontal_speed
	ball["vy"] = vertical_speed
	ball["spin"] = spin
	ball["topspin"] = 0.0
	set_last(player)
	ball["lastKick"] = {"by": player["id"], "team": player["team"], "t": now, "kind": kind}
	player["touchCool"] = now + 0.28
	player["lock"] = now + (0.6 if options.get("throwIn", false) else 0.22)
	var clip: String = "throw_in" if options.get("throwIn", false) else "pass_first" if options.get("first", false) else "cross" if kind == "cross" else "pass_long" if kind == "long" or kind == "lob" else "pass"
	player["act"] = {"clip": clip, "t0": now, "t1": now + (0.9 if options.get("throwIn", false) else 0.55), "p": _strike_contact(player)}
	stats[player["team"]]["passes"] += 1
	player["st"]["passes"] += 1
	var key_pass: bool = receiver != null and relative_x(player["team"], target_z) > 0.0 and relative_x(player["team"], target_x) > P["L"] * 0.55
	intended = {"from": player, "to": receiver, "team": player["team"], "t": now, "kind": kind, "x": target_x, "z": target_z, "key": key_pass}
	if receiver != null:
		receiver["ai"]["recvT"] = now
		receiver["ai"]["recvX"] = target_x
		receiver["ai"]["recvZ"] = target_z
	snap_offside(player, options.get("throwIn", false) or options.get("set") == "corner" or options.get("set") == "goalkick")
	fx_add("kick", {"power": horizontal_speed / 28.0})
	for controller: Dictionary in humans:
		if controller["player"] == player and receiver != null and receiver["human"] == null:
			controlled(controller, receiver)
	if options.get("oneTwo", false) and receiver != null:
		receiver["ai"]["oneTwo"] = {"back": player, "t": now}
	return true

func expected_goals(player: Dictionary, x: float, z: float) -> float:
	var distance := Vector2(goal_x(player["team"]) - x, z).length()
	var goal_width: float = P["goalHalfW"]
	var angle_top := atan2(goal_width - z, absf(goal_x(player["team"]) - x))
	var angle_bottom := atan2(-goal_width - z, absf(goal_x(player["team"]) - x))
	var angle := absf(angle_top - angle_bottom)
	var scale := 2.2 if small else 1.0
	return clampf(1.0 / (1.0 + exp(-(-1.35 - 0.095 * distance * scale + 2.2 * angle))), 0.01, 0.85)

func shoot_ball(player: Dictionary, options: Dictionary) -> bool:
	var now := time
	if not _can_strike(player, options):
		return false
	var team_index: int = player["team"]
	var target_goal := goal_x(team_index)
	var goal_direction := signf(target_goal)
	var kind: String = "shot" if options.get("kind", "shot") == "shot" else str(options.get("kind", "shot"))
	var power := clampf(float(options.get("power", 0.7)), 0.0, 1.0)
	var rival_goalkeeper: Variant = goalkeeper(opponent(team_index))
	var stick := Vector2(options.get("dirx", 0.0), options.get("dirz", 0.0))
	var side: float
	if absf(stick.y) > 0.25:
		side = signf(stick.y)
	elif rival_goalkeeper != null:
		var lateral: float = rival_goalkeeper.z - ball.z * (0.15 if stick.is_zero_approx() else 0.2)
		side = -1.0 if lateral > 0.0 or lateral == 0.0 and not stick.is_zero_approx() else 1.0
	else:
		side = -1.0 if ball.z > 0.0 and stick.is_zero_approx() else 1.0
	var aim_z := side * float(P["goalHalfW"]) * (0.5 + 0.32 * (float(player["a"]["finishing"]) * 0.6 + float(player["a"]["composure"]) * 0.4))
	var low: bool = kind == "low" or (kind != "chip" and options.get("low", false))
	var aim_y := 0.25 if low else float(P["goalH"]) * 0.75 if kind == "chip" else float(P["goalH"]) * 0.55 if kind == "placed" else float(P["goalH"]) * (0.25 + power * 0.42)
	if not stick.is_zero_approx() and not options.get("set", false):
		aim_z = clampf(stick.y, -1.0, 1.0) * float(P.goalHalfW) * 0.88
		side = signf(stick.y)
	if not options.get("assist", false) and options.get("manualAim") is Dictionary:
		aim_z = clampf(float(options["manualAim"].get("z", aim_z)), -float(P["goalHalfW"]) - 1.0, float(P["goalHalfW"]) + 1.0)
	var target_x := target_goal + goal_direction * 0.3
	var distance := Vector2(target_x - ball["x"], aim_z - ball["z"]).length()
	var execution := _execution_multiplier(player)
	var pressure := pressure_on(player)
	var finishing: float = player["a"]["finishing"] * 0.7 + player["a"]["composure"] * 0.3
	var body_angle := absf(_angle_difference(atan2(aim_z - ball["z"], target_x - ball["x"]), player["f"]))
	var speed: float
	var flight_time: float
	if kind == "chip":
		flight_time = clampf(0.9 + distance / 30.0, 1.0, 1.6) * lerpf(1.15, 0.85, power)
		speed = minf(19.0, distance / flight_time)
	elif kind == "placed":
		speed = 14.0 + power * 8.0
	elif kind == "low":
		speed = 15.0 + power * 10.0
	elif kind == "power":
		speed = 21.0 + power * 13.0
	else:
		speed = 15.0 + power * 14.0 * (0.8 + 0.2 * float(player["a"]["strength"]))
	var error := ((1.0 - finishing) * 0.13 + 0.038 + pressure * 0.07 + clampf(body_angle - 0.7, 0.0, 2.0) * 0.05 + (0.035 if options.get("first", false) else 0.0) + (0.05 if float(ball["y"]) > 0.5 else 0.0) + distance * 0.0016 + (-0.01 if kind == "placed" else 0.0)) * execution
	if not options.get("set", false):
		error *= 0.31 if player.human != null else 0.48
	var vertical_error := error * 1.05 + maxf(0.0, power - 0.8) * 0.38 * (1.2 - finishing)
	var manual: bool = not options.get("assist", true) and not stick.is_zero_approx() and not options.has("manualAim")
	var angle := (stick.angle() if manual else atan2(aim_z - ball["z"], target_x - ball["x"])) + gaussian_value() * error
	if kind != "chip":
		flight_time = distance / speed
	var target_y := aim_y + gaussian_value() * vertical_error * distance * 0.9
	var top_spin := -2.0 if kind == "chip" else 0.0 if kind == "low" else 0.8 if kind == "placed" else 2.6 * power
	var effective_gravity := GRAVITY + top_spin * speed / TRSPhysics.SPIN_REFERENCE_SPEED * (1.0 - 0.3 * minf(flight_time, 1.5))
	var vertical_speed := (target_y - float(ball["y"])) / flight_time + effective_gravity * flight_time / 2.0
	if low:
		vertical_speed = minf(vertical_speed, 1.5)
	elif kind in ["shot", "power"] and not options.get("set", false) and ball.y < 0.35:
		vertical_speed = minf(vertical_speed, lerpf(1.9, 4.8, power))
	ball["owner"] = null
	gkHolding = null
	ball["vx"] = cos(angle) * speed
	ball["vz"] = sin(angle) * speed
	ball["vy"] = vertical_speed
	ball["spin"] = -side * goal_direction * (2.4 + float(player["a"]["dribbling"]) * 1.5) * (1.0 if random_value() < 0.5 else 0.6) if kind == "placed" else side * goal_direction * 3.0 if kind == "flair" else gaussian_value() * 0.6
	ball["topspin"] = top_spin
	set_last(player)
	var shot_xg := expected_goals(player, ball["x"], ball["z"])
	ball["lastKick"] = {"by": player["id"], "team": team_index, "t": now, "kind": "shot", "shot": true, "xg": shot_xg}
	player["touchCool"] = now + 0.35
	player["lock"] = now + 0.32
	var clip: String = "volley" if options.get("first", false) and float(ball["y"]) > 0.45 else "shot_first" if options.get("first", false) else "chip" if kind == "chip" else "shot_placed" if kind == "placed" else "shot_low" if low else "shot_power"
	player["act"] = {"clip": clip, "t0": now, "t1": now + 0.75, "p": _strike_contact(player)}
	stats[team_index]["shots"] += 1
	player["st"]["shots"] += 1
	stats[team_index]["xg"] += shot_xg
	intended = null
	snap_offside(player)
	fx_add("kick", {"power": minf(1.0, speed / 30.0), "shot": true})
	event("shot", {"team": team_index, "pid": player["id"], "xg": shot_xg})
	if rival_goalkeeper != null:
		rival_goalkeeper["ai"]["shotT"] = now
		rival_goalkeeper["ai"]["planned"] = false
	return true

func _strike_contact(player: Dictionary) -> Dictionary:
	var offset := Vector2(ball.x - player.x, ball.z - player.z)
	var lateral := Vector2.from_angle(player.f).cross(offset)
	var foot: String = player.data.get("foot", "R")
	if absf(lateral) > 0.16:
		foot = "R" if lateral > 0.0 else "L"
	return {"foot": foot, "contact": offset}

func gain_ball(player: Dictionary, how: String) -> void:
	var previous_team: int = ball["lastTeam"]
	var previous_player: Variant = ball["last"]
	ball["owner"] = player
	_physics.first_touch(ball, player, time)
	player.ai.gotT = time
	set_last(player)
	ball["inNet"] = false
	fx_add("tackle" if how == "tackle" else "touch")
	if intended != null:
		var pass_intent: Dictionary = intended
		if pass_intent["team"] == player["team"] and previous_player != null and previous_player["team"] == player["team"] and previous_player != player:
			stats[player["team"]]["passOk"] += 1
			previous_player["st"]["passOk"] += 1
			if pass_intent.get("key", false):
				previous_player["st"]["keyPasses"] += 1
			player["lastPassFrom"] = previous_player
			player["lastPassT"] = time
		elif pass_intent["team"] != player["team"]:
			player["st"]["inter"] += 1
		intended = null
	if how == "receive" or how == "duel":
		player["act"] = {"clip": "chest_control" if float(ball["y"]) > 0.6 else "receive", "t0": time, "t1": time + 0.45, "p": {"foot": "L" if player.touchFoot < 0 else "R"}}
	if previous_team != player["team"] and previous_team >= 0:
		event("turnover", {"team": player["team"], "pid": player["id"]})
	if advantage != null and player["team"] != advantage["offTeam"] and time - float(advantage["t"]) < 2.0:
		advantage["kept"] = true
	for controller: Dictionary in humans:
		if controller["ti"] != player["team"] or not controller["autoSwitch"] or player["human"] != null or player["gk"]:
			continue
		var other_controller: Variant = null
		for candidate: Dictionary in humans:
			if candidate != controller and candidate["ti"] == controller["ti"]:
				other_controller = candidate
				break
		if other_controller == null or other_controller["player"] != player:
			controlled(controller, player)
		break

func _reaction_time(player: Dictionary) -> float:
	return 0.1 + (1.0 - player["a"]["gkReflexes"]) * 0.1 if player["gk"] else 0.12 + (1.0 - player["a"]["agility"]) * 0.12

func in_own_box(player: Dictionary, x: float, z: float) -> bool:
	return in_box(-float(teams[player["team"]]["dir"]), x, z)

func contacts() -> void:
	if gkHolding != null:
		return
	var carrier: Variant = ball.owner
	var best: Variant = null
	var best_distance := INF
	var shot_live: bool = ball["lastKick"] != null and ball["lastKick"].get("shot", false) and time - float(ball["lastKick"]["t"]) < 2.2 and ball["lastTeam"] == ball["lastKick"]["team"]
	var pass_intent: Variant = intended
	for player: Dictionary in all_players():
		if player["off"] or player["down"] > time or player["touchCool"] > time:
			continue
		if carrier != null and carrier.team == player.team:
			continue
		var offset := Vector2(ball.x - player.x, ball.z - player.z)
		var keeper_reach: bool = player.gk and in_own_box(player, ball.x, ball.z) and ball.lastTeam != player.team
		if not keeper_reach and offset.length_squared() > TRSPhysics.FOOT_REACH * TRSPhysics.FOOT_REACH:
			continue
		if carrier != null and not keeper_reach:
			var exposed := Vector2(ball.x - carrier.x, ball.z - carrier.z).length()
			var reach := 0.3 if carrier.get("shield", 0.0) > time else 0.46
			if offset.length() > minf(reach, exposed - 0.08):
				continue
		var kick: Variant = ball["lastKick"]
		if kick != null and not kick.get("shot", false) and player["id"] != kick["by"] and (pass_intent == null or pass_intent.get("to") != player) and time - float(kick["t"]) < _reaction_time(player) and not (Vector2(ball["x"] - player["x"], ball["z"] - player["z"]).length() < TRSPhysics.BODY_RADIUS + BALL_RADIUS and ball["y"] < 1.9):
			continue
		if player["gk"] and shot_live and ball["lastKick"]["team"] != player["team"] and not (save != null and save.get("gk") == player and save.get("ok", false)):
			continue
		var action: Variant = player["act"]
		if player["lock"] > time and not (action != null and action.get("clip") == "slide"):
			continue
		var distance := (offset - Vector2.from_angle(player.f) * 0.23).length()
		var reach: float = 0.55 + player.a.agility * 0.25 + (0.55 if keeper_reach else 0.0)
		var pending: Variant = player["pending"]
		var aerial_action: bool = pending != null and ["header", "shot", "pass", "cross", "volley", "bicycle"].has(pending.get("kind"))
		var max_height: float = 2.35 if keeper_reach else 2.3 if aerial_action else 0.95
		if distance < reach and ball["y"] < max_height and distance < best_distance:
			best_distance = distance
			best = player
	if best != null:
		if carrier != null:
			carrier.touchCool = time + 0.22
			ball.owner = null
		touch_ball(best)
	elif carrier == null and ball.y < 1.65:
		_deflect_loose_ball()

func _deflect_loose_ball() -> void:
	var velocity := Vector2(ball.vx, ball.vz)
	if velocity.length_squared() < 4.0:
		return
	var radius := TRSPhysics.BODY_RADIUS + BALL_RADIUS
	var contact: Dictionary
	var normal := Vector2.ZERO
	var nearest_distance := radius * radius
	for player: Dictionary in all_players():
		if player.off or player.gk or player.down > time or player.touchCool > time:
			continue
		var offset := Vector2(ball.x - player.x, ball.z - player.z)
		var distance := offset.length_squared()
		if distance < nearest_distance:
			var relative := velocity - Vector2(player.vx, player.vz)
			var axis := offset.normalized() if distance > 0.000001 else -relative.normalized()
			if relative.dot(axis) < 0.0:
				contact = player
				normal = axis
				nearest_distance = distance
	if contact.is_empty():
		return
	var relative := velocity - Vector2(contact.vx, contact.vz)
	var bounced := velocity - normal * relative.dot(normal) * 1.35
	ball.vx = bounced.x
	ball.vz = bounced.y
	contact.touchCool = time + 0.12
	intended = null
	set_last(contact)

func touch_ball(player: Dictionary) -> void:
	var relative_velocity := Vector3(ball["vx"] - player["vx"], ball["vy"], ball["vz"] - player["vz"]).length()
	if offsideSnap != null and offsideOn:
		var snapshot: Dictionary = offsideSnap
		if player["team"] == snapshot["team"] and snapshot["ids"].has(player["id"]) and player != snapshot["from"]:
			call_offside(player)
			return
		offsideSnap = null
	if player["pending"] != null and time - float(player["pending"]["t"]) < 1.1:
		var pending: Dictionary = player["pending"]
		player["pending"] = null
		var kind: String = str(pending.get("kind", ""))
		if kind == "header" or (ball["y"] > 1.1 and ["shot", "pass", "cross"].has(kind)):
			header_ball(player, pending)
			return
		if kind == "shot":
			shoot_ball(player, pending.merged({"first": true, "kind": pending.get("shotKind", "shot")}, true))
			return
		if ["pass", "through", "cross", "lob"].has(kind):
			var pass_options := pending.duplicate(true)
			pass_options["kind"] = "through" if kind == "through" else "cross" if kind == "cross" else "lob" if kind == "lob" else "ground"
			pass_options["first"] = true
			pass_ball(player, pass_options)
			return
	if player["gk"] and in_own_box(player, ball["x"], ball["z"]) and ball["lastTeam"] != player["team"]:
		var hard_shot: bool = relative_velocity > 17.0 + player["a"]["gkReflexes"] * 9.0
		if not hard_shot or random_value() < 0.35 + 0.4 * player["a"]["gkReflexes"]:
			gk_catch(player)
		else:
			parry(player)
		return
	if ball["y"] > 1.15 and not player["gk"]:
		if ai != null and player["human"] == null:
			ai.header_decision(player)
		else:
			header_ball(player, {"kind": "header", "power": 0.6, "dirx": 0.0, "dirz": 0.0})
		return
	var control_limit: float = 8.0 + player["a"]["ballControl"] * 12.0
	if relative_velocity > control_limit and random_value() < clampf((relative_velocity - control_limit) / 10.0, 0.0, 0.85):
		var scale := 0.35 + random_value() * 0.3
		ball["vx"] = (ball["vx"] * -0.25 + player["vx"] * 0.6 + (random_value() - 0.5) * 4.0) * (scale + 0.5)
		ball["vz"] = (ball["vz"] * -0.25 + player["vz"] * 0.6 + (random_value() - 0.5) * 4.0) * (scale + 0.5)
		ball["vy"] = maxf(0.0, ball["vy"] * -0.2) + random_value() * 1.2
		set_last(player)
		player["touchCool"] = time + 0.3
		fx_add("touch")
		return
	gain_ball(player, "receive" if relative_velocity > 6.0 else "touch")

func header_ball(player: Dictionary, options: Dictionary) -> void:
	if ball.frozen or ball.owner != null or ball.y > 2.3 or Vector2(ball.x - player.x, ball.z - player.z).length_squared() > TRSPhysics.FOOT_REACH * TRSPhysics.FOOT_REACH:
		return
	var team_index: int = player["team"]
	var target_goal := goal_x(team_index)
	var direction := signf(target_goal)
	var goal_distance := Vector2(target_goal - ball["x"], ball["z"]).length()
	var shoot_header: bool = goal_distance < (12.0 if small else 20.0) and relative_x(team_index, ball["x"]) > 0.0
	var heading_quality: float = player["a"]["heading"] * 0.7 + player["a"]["jumping"] * 0.3
	var execution := _execution_multiplier(player)
	var angle: float
	var speed: float
	var vertical_speed: float
	if shoot_header or options.get("kind") == "shot":
		var rival_goalkeeper: Variant = goalkeeper(opponent(team_index))
		var side := -1.0 if rival_goalkeeper != null and float(rival_goalkeeper["z"]) > float(ball["z"]) * 0.1 else 1.0
		var aim_z: float = side * (float(P["goalHalfW"]) - 0.5)
		angle = atan2(aim_z - ball["z"], target_goal - ball["x"]) + gaussian_value() * ((1.0 - heading_quality) * 0.12 + 0.04) * execution
		speed = 9.0 + heading_quality * 8.0
		var flight_time := goal_distance / speed
		vertical_speed = (0.6 - ball["y"]) / flight_time + GRAVITY * flight_time / 2.0 + gaussian_value() * 0.8
		stats[team_index]["shots"] += 1
		player["st"]["shots"] += 1
		var shot_xg := expected_goals(player, ball["x"], ball["z"]) * 0.7
		ball["lastKick"] = {"by": player["id"], "team": team_index, "t": time, "kind": "shot", "shot": true, "header": true, "xg": shot_xg}
		stats[team_index]["xg"] += shot_xg
		event("shot", {"team": team_index, "pid": player["id"], "header": true})
	else:
		var direction_x: float = float(options.get("dirx", 0.0))
		var direction_z: float = float(options.get("dirz", 0.0))
		var target: Dictionary = pass_target(player, atan2(direction_z, direction_x) if direction_x != 0.0 or direction_z != 0.0 else atan2(-ball["z"] * 0.3, teams[team_index]["dir"]), "lob", true)
		angle = atan2(target["z"] - ball["z"], target["x"] - ball["x"]) + gaussian_value() * ((1.0 - heading_quality) * 0.2 + 0.06)
		speed = 7.0 + heading_quality * 6.0
		vertical_speed = 2.5
		ball["lastKick"] = {"by": player["id"], "team": team_index, "t": time, "kind": "header"}
		intended = {"from": player, "to": target["to"], "team": team_index, "t": time, "kind": "header"}
	ball["owner"] = null
	ball["vx"] = cos(angle) * speed
	ball["vz"] = sin(angle) * speed
	ball["vy"] = vertical_speed
	ball["spin"] = 0.0
	ball["topspin"] = 0.0
	set_last(player)
	player["touchCool"] = time + 0.4
	player["lock"] = time + 0.45
	player["act"] = {"clip": "jump_header" if ball["y"] > 1.9 else "header", "t0": time - 0.15, "t1": time + 0.75, "p": {}}
	fx_add("header")
	snap_offside(player)

func gk_catch(player: Dictionary) -> void:
	ball["owner"] = player
	ball["vx"] = 0.0
	ball["vy"] = 0.0
	ball["vz"] = 0.0
	ball["spin"] = 0.0
	ball["topspin"] = 0.0
	set_last(player)
	gkHolding = player
	gkHoldT = time
	intended = null
	offsideSnap = null
	var kick: Variant = ball["lastKick"]
	if kick != null and kick.get("shot", false) and kick["team"] != player["team"] and time - float(kick["t"]) < 2.2:
		stats[player["team"]]["saves"] += 1
		player["st"]["saves"] += 1
		stats[opponent(player["team"])]["onTarget"] += 1
		var shooter: Variant = by_id(str(kick["by"]))
		if shooter != null:
			shooter["st"]["onT"] += 1
		event("save", {"team": player["team"], "pid": player["id"], "catch": true})
		fx_add("save")
	if player["act"] == null or not str(player["act"]["clip"]).begins_with("gk_"):
		player["act"] = {"clip": "gk_catch", "t0": time, "t1": time + 0.7, "p": {}}
	player["lock"] = time + 0.5
	for controller: Dictionary in humans:
		if controller["ti"] == player["team"] and controller["player"] != player:
			controlled(controller, player)

func parry(player: Dictionary) -> void:
	var side := signf(float(ball["z"]) - float(player["z"]))
	if side == 0.0:
		side = -1.0 if random_value() < 0.5 else 1.0
	var wide := random_value() < 0.55
	ball["vx"] = ball["vx"] * (0.25 + random_value() * 0.2) if wide else -ball["vx"] * (0.15 + random_value() * 0.15)
	ball["vz"] = side * (6.0 + random_value() * 7.0 if wide else 3.0 + random_value() * 5.0)
	ball["vy"] = absf(ball["vy"]) * 0.3 + 1.5 + random_value() * 3.0
	ball["owner"] = null
	ball["spin"] = 0.0
	ball["topspin"] = 0.0
	set_last(player)
	player["touchCool"] = time + 0.4
	var kick: Variant = ball["lastKick"]
	if kick != null and kick.get("shot", false) and kick["team"] != player["team"] and time - float(kick["t"]) < 2.2:
		stats[player["team"]]["saves"] += 1
		player["st"]["saves"] += 1
		stats[opponent(player["team"])]["onTarget"] += 1
		var shooter: Variant = by_id(str(kick["by"]))
		if shooter != null:
			shooter["st"]["onT"] += 1
		event("save", {"team": player["team"], "pid": player["id"]})
		fx_add("save")
	intended = null

func by_id(identifier: String) -> Variant:
	for player: Dictionary in all_players():
		if player["id"] == identifier:
			return player
	for team: Dictionary in teams:
		for substitute: Dictionary in team["bench"]:
			if substitute.get("p") != null and substitute["p"]["id"] == identifier:
				return substitute["p"]
	return null

func call_offside(player: Dictionary) -> void:
	var team_index: int = player["team"]
	offsideSnap = null
	stats[team_index]["offsides"] += 1
	event("offside", {"team": team_index, "pid": player["id"]})
	fx_add("whistle")
	var assistant: Dictionary = ars[0] if signf(player["x"]) == signf(ars[0]["x"]) else ars[1]
	assistant["act"] = {"clip": "flag_up", "t0": time, "t1": time + 2.0, "p": {}}
	stop_play({"type": "freekick", "team": opponent(team_index), "x": player["x"], "z": player["z"], "indirect": true, "reason": "Impedimento"})

func stop_play(restart_info: Dictionary) -> void:
	fx_add("whistle")
	ref["act"] = {"clip": "point_spot" if restart_info["type"] == "penalty" else "whistle", "t0": time, "t1": time + 1.2, "p": {}}
	phase = "dead"
	stopT = time
	pendingRestart = restart_info
	ball["owner"] = null
	intended = null
	offsideSnap = null
	gkHolding = null
	advantage = null
	if restart_info["type"] == "corner":
		stats[restart_info["team"]]["corners"] += 1
	if restart_info["type"] == "throw":
		stats[restart_info["team"]]["throwins"] += 1
	if restart_info.get("reason"):
		event("stop", {"type": restart_info["type"], "team": restart_info["team"], "reason": restart_info["reason"]})
	for pending: Dictionary in pendingCards:
		give_card(pending["p"], str(pending["card"]))
	pendingCards.clear()

func foul(offender: Dictionary, victim: Dictionary, options: Dictionary) -> void:
	var team_index: int = offender["team"]
	stats[team_index]["fouls"] += 1
	offender["st"]["fouls"] += 1
	victim["down"] = time + 1.1
	victim["lock"] = time + 1.1
	victim["act"] = {"clip": "fall_slide" if options.get("kind") == "slide" else "fall_trip", "t0": time, "t1": time + 1.4, "p": {}}
	victim["emos"].append({"e": "pain", "t0": time, "t1": time + 1.5, "k": 1.0})
	var x: float = victim["x"]
	var z: float = victim["z"]
	var penalty: bool = in_box(-float(teams[team_index]["dir"]), x, z)
	var severity := float(options.get("sev", 0.0))
	if severity == 0.0:
		severity = 0.3
	var red_card := false
	var yellow_card := false
	var roll := random_value()
	var dogso: bool = relative_x(victim["team"], x) > P["L"] * 0.55 and not penalty
	if dogso:
		var defenders_ahead := 0
		for defender: Dictionary in on_pitch(team_index):
			if relative_x(victim["team"], defender["x"]) > relative_x(victim["team"], x):
				defenders_ahead += 1
		dogso = defenders_ahead <= 1
	if severity > 1.05 and roll < 0.6 or dogso and roll < 0.55:
		red_card = true
	elif roll < clampf((severity - 0.4) * 0.85, 0.0, 0.85):
		yellow_card = true
	event("foul", {"team": team_index, "pid": offender["id"], "vid": victim["id"], "pen": penalty})
	var ball_owner: Variant = ball["owner"]
	var keeps_advantage: bool = not penalty and ball_owner != null and ball_owner["team"] == victim["team"] and ball_owner != victim and relative_x(victim["team"], ball["x"]) > -5.0 and not red_card and not yellow_card
	if keeps_advantage:
		advantage = {"t": time, "offTeam": team_index, "x": x, "z": z}
		ref["act"] = {"clip": "advantage", "t0": time, "t1": time + 1.4, "p": {}}
		event("advantage", {"team": victim["team"]})
		return
	if red_card:
		pendingCards.append({"p": offender, "card": "red"})
	elif yellow_card:
		pendingCards.append({"p": offender, "card": "yellow"})
	if penalty:
		stop_play({"type": "penalty", "team": victim["team"], "reason": "Pênalti"})
	else:
		stop_play({"type": "freekick", "team": victim["team"], "x": x, "z": z, "direct": true, "reason": "Falta"})

func give_card(player: Dictionary, initial_color: String) -> void:
	var color := initial_color
	var team_index: int = player["team"]
	var second_yellow := false
	if color == "yellow":
		player["yellow"] += 1
		stats[team_index]["yellow"] += 1
		if player["yellow"] >= 2:
			color = "red"
			second_yellow = true
	if color == "red":
		player["red"] = true
		stats[team_index]["red"] += 1
	ref["act"] = {"clip": "show_card", "t0": time, "t1": time + 1.8, "p": {"color": color}}
	fx_add("card", {"color": color})
	event("card", {"team": team_index, "pid": player["id"], "color": color, "second": second_yellow})
	if color != "red":
		return
	player["off"] = true
	if player["human"] != null:
		var controller: Variant = human(str(player["human"]))
		player["human"] = null
		if controller != null:
			controller["player"] = null
			pick_player_for(controller, true)
	player["x"] = clampf(player["x"], -P["L"], P["L"])
	teams[team_index]["sentOff"] += 1
	if ai != null:
		ai.reshape(team_index)

func tackle_player(player: Dictionary) -> bool:
	if gkHolding != null or player["tackleCool"] > time or player["down"] > time or player["lock"] > time:
		return false
	var distance := Vector2(ball["x"] - player["x"], ball["z"] - player["z"]).length()
	var carrier: Variant = ball["owner"]
	player["tackleCool"] = time + 0.55
	player["act"] = {"clip": "tackle", "t0": time, "t1": time + 0.55, "p": {}}
	player["lock"] = time + 0.32
	stats[player["team"]]["tackles"] += 1
	player["st"]["tackles"] += 1
	var foot := Vector2(player.x, player.z) + Vector2.from_angle(player.f) * 0.46
	if ball.y > 0.65 or foot.distance_to(Vector2(ball.x, ball.z)) > 0.77:
		player["lock"] = time + 0.55
		return true
	if carrier == null or carrier["team"] == player["team"]:
		if distance < 1.2:
			kick_loose(player, 4.0)
		return true
	var from_behind := absf(_angle_difference(atan2(player["z"] - carrier["z"], player["x"] - carrier["x"]), carrier["f"])) > 2.2
	var difficulty: Dictionary = diff[teams[player["team"]]["side"]]
	var probability: float = 0.5 + (float(player["a"]["tackling"]) * 0.65 + float(player["a"]["marking"]) * 0.15 - float(carrier["a"]["dribbling"]) * 0.45 - float(carrier["a"]["ballControl"]) * 0.3) * 0.9
	probability -= 0.22 if float(carrier.get("shield", 0.0)) > time else 0.0
	probability -= 0.06 if carrier["sp"] > 5.5 else 0.0
	probability += 0.1 if distance < 1.0 else 0.0
	probability = clampf(probability * (1.0 if player["human"] != null else difficulty["tackleSkill"]), 0.08, 0.88)
	var roll := random_value()
	if from_behind and roll < 0.22 + player["a"]["aggression"] * 0.15:
		foul(player, carrier, {"kind": "tackle", "sev": 0.45 + player["a"]["aggression"] * 0.3})
		return true
	if roll < probability:
		carrier["beaten"] = 0.0
		stats[player["team"]]["tackleOk"] += 1
		if distance <= TRSPhysics.FOOT_REACH and random_value() < 0.55:
			gain_ball(player, "tackle")
		else:
			kick_loose(player, 4.5)
		carrier["lock"] = time + 0.35
		carrier["act"] = {"clip": "stumble", "t0": time, "t1": time + 0.6, "p": {}}
		return true
	if roll < probability + 0.05 + player["a"]["aggression"] * 0.05:
		foul(player, carrier, {"kind": "tackle", "sev": 0.25 + player["a"]["aggression"] * 0.25})
		return true
	player["lock"] = time + 0.65
	player["beaten"] = time + 0.8
	player["act"] = {"clip": "beaten", "t0": time, "t1": time + 0.7, "p": {}}
	return true

func kick_loose(player: Dictionary, speed: float, sliding: bool = false) -> void:
	var angle: float = float(player["f"]) + gaussian_value() * 0.7
	ball["owner"] = null
	ball["vx"] = cos(angle) * speed
	ball["vz"] = sin(angle) * speed
	ball["vy"] = 0.5 if sliding else 0.8 + random_value()
	ball["spin"] = 0.0
	ball["topspin"] = 0.0
	set_last(player)
	player["touchCool"] = time + 0.25
	intended = null
	fx_add("tackle")

func slide_player(player: Dictionary) -> bool:
	if player["down"] > time or player["lock"] > time or player["tackleCool"] > time:
		return false
	var speed := maxf(float(player["sp"]), 4.5) + 1.2
	player["vx"] = cos(player["f"]) * speed
	player["vz"] = sin(player["f"]) * speed
	player["lock"] = time + 0.85
	player["down"] = time + 1.35
	player["tackleCool"] = time + 1.6
	player["act"] = {"clip": "slide", "t0": time, "t1": time + 1.2, "p": {}}
	player["sliding"] = {"t0": time, "hit": false}
	stats[player["team"]]["tackles"] += 1
	player["st"]["tackles"] += 1
	return true

func resolve_slide_contacts() -> void:
	slide_contacts()

func nearest_opponent_within(player: Dictionary, radius: float) -> Variant:
	var nearest_player: Variant = null
	var nearest_distance := radius
	for opponent: Dictionary in teams[1 - player["team"]]["players"]:
		if opponent["off"]:
			continue
		var distance := Vector2(opponent["x"] - player["x"], opponent["z"] - player["z"]).length()
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_player = opponent
	return nearest_player

func shield_player(player: Dictionary) -> void:
	player["shield"] = time + 0.35

func dribble_skill(player: Dictionary, skill_name: String, direction_x: float, direction_z: float) -> bool:
	if gkHolding != null or not _can_strike(player, {}) or player["lock"] > time or float(player.get("skillCool", 0.0)) > time:
		return false
	var definitions: Dictionary = {
		"cut": ["skill_direction", 0.45, 0.15],
		"stepover": ["skill_stepover", 0.60, 0.35],
		"bodyfeint": ["skill_bodyFeint", 0.55, 0.2],
		"turn": ["skill_turn", 0.75, 0.3],
		"elastico": ["skill_elastico", 0.6, 0.55],
		"nutmeg": ["skill_nutmeg", 0.6, 0.5],
		"sombrero": ["skill_sombrero", 0.8, 0.6],
		"rainbow": ["skill_rainbow", 0.9, 0.65],
		"drag": ["skill_drag", 0.5, 0.15],
		"burst": ["skill_speed", 0.45, 0.25],
		"short": ["skill_short", 0.45, 0.1],
		"fakeshot": ["skill_shotFeint", 0.6, 0.3],
	}
	var definition: Array = definitions.get(skill_name, definitions["short"])
	var duration := float(definition[1])
	player["act"] = {"clip": definition[0], "t0": time, "t1": time + duration, "p": {}}
	player["skillCool"] = time + duration + 0.15
	var opponent_info: Variant = nearest(opponent(player["team"]), player["x"], player["z"])
	var close_opponent: bool = opponent_info != null and opponent_info["d"] < 3.2
	var opponent_player: Variant = opponent_info["p"] if opponent_info != null else null
	var skill_score := float(player["a"]["dribbling"]) * 0.6 + float(player["a"]["ballControl"]) * 0.25 + float(player["a"]["agility"]) * 0.15
	var success_chance := 0.55 + skill_score * 0.55 - float(definition[2]) * 0.6
	if close_opponent:
		var defender_to_ball := Vector2(ball.x - opponent_player.x, ball.z - opponent_player.z).normalized()
		var facing_ball := Vector2.from_angle(opponent_player.f).dot(defender_to_ball)
		var extra_resistance := 0.0 if skill_name in ["nutmeg", "sombrero", "rainbow"] else 0.22 * maxf(0.0, facing_ball)
		success_chance -= float(opponent_player["a"]["marking"]) * (0.25 + extra_resistance)
	else:
		success_chance += 0.25
	var success := random_value() < clampf(success_chance, 0.08, 0.95)
	var angle: float = float(player["f"]) if direction_x == 0.0 and direction_z == 0.0 else atan2(direction_z, direction_x)
	match skill_name:
		"cut", "drag", "turn", "burst", "short", "fakeshot":
			var move_angle: float = angle
			if skill_name == "drag":
				move_angle = player["f"] + PI
			elif skill_name == "turn":
				var turn_direction := signf(_angle_difference(angle, player["f"]))
				if turn_direction == 0.0:
					turn_direction = 1.0
				move_angle = player["f"] + PI * 0.85 * turn_direction
			var speed := maxf(float(player["sp"]), 5.0) + 1.6 if skill_name == "burst" else maxf(2.2, float(player["sp"]) * 0.6)
			if skill_name == "fakeshot" and direction_x == 0.0 and direction_z == 0.0:
				speed = 0.0
			player.act.p.drive = Vector2.from_angle(move_angle) * speed
		"nutmeg", "sombrero", "rainbow":
			var speed := 7.0 if skill_name == "nutmeg" else 6.0
			ball["owner"] = null
			ball["vx"] = cos(player["f"]) * speed
			ball["vz"] = sin(player["f"]) * speed
			ball["vy"] = 0.0 if skill_name == "nutmeg" else 4.6 if skill_name == "rainbow" else 4.1
			set_last(player)
			player["touchCool"] = time + 0.25
			if success and close_opponent:
				opponent_player["beaten"] = time + 1.1
				opponent_player["lock"] = time + 0.55
				opponent_player["act"] = {"clip": "beaten_nutmeg" if skill_name == "nutmeg" else "beaten", "t0": time, "t1": time + 0.8, "p": {}}
				player["st"]["dribbles"] += 1
				event("skill", {"team": player["team"], "pid": player["id"], "name": skill_name})
			elif close_opponent:
				ball["vx"] *= 0.2
				ball["vz"] *= 0.2
				ball["vy"] *= 0.3
			return true
	if close_opponent:
		if success:
			opponent_player["beaten"] = time + (0.8 if skill_name in ["stepover", "elastico", "bodyfeint"] else 0.55)
			opponent_player["lock"] = maxf(opponent_player["lock"], time + 0.35)
			opponent_player["vx"] += cos(player["f"] + PI / 2.0) * 2.0
			opponent_player["vz"] += sin(player["f"] + PI / 2.0) * 2.0
			player["st"]["dribbles"] += 1
			event("skill", {"team": player["team"], "pid": player["id"], "name": skill_name})
		elif random_value() < 0.35 + player["a"]["tackling"] * 0.3:
			kick_loose(player, 3.2)
	if skill_name == "fakeshot" and close_opponent and success:
		opponent_player["lock"] = time + 0.6
		opponent_player["act"] = {"clip": "block", "t0": time, "t1": time + 0.6, "p": {}}
	return true

func gk_distribute(player: Dictionary, options: Dictionary) -> bool:
	if not _can_strike(player, options):
		return false
	if options.get("kind") == "throw":
		var throw_options: Dictionary = options.duplicate()
		throw_options["kind"] = "ground"
		throw_options["throwIn"] = false
		throw_options["set"] = "gk"
		var throw_succeeded := pass_ball(player, throw_options)
		player["act"] = {"clip": "gk_throw", "t0": time, "t1": time + 0.8, "p": {}}
		return throw_succeeded
	ball["y"] = BALL_RADIUS
	var kick_options: Dictionary = options.duplicate()
	kick_options["kind"] = str(options.get("kind", "long"))
	return pass_ball(player, kick_options)

func plan_save(goalkeeper_player: Dictionary, successful: bool, delay: float, target_offset: float) -> void:
	save = {
		"gk": goalkeeper_player,
		"ok": successful,
		"t": time + delay,
		"dz": target_offset,
		"k": ball["lastKick"], "done": false,
		"catch": successful and random_value() < 0.35
	}

func begin_restart(restart_info: Dictionary) -> void:
	var pitch_length: float = P["L"]
	var pitch_width: float = P["W"]
	var team: Dictionary = teams[restart_info["team"]]
	var direction: float = team["dir"]
	phase = "restart"
	restart_info["t"] = time
	restart_info["ready"] = false
	match restart_info["type"]:
		"throw":
			restart_info["tx"] = restart_info["x"]
			restart_info["tz"] = signf(restart_info["z"]) * (pitch_width + 0.35)
			restart_info["face"] = atan2(-signf(restart_info["z"]), direction * 0.35)
		"corner":
			restart_info["tx"] = restart_info["x"] + signf(restart_info["x"]) * 0.3
			restart_info["tz"] = restart_info["z"] + signf(restart_info["z"]) * 0.3
			restart_info["face"] = atan2(-restart_info["z"], -restart_info["x"] * 0.6)
		"goalkick":
			restart_info["tx"] = restart_info["x"] - direction * 0.4
			restart_info["tz"] = restart_info["z"]
			restart_info["face"] = 0.0 if direction > 0.0 else PI
		"freekick":
			var spot_x: float = clampf(restart_info["x"], -pitch_length + 1.0, pitch_length - 1.0)
			var spot_z: float = clampf(restart_info["z"], -pitch_width + 1.0, pitch_width - 1.0)
			restart_info["x"] = spot_x
			restart_info["z"] = spot_z
			var goal_x := direction * pitch_length
			var angle := atan2(-spot_z, goal_x - spot_x)
			restart_info["tx"] = spot_x - cos(angle) * 0.55
			restart_info["tz"] = spot_z - sin(angle) * 0.55
			restart_info["face"] = angle
			var goal_distance := Vector2(goal_x - spot_x, spot_z).length()
			restart_info["shootable"] = not restart_info.get("indirect", false) and goal_distance < (14.0 if P["small"] else 32.0) and absf(spot_z) < (9.0 if P["small"] else 24.0)
		"penalty":
			var goal_x := direction * pitch_length
			restart_info["x"] = goal_x - direction * P["penSpot"]
			restart_info["z"] = 0.0
			restart_info["tx"] = restart_info["x"] - direction * 1.6
			restart_info["tz"] = 0.0
			restart_info["face"] = 0.0 if direction > 0.0 else PI
	restart = restart_info
	assign_taker(restart_info)
	ball["owner"] = null
	ball["vx"] = 0.0
	ball["vy"] = 0.0
	ball["vz"] = 0.0
	ball["frozen"] = true
	if ai != null:
		ai.set_piece(restart_info)
	if restart_info["type"] == "penalty":
		event("penalty", {"team": restart_info["team"]})
	_control_restart_taker(restart_info)

func _control_restart_taker(restart_info: Dictionary) -> void:
	var taker: Variant = restart_info.get("taker")
	if taker == null or taker.human != null:
		return
	for controller: Dictionary in humans:
		if controller.ti == restart_info.team:
			controlled(controller, taker)
			return

func assign_taker(restart_info: Dictionary) -> void:
	var team_index: int = restart_info["team"]
	var team: Dictionary = teams[team_index]
	var players := on_pitch(team_index)
	var takers: Dictionary = team.get("takers", {})
	var taker: Variant = null
	var preferred_id: Variant = null
	match restart_info["type"]:
		"goalkick":
			taker = goalkeeper(team_index)
			if taker == null and not players.is_empty():
				taker = players[0]
		"penalty":
			preferred_id = takers.get("penalty")
			if preferred_id == null:
				taker = _best_restart_taker(players, ["finishing", "composure"])
		"corner":
			preferred_id = takers.get("corner")
			if preferred_id == null:
				taker = _best_restart_taker(players, ["passing", "vision"])
		"freekick":
			if restart_info.get("shootable", false):
				preferred_id = takers.get("freekick")
				if preferred_id == null:
					taker = _best_restart_taker(players, ["finishing", "passing"])
	if preferred_id != null:
		for player: Dictionary in players:
			if player["id"] == preferred_id:
				taker = player
				break
	if taker == null:
		var best_distance := INF
		for player: Dictionary in players:
			if player["gk"] and restart_info["type"] != "freekick":
				continue
			if player["gk"] and relative_x(team_index, restart_info["x"]) > -P["L"] * 0.6:
				continue
			var distance := Vector2(player["x"] - restart_info["x"], player["z"] - restart_info["z"]).length()
			if distance < best_distance:
				best_distance = distance
				taker = player
	restart_info["taker"] = taker
	if taker != null:
		taker["ai"]["tx"] = restart_info["tx"]
		taker["ai"]["tz"] = restart_info["tz"]
		taker["ai"]["speed"] = "sprint"
		taker["ai"]["want"] = null

func _best_restart_taker(players: Array[Dictionary], attributes: Array[String]) -> Variant:
	var best: Variant = null
	var best_score := -INF
	for player: Dictionary in players:
		if player["gk"]:
			continue
		var score := float(player["a"][attributes[0]]) + float(player["a"][attributes[1]])
		if score > best_score:
			best_score = score
			best = player
	return best

func place_ball(restart_info: Dictionary) -> void:
	ball["frozen"] = false
	ball["vx"] = 0.0
	ball["vy"] = 0.0
	ball["vz"] = 0.0
	ball["spin"] = 0.0
	ball["topspin"] = 0.0
	ball["inNet"] = false
	if restart_info["type"] == "throw":
		ball["x"] = restart_info["x"]
		ball["z"] = signf(restart_info["z"]) * (P["W"] - (0.05 if kickIn else 0.02))
		ball["y"] = BALL_RADIUS if kickIn else 2.0
	else:
		ball["x"] = restart_info["x"]
		ball["z"] = restart_info["z"]
		ball["y"] = BALL_RADIUS
	if restart_info["type"] == "kickoff":
		ball["x"] = 0.0
		ball["z"] = 0.0
	ball["frozen"] = true

func take_restart(options: Dictionary) -> bool:
	if restart == null or not restart["ready"]:
		return false
	var restart_info: Dictionary = restart
	var taker: Dictionary = restart_info["taker"]
	if restart_info.type == "throw" and not kickIn and not restart_info.has("throwRelease"):
		restart_info.throwRelease = time + 0.36
		restart_info.throwOptions = options.duplicate()
		taker.act = {"clip": "throw_in", "t0": time, "t1": time + 0.72, "p": {}}
		return true
	if time < float(restart_info.get("throwRelease", time)):
		return false
	ball["frozen"] = false
	phase = "play"
	for player: Dictionary in all_players():
		player["ai"]["setTarget"] = null
		player["ai"]["face"] = null
		if restart_info.get("returning", false):
			player.ai.speed = "jog"
			player.ai.thought = false
	if restart_info["type"] == "penalty":
		ball["x"] = restart_info["x"]
		ball["z"] = 0.0
		ball["y"] = BALL_RADIUS
		restart = null
		penalty_kick(taker, options)
		return true
	var succeeded: bool
	if restart_info["type"] == "throw" and not kickIn:
		ball["x"] = restart_info["x"]
		ball["z"] = signf(restart_info["z"]) * (P["W"] - 0.02)
		ball["y"] = 2.0
		var throw_options: Dictionary = options.duplicate()
		throw_options["kind"] = "lob" if options.get("long", false) else "ground"
		throw_options["throwIn"] = true
		throw_options["long"] = options.get("long", false)
		throw_options["set"] = "throw"
		var gesture: Dictionary = taker.act
		succeeded = pass_ball(taker, throw_options)
		taker.act = gesture
	else:
		ball["owner"] = null
		var set_piece: String = "corner" if restart_info["type"] == "corner" else "goalkick" if restart_info["type"] == "goalkick" else restart_info["type"]
		if options.get("kind") == "shot" and restart_info["type"] == "freekick":
			ball["owner"] = taker
			var shot_options: Dictionary = options.duplicate()
			shot_options["set"] = true
			shot_options["kind"] = "placed" if options.get("placed", false) else "shot"
			succeeded = shoot_ball(taker, shot_options)
			if succeeded:
				taker["act"] = {"clip": "freekick", "t0": time, "t1": time + 0.9, "p": {}}
		elif options.get("kind") == "dribble":
			ball["owner"] = taker
			succeeded = true
		else:
			ball["owner"] = taker
			var pass_options: Dictionary = options.duplicate()
			pass_options["set"] = set_piece
			succeeded = pass_ball(taker, pass_options)
	restart = null
	var current_period: Variant = period()
	if restart_info["type"] == "kickoff" and current_period != null and clock <= current_period["start"] + 0.1:
		fx_add("whistle")
	if restart_info["type"] == "freekick" and restart_info.get("indirect", false):
		taker["ifkTouch"] = true
	wall = null
	return succeeded

func penalty_kick(taker: Dictionary, options: Dictionary) -> void:
	var team_index: int = taker["team"]
	var goal_position: float = goal_x(team_index)
	var goal_direction := signf(goal_position)
	ball["owner"] = taker
	var direction_z := float(options.get("dirz", 0.0))
	var direction_x := float(options.get("dirx", 0.0))
	var side: float
	if direction_z != 0.0:
		side = signf(direction_z) * (1.0 if absf(direction_z) > 0.3 else 0.4)
	else:
		side = (-1.0 if random_value() < 0.5 else 1.0) * (0.2 if random_value() < 0.2 else 1.0)
	var power_value: Variant = options.get("power", 0.65)
	var power := clampf(float(power_value), 0.0, 1.0)
	var height := 0.3 + (0.6 if direction_z == 0.0 and direction_x != 0.0 else 0.0) + power * 0.5
	height = clampf(height, 0.15, 1.4)
	var finishing := (float(taker["a"]["finishing"]) + float(taker["a"]["composure"])) * 0.5
	var error := (1.0 - finishing) * 0.075 + 0.012 + ((power - 0.85) * 0.45 if power > 0.85 else 0.0)
	var target_z: float = side * (float(P["goalHalfW"]) - 0.55) + gaussian_value() * error * 11.0
	var target_y := height + gaussian_value() * error * 6.0 + maxf(0.0, power - 0.9) * 2.2
	var distance := Vector2(goal_position - ball["x"], target_z - ball["z"]).length()
	var speed := 17.0 + power * 10.0
	var flight_time := distance / speed
	ball["owner"] = null
	ball["vx"] = (goal_position - ball["x"]) / flight_time
	ball["vz"] = (target_z - ball["z"]) / flight_time
	ball["vy"] = (target_y - ball["y"]) / flight_time + GRAVITY * flight_time * 0.5
	set_last(taker)
	ball["lastKick"] = {"by": taker["id"], "team": team_index, "t": time, "kind": "shot", "shot": true, "penalty": true, "xg": 0.76}
	stats[team_index]["shots"] += 1
	taker["st"]["shots"] += 1
	stats[team_index]["xg"] += 0.76
	taker["act"] = {"clip": "penalty_kick", "t0": time, "t1": time + 0.8, "p": {}}
	taker["touchCool"] = time + 0.5
	fx_add("kick", {"power": 0.9, "shot": true})
	var keeper: Variant = goalkeeper(opponent(team_index))
	if keeper != null:
		var dive: float
		var controller: Variant = human(str(keeper["human"])) if keeper["human"] != null else null
		if controller != null:
			var command: Dictionary = controller["cmd"]
			dive = signf(command["mz"]) if absf(command["mz"]) > 0.3 else -signf(command["mx"]) * goal_direction if absf(command["mx"]) > 0.3 else 0.0
		else:
			var guess_chance := 0.42 + float(keeper["a"]["gkPenalties"]) * 0.28
			if random_value() < guess_chance:
				dive = signf(target_z)
			else:
				dive = (-1.0 if random_value() < 0.5 else 1.0) * (0.0 if random_value() < 0.18 else 1.0)
		var reach := 0.9 if dive == 0.0 else 2.6
		var hit := absf(target_z) < 0.95 and target_y < 1.9 if dive == 0.0 else signf(target_z) == dive and absf(target_z) < reach + 0.35 and target_y < 2.2
		var save_probability := 0.0
		if hit:
			save_probability = clampf(0.5 + float(keeper["a"]["gkPenalties"]) * 0.35 + float(keeper["a"]["gkReflexes"]) * 0.15 - power * 0.25 - (0.22 if absf(target_z) > P["goalHalfW"] - 0.6 else 0.0), 0.05, 0.88)
		keeper["act"] = {"clip": "gk_ready" if dive == 0.0 else "gk_dive", "t0": time + 0.08, "t1": time + 1.3, "p": {"side": dive * -goal_direction, "height": target_y}}
		keeper["lock"] = time + 1.0
		if dive != 0.0:
			keeper["ai"]["penDive"] = {"side": dive, "t": time}
			keeper["vz"] = dive * minf(6.0, 2.4 / maxf(0.25, flight_time))
			keeper["vx"] = 0.0
		plan_save(keeper, random_value() < save_probability, flight_time * 0.92, dive * (reach * 0.8))
	event("penalty_kick", {"team": team_index, "pid": taker["id"]})
	if pens != null and pens.get("active", false):
		pens["kickT"] = time

func period_end() -> float:
	var current_period: Variant = period()
	if current_period == null:
		return 0.0
	return float(current_period["start"]) + float(current_period["len"]) + float(added.get(current_period["id"], 0.0))

func update_clock(stopped: bool = false) -> void:
	var current_period: Variant = period()
	if current_period == null:
		return
	clock += DT * clockRate
	var period_id: String = str(current_period["id"])
	if not added.get(period_id, 0.0) and clock > float(current_period["start"]) + float(current_period["len"]) - 60.0 and not current_period.get("golden", false) and mode.get("rules", {}).get("addedTime", true) != false:
		var base := 0.0 if small else 60.0 + stoppage * 0.7 + random_value() * 90.0
		added[period_id] = roundi(clampf(base, 60.0, 360.0) / 60.0) * 60
		stoppage = 0.0
		event("added", {"min": added[period_id] / 60.0})
	if clock < period_end():
		return
	var owner: Variant = ball["owner"]
	var danger: bool = phase == "play" and owner != null and relative_x(owner["team"], ball["x"]) > P["L"] * 0.55
	if danger and clock < period_end() + (6.0 if small else 40.0) * clockRate:
		return
	if phase == "goal":
		return
	end_period()

func end_period() -> void:
	var current_period: Dictionary = period()
	fx_add("whistle", {"long": true})
	event("period_end", {"id": current_period["id"]})
	ball["owner"] = null
	gkHolding = null
	restart = null
	var regulation_end: bool = pi >= int(mode["periods"]) - 1
	var scores_level: bool = score[0] == score[1]
	var knockout: Variant = opts.get("knockout")
	if current_period.get("golden", false) or current_period["id"] == "et2" or regulation_end and not current_period.get("extra", false):
		if scores_level and knockout is Dictionary and pi < periods.size() - 1:
			pi += 1
			phase = "break"
			breakKind = "pre_extra"
			return
		if scores_level and knockout is Dictionary and knockout.get("shootout", true):
			phase = "break"
			breakKind = "pre_shootout"
			return
		finish("time")
		return
	pi += 1
	phase = "break"
	breakKind = "extra_half" if current_period["id"] == "et1" else "half"

func resume() -> void:
	if phase != "break":
		return
	var break_kind: Variant = breakKind
	breakKind = null
	if break_kind == "pre_shootout":
		start_shootout()
		return
	var next_period: Dictionary = period()
	if next_period.get("half") == "second" or next_period["id"] == "et2":
		teams[0]["dir"] *= -1
		teams[1]["dir"] *= -1
	var kickoff_team := 1 if next_period["id"] == "second" or next_period["id"] == "et2" else 0
	clock = float(next_period["start"])
	setup_kickoff(kickoff_team, true)

func finish(reason: String) -> void:
	phase = "fulltime"
	endReason = reason
	done = true
	fx_add("whistle", {"final": true})
	event("fulltime", {"score": score.duplicate()})
	if ai != null:
		ai.fulltime()

func winner() -> Variant:
	if score[0] != score[1]:
		return "home" if score[0] > score[1] else "away"
	if pens != null and pens.get("decided", false):
		return pens["winner"]
	return null

func kickoff_after_goal() -> void:
	if phase != "goal":
		return
	var goal: Variant = lastGoal
	waitReplay = false
	skip_goal = false
	if ai != null:
		ai.cel = null
	var end_goals := int(mode.get("endGoals", 0))
	if end_goals > 0 and maxi(score[0], score[1]) >= end_goals:
		finish("goals")
		return
	var current_period: Variant = period()
	if current_period != null and current_period.get("golden", false):
		finish("golden")
		return
	if clock >= period_end():
		end_period()
		return
	setup_kickoff(opponent(goal["team"]) if goal != null else 0, false)

func start_shootout() -> void:
	var kicks := int(mode.get("shootoutKicks", 5))
	if kicks == 0:
		kicks = 5
	pens = {
		"active": true,
		"kicks": kicks,
		"home": 0,
		"away": 0,
		"list": [],
		"next": 0,
		"decided": false,
		"winner": null,
		"first": 0 if random_value() < 0.5 else 1,
		"kickT": 0.0
	}
	phase = "shootout"
	event("shootout")
	teams[0]["dir"] = 1
	teams[1]["dir"] = 1
	next_penalty()

func next_penalty() -> void:
	var shootout: Dictionary = pens
	var team_index: int = (int(shootout["first"]) + int(shootout["next"])) % 2
	var order := on_pitch(team_index)
	order = order.filter(func(player: Dictionary) -> bool: return not player["gk"])
	for index in range(1, order.size()):
		var player: Dictionary = order[index]
		var player_score := float(player["a"]["finishing"]) + float(player["a"]["composure"])
		var insert_at := index
		while insert_at > 0:
			var previous: Dictionary = order[insert_at - 1]
			var previous_score := float(previous["a"]["finishing"]) + float(previous["a"]["composure"])
			if player_score <= previous_score:
				break
			order[insert_at] = previous
			insert_at -= 1
		order[insert_at] = player
	var order_index := int(floor(float(shootout["next"]) / 2.0)) % order.size()
	var taker: Dictionary = order[order_index]
	teams[0]["dir"] = 1
	teams[1]["dir"] = 1
	var keeper: Variant = goalkeeper(1 - team_index)
	for player: Dictionary in all_players():
		if player["off"]:
			continue
		var x: float = clampf(-4.0 + float(player["slot"] % 5) * 1.2, -P["L"], P["L"]) * (0.4 if small else 1.0)
		var z: float = -2.0 + floor(float(player["slot"]) / 5.0) * 1.5 + (4.0 if player["team"] == 1 else 0.0)
		player["x"] = x
		player["px"] = x
		player["z"] = z
		player["pz"] = z
		player["vx"] = 0.0
		player["vz"] = 0.0
		player["ai"]["tx"] = x
		player["ai"]["tz"] = z
	if keeper != null:
		keeper["x"] = P["L"] - 0.3
		keeper["px"] = keeper["x"]
		keeper["z"] = 0.0
		keeper["pz"] = 0.0
		keeper["ai"]["tx"] = keeper["x"]
		keeper["ai"]["tz"] = 0.0
		keeper["f"] = PI
	var restart_info := {
		"type": "penalty",
		"team": team_index,
		"x": P["L"] - P["penSpot"],
		"z": 0.0,
		"tx": P["L"] - P["penSpot"] - 1.6,
		"tz": 0.0,
		"face": 0.0,
		"ready": false,
		"t": time,
		"shootout": true,
		"taker": taker
	}
	restart = restart_info
	taker["x"] = restart_info["tx"] - 2.0
	taker["px"] = taker["x"]
	taker["z"] = 0.0
	taker["pz"] = 0.0
	taker["ai"]["tx"] = restart_info["tx"]
	taker["ai"]["tz"] = 0.0
	phase = "restart"
	ball["x"] = restart_info["x"]
	ball["z"] = 0.0
	ball["y"] = BALL_RADIUS
	ball["vx"] = 0.0
	ball["vy"] = 0.0
	ball["vz"] = 0.0
	ball["owner"] = null
	ball["frozen"] = true
	goalLock = 0.0
	save = null
	for controller: Dictionary in humans:
		if controller["ti"] == team_index:
			controlled(controller, taker)
		elif keeper != null:
			controlled(controller, keeper)

func shootout_step() -> void:
	if pens == null or not pens.get("active", false) or not pens.get("kickT", 0.0):
		return
	var elapsed := time - float(pens["kickT"])
	var ended: bool = elapsed > 3.2 or pensGoalFlag or elapsed > 0.8 and Vector2(ball["vx"], ball["vz"]).length() < 1.5
	if not ended:
		return
	var scored := pensGoalFlag
	pensGoalFlag = false
	var team_index: int = (int(pens["first"]) + int(pens["next"])) % 2
	pens["list"].append({"team": team_index, "ok": scored})
	phase = "restart"
	restart = null
	ball["frozen"] = true
	if scored:
		pens["away" if team_index == 1 else "home"] += 1
	pens["next"] += 1
	pens["kickT"] = 0.0
	event("shootout_kick", {"team": team_index, "ok": scored})
	var home_kicks := 0
	var away_kicks := 0
	for kick: Dictionary in pens["list"]:
		if kick["team"] == 0:
			home_kicks += 1
		else:
			away_kicks += 1
	var kicks_needed: int = pens["kicks"]
	var home_remaining := maxi(0, kicks_needed - home_kicks)
	var away_remaining := maxi(0, kicks_needed - away_kicks)
	if home_kicks <= kicks_needed or away_kicks <= kicks_needed:
		if pens["home"] + home_remaining < pens["away"] or pens["away"] + away_remaining < pens["home"]:
			pens["decided"] = true
	if not pens["decided"] and home_kicks >= kicks_needed and away_kicks >= kicks_needed and home_kicks == away_kicks and pens["home"] != pens["away"]:
		pens["decided"] = true
	if pens["decided"]:
		pens["winner"] = "home" if pens["home"] > pens["away"] else "away"
		pens["active"] = false
		ball["frozen"] = false
		finish("pens")
		return
	shootoutWait = time + 1.4
