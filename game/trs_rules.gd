extends RefCounted
class_name TRSRules

const DIRECT_OFFENCES: Array[String] = ["trip", "kick", "push", "charge", "tackle", "hold", "strike", "jump_at", "handball", "elbow"]
const INDIRECT_OFFENCES: Array[String] = ["dangerous_play", "impeding", "gk_handling", "gk_backpass", "obstruct_gk"]
const ADDED_COST: Dictionary = {
	"goal": 42, "sub": 25, "card": 14, "injury": 45, "penalty": 50,
	"red": 30, "var": 0, "keeperTime": 10, "freeKick": 4
}
const LABELS: Dictionary = {
	"penalty": "PÊNALTI", "direct_free_kick": "FALTA DIRETA", "indirect_free_kick": "FALTA INDIRETA",
	"corner": "ESCANTEIO", "goal_kick": "TIRO DE META", "throw_in": "LATERAL",
	"kick_in": "TIRO LATERAL", "offside": "IMPEDIMENTO", "yellow": "CARTÃO AMARELO", "red": "CARTÃO VERMELHO"
}

func in_penalty_area(x: float, z: float, pitch: Dictionary) -> bool:
	return x >= pitch["L"] - pitch["boxDepth"] and x <= pitch["L"] and absf(z) <= pitch["boxHalfW"]

func in_goal_area(x: float, z: float, pitch: Dictionary) -> bool:
	return x >= pitch["L"] - pitch["sixDepth"] and x <= pitch["L"] and absf(z) <= pitch["sixHalfW"]

func distance_to_goal(x: float, z: float, pitch: Dictionary) -> float:
	return Vector2(float(pitch["L"]) - x, z).length()

func classify_foul(foul: Dictionary, pitch: Dictionary) -> Dictionary:
	var offence: String = str(foul.get("offence", ""))
	var direct: bool = DIRECT_OFFENCES.has(offence) or (not INDIRECT_OFFENCES.has(offence) and foul.get("contact", true) != false)
	var inside_box := in_penalty_area(float(foul.get("x", 0.0)), float(foul.get("z", 0.0)), pitch)
	if direct and inside_box:
		return {"restart": "penalty", "direct": true, "inBox": true,
			"spot": [pitch["L"] - pitch["penSpot"], 0.0], "dangerous": true}
	var x: float = float(foul.get("x", 0.0))
	var z: float = float(foul.get("z", 0.0))
	if not direct and in_goal_area(x, z, pitch):
		x = float(pitch["L"] - pitch["sixDepth"])
	var distance := distance_to_goal(x, z, pitch)
	return {
		"restart": "direct_free_kick" if direct else "indirect_free_kick", "direct": direct,
		"inBox": inside_box, "spot": [x, z], "dangerous": distance < 30.0 and absf(z) < 26.0,
		"shootable": direct and distance < 32.0 and absf(z) < 22.0
	}

func foul_card(foul: Dictionary) -> Dictionary:
	var card: Variant = null
	var reason := ""
	var penalty: bool = foul.get("restart") == "penalty"
	if foul.get("severity") == "excessive":
		card = "red"
		reason = "Jogo brusco grave"
	elif foul.get("dogso", false):
		if penalty and foul.get("attemptToPlayBall", false) and not ["hold", "push", "handball"].has(foul.get("offence")):
			card = "yellow"
			reason = "Impediu chance clara (pênalti com disputa de bola)"
		else:
			card = "red"
			reason = "Impediu oportunidade clara de gol"
	elif foul.get("severity") == "reckless":
		card = "yellow"
		reason = "Entrada temerária"
	elif foul.get("spa", false):
		if not (penalty and foul.get("attemptToPlayBall", false)):
			card = "yellow"
			reason = "Parou ataque promissor"
	elif foul.get("offence") == "handball" and foul.get("deliberate", false):
		card = "yellow"
		reason = "Toque de mão deliberado"
	if card == "yellow" and int(foul.get("existingYellows", 0)) >= 1:
		return {"card": "red", "secondYellow": true, "reason": "Segundo amarelo"}
	return {"card": card, "secondYellow": false, "reason": reason}

