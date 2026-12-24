extends RefCounted
class_name TRSAnimation

const JOINT_COUNT := 27
const RY := 0
const RP := 1
const RR := 2
const RW := 3
const SB := 4
const ST := 5
const SS := 6
const HP := 7
const HY := 8
const HR := 9
const LSF := 10
const LSA := 11
const LE := 12
const RSF := 13
const RSA := 14
const RE := 15
const LHF := 16
const LHA := 17
const LK := 18
const LA := 19
const RHF := 20
const RHA := 21
const RK := 22
const RA := 23
const RF := 24
const RS := 25
const MO := 26

const KICK_CONFIG := {
	"pass": [0.45, 0.02, 0.1], "pass_first": [0.4, 0.0, 0.12], "pass_long": [0.8, 0.18, 0.0],
	"cross": [0.85, 0.15, 0.35], "cross_low": [0.6, 0.02, 0.3], "chip": [0.55, 0.3, 0.0],
	"shot_power": [1.05, 0.22, 0.0], "shot_placed": [0.75, 0.06, 0.2], "shot_low": [0.85, -0.12, 0.0],
	"shot_first": [0.85, 0.05, 0.1], "freekick": [0.85, 0.15, 0.35], "penalty_kick": [0.95, 0.12, 0.05],
	"clear": [1.0, 0.3, 0.0],
}
const ACTION_FADE := {
	"sit_grass": [0.3, 0.4], "trophy_lift": [0.2, 0.3], "handshake": [0.15, 0.15],
	"fall_trip": [0.1, 0.3], "fall_push": [0.1, 0.3], "fall_slide": [0.1, 0.3],
	"gk_dive": [0.06, 0.35], "gk_low": [0.06, 0.35], "slide": [0.08, 0.3],
	"block_slide": [0.08, 0.3], "knee_slide": [0.12, 0.35], "bicycle": [0.08, 0.3],
	"gk_down": [0.2, 0.4],
	"griddy": [0.22, 0.35], "shush": [0.33, 0.38], "siuuu": [0.18, 0.4],
	"arms_wide": [0.32, 0.45], "punch_air": [0.16, 0.32],
}

const MIRROR_ACTIONS := {
	"pass": true, "pass_first": true, "pass_long": true, "cross": true, "cross_low": true, "chip": true,
	"shot_power": true, "shot_placed": true, "shot_low": true, "shot_first": true, "freekick": true,
	"penalty_kick": true, "clear": true, "volley": true, "receive": true, "intercept": true,
	"tackle": true, "tackle_trip": true, "bicycle": true, "clear_fail": true,
}

const EMOTION_PRESETS := {
	"neutral": [0.0, 0.0, 1.0, 0.04, 0.12, 1.0, 0.0, 0.0],
	"concentrated": [-0.18, -0.35, 0.86, 0.0, -0.05, 0.95, 0.04, 0.0],
	"happy": [0.22, 0.15, 0.88, 0.25, 0.75, 1.08, -0.05, 0.0],
	"veryhappy": [0.4, 0.2, 0.78, 0.55, 1.0, 1.12, -0.1, 0.0],
	"euphoric": [0.62, 0.1, 1.15, 1.0, 0.75, 1.05, -0.2, 0.0],
	"sad": [0.08, 0.85, 0.7, 0.05, -0.75, 0.92, 0.3, 0.18],
	"frustrated": [-0.22, -0.6, 0.8, 0.32, -0.6, 1.05, 0.2, 0.1],
	"angry": [-0.38, -1.0, 1.05, 0.55, -0.5, 1.12, 0.0, 0.0],
	"surprised": [0.85, 0.25, 1.32, 0.75, 0.0, 0.72, -0.05, 0.0],
	"worried": [0.3, 0.75, 1.05, 0.15, -0.32, 0.94, 0.08, 0.05],
	"tired": [-0.1, 0.2, 0.55, 0.48, -0.12, 1.0, 0.15, 0.12],
	"pain": [-0.08, 0.65, 0.32, 0.62, -0.65, 1.15, 0.12, 0.05],
	"shame": [0.1, 0.6, 0.6, 0.05, -0.45, 0.9, 0.4, 0.2],
}

var _scratch_pose: Array[float] = []

func _init() -> void:
	_scratch_pose.resize(JOINT_COUNT)


func seed_for(identifier: String) -> float:
	var hash_value: int = 2166136261
	for code in identifier.to_utf8_buffer():
		hash_value = ((hash_value ^ int(code)) * 16777619) & 0xffffffff
	return float(hash_value % 1000) / 97.0

# Phase advances by each displacement, not lifetime distance divided by a changing stride.
func locomotion(pose: Array[float], speed: float, phase: float, time: float, seed: float, turn: float) -> void:
	if pose.size() != JOINT_COUNT:
		pose.resize(JOINT_COUNT)
	pose.fill(0.0)
	var moving := smoothstep(0.0, 1.2, speed)
	var running := smoothstep(1.7, 6.5, speed)
	var idle := 1.0 - moving
	pose[RY] = -0.02 - moving * (0.041 + 0.02 * running + 0.023 * cos(phase * TAU * 2.0))
	pose[RS] = moving * 0.018 * cos(phase * TAU)
	pose[SB] = 0.025 * sin(time * 1.7 + seed) * idle
	pose[SS] = clampf(turn * speed * 0.022, -0.2, 0.2)
	pose[HP] = -0.09 * running
	pose[HY] = sin(time * 0.4 + seed * 3.0) * 0.16 * idle
	pose[LE] = 0.28
	pose[RE] = 0.28
	pose[LSA] = 0.115
	pose[RSA] = 0.115

func apply_action(pose: Array[float], action: Variant, time: float) -> void:
	if typeof(action) != TYPE_DICTIONARY or pose.size() != JOINT_COUNT:
		return
	var clip: String = str(action.get("clip", ""))
	if not KICK_CONFIG.has(clip) and not _supports_action(clip):
		return
	var start: float = float(action.get("t0", 0.0))
	var finish: float = float(action.get("t1", 0.0))
	var duration: float = finish - start
	var elapsed: float = time - start
	if elapsed < 0.0 or elapsed > duration:
		return
	var fade: Array = ACTION_FADE.get(clip, [0.12, 0.16])
	var weight: float = minf(1.0, minf(elapsed / float(fade[0]), (duration - elapsed) / float(fade[1])))
	var params_value: Variant = action.get("p", {})
	var params: Dictionary = params_value if params_value is Dictionary else {}
	if elapsed < float(fade[0]) and params.has("previous"):
		apply_action(pose, params.previous, time)
		_scratch_pose.fill(0.0)
	else:
		if weight <= 0.0:
			return
		for index in JOINT_COUNT:
			_scratch_pose[index] = pose[index]
	_apply_source_clip(_scratch_pose, clip, elapsed, duration, params)
	if params.get("foot", "") == "L" and (MIRROR_ACTIONS.has(clip) or clip.begins_with("skill_")):
		_mirror_left_foot(_scratch_pose)
	for index in JOINT_COUNT:
		pose[index] = lerpf(pose[index], _scratch_pose[index], weight)

func _supports_action(clip: String) -> bool:
	return clip in [
		"clear_fail", "receive", "chest_control", "header", "jump_header", "bicycle", "volley", "intercept",
		"block", "slide", "block_slide", "tackle", "tackle_trip", "push", "hold_shirt", "shoulder", "defend_stance",
		"beaten", "beaten_nutmeg", "fall_trip", "fall_slide", "fall_push", "stumble",
		"gk_ready", "gk_dive", "gk_low", "gk_high", "gk_tip", "gk_catch", "gk_foot", "gk_claim", "gk_down", "gk_slap", "gk_throw", "gk_rush",
		"whistle", "show_card", "point_spot", "advantage", "signal_ifk", "flag_up", "flag_corner", "flag_point", "arm_signal",
		"arms_up", "run_celebrate", "run_airplane", "knee_slide", "corner_pose", "arms_wide", "punch_air", "jump_joy", "hug",
		"griddy", "shush", "siuuu",
		"dance", "crowd_wave", "point_sky", "heart", "badge", "arms_crossed", "scream", "pose", "robot", "hands_head", "hands_hips",
		"kneel", "protest", "point", "frustration", "wall", "jostle", "throw_in", "call",
		"skill_short", "skill_direction", "skill_speed", "skill_cutIn", "skill_bodyFeint", "skill_drag", "skill_sharpCut",
		"skill_turn", "skill_shotFeint", "skill_stepover", "skill_flick", "skill_rainbow", "skill_nutmeg", "skill_sombrero", "skill_elastico",
		"idle_bounce", "anthem", "arm_over", "hand_chest", "handshake", "applaud", "wave", "look_around", "coin_toss",
		"trophy_hold", "trophy_lift", "stretch", "sad_stand", "sit_grass",
	]

