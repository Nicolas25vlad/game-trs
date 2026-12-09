extends RefCounted
class_name TRSModes

const PRO: Dictionary = {
	"id": "pro", "name": "Futebol de campo", "short": "11 x 11", "pitch": null, "rules": {},
	"players": 11, "periods": 2, "periodLen": 2700, "endGoals": 0, "venue": "arena",
	"restartAfterGoal": [55, 85],
	"pace": {
		"slow": {"accel": 15.0, "gap": 15.0, "k": 1.3},
		"normal": {"accel": 24.0, "gap": 11.0, "k": 1.15},
		"fast": {"accel": 38.0, "gap": 8.0, "k": 1.0}
	},
	"extraLen": 900, "goldenLen": 0, "shootoutKicks": 5
}
const GERMINARE: Dictionary = {
	"id": "germinare", "name": "Germinare", "short": "5 x 5",
	"pitch": {"L": 20.0, "W": 12.5, "boxDepth": 6.0, "boxHalfW": 7.5, "sixDepth": 2.0,
		"sixHalfW": 3.5, "penSpot": 6.0, "goalHalfW": 1.5, "goalH": 2.0, "arcR": 3.0,
		"wallDist": 5.0, "netDepth": 1.0, "small": true},
	"rules": {"id": "germinare", "offside": false, "penalties": true, "restart": "kick",
		"addedTime": false, "cards": true, "corners": true},
	"players": 5, "periods": 1, "periodLen": 300, "endGoals": 2, "venue": "germinare",
	"restartAfterGoal": [12, 20],
	"pace": {
		"slow": {"accel": 2.6, "gap": 6.0, "k": 1.1},
		"normal": {"accel": 3.6, "gap": 4.5, "k": 1.0},
		"fast": {"accel": 5.5, "gap": 3.0, "k": 0.9}
	},
	"extraLen": 0, "goldenLen": 120, "shootoutKicks": 3
}
const FORMATIONS_G: Dictionary = {
	"1-2-1": [["GOL", -18.3, 0.0], ["FIX", -11.0, 0.0], ["ALD", -4.5, 6.4], ["ALE", -4.5, -6.4], ["PIV", 4.5, 0.0]],
	"2-2": [["GOL", -18.3, 0.0], ["FIX", -11.5, 4.0], ["FIX", -11.5, -4.0], ["ALD", 0.5, 5.2], ["PIV", 1.5, -4.2]],
	"3-1": [["GOL", -18.3, 0.0], ["FIX", -12.0, 0.0], ["ALD", -8.0, 7.5], ["ALE", -8.0, -7.5], ["PIV", 3.0, 0.0]],
	"1-1-2": [["GOL", -18.3, 0.0], ["FIX", -12.0, 0.0], ["MEI", -4.5, 0.0], ["ALD", 3.5, 5.5], ["PIV", 4.5, -4.5]]
}
const POS_LABEL: Dictionary = {"FIX": "FIXO", "ALD": "ALA D", "ALE": "ALA E", "PIV": "PIVÔ", "MEI": "MEIA"}
const TIEBREAKS: Array = [["none", "Empate permitido"], ["penalties", "Disputa de pênaltis"], ["golden", "Gol de ouro (2 min) + pênaltis"]]

func resolve(mode_id: String, options: Dictionary = {}) -> Dictionary:
	var mode: Dictionary = (GERMINARE if mode_id == "germinare" else PRO).duplicate(true)
	if mode.get("id") != "germinare":
		return mode
	var settings: Dictionary = options.get("germinare", {})
	if settings.get("minutes"):
		mode["periodLen"] = roundi(clampf(float(settings["minutes"]), 2.0, 20.0) * 60.0)
	if settings.has("goalsToWin"):
		mode["endGoals"] = clampi(roundi(float(settings["goalsToWin"]) if settings["goalsToWin"] else 0.0), 0, 9)
	if settings.has("penalties"):
		mode["rules"]["penalties"] = bool(settings["penalties"])
	if settings.get("restart"):
		mode["rules"]["restart"] = "throw" if settings["restart"] == "throw" else "kick"
	var pace_scale: float = float(mode["periodLen"]) / 300.0
	pace_scale = clampf(pace_scale, 0.6, 3.0)
	for key: String in mode["pace"]:
		mode["pace"][key]["accel"] *= pace_scale
	return mode

func periods(mode: Dictionary) -> Array[Dictionary]:
	var length: int = mode["periodLen"]
	var output: Array[Dictionary] = [{
		"id": "first", "half": "first", "start": 0, "len": length,
		"label": "TEMPO ÚNICO" if mode["periods"] == 1 else "1º TEMPO"
	}]
	if mode["periods"] >= 2:
		output.append({"id": "second", "half": "second", "start": length, "len": length, "label": "2º TEMPO"})
	var regulation_length: int = length * mode["periods"]
	if mode["extraLen"]:
		output.append({"id": "et1", "half": "first", "start": regulation_length, "len": mode["extraLen"], "label": "1º T PRORR.", "extra": true})
		output.append({"id": "et2", "half": "second", "start": regulation_length + mode["extraLen"], "len": mode["extraLen"], "label": "2º T PRORR.", "extra": true})
	if mode["goldenLen"]:
		output.append({"id": "golden", "half": "first", "start": regulation_length, "len": mode["goldenLen"], "label": "GOL DE OURO", "extra": true, "golden": true})
	return output