func advantage(foul: Dictionary) -> bool:
	if foul.get("restart") == "penalty" or foul.get("severity") == "excessive":
		return false
	return bool(foul.get("keepsPossession", false) and foul.get("promising", false))

func second_last_defender_x(defender_x: Array, pitch_length: float = 54.0) -> float:
	var sorted: Array = defender_x.duplicate()
	sorted.sort_custom(func(a: float, b: float) -> bool: return a > b)
	if sorted.size() > 1:
		return float(sorted[1])
	if not sorted.is_empty():
		return float(sorted[0])
	return pitch_length

func offside_position(situation: Dictionary, pitch_length: float = 54.0) -> bool:
	if float(situation.get("receiverX", 0.0)) <= 0.0:
		return false
	var line := maxf(second_last_defender_x(situation.get("defXs", []), pitch_length), float(situation.get("ballX", 0.0)))
	return float(situation["receiverX"]) > line + float(situation.get("tolerance", 0.0))

func is_offside(situation: Dictionary, profile: Dictionary, pitch_length: float = 54.0) -> bool:
	if not profile.get("offside", true):
		return false
	if ["throw_in", "goal_kick", "corner"].has(situation.get("restart")):
		return false
	if not situation.get("involved", false):
		return false
	return offside_position(situation, pitch_length)

func ball_out(situation: Dictionary, pitch: Dictionary, profile: Dictionary) -> Dictionary:
	var x: float = float(situation.get("x", 0.0))
	var z: float = float(situation.get("z", 0.0))
	var last_touch: String = str(situation.get("lastTouch", ""))
	if x > pitch["L"] and absf(z) < pitch["goalHalfW"] and situation.has("y") and float(situation["y"]) < pitch["goalH"]:
		return {"type": "goal"}
	if x > pitch["L"]:
		if last_touch == "def":
			return {"type": "corner", "team": "att", "spot": [pitch["L"], signf(z if z != 0.0 else 1.0) * pitch["W"]]}
		return {"type": "goal_kick", "team": "def", "spot": [pitch["L"] - pitch["sixDepth"], 0.0]}
	if x < -pitch["L"]:
		if last_touch == "att":
			return {"type": "corner", "team": "def", "spot": [-pitch["L"], signf(z if z != 0.0 else 1.0) * pitch["W"]]}
		return {"type": "goal_kick", "team": "att", "spot": [-pitch["L"] + pitch["sixDepth"], 0.0]}
	if absf(z) > pitch["W"]:
		return {
			"type": "kick_in" if profile.get("restart") == "kick" else "throw_in",
			"team": "def" if last_touch == "att" else "att",
			"spot": [clampf(x, -pitch["L"], pitch["L"]), signf(z) * pitch["W"]]
		}
	return {"type": "in_play"}

func goal_valid(goal: Dictionary) -> Dictionary:
	if goal.get("offside", false):
		return {"valid": false, "reason": "Impedimento"}
	if goal.get("attackerFoul", false):
		return {"valid": false, "reason": "Falta do ataque"}
	if goal.get("handball", false):
		return {"valid": false, "reason": "Toque de mão do atacante"}
	if goal.get("crossedLine", true) == false:
		return {"valid": false, "reason": "A bola não entrou"}
	return {"valid": true, "reason": ""}

func added_time(counts: Dictionary, half: String, profile: Dictionary) -> int:
	if not profile.get("addedTime", true):
		return 0
	if half == "et1" or half == "et2":
		var major_stops: int = int(counts.get("goal", 0)) + int(counts.get("sub", 0)) + int(counts.get("card", 0))
		return 120 if major_stops > 3 else 60
	var seconds := 30 if half == "first" else 60
	for key: Variant in counts:
		seconds += int(ADDED_COST.get(key, 0)) * int(counts[key])
	var rounded_minutes := roundi(float(seconds) / 60.0)
	return clampi(rounded_minutes, 1 if half == "first" else 2, 5 if half == "first" else 9) * 60

func can_substitute(team: Dictionary, settings: Dictionary = {}) -> bool:
	if int(team.get("subsUsed", 0)) >= int(settings.get("maxSubs", 5)):
		return false
	for player: Dictionary in team.get("bench", []):
		if not player.get("used", false):
			return true
	return false