func _apply_source_clip(pose: Array[float], clip: String, t: float, duration: float, params: Dictionary) -> void:
	if KICK_CONFIG.has(clip):
		_apply_kick(pose, t, KICK_CONFIG[clip])
		return
	match clip:
		"receive":
			pose[RHF] = _curve(t, [[0, 0], [0.15, 0.45], [0.35, 0.1]])
			pose[RK] = _curve(t, [[0, 0.2], [0.15, 0.5], [0.4, 0.2]])
			pose[HP] = 0.35
			pose[RP] = 0.08
		"chest_control":
			pose[RP] = _curve(t, [[0, 0], [0.15, -0.25], [0.45, 0]])
			pose[LSA] = 0.8
			pose[RSA] = 0.8
			pose[HP] = -0.2
			pose[RY] = _curve(t, [[0, 0], [0.2, 0.06], [0.4, 0]])
		"header", "jump_header":
			_apply_header(pose, t, clip == "jump_header")
		"clear_fail":
			pose[RHF] = _curve(t, [[0, 0], [0.3, 1.1], [0.7, 0.3]])
			pose[RK] = _curve(t, [[0, 0.6], [0.3, 0.1], [0.7, 0.4]])
			pose[RY] = _curve(t, [[0, 0], [0.3, -0.25], [0.8, -0.1]])
			pose[RP] = _curve(t, [[0, 0], [0.3, -0.25]])
			pose[LSA] = 0.9
			pose[RSA] = 0.7
		"intercept":
			pose[RHF] = _curve(t, [[0, 0], [0.25, 0.9], [0.6, 0.4], [1, 0]])
			pose[RHA] = _curve(t, [[0, 0], [0.25, -0.6], [0.7, 0]])
			pose[RK] = _curve(t, [[0, 0.3], [0.25, 0.1], [0.7, 0.3]])
			pose[RY] = _curve(t, [[0, 0], [0.25, -0.2], [0.8, 0]])
			pose[LSA] = 0.9
			pose[RSA] = 0.6
			pose[RR] = _curve(t, [[0, 0], [0.25, -0.2], [0.8, 0]])
		"volley":
			pose[RR] = _curve(t, [[0, 0], [0.3, -0.55], [0.6, -0.4], [1, 0]])
			pose[RHA] = _curve(t, [[0, 0], [0.22, -0.9], [0.32, -1.2], [0.6, -0.6], [1, 0]])
			pose[RHF] = _curve(t, [[0, 0], [0.2, -0.4], [0.32, 0.8], [0.6, 0.5], [1, 0]])
			pose[RK] = _curve(t, [[0, 0.3], [0.2, 1.3], [0.32, 0.2], [0.7, 0.3]])
			pose[LSA] = 1.2
			pose[RSA] = 0.6
			pose[ST] = _curve(t, [[0, 0], [0.2, -0.4], [0.4, 0.4], [0.8, 0]])
			pose[LK] = 0.35
		"bicycle":
			pose[RY] = _curve(t, [[0, 0], [0.2, -0.2], [0.55, 0.75], [0.9, -0.2], [1.3, -0.75], [1.6, -0.75]])
			pose[RP] = _curve(t, [[0, 0], [0.35, -1.4], [0.6, -2.4], [0.9, -2.2], [1.2, -1.6], [1.6, -1.5]])
			pose[RHF] = _curve(t, [[0, 0], [0.4, 0.4], [0.55, 2.2], [0.8, 1.4], [1.2, 0.5]])
			pose[RK] = _curve(t, [[0, 0.2], [0.4, 1.3], [0.55, 0.1], [0.8, 0.4]])
			pose[LHF] = _curve(t, [[0, 0], [0.4, 1.5], [0.55, 0.4], [1, 0.6]])
			pose[LSA] = 1.5
			pose[RSA] = 1.5
			pose[LSF] = -0.5
			pose[RSF] = -0.5
		"fall_trip", "fall_slide", "fall_push":
			_apply_fall(pose, t, duration, -1.0 if clip == "fall_push" else 1.0)
		"slide", "block_slide":
			_apply_slide(pose, t, duration)
		"tackle", "tackle_trip":
			pose[RHF] = _curve(t, [[0, 0], [0.2, 0.85], [0.45, 0.6], [0.8, 0]])
			pose[RHA] = _curve(t, [[0, 0], [0.2, -0.35], [0.8, 0]])
			pose[RK] = _curve(t, [[0, 0.4], [0.2, 0.15], [0.6, 0.3]])
			pose[LK] = _curve(t, [[0, 0.3], [0.2, 0.75], [0.7, 0.3]])
			pose[RY] = _curve(t, [[0, 0], [0.2, -0.2], [0.7, 0]])
			pose[RP] = _curve(t, [[0, 0], [0.2, 0.25], [0.7, 0]])
			pose[LSA] = 0.8
			pose[RSA] = 0.7
			if clip == "tackle_trip":
				pose[RHA] = _curve(t, [[0, 0], [0.25, -0.55], [0.6, -0.3], [0.9, 0]])
		"block":
			pose[RY] = _curve(t, [[0, 0], [0.2, 0.25], [0.5, 0]])
			pose[LSF] = -0.6
			pose[RSF] = -0.6
			pose[LSA] = -0.1
			pose[RSA] = -0.1
			pose[LE] = 0.3
			pose[RE] = 0.3
			pose[RW] = _curve(t, [[0, 0], [0.25, 0.6], [0.8, 0.2]])
			pose[HP] = -0.3
			pose[RK] = 0.4
			pose[LK] = 0.4
		"push":
			pose[LSF] = _curve(t, [[0, 0], [0.2, 1.4], [0.5, 1.2], [0.9, 0]])
			pose[RSF] = pose[LSF]
			pose[LE] = _curve(t, [[0, 0.6], [0.25, 0.1], [0.8, 0.5]])
			pose[RE] = pose[LE]
			pose[RP] = _curve(t, [[0, 0], [0.25, 0.25], [0.8, 0]])
		"hold_shirt":
			pose[RSF] = _curve(t, [[0, 0], [0.2, 1.5], [0.8, 1.3], [1, 0]])
			pose[RE] = 0.2
			pose[RP] = 0.15
			pose[ST] = -0.3
		"shoulder":
			pose[RR] = _curve(t, [[0, 0], [0.2, 0.35], [0.5, 0.25], [0.8, 0]])
			pose[LSA] = _curve(t, [[0, 0.1], [0.2, -0.1]])
			pose[RSA] = 0.6
			pose[RY] = -0.08
		"defend_stance":
			pose[RY] = -0.14
			pose[LK] = 0.7
			pose[RK] = 0.7
			pose[LHF] = 0.45
			pose[RHF] = 0.45
			pose[RP] = 0.22
			pose[LSA] = 0.45
			pose[RSA] = 0.45
			pose[LE] = 0.8
			pose[RE] = 0.8
			pose[RW] = 0.35
		"stumble":
			pose[RP] = _curve(t, [[0, 0], [0.2, 0.4], [0.5, 0.15], [0.9, 0]])
			pose[LSA] = _curve(t, [[0, 0.2], [0.2, 1.3], [0.8, 0.2]])
			pose[RSA] = pose[LSA]
			pose[RY] = _curve(t, [[0, 0], [0.25, -0.15], [0.8, 0]])
			pose[LK] = 0.5
		"beaten":
			var side: float = float(params.get("side", 1.0)) if params.get("side", 1.0) else 1.0
			pose[RS] = _curve(t, [[0, 0], [0.3, side * 0.6], [0.8, side * 0.4]])
			pose[RR] = _curve(t, [[0, 0], [0.3, side * 0.45], [0.6, side * 0.2], [1, 0]])
			pose[RY] = _curve(t, [[0, 0], [0.3, -0.25], [0.8, -0.05]])
			pose[LSA] = _curve(t, [[0, 0.2], [0.3, 1.1], [1, 0.3]])
			pose[RSA] = pose[LSA]
			if side > 0.0:
				pose[LHA] = _curve(t, [[0, 0], [0.3, 0.5], [0.9, 0.1]])
			else:
				pose[RHA] = _curve(t, [[0, 0], [0.3, 0.5], [0.9, 0.1]])
			pose[HY] = _curve(t, [[0, 0], [0.5, -1.2 * side], [1, -0.6 * side]])
		"beaten_nutmeg":
			pose[LHA] = _curve(t, [[0, 0], [0.2, 0.35], [0.8, 0.1]])
			pose[RHA] = pose[LHA]
			pose[RY] = -0.08
			pose[HP] = _curve(t, [[0, 0.2], [0.3, 0.6], [0.6, -0.3]])
			pose[HY] = _curve(t, [[0, 0], [0.5, 0], [0.8, 2.4]])
			pose[RW] = _curve(t, [[0, 0], [0.6, 0], [1, 1.2]])
		"gk_ready":
			pose[RY] = -0.16 + (absf(sin(t * 5.0)) * 0.04 if params.get("bounce", false) else 0.0)
			pose[LK] = 0.75
			pose[RK] = 0.75
			pose[LHF] = 0.5
			pose[RHF] = 0.5
			pose[LHA] = 0.2
			pose[RHA] = 0.2
			pose[RP] = 0.25
			pose[LSA] = 0.55
			pose[RSA] = 0.55
			pose[LSF] = 0.35
			pose[RSF] = 0.35
			pose[LE] = 0.9
			pose[RE] = 0.9
			pose[HP] = -0.15
		"gk_dive", "gk_low":
			_apply_goalkeeper_dive(pose, t, duration, params, clip == "gk_low")
		"gk_rush":
			pose[RP] = 0.35
			pose[RY] = -0.12
			pose[LSA] = 0.7
			pose[RSA] = 0.7
			pose[LE] = 0.7
			pose[RE] = 0.7
			pose[LK] = 0.6
			pose[RK] = 0.6
		"gk_high":
			pose[RY] = _curve(t, [[0, -0.1], [0.15, -0.2], [0.45, 0.45], [0.9, 0]])
			pose[RSF] = _curve(t, [[0, 0.3], [0.35, 2.9], [0.9, 1]])
			pose[LSF] = _curve(t, [[0, 0.3], [0.35, 2.7], [0.9, 1]])
			pose[LE] = 0.1
			pose[RE] = 0.1
			pose[LK] = _curve(t, [[0, 0.7], [0.15, 1], [0.45, 0.3]])
			pose[RK] = pose[LK]
			pose[RR] = float(params.get("side", 0.0)) * 0.2
		"gk_tip":
			_apply_goalkeeper_tip(pose, t, duration, params)
		"gk_catch":
			pose[RY] = _curve(t, [[0, -0.12], [0.3, -0.18], [duration, -0.05]])
			pose[LSF] = _curve(t, [[0, 0.3], [0.25, 1.35], [duration, 1.1]])
			pose[RSF] = pose[LSF]
			pose[LE] = _curve(t, [[0, 0.6], [0.3, 1.5]])
			pose[RE] = pose[LE]
			pose[LSA] = -0.15
			pose[RSA] = -0.15
			pose[RP] = _curve(t, [[0, 0.2], [0.3, 0.4], [duration, 0.15]])
			pose[HP] = 0.2
			pose[LK] = 0.6
			pose[RK] = 0.6
		"gk_foot":
			var foot_side: float = float(params.get("side", 1.0)) if params.get("side", 1.0) else 1.0
			pose[LHA if foot_side > 0.0 else RHA] = _curve(t, [[0, 0], [0.3, 1.1], [0.9, 0.3], [duration, 0]])
			pose[RR] = _curve(t, [[0, 0], [0.3, -foot_side * 0.4], [duration, 0]])
			pose[RY] = _curve(t, [[0, -0.1], [0.3, -0.35], [duration, 0]])
			pose[LSA] = 1.0
			pose[RSA] = 1.0
		"gk_claim":
			pose[RY] = _curve(t, [[0, 0], [0.15, -0.15], [0.45, 0.5], [0.9, 0]])
			pose[LSF] = _curve(t, [[0, 0.2], [0.35, 2.7], [0.6, 1.4], [1, 1.1]])
			pose[RSF] = pose[LSF]
			pose[LE] = _curve(t, [[0, 0.4], [0.35, 0.2], [0.7, 1.4]])
			pose[RE] = pose[LE]
			pose[RHF] = _curve(t, [[0, 0], [0.3, 1.2], [0.7, 0.2]])
			pose[RK] = _curve(t, [[0, 0.2], [0.3, 1.4], [0.7, 0.3]])
		"gk_down", "gk_slap":
			pose[RY] = _curve(t, [[0, 0], [0.5, -0.62], [duration - 0.5, -0.62], [duration, 0]])
			pose[RP] = _curve(t, [[0, 0], [0.5, -0.55], [duration - 0.5, -0.5], [duration, 0]])
			pose[LHF] = _curve(t, [[0, 0], [0.5, 1.3], [duration - 0.5, 1.2], [duration, 0]])
			pose[RHF] = pose[LHF]
			pose[LK] = _curve(t, [[0, 0.2], [0.5, 1.2]])
			pose[RK] = pose[LK]
			pose[LSF] = -0.4
			pose[RSF] = -0.4
			pose[LSA] = 0.35
			pose[RSA] = 0.35
			pose[HP] = 0.35
			if clip == "gk_slap":
				pose[RSF] = 1.0 + sin(t * 9.0) * 0.7
				pose[RE] = 0.3
		"gk_throw":
			pose[RSF] = _curve(t, [[0, 0.8], [0.25, -0.8], [0.42, 2.2], [0.7, 1.4], [duration, 0.3]])
			pose[RE] = 0.15
			pose[LSF] = 0.6
			pose[LSA] = 0.5
			pose[RP] = _curve(t, [[0, 0], [0.3, -0.15], [0.5, 0.3], [duration, 0]])
			pose[LHF] = _curve(t, [[0, 0], [0.35, 0.5], [duration, 0]])
			pose[ST] = _curve(t, [[0, 0], [0.3, 0.5], [0.55, -0.4], [duration, 0]])
		"whistle":
			pose[RSF] = _curve(t, [[0, 0], [0.2, 2.1], [0.7, 2.1], [0.9, 0]])
			pose[RSA] = -0.35
			pose[RE] = _curve(t, [[0, 0.3], [0.2, 2.3]])
			pose[HP] = -0.1
		"show_card":
			pose[RSF] = _curve(t, [[0, 0], [0.3, 3.05], [duration - 0.3, 3.05], [duration, 0]])
			pose[RE] = 0.05
			pose[RSA] = -0.1
			pose[HP] = -0.15
			pose[LSA] = 0.2
		"point_spot":
			pose[RSF] = _curve(t, [[0, 0], [0.3, 1.25], [duration - 0.2, 1.2], [duration, 0]])
			pose[RE] = 0.05
			pose[ST] = -0.25
			pose[HY] = -0.3
		"advantage":
			pose[LSF] = _curve(t, [[0, 0], [0.25, 1.5], [duration - 0.2, 1.4], [duration, 0]])
			pose[RSF] = pose[LSF]
			pose[LE] = 0.1
			pose[RE] = 0.1
			pose[LSA] = -0.1
			pose[RSA] = -0.1
		"signal_ifk":
			pose[RSF] = _curve(t, [[0, 0], [0.3, 3.0], [duration - 0.2, 3.0], [duration, 0]])
			pose[RE] = 0.05
		"flag_up":
			pose[RSF] = _curve(t, [[0, 0], [0.25, 3.05], [duration - 0.3, 3], [duration, 0]])
			pose[RE] = 0.05
		"flag_corner", "flag_point":
			pose[RSF] = _curve(t, [[0, 0], [0.3, 1.2 if clip == "flag_corner" else 1.4], [duration, 0]])
			pose[RSA] = 0.6 if clip == "flag_corner" else pose[RSA]
			pose[RE] = 0.05
		"arms_up":
			var wave: float = sin(t * 7.0) * 0.15
			pose[LSF] = _curve(t, [[0, 0], [0.25, 2.9], [duration - 0.2, 2.8], [duration, 0]]) + wave
			pose[RSF] = _curve(t, [[0, 0], [0.25, 2.9], [duration - 0.2, 2.8], [duration, 0]]) - wave
			pose[LSA] = 0.3
			pose[RSA] = 0.3
			pose[LE] = 0.2
			pose[RE] = 0.2
			pose[HP] = -0.3
		"run_celebrate":
			pose[LSF] = 2.6 + sin(t * 9.0) * 0.25
			pose[RSF] = 2.6 - sin(t * 9.0) * 0.25
			pose[LSA] = 0.5
			pose[RSA] = 0.5
			pose[LE] = 0.3
			pose[RE] = 0.3
			pose[HP] = -0.25
		"run_airplane":
			pose[LSA] = 1.55
			pose[RSA] = 1.55
			pose[LSF] = 0.0
			pose[RSF] = 0.0
			pose[LE] = 0.05
			pose[RE] = 0.05
			pose[RR] = sin(t * 2.2) * 0.35
			pose[HP] = -0.2
		"griddy":
			var beat := t * TAU / 0.8
			var step := sin(beat)
			var scoop := smoothstep(-0.55, 0.95, -cos(beat * 2.0 - 0.75))
			_brace(pose, 0.28 + 0.32 * (1.0 - absf(step)), 0.09)
			pose[RS] = -step * 0.09
			pose[SB] = 0.19 + 0.07 * cos(beat * 2.0)
			pose[ST] = -0.18 * step
			pose[HP] = 0.19 - 0.22 * scoop
			for side in 2:
				var lift := maxf(0.0, step if side == 0 else -step)
				var hip := LHF + side * 4
				var arm := LSF + side * 3
				pose[hip] += 0.73 * lift
				pose[hip+2] += 0.49 * lift
				pose[hip+3] += 0.24 * lift
				pose[arm] = -0.48 + 1.75 * scoop + 0.16 * lift
				pose[arm+1] = 0.34 + 0.33 * scoop
				pose[arm+2] = 0.36 + 1.82 * scoop
		"shush":
			_brace(pose, 0.27, 0.16)
			pose[RS] = 0.055 * sin(t * 2.1)
			pose[SB] = 0.13 + 0.045 * sin(t * 2.8)
			pose[ST] = 0.12 * sin(t * 2.1)
			pose[HP] = -0.03
			pose[HY] = 0.0
			# With the forearm folded above the shoulder, positive abduction brings fingertips inward.
			pose[RSF] = 1.23
			pose[RSA] = 0.91
			pose[RE] = 2.27
			pose[LSA] = 0.65 + 0.38 * smoothstep(0.4, 1.15, t)
			pose[LSF] = -0.2
			pose[LE] = 0.35
		"siuuu":
			var wind := smoothstep(0.0, 0.21, t) * (1.0 - smoothstep(0.21, 0.35, t))
			var flight := clampf((t - 0.29) / 0.54, 0.0, 1.0)
			var jump := 4.0 * flight * (1.0 - flight)
			var open := smoothstep(0.49, 0.91, t)
			var impact := smoothstep(0.72, 0.91, t) * (1.0 - smoothstep(0.91, 1.24, t))
			_brace(pose, 0.32 + wind * 0.8 + impact * 0.81 + jump * 0.42, 0.1 + open * 0.34)
			pose[RY] += 0.41 * jump
			pose[RW] = -0.54 * wind + jump * 0.65
			pose[ST] = 0.32 * jump - 0.09 * wind
			pose[SB] = 0.34 * (wind + impact) - 0.11 * open
			pose[HP] = -0.16 * open
			pose[MO] = open
			pose[LSF] = 2.95 * (smoothstep(0.13, 0.46, t) - open) - 0.45 * (wind + open)
			pose[RSF] = pose[LSF]
			pose[LSA] = 0.24 + 0.48 * open + 0.11 * sin(t * 5.5)
			pose[RSA] = pose[LSA]
			pose[LE] = 0.21 + 0.5 * wind + 0.32 * impact
			pose[RE] = pose[LE]
		"knee_slide":
			_apply_knee_slide(pose, t, duration)
		"hug":
			pose[LSF] = 1.35
			pose[RSF] = 1.35
			pose[LSA] = 0.5
			pose[RSA] = 0.5
			pose[LE] = 1.2
			pose[RE] = 1.2
			pose[RP] = 0.2
			pose[RY] = absf(sin(t * 5.0)) * 0.05
			pose[HY] = sin(t * 2.0) * 0.3

		"corner_pose":
			pose[RSF] = 2.9
			pose[RE] = 0.05
			pose[LSA] = 0.45
			pose[LE] = 1.7
			pose[LSF] = 0.3
			pose[HP] = -0.3
			pose[RY] = absf(sin(t * 4.0)) * 0.08
		"arms_wide":
			var sway := sin(t * 2.25)
			var lift := smoothstep(0.65, 1.5, t) * (0.25 + 0.16 * sin(t * 3.2))
			_brace(pose, 0.31 + 0.08 * sway, 0.22)
			pose[RS] = 0.055 * sway
			pose[ST] = 0.27 * sway
			pose[SS] = -0.08 * sway
			pose[HY] = -0.2 * sway
			pose[LSA] = 1.5 + lift
			pose[RSA] = 1.5 + lift
			pose[LSF] = 0.25
			pose[RSF] = 0.25
			pose[LE] = 0.05
			pose[RE] = 0.05
			pose[HP] = -0.45 + lift
			pose[RP] = -0.1
		"punch_air":
			var wave := sin(t * 6.0)
			var punch := maxf(0.0, wave)
			var pull := maxf(0.0, -wave)
			_brace(pose, 0.26 + 0.46 * pull, 0.11)
			pose[RHF] += 0.63 * punch
			pose[RK] += 0.72 * punch
			pose[RS] = 0.075 * punch
			pose[ST] = 0.25 * wave
			pose[SS] = -0.12 * punch
			pose[RSF] = 2.5 + punch * 0.5 - pull * 1.95
			pose[RSA] = 0.25 - punch * 0.15
			pose[RE] = 0.6 - punch * 0.55 + pull * 1.05
			pose[LSF] = 0.18 - 0.45 * punch
			pose[LSA] = 0.4
			pose[LE] = 1.4
			pose[RY] = punch * 0.12 + pull * pose[RY]
			pose[HP] = -0.3
		"jump_joy":
			var jump: float = maxf(0.0, sin(t * 6.5))
			pose[RY] = jump * 0.4
			pose[LK] = 0.3 + (1.0 - jump) * 0.7
			pose[RK] = pose[LK]
			pose[LSF] = 2.7
			pose[RSF] = 2.7
			pose[LSA] = 0.4
			pose[RSA] = 0.4
			pose[HP] = -0.35
		"dance":
			var dance_sine: float = sin(t * 6.0)
			pose[RR] = dance_sine * 0.18
			pose[SS] = dance_sine * 0.15
			pose[LSF] = 1.2 + dance_sine * 0.6
			pose[RSF] = 1.2 - dance_sine * 0.6
			pose[LE] = 1.4
			pose[RE] = 1.4
			pose[LK] = 0.4 + maxf(0.0, dance_sine) * 0.4
			pose[RK] = 0.4 + maxf(0.0, -dance_sine) * 0.4
			pose[HY] = dance_sine * 0.3
			pose[RY] = -0.05 + absf(dance_sine) * 0.05
		"crowd_wave":
			pose[LSF] = 2.8
			pose[RSF] = 2.8
			pose[LSA] = 0.6 + sin(t * 5.0) * 0.25
			pose[RSA] = 0.6 + sin(t * 5.0 + 1.0) * 0.25
			pose[HP] = -0.3
		"point_sky":
			pose[LSF] = 2.95
			pose[RSF] = 2.95
			pose[LE] = 0.05
			pose[RE] = 0.05
			pose[HP] = -0.6
			pose[RP] = -0.1
		"heart":
			pose[LSF] = 1.5
			pose[RSF] = 1.5
			pose[LSA] = -0.35
			pose[RSA] = -0.35
			pose[LE] = 1.9
			pose[RE] = 1.9
			pose[HP] = 0.05
		"badge":
			pose[RSF] = 1.05
			pose[RSA] = -0.55
			pose[RE] = 2.2
			pose[LSA] = 0.5
			pose[LSF] = _curve(t, [[0, 0], [0.6, 0], [1, 1.5]])
			pose[LE] = _curve(t, [[0, 0.3], [1, 2.1]])
			pose[HP] = _curve(t, [[0, -0.3], [1, 0.35], [1.6, -0.2]])
		"arms_crossed":
			pose[LSF] = 0.95
			pose[RSF] = 0.95
			pose[LSA] = -0.55
			pose[RSA] = -0.55
			pose[LE] = 2.3
			pose[RE] = 2.3
			pose[HP] = -0.15
			pose[RP] = -0.08
		"scream":
			pose[RP] = 0.35
			pose[SB] = 0.2
			pose[LSF] = -0.55
			pose[RSF] = -0.55
			pose[LSA] = 0.55
			pose[RSA] = 0.55
			pose[LE] = 1.2
			pose[RE] = 1.2
			pose[MO] = 1.0
			pose[LK] = 0.5
			pose[RK] = 0.5
			pose[RY] = -0.08
			pose[HP] = -0.2
		"pose":
			pose[RSF] = 2.2
			pose[RSA] = -0.6
			pose[RE] = 2.4
			pose[LSA] = 0.5
			pose[LE] = 1.5
			pose[LSF] = -0.2
			pose[HP] = -0.2
			pose[HY] = 0.3
		"robot":
			var robot_side: bool = int(floor(t * 3.0)) % 2 != 0
			pose[LSF] = 1.6 if robot_side else 0.0
			pose[RSF] = 0.0 if robot_side else 1.6
			pose[LE] = 1.6 if robot_side else 0.0
			pose[RE] = 0.0 if robot_side else 1.6
			pose[HY] = 0.5 if robot_side else -0.5
			pose[RR] = 0.08 if robot_side else -0.08
		"hands_head":
			pose[LSF] = _curve(t, [[0, 0], [0.3, 2.45], [duration - 0.3, 2.4], [duration, 0]])
			pose[RSF] = pose[LSF]
			pose[LSA] = _curve(t, [[0, 0.1], [0.3, 0.95], [duration, 0.1]])
			pose[RSA] = pose[LSA]
			pose[LE] = _curve(t, [[0, 0.2], [0.3, 2.25], [duration, 0.2]])
			pose[RE] = pose[LE]
			pose[HP] = _curve(t, [[0, 0], [0.4, -0.3], [duration, 0]])
		"hands_hips":
			pose[LSF] = 0.15
			pose[RSF] = 0.15
			pose[LSA] = 0.55
			pose[RSA] = 0.55
			pose[LE] = 1.65
			pose[RE] = 1.65
			pose[HP] = 0.35
			pose[SB] = 0.08
		"kneel":
			pose[RY] = _curve(t, [[0, 0], [0.4, -0.45], [duration - 0.4, -0.45], [duration, 0]])
			pose[LK] = _curve(t, [[0, 0.2], [0.4, 1.65]])
			pose[LHF] = _curve(t, [[0, 0], [0.4, -0.15]])
			pose[RHF] = _curve(t, [[0, 0], [0.4, 1.3]])
			pose[RK] = _curve(t, [[0, 0.2], [0.4, 1.6]])
			pose[HP] = 0.55
			pose[SB] = 0.2
			pose[LSF] = 0.3
			pose[RSF] = 0.6
			pose[RE] = 1.5
		"protest":
			var protest_sine: float = sin(t * 4.0)
			pose[LSF] = 0.75 + protest_sine * 0.15
			pose[RSF] = 0.75 - protest_sine * 0.15
			pose[LSA] = 0.75
			pose[RSA] = 0.75
			pose[LE] = 0.55
			pose[RE] = 0.55
			pose[HY] = protest_sine * 0.25
			pose[HP] = -0.1
		"point":
			pose[RSF] = _curve(t, [[0, 0], [0.25, 1.55], [duration - 0.2, 1.5], [duration, 0]])
			pose[RE] = 0.05
			pose[RSA] = 0.1
		"frustration":
			pose[LSF] = _curve(t, [[0, 0], [0.2, -0.3], [0.5, 0.2]])
			pose[RSF] = pose[LSF]
			pose[LSA] = 0.4
			pose[RSA] = 0.4
			pose[RP] = 0.25
			pose[HP] = 0.5
			pose[RHF] = _curve(t, [[0, 0], [0.25, 0.6], [0.5, 0]])
		"wall":
			pose[LSF] = 0.35
			pose[RSF] = 0.35
			pose[LSA] = -0.25
			pose[RSA] = -0.25
			pose[LE] = 1.7
			pose[RE] = 1.7
			pose[RY] = maxf(0.0, sin((t - 2.4) * 4.0)) * 0.35 * (1.0 if t > 2.4 and t < 3.2 else 0.0)
		"jostle":
			var jostle_sine: float = sin(t * 5.0)
			pose[LSF] = 0.6 + jostle_sine * 0.3
			pose[RSF] = 0.6 - jostle_sine * 0.3
			pose[LE] = 0.9
			pose[RE] = 0.9
			pose[RR] = sin(t * 3.0) * 0.08
		"throw_in":
			pose[LSF] = _curve(t, [[0, 0.4], [0.24, 2.8], [0.36, 2.3], [0.49, 1.15], [duration, 0.2]])
			pose[RSF] = pose[LSF]
			pose[LE] = _curve(t, [[0, 0.4], [0.24, 1.5], [0.36, 0.18], [duration, 0.3]])
			pose[RE] = pose[LE]
			pose[RP] = _curve(t, [[0, 0], [0.6, -0.3], [0.85, 0.25], [duration, 0]])
			pose[HP] = _curve(t, [[0, 0], [0.6, -0.25], [0.9, 0.1]])
			pose[LHF] = 0.25
			pose[RHF] = -0.2
		"call":
			pose[RSF] = _curve(t, [[0, 0], [0.2, 2.6], [duration - 0.15, 2.6], [duration, 0]]) + sin(t * 9.0) * 0.12
			pose[RE] = 0.25
			pose[HY] = 0.2
		"arm_signal":
			pose[LSF] = _curve(t, [[0, 0], [0.25, 2.9], [duration - 0.2, 2.9], [duration, 0]])
			pose[LE] = 0.1
		"skill_short":
			pose[RHA] = _curve(t, [[0, 0], [0.2, -0.3], [0.4, 0]])
			pose[RR] = _curve(t, [[0, 0], [0.25, 0.15], [0.6, 0]])
		"skill_direction":
			pose[RR] = _curve(t, [[0, 0], [0.3, 0.35], [0.7, 0]])
			pose[SS] = _curve(t, [[0, 0], [0.3, 0.2], [0.7, 0]])
			pose[RY] = -0.06
		"skill_speed":
			pose[RP] = 0.3
			pose[RHF] = _curve(t, [[0, 0], [0.15, 0.6], [0.35, 0]])
		"skill_cutIn":
			pose[RR] = _curve(t, [[0, 0], [0.3, -0.3], [0.7, 0]])
			pose[RHA] = _curve(t, [[0, 0], [0.25, -0.5], [0.6, 0]])
			pose[RW] = _curve(t, [[0, 0], [0.4, -0.5], [0.8, -0.2]])
		"skill_bodyFeint":
			pose[RR] = _curve(t, [[0, 0], [0.3, 0.42], [0.6, -0.4], [0.9, 0]])
			pose[SS] = _curve(t, [[0, 0], [0.3, 0.3], [0.6, -0.3], [0.9, 0]])
			pose[LSA] = 0.7
			pose[RSA] = 0.7
			pose[RY] = -0.08
		"skill_drag":
			pose[RHF] = _curve(t, [[0, 0], [0.25, 0.45], [0.55, -0.25], [0.9, 0]])
			pose[RK] = _curve(t, [[0, 0.2], [0.3, 0.8], [0.7, 0.3]])
			pose[RP] = -0.12
			pose[RW] = _curve(t, [[0, 0], [0.6, 0.6], [1, 0.3]])
		"skill_sharpCut":
			pose[RR] = _curve(t, [[0, 0], [0.25, 0.45], [0.6, 0]])
			pose[RY] = _curve(t, [[0, 0], [0.25, -0.15], [0.6, 0]])
			pose[RHA] = _curve(t, [[0, 0], [0.25, -0.55], [0.5, 0]])
		"skill_turn":
			pose[RW] = fposmod(_curve(t, [[0, 0], [duration * 0.8, TAU], [duration, TAU]]), TAU)
			pose[RY] = -0.08
			pose[LSA] = 0.6
			pose[RSA] = 0.6
			pose[RHF] = _curve(t, [[0, 0], [0.2, 0.3], [0.5, -0.2], [0.8, 0]])
		"skill_shotFeint":
			pose[RHF] = _curve(t, [[0, 0], [0.25, -0.85], [0.42, 0.15], [0.6, -0.1], [0.9, 0]])
			pose[RK] = _curve(t, [[0, 0.2], [0.25, 1.3], [0.45, 0.4]])
			pose[LSA] = _curve(t, [[0, 0.2], [0.25, 1], [0.7, 0.3]])
			pose[ST] = _curve(t, [[0, 0], [0.25, -0.3], [0.5, 0.1], [0.8, 0]])
		"skill_stepover":
			var sweep := sin(clampf(t / 0.52, 0.0, 1.0) * PI)
			pose[RHF] += 0.72 * sweep
			pose[RHA] += lerpf(-0.26, 0.48, smoothstep(0.12, 0.37, t)) * sweep
			pose[RK] += 0.67 * sweep
			pose[RA] += 0.26 * sweep
			pose[RR] -= 0.16 * sweep
			pose[LSA] += 0.24 * sweep
		"skill_flick":
			pose[RHF] = _curve(t, [[0, 0], [0.2, 0.2], [0.32, 1], [0.6, 0.2]])
			pose[RA] = _curve(t, [[0, 0], [0.3, -0.6], [0.6, 0]])
			pose[RY] = _curve(t, [[0, 0], [0.35, 0.1], [0.6, 0]])
		"skill_rainbow":
			pose[RK] = _curve(t, [[0, 0.2], [0.25, 1.6], [0.38, 2.1], [0.6, 0.6]])
			pose[RHF] = _curve(t, [[0, 0], [0.3, -0.5], [0.5, 0.2], [0.8, 0]])
			pose[LHF] = _curve(t, [[0, 0], [0.3, 0.4], [0.6, 0]])
			pose[RY] = _curve(t, [[0, 0], [0.35, 0.25], [0.7, 0]])
			pose[LSA] = 0.9
			pose[RSA] = 0.9
		"skill_nutmeg":
			pose[RHF] = _curve(t, [[0, 0], [0.15, -0.35], [0.28, 0.45], [0.55, 0]])
			pose[RP] = 0.2
			pose[HP] = 0.3
		"skill_sombrero":
			pose[RHF] = _curve(t, [[0, 0], [0.2, 0.25], [0.32, 1.05], [0.6, 0.2]])
			pose[RA] = _curve(t, [[0, 0], [0.28, 0.7], [0.5, 0]])
			pose[RY] = _curve(t, [[0, 0], [0.4, 0.25], [0.8, 0]])
			pose[HP] = -0.3
		"skill_elastico":
			pose[RHA] = _curve(t, [[0, 0], [0.22, 0.55], [0.38, -0.5], [0.7, 0]])
			pose[RK] = 0.45
			pose[RR] = _curve(t, [[0, 0], [0.22, 0.3], [0.4, -0.35], [0.8, 0]])
			pose[LSA] = 0.8
			pose[RSA] = 0.6
		"idle_bounce":
			var bounce: float = absf(sin(t * 4.6))
			pose[LK] = 0.12 + bounce * 0.2
			pose[RK] = 0.12 + bounce * 0.2
			pose[LHF] = bounce * 0.08
			pose[RHF] = bounce * 0.08
			pose[RY] = -bounce * 0.035
			pose[LSF] = sin(t * 4.6) * 0.25
			pose[RSF] = -sin(t * 4.6) * 0.25
			pose[LE] = 0.5
			pose[RE] = 0.5
		"anthem":
			pose[LSF] = -0.28
			pose[RSF] = -0.28
			pose[LSA] = 0.18
			pose[RSA] = 0.18
			pose[LE] = 0.95
			pose[RE] = 0.95
			pose[HP] = -0.06 + sin(t * 0.9) * 0.02
			pose[SB] = sin(t * 1.5) * 0.03
		"arm_over":
			pose[LSA] = 1.25
			pose[RSA] = 1.25
			pose[LSF] = 0.35
			pose[RSF] = 0.35
			pose[LE] = 1.25
			pose[RE] = 1.25
			pose[HP] = -0.05
			pose[SB] = sin(t * 1.4) * 0.025
			pose[RR] = sin(t * 0.7) * 0.03
		"hand_chest":
			pose[RSF] = 1.05
			pose[RSA] = -0.35
			pose[RE] = 2.15
			pose[LSF] = -0.2
			pose[LSA] = 0.15
			pose[LE] = 0.5
			pose[HP] = -0.08
		"handshake":
			pose[RSF] = _curve(t, [[0, 0], [0.28, 0.95], [duration - 0.22, 0.95], [duration, 0]]) + (sin(t * 15.0) * 0.07 if t > 0.3 and t < duration - 0.25 else 0.0)
			pose[RE] = 0.4
			pose[RSA] = 0.05
			pose[HP] = 0.12
			pose[HY] = 0.15
			pose[RP] = 0.06
		"applaud":
			var clap: float = absf(sin(t * 11.0))
			pose[LSF] = 0.95
			pose[RSF] = 0.95
			pose[LE] = 1.25
			pose[RE] = 1.25
			pose[LSA] = -0.32 + clap * 0.3
			pose[RSA] = -0.32 + clap * 0.3
			pose[HP] = -0.1
		"wave":
			pose[RSF] = 2.55
			pose[RSA] = 0.45 + sin(t * 8.0) * 0.35
			pose[RE] = 0.35
			pose[HY] = 0.2
			pose[HP] = -0.25
		"look_around":
			pose[HY] = sin(t * 0.75) * 0.75
			pose[HP] = -0.28 + sin(t * 0.5) * 0.08
		"coin_toss":
			pose[RSF] = _curve(t, [[0, 0.5], [0.25, 1.1], [0.45, 2.4], [0.9, 1.5], [duration, 0.4]])
			pose[RE] = _curve(t, [[0, 1.5], [0.4, 0.25], [duration, 1.1]])
			pose[HP] = _curve(t, [[0, 0], [0.5, -0.6], [1.1, -0.3], [duration, 0]])
		"trophy_hold":
			pose[LSF] = 1.15
			pose[RSF] = 1.15
			pose[LE] = 1.05
			pose[RE] = 1.05
			pose[LSA] = -0.12
			pose[RSA] = -0.12
			pose[HP] = 0.05
		"trophy_lift":
			var trophy_up: float = _curve(t, [[0, 1.1], [0.7, 2.95], [duration - 0.3, 2.95], [duration, 1.1]])
			var trophy_bob: float = sin(t * 5.0) * 0.05
			pose[LSF] = trophy_up + trophy_bob
			pose[RSF] = trophy_up + trophy_bob
			pose[LSA] = 0.22
			pose[RSA] = 0.22
			pose[LE] = _curve(t, [[0, 1.05], [0.7, 0.3]])
			pose[RE] = pose[LE]
			pose[HP] = -0.45
			pose[RY] = maxf(0.0, sin(t * 5.5)) * 0.12 * clampf((t - 0.8) / 0.3, 0.0, 1.0)
		"stretch":
			var stretch_sine: float = sin(t * 2.2)
			pose[RHF] = 0.6 + stretch_sine * 0.5
			pose[RK] = 0.2
			pose[LSA] = 1.2
			pose[RSA] = 1.2
			pose[LE] = 0.1
			pose[RE] = 0.1
		"sad_stand":
			pose[HP] = 0.5
			pose[SB] = 0.15
			pose[LSF] = 0.05
			pose[RSF] = 0.05
			pose[LE] = 0.2
			pose[RE] = 0.2
			pose[LSA] = 0.05
			pose[RSA] = 0.05
		"sit_grass":
			pose[RY] = _curve(t, [[0, 0], [0.6, -0.62], [duration - 0.5, -0.62], [duration, 0]])
			pose[LHF] = _curve(t, [[0, 0], [0.6, 1.5]])
			pose[RHF] = pose[LHF]
			pose[LK] = _curve(t, [[0, 0.2], [0.6, 1.2]])
			pose[RK] = pose[LK]
			pose[SB] = 0.25
			pose[HP] = 0.35
			pose[LSF] = -0.5
			pose[RSF] = -0.5
			pose[LE] = 0.2
			pose[RE] = 0.2
