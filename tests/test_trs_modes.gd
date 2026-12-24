extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var script := load("res://game/trs_modes.gd")
	_check(script != null, "native mode definitions exist")
	if script == null:
		quit(1)
		return
	var modes: Variant = script.new()
	var pro: Dictionary = modes.resolve("pro")
	_check(pro.get("players") == 11 and pro.get("periodLen") == 2700, "field mode defaults match source")
	_check(pro.get("extraLen") == 900 and pro.get("shootoutKicks") == 5, "field knockout timing matches source")
	var pro_periods: Array = modes.periods(pro)
	_check(pro_periods.size() == 4, "field periods include regulation and extra time")
	_check(pro_periods[2].get("start") == 5400 and pro_periods[3].get("start") == 6300, "extra-time offsets match source")

	var small: Dictionary = modes.resolve("germinare")
	_check(small.get("players") == 5 and small.get("periodLen") == 300, "Germinare defaults match source")
	_check(small.get("pitch", {}).get("L") == 20.0 and small.get("rules", {}).get("offside") == false, "Germinare field and rules match source")
	var configured: Dictionary = modes.resolve("germinare", {"germinare": {"minutes": 4, "goalsToWin": 3, "penalties": false, "restart": "throw"}})
	_check(configured.get("periodLen") == 240 and configured.get("endGoals") == 3, "Germinare duration and goal target configure")
	_check(configured.get("rules", {}).get("penalties") == false and configured.get("rules", {}).get("restart") == "throw", "Germinare restart and penalty options configure")
	_check(is_equal_approx(configured.get("pace", {}).get("normal", {}).get("accel", 0.0), 2.88), "Germinare clock pace scales with duration")
	var small_periods: Array = modes.periods(configured)
	_check(small_periods.size() == 2 and small_periods[1].get("golden") == true, "Germinare golden-goal period is retained")
	_check(modes.resolve("unknown").get("id") == "pro", "unknown mode follows source fallback")
	_check(modes.resolve("germinare", {"germinare": {"minutes": 1}}).get("periodLen") == 120, "Germinare duration clamps to two minutes")
	_check(modes.resolve("germinare", {"germinare": {"minutes": 30}}).get("periodLen") == 1200, "Germinare duration clamps to twenty minutes")

	print("TRS mode tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
