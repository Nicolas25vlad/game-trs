extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var animation_script: Script = load("res://game/trs_animation.gd")
	if animation_script == null:
		_check(false, "native animation module exists")
		quit(1)
		return
	var animation: Variant = animation_script.new()
	_check(animation.has_method("seed_for"), "animation module exposes source actor seed")
	if animation.has_method("seed_for"):
		_check(absf(animation.seed_for("br-flamengo-01") - 8.608247422680412) < 0.000001, "animation seed matches official FNV hash")
	_verify_pose(animation, "walk", 1.5, 4.2, 0.75, 0.43, 0.0, [
		-0.014999999664723873, 0.029999999329447746, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
		-0.22590337693691254, 0.10000000149011612, 0.550000011920929, 0.22590337693691254, 0.10000000149011612, 0.550000011920929,
		0.30722859501838684, 0.0, 0.4932299256324768, -0.13554202020168304,
		-0.30722859501838684, 0.0, 0.14000000059604645, 0.13554202020168304, 0.0, 0.0, 0.0
	])
	_verify_pose(animation, "run", 4.2, 17.8, 3.25, 0.43, -1.2, [
		-0.039831191301345825, 0.11636363714933395, -0.17640000581741333, 0.0, 0.0,
		-0.08478766679763794, 0.0, -0.04318181797862053, 0.0, 0.0,
		-0.5578135848045349, 0.10000000149011612, 1.4568182229995728, 0.5578135848045349, 0.10000000149011612, 1.4568182229995728,
		0.5890511870384216, 0.0, 0.14000000059604645, -0.12271898984909058,
		-0.5890511870384216, 0.0, 0.4183042347431183, 0.12271898984909058, 0.0, 0.0, 0.0
	])
	_verify_pose(animation, "sprint", 7.2, 29.5, 6.1, 0.43, 0.8, [
		-0.029376152902841568, 0.2199999988079071, 0.20160000026226044, 0.0, 0.0,
		-0.1149328425526619, 0.0, -0.05000000074505806, 0.0, 0.0,
		-0.897912859916687, 0.10000000149011612, 1.600000023841858, 0.897912859916687, 0.10000000149011612, 1.600000023841858,
		0.890729546546936, 0.0, 0.16210171580314636, -0.14366605877876282,
		-0.890729546546936, 0.0, 0.14000000059604645, 0.14366605877876282, 0.0, 0.0, 0.0
	])
	_check(animation.has_method("apply_action"), "animation module exposes source action clips")
	if animation.has_method("apply_action"):
		_verify_action(animation, "pass", 1.0, 1.8, 1.3, {}, {1: -0.02, 13: -0.5, 20: 0.2775926, 22: 0.3425926})
		_verify_action(animation, "pass", 1.0, 1.8, 1.3, {"foot": "L"}, {1: -0.02, 10: -0.5, 13: 0.4, 16: 0.2775926, 20: 0.25})
		_verify_action(animation, "fall_trip", 2.0, 3.4, 2.5, {}, {0: -0.63696, 1: 1.2037038, 10: 1.8276968, 16: -0.0437081})
		_verify_action(animation, "gk_dive", 4.0, 5.4, 4.5, {"side": 1.0, "height": 1.3, "reach": 0.6}, {2: 1.3111111, 11: 2.6981483, 14: 2.2240741, 25: 0.36})
		_verify_action(animation, "show_card", 6.0, 7.8, 6.9, {"color": "red"}, {13: 3.05, 14: -0.1, 15: 0.05, 22: 0.32249296})
		_verify_action(animation, "receive", 1.0, 1.45, 1.2, {}, {7: 0.35, 20: 0.3953125, 22: 0.4688})
		_verify_action(animation, "intercept", 1.0, 1.8, 1.35, {}, {11: 0.9, 20: 0.80087465, 21: -0.52427983})
		_verify_action(animation, "volley", 1.0, 2.0, 1.4, {}, {2: -0.51111114, 20: 0.74052477, 21: -1.08104956, 22: 0.21143024})
		_verify_action(animation, "bicycle", 1.0, 2.6, 1.7, {}, {1: -2.3481481, 16: 0.45185184, 20: 1.6816})
		_verify_action(animation, "clear_fail", 1.0, 2.0, 1.35, {"foot": "L"}, {1: -0.25, 12: 0.445, 14: 0.9, 16: 1.06562495})
		_verify_action(animation, "gk_low", 1.0, 2.4, 1.5, {"side": -1.0, "height": 0.8}, {2: -1.3111111, 11: 2.2240741, 14: 2.6981483, 25: -0.36})
		_verify_action(animation, "gk_throw", 1.0, 1.8, 1.5, {}, {1: 0.3, 5: -0.3064, 13: 2.0413995, 16: 0.37037036})
		_verify_action(animation, "tackle", 1.0, 1.55, 1.3, {"foot": "L"}, {16: 0.762, 17: -0.32407406, 22: 0.7032})
		_verify_action(animation, "push", 1.0, 1.9, 1.3, {}, {1: 0.24417731, 10: 1.3481481, 12: 0.1093163, 13: 1.3481481})
		_verify_action(animation, "hold_shirt", 1.0, 2.0, 1.4, {}, {5: -0.3, 13: 1.4481481, 14: 0.135, 15: 0.2})
		_verify_action(animation, "shoulder", 1.0, 1.8, 1.35, {}, {0: -0.08, 2: 0.3, 11: -0.1, 14: 0.6})
		_verify_action(animation, "defend_stance", 1.0, 2.0, 1.5, {}, {0: -0.14, 1: 0.22, 11: 0.45, 16: 0.45, 18: 0.7, 20: 0.45})
		_verify_action(animation, "gk_rush", 1.0, 1.8, 1.4, {}, {0: -0.12, 1: 0.35, 11: 0.7, 12: 0.7, 18: 0.6})
		_verify_action(animation, "corner_pose", 1.0, 2.0, 1.4, {}, {0: 0.07996589, 7: -0.3, 10: 0.3, 12: 1.7, 13: 2.9})
		_verify_action(animation, "arms_wide", 1.0, 2.0, 1.4, {}, {1: -0.1, 7: -0.45, 10: 0.25, 11: 1.5})
		_verify_action(animation, "punch_air", 1.0, 2.0, 1.5, {}, {0: 0.0169344, 7: -0.3, 11: 0.4, 13: 2.57056, 15: 0.522384})
		_verify_action(animation, "jump_joy", 1.0, 2.0, 1.4, {}, {0: 0.20620055, 11: 0.4, 13: 2.7, 18: 0.639149})
		_verify_action(animation, "dance", 1.0, 2.0, 1.35, {}, {0: -0.00683953, 2: 0.15537769, 6: 0.1294814, 8: 0.25896281, 13: 0.68207437})
		_verify_action(animation, "throw_in", 1.0, 2.0, 1.5, {}, {1: -0.27777779, 10: 3.0, 12: 1.9, 13: 3.0, 15: 1.9})
		_verify_action(animation, "skill_cutIn", 1.0, 1.8, 1.35, {}, {2: -0.28710938, 3: -0.47851563, 21: -0.40087464})
		_verify_action(animation, "skill_turn", 1.0, 1.9, 1.3, {}, {0: -0.08, 3: 2.36346674, 11: 0.6, 20: 0.17037037})
		_verify_action(animation, "handshake", 1.0, 2.0, 1.4, {}, {1: 0.06, 7: 0.12, 8: 0.15, 13: 0.9304409, 15: 0.4})
		_verify_action(animation, "sit_grass", 1.0, 2.8, 1.7, {}, {0: -0.62, 4: 0.25, 7: 0.35, 16: 1.5, 18: 1.2})
		_verify_action(animation, "trophy_lift", 1.0, 3.0, 1.9, {}, {7: -0.45, 10: 2.9011235, 11: 0.22, 12: 0.3, 13: 2.9011235})
		var untouched: Array[float] = []
		untouched.resize(27)
		animation.locomotion(untouched, 0.5, 2.0, 3.0, 0.43, 0.0)
		var base_rhf: float = untouched[20]
		animation.apply_action(untouched, {"clip": "pass", "t0": 2.0, "t1": 2.8, "p": {}}, 2.0)
		_check(absf(untouched[20] - base_rhf) < 0.000001, "action fade-in leaves base pose unchanged at clip start")
		animation.apply_action(untouched, {"clip": "unknown", "t0": 2.0, "t1": 2.8, "p": {}}, 2.4)
		_check(absf(untouched[20] - base_rhf) < 0.000001, "unknown action clip leaves base pose unchanged")
	_check(animation.has_method("face"), "animation module exposes source emotion blending")
	if animation.has_method("face"):
		_verify_face(animation, "neutral", [], 1.0, "neutral", [0.0, 0.0, 1.0, 0.04, 0.12, 1.0, 0.0, 0.0])
		_verify_face(animation, "concentrated", [], 1.0, "concentrated", [-0.18, -0.35, 0.86, 0.0, -0.05, 0.95, 0.04, 0.0])
		_verify_face(animation, "tired", [], 1.0, "tired", [-0.1, 0.2, 0.55, 0.48, -0.12, 1.0, 0.15, 0.12])
		_verify_face(animation, "pain midpoint", [{"e": "pain", "t0": 2.0, "t1": 3.0, "k": 1.0}], 2.175, "concentrated", [-0.13, 0.15, 0.59, 0.31, -0.35, 1.05, 0.08, 0.025])
		_verify_face(animation, "ordered emotion layers", [{"e": "pain", "t0": 2.0, "t1": 3.0, "k": 0.8}, {"e": "happy", "t0": 2.1, "t1": 2.8, "k": 0.6}], 2.3, "concentrated", [0.00220408, 0.27204081, 0.62352651, 0.36509389, -0.04608164, 1.08469391, 0.04519184, 0.02253061])
		_verify_face(animation, "pain fade", [{"e": "pain", "t0": 2.0, "t1": 3.0, "k": 1.0}], 3.25, "neutral", [-0.04, 0.325, 0.66, 0.33, -0.265, 1.075, 0.06, 0.025])
		_verify_face(animation, "emotion after fade", [{"e": "pain", "t0": 2.0, "t1": 3.0, "k": 1.0}], 3.51, "neutral", [0.0, 0.0, 1.0, 0.04, 0.12, 1.0, 0.0, 0.0])

	print("TRS animation tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _verify_pose(animation: Variant, label: String, speed: float, distance: float, time: float, seed: float, turn: float, expected: Array) -> void:
	var pose: Array[float] = []
	pose.resize(27)
	animation.locomotion(pose, speed, distance, time, seed, turn)
	_check(pose.size() == expected.size(), label + " pose has the source joint count")
	for index in expected.size():
		_check(absf(pose[index] - float(expected[index])) < 0.00001, label + " joint " + str(index) + " matches official Anim.locomotion")

func _verify_action(animation: Variant, clip: String, start: float, finish: float, now: float, params: Dictionary, expected: Dictionary) -> void:
	var pose: Array[float] = []
	pose.resize(27)
	animation.locomotion(pose, 0.5, 2.0, 3.0, 0.43, 0.0)
	animation.apply_action(pose, {"clip": clip, "t0": start, "t1": finish, "p": params}, now)
	for joint: int in expected:
		_check(absf(pose[joint] - float(expected[joint])) < 0.00002, clip + " joint " + str(joint) + " matches official Anim.applyAction")

func _verify_face(animation: Variant, label: String, emotions: Array, time: float, base: String, expected: Array) -> void:
	var pose: Array[float] = []
	pose.resize(8)
	animation.face(pose, emotions, time, base)
	for index in expected.size():
		_check(absf(pose[index] - float(expected[index])) < 0.00002, label + " facial parameter " + str(index) + " matches official Anim.face")
func _check(passed: bool, message: String) -> void:
	checks += 1
	if not passed:
		failed += 1
		push_error("FAIL: " + message)