func _apply_kick(pose: Array[float], t: float, config: Array) -> void:
	var power: float = config[0]
	var lean: float = config[1]
	var wrap: float = config[2]
	pose[RHF] = _curve(t, [[0, 0], [0.2, -0.95 * power - 0.2], [0.32, 0.35], [0.5, 0.95 * power + 0.2], [0.85, 0.1], [1.1, 0]])
	pose[RK] = _curve(t, [[0, 0.2], [0.2, 1.5], [0.32, 0.25], [0.55, 0.35], [0.9, 0.2]])
	pose[RA] = _curve(t, [[0, 0], [0.3, -0.5], [0.6, 0]])
	pose[RHA] = _curve(t, [[0, 0], [0.25, 0.15], [0.4, -wrap], [0.8, 0]])
	pose[LK] = _curve(t, [[0, 0.25], [0.3, 0.45], [0.6, 0.25]])
	pose[LHF] = _curve(t, [[0, 0.1], [0.3, 0.25], [0.7, 0]])
	pose[LSA] = _curve(t, [[0, 0.2], [0.25, 1.1], [0.5, 0.9], [1, 0.2]])
	pose[LSF] = _curve(t, [[0, 0], [0.3, 0.4], [0.8, 0]])
	pose[RSA] = _curve(t, [[0, 0.2], [0.3, 0.6], [0.8, 0.2]])
	pose[RSF] = _curve(t, [[0, 0], [0.3, -0.5], [0.8, 0]])
	pose[ST] = _curve(t, [[0, 0], [0.2, -0.35], [0.4, 0.3], [0.8, 0]])
	pose[RP] = _curve(t, [[0, 0.08], [0.3, -lean], [0.6, -lean * 0.6], [1, 0]])
	pose[RY] = _curve(t, [[0, 0], [0.3, -0.06], [0.6, 0]])
	pose[HP] = _curve(t, [[0, 0.2], [0.35, 0.35], [0.8, 0]])
	pose[RR] = _curve(t, [[0, 0], [0.3, 0.12], [0.8, 0]])

func _apply_header(pose: Array[float], t: float, jump: bool) -> void:
	if not jump:
		pose[RY] = _curve(t, [[0, 0], [0.15, -0.12], [0.45, 0.35], [0.8, 0]])
		pose[HP] = _curve(t, [[0, 0], [0.35, -0.45], [0.47, 0.5], [0.7, 0]])
		pose[LSF] = _curve(t, [[0, 0], [0.35, 0.8], [0.7, 0]])
		pose[RSF] = pose[LSF]
		pose[LSA] = 0.6
		pose[RSA] = 0.6
		pose[LK] = _curve(t, [[0, 0.2], [0.15, 1], [0.45, 0.6], [0.8, 0.2]])
		pose[RK] = pose[LK]
		return
	pose[RY] = _curve(t, [[0, 0], [0.12, -0.15], [0.45, 0.55], [0.8, 0.05], [1.1, 0]])
	pose[HP] = _curve(t, [[0, 0], [0.35, -0.5], [0.47, 0.45], [0.75, 0]])
	pose[LSA] = _curve(t, [[0, 0.2], [0.3, 1.4], [0.7, 0.6]])
	pose[RSA] = _curve(t, [[0, 0.2], [0.3, 1.2], [0.7, 0.6]])
	pose[LSF] = 0.4
	pose[RSF] = 0.3
	pose[LK] = _curve(t, [[0, 0.2], [0.12, 1.1], [0.45, 0.9], [0.8, 0.3]])
	pose[RK] = _curve(t, [[0, 0.2], [0.12, 1.1], [0.45, 0.6], [0.8, 0.3]])
	pose[LHF] = _curve(t, [[0, 0], [0.45, 0.5], [0.8, 0]])
	pose[RP] = _curve(t, [[0, 0], [0.45, -0.15], [0.7, 0.1]])

func _apply_fall(pose: Array[float], t: float, duration: float, direction: float) -> void:
	var up: float = maxf(1.1, duration - 0.75)
	pose[RP] = _curve(t, [[0, 0], [0.3, 0.5 * direction], [0.6, 1.45 * direction], [up, 1.45 * direction], [duration, 0]])
	pose[RY] = _curve(t, [[0, 0], [0.35, -0.3], [0.6, -0.82], [up, -0.82], [duration - 0.25, -0.5], [duration, 0]])
	pose[LSF] = _curve(t, [[0, 0], [0.4, 1.8 if direction > 0.0 else -0.4], [up, 2.3 if direction > 0.0 else 0.2], [duration, 0]])
	pose[RSF] = pose[LSF]
	pose[LSA] = _curve(t, [[0, 0.2], [0.4, 0.6], [up, 0.4], [duration, 0.2]])
	pose[RSA] = pose[LSA]
	pose[LK] = _curve(t, [[0, 0.2], [0.5, 0.4], [up, 0.3], [duration - 0.25, 1.2], [duration, 0.2]])
	pose[RK] = pose[LK]
	pose[HP] = _curve(t, [[0, 0], [0.6, -0.5 * direction], [up, -0.4 * direction], [duration, 0]])
	pose[RR] = _curve(t, [[0, 0], [0.7, 0.15], [up, 0.25], [duration, 0]])

func _apply_slide(pose: Array[float], t: float, duration: float) -> void:
	var hold: float = maxf(0.9, duration - 0.5)
	pose[RY] = _curve(t, [[0, 0], [0.25, -0.45], [0.4, -0.7], [hold, -0.7], [duration, 0]])
	pose[RP] = _curve(t, [[0, 0], [0.3, -1.05], [hold, -1.0], [duration, 0]])
	pose[RHF] = _curve(t, [[0, 0], [0.3, 1.35], [hold, 1.2], [duration, 0]])
	pose[RK] = _curve(t, [[0, 0.3], [0.3, 0.05], [hold, 0.2], [duration, 0.2]])
	pose[LHF] = _curve(t, [[0, 0], [0.3, 0.3], [hold, 0.4], [duration, 0]])
	pose[LK] = _curve(t, [[0, 0.3], [0.3, 1.7], [hold, 1.6], [duration, 0.3]])
	pose[LSA] = _curve(t, [[0, 0.2], [0.3, 1.2], [duration, 0.2]])
	pose[RSA] = _curve(t, [[0, 0.2], [0.3, 0.9], [duration, 0.2]])
	pose[LSF] = _curve(t, [[0, 0], [0.3, -0.6], [duration, 0]])
	pose[RSF] = pose[LSF]
	pose[RF] = _curve(t, [[0, 0], [0.4, 0.8], [hold, 1.2], [duration, 1.2]])
	pose[HP] = 0.35

func _apply_goalkeeper_dive(pose: Array[float], t: float, duration: float, params: Dictionary, low: bool) -> void:
	var side: float = float(params.get("side", 1.0)) if params.get("side", 1.0) else 1.0
	var height_value: float = 0.2 if low else float(params.get("height", 1.0))
	var height: float = clampf(height_value - 0.6, -0.4, 1.4)
	var land := 0.75
	pose[RR] = _curve(t, [[0, 0], [0.15, side * 0.2], [0.45, side * 1.3], [land, side * 1.45], [duration - 0.7, side * 1.45], [duration, 0]])
	pose[RY] = _curve(t, [[0, -0.12], [0.15, -0.2], [0.42, -0.1 + height * 0.55], [land, -0.78], [duration - 0.7, -0.78], [duration, 0]])
	var reach: float = float(params.get("reach", 0.6)) if params.get("reach", 0.6) else 0.6
	pose[RS] = _curve(t, [[0, 0], [0.42, side * reach * 0.6], [duration, side * reach * 0.6]])
	var up := 2.75
	if side > 0.0:
		pose[LSA] = _curve(t, [[0, 0.5], [0.4, up], [duration - 0.7, up - 0.2], [duration, 0.3]])
		pose[RSA] = _curve(t, [[0, 0.5], [0.4, up - 0.5], [duration - 0.7, up - 0.6], [duration, 0.3]])
	else:
		pose[RSA] = _curve(t, [[0, 0.5], [0.4, up], [duration - 0.7, up - 0.2], [duration, 0.3]])
		pose[LSA] = _curve(t, [[0, 0.5], [0.4, up - 0.5], [duration - 0.7, up - 0.6], [duration, 0.3]])
	pose[LE] = 0.15
	pose[RE] = 0.15
	pose[LK] = _curve(t, [[0, 0.7], [0.3, 0.2], [land, 0.5]])
	pose[RK] = pose[LK]
	pose[RHA if side > 0.0 else LHA] = _curve(t, [[0, 0], [0.3, 0.4], [land, 0.2]])
	pose[HP] = -0.2
	pose[HR] = -side * 0.3

func _apply_goalkeeper_tip(pose: Array[float], t: float, duration: float, params: Dictionary) -> void:
	var side: float = float(params.get("side", 1.0)) if params.get("side", 1.0) else 1.0
	_apply_source_clip(pose, "gk_high", t, duration, params)
	pose[RR] = _curve(t, [[0, 0], [0.4, side * 0.6], [1, side * 0.9], [duration, 0]])
	pose[RY] = _curve(t, [[0, -0.1], [0.15, -0.2], [0.45, 0.55], [1, -0.6], [duration - 0.5, -0.7], [duration, 0]])
	pose[LSA if side > 0.0 else RSA] = _curve(t, [[0, 0.4], [0.35, 2.6], [1, 2]])

func _brace(pose: Array[float], bend: float, spread: float) -> void:
	pose[RY] = 0.853 * (cos(bend * 0.5) * cos(spread) - 1.0)
	pose[LHF] = bend * 0.5
	pose[RHF] = pose[LHF]
	pose[LK] = bend
	pose[RK] = bend
	pose[LHA] = spread
	pose[RHA] = spread
	pose[LA] = bend * 0.5
	pose[RA] = pose[LA]

func _apply_knee_slide(pose: Array[float], t: float, duration: float) -> void:
	# Travel is physical, not a root translation that snaps back on release.
	var drop := smoothstep(0.0, 0.35, t) * smoothstep(0.35, 1.05, duration - t)
	var arch := smoothstep(0.12, 0.62, t) * (1.0 - smoothstep(0.85, 1.75, t))
	var pump := smoothstep(1.0, 1.6, t) * (0.5 + 0.5 * sin(t * 4.8))
	# Follow the shortening shin projection; roll over the boot tips on entry and exit.
	pose[RY] = 0.408 * (cos(1.66 * drop) - 1.0) + 0.1 * sin(PI * drop)
	pose[SB] = 0.2 * (1.0 - drop) - 0.33 * arch
	pose[ST] = 0.12 * sin(2.6 * t)
	pose[LK] = 1.83 * drop
	pose[RK] = pose[LK]
	pose[LHF] = 0.17 * drop
	pose[RHF] = pose[LHF]
	pose[LHA] = 0.16 * drop
	pose[RHA] = pose[LHA]
	pose[LA] = -0.95 * drop
	pose[RA] = pose[LA]
	pose[LSA] = 0.45 + 1.08 * drop - 0.63 * pump
	pose[RSA] = pose[LSA]
	pose[LSF] = 0.14 - 0.43 * arch
	pose[RSF] = pose[LSF]
	pose[LE] = 0.17 + 1.12 * pump
	pose[RE] = pose[LE]
	pose[HP] = -0.18 * drop
	pose[MO] = drop

func _curve(time: float, points: Array) -> float:
	if time <= float(points[0][0]):
		return float(points[0][1])
	for index in range(1, points.size()):
		if time <= float(points[index][0]):
			var previous: Array = points[index - 1]
			var current: Array = points[index]
			var span: float = float(current[0]) - float(previous[0])
			if span == 0.0:
				span = 1.0
			var fraction: float = (time - float(previous[0])) / span
			var smooth: float = fraction * fraction * (3.0 - 2.0 * fraction)
			return float(previous[1]) + (float(current[1]) - float(previous[1])) * smooth
	return float(points[points.size() - 1][1])

func _mirror_left_foot(pose: Array[float]) -> void:
	var value: float = pose[LSF]
	pose[LSF] = pose[RSF]
	pose[RSF] = value
	value = pose[LSA]
	pose[LSA] = pose[RSA]
	pose[RSA] = value
	value = pose[LE]
	pose[LE] = pose[RE]
	pose[RE] = value
	value = pose[LHF]
	pose[LHF] = pose[RHF]
	pose[RHF] = value
	value = pose[LHA]
	pose[LHA] = pose[RHA]
	pose[RHA] = value
	value = pose[LK]
	pose[LK] = pose[RK]
	pose[RK] = value
	value = pose[LA]
	pose[LA] = pose[RA]
	pose[RA] = value
	pose[RR] = -pose[RR]
	pose[RW] = -pose[RW]
	pose[ST] = -pose[ST]
	pose[SS] = -pose[SS]
	pose[HY] = -pose[HY]
	pose[HR] = -pose[HR]
	pose[RS] = -pose[RS]

func face(out: Array[float], emotions: Array, time: float, base: String) -> void:
	if out.size() != 8:
		out.resize(8)
	var base_preset: Array = EMOTION_PRESETS.get(base, EMOTION_PRESETS["neutral"])
	for index in 8:
		out[index] = float(base_preset[index])
	for item: Variant in emotions:
		if not item is Dictionary:
			continue
		var start: float = float(item.get("t0", 0.0))
		var finish: float = float(item.get("t1", 0.0))
		if time < start - 0.01 or time > finish + 0.5:
			continue
		var target: Array = EMOTION_PRESETS.get(str(item.get("e", "")), [])
		if target.is_empty():
			continue
		var weight: float = minf(1.0, minf((time - start) / 0.35, (finish + 0.5 - time) / 0.5)) * float(item.get("k", 1.0))
		if weight <= 0.0:
			continue
		weight = clampf(weight, 0.0, 1.0)
		for index in 8:
			out[index] = lerpf(out[index], float(target[index]), weight)
