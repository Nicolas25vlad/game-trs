extends RefCounted

const BODY := preload("res://assets/players/body/athlete.glb")
const A := preload("res://game/trs_animation.gd")
const Gait := preload("res://assets/players/animation/gait.gd")
const THIGH := 0.445
const SHIN := 0.408
const SOLE := 0.087
const BONES := [&"Pelvis", &"Spine", &"Head", &"Arm_L", &"Elbow_L", &"Thigh_L", &"Shin_L", &"Foot_L", &"Arm_R", &"Elbow_R", &"Thigh_R", &"Shin_R", &"Foot_R"]
const MOTION_KEYS := ["body", "middle", "neck", "left_shoulder", "left_elbow", "left_thigh", "left_knee", "left_ankle", "right_shoulder", "right_elbow", "right_thigh", "right_knee", "right_ankle"]

var root: Node3D = BODY.instantiate()
var skeleton: Skeleton3D = root.get_node("Football/Skeleton3D")
var mesh: MeshInstance3D = skeleton.get_node("Athlete")
var head := Node3D.new()
var face_parts: Dictionary
var face_pose: Array[float] = []
var pose: Array[float] = []
var seed: float
var phase: float
var _previous := Vector3.INF
var _support: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _plant_heading: Array[float] = [0.0, 0.0]
var _foot_yaw: Array[float] = [0.0, 0.0]
var _strike_time := -INF
var _strike_plant := Vector3.ZERO
var _rotation: Array[Quaternion] = []
var _rest: Array[Quaternion] = []
var _parent_inv: Array[Quaternion] = []
var _ids := PackedInt32Array()
var _last_time := -INF
var _lean := Vector2.ZERO
var _ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _tilt: Array[float] = [0.0, 0.0]
var _sample_a: Array
var _sample_b: Array
var _blend: float
var _frame: int
var _fraction: float
var _leg_scale: float
var _shin_ratio: float
var _hip_y: float

func _init(appearance: Dictionary, actor_seed: float) -> void:
	seed = actor_seed
	phase = fposmod(seed / TAU, 1.0)
	face_pose.resize(8)
	_rotation.resize(BONES.size())
	for bone in BONES:
		var id := skeleton.find_bone(bone)
		_ids.append(id)
		_rest.append(skeleton.get_bone_global_rest(id).basis.get_rotation_quaternion())
		_parent_inv.append(skeleton.get_bone_global_rest(skeleton.get_bone_parent(id)).basis.get_rotation_quaternion().inverse())
	var height := clampf(appearance.get("height", 1.0), 0.65, 1.6)
	var shape: String = appearance.get("bodyShape", "normal")
	var width := clampf(appearance.get("bodyWidth", 1.0), 0.55, 2.0)
	width *= {"slim": 0.88, "strong": 1.09, "sponge": 1.35, "round": 1.2, "star": 1.24}.get(shape, 1.0)
	root.scale = Vector3(width, 1.0, sqrt(width)) * height
	_leg_scale = clampf(appearance.get("legLength", 1.0), 0.55, 1.65) * (0.75 if shape == "sponge" else 1.0)
	_hip_y = (THIGH + SHIN) * _leg_scale + SOLE
	var shoulder := sqrt(clampf(appearance.get("shoulders", 1.0), 0.65, 1.8))
	var trunk := Vector3(shoulder, clampf(appearance.get("torso", 1.0), 0.7, 1.45), 1.0 + 0.28 * clampf(appearance.get("belly", 0.0), 0.0, 1.6))
	skeleton.set_bone_pose_scale(_ids[1], trunk)
	var thick := clampf(appearance.get("legThick", 1.0), 0.6, 1.8)
	_shin_ratio = thick / _leg_scale
	var feet := clampf(appearance.get("feet", 1.0), 0.6, 1.9) * clampf(float(appearance.get("bootSize", 42)) / 42.0, 0.85, 1.15)
	var forearm := clampf(appearance.get("forearm", 1.0), 0.6, 1.65)
	for i in [3, 8]:
		skeleton.set_bone_pose_scale(_ids[i+1], Vector3(forearm, 1.0, forearm))
		skeleton.set_bone_pose_scale(_ids[i], Vector3(1.0, clampf(appearance.get("armLength", 1.0), 0.6, 1.65), 1.0) / trunk)
		skeleton.set_bone_pose_scale(_ids[i+2], Vector3(thick, _leg_scale, thick))
		skeleton.set_bone_pose_scale(_ids[i+4], Vector3(feet / thick, feet / thick, 1.0 / _leg_scale))
	head.name = "Head"
	root.add_child(head)
	head.scale = Vector3(clampf(appearance.get("headWidth", 1.0), 0.7, 1.6)/width, 1, 1/sqrt(width)) * clampf(appearance.get("headSize", 1.12), 0.65, 2.3) / 1.12
	head.position.y = 1.655

func animate(actor: Dictionary, time: float, ball: Dictionary, driver: TRSAnimation, motions: Dictionary) -> void:
	var info: Dictionary = actor.get("info", {})
	var emotion := "neutral" if actor.get("official", false) else "tired" if float(info.get("energy", actor.get("stamina", 1.0))) < 0.45 else "concentrated"
	driver.face(face_pose, actor.emos, time, emotion)
	_gait(actor, driver, time, ball)
	if actor.act == null or not actor.act.get("p", {}).get("celebration", false):
		var look: float = atan2(ball.z - actor.z, ball.x - actor.x) - actor.f
		pose[A.HY] -= clampf(wrapf(look, -PI, PI), -1.1, 1.1) * 0.6
	var authored_pose: bool = actor.act != null and not A.KICK_CONFIG.has(actor.act.clip)
	if authored_pose:
		driver.apply_action(pose, actor.act, time)
	_rotation[0] = Quaternion.from_euler(Vector3(pose[A.RP], pose[A.RW], pose[A.RR]))
	_rotation[1] = Quaternion.from_euler(Vector3(pose[A.SB], pose[A.ST], pose[A.SS]))
	_rotation[2] = Quaternion.from_euler(Vector3(pose[A.HP] + face_pose[6] * 0.4, pose[A.HY], pose[A.HR]))
	for side in 2:
		var sign_x := 1.0 if side == 0 else -1.0
		var bone := 3 + side * 5
		var arm := A.LSF + side * 3
		var hip := A.LHF + side * 4
		_rotation[bone] = Quaternion(Vector3.BACK, sign_x * pose[arm+1]) * Quaternion(Vector3.RIGHT, -pose[arm])
		_rotation[bone+1] = Quaternion(Vector3.RIGHT, -pose[arm+2])
		_rotation[bone+2] = Quaternion(Vector3.BACK, sign_x * pose[hip+1]) * Quaternion(Vector3.RIGHT, -pose[hip])
		_rotation[bone+3] = Quaternion(Vector3.RIGHT, pose[hip+2])
		if authored_pose:
			_rotation[bone+4] = Quaternion(Vector3.RIGHT, -pose[hip+3]) * Quaternion(Vector3.BACK, -sign_x * pose[hip+1])
		else:
			var shin := _rotation[0] * _rotation[bone+2] * _rotation[bone+3]
			_rotation[bone+4] = shin.inverse() * Quaternion(Vector3.UP, _foot_yaw[side]) * Quaternion(Vector3.RIGHT, _tilt[side])
	if not authored_pose and motions.has("capture_Idle"):
		_blend_gait_capture(motions, actor.sp, time)
	if actor.act is Dictionary:
		_blend_action(actor.act, time, motions)
	skeleton.set_bone_pose_position(_ids[0], Vector3(pose[A.RS], _hip_y + pose[A.RY], pose[A.RF]))
	for i in _ids.size():
		skeleton.set_bone_pose_rotation(_ids[i], (_parent_inv[i] * _rotation[i] * _rest[i]).normalized())
	var neck := skeleton.get_bone_global_pose(_ids[2])
	head.position = neck.origin
	head.quaternion = neck.basis.orthonormalized().get_rotation_quaternion()

# Each channel is one cycle, indexed from left midstance. The right limbs
# use the opposite half of the same capture, including while changing pace.
func _sample(channel: int, side: int = 0) -> Vector3:
	var i := (_frame + side * 16) % 32
	var j := (i + 1) % 32
	var a: Vector3 = _sample_a[i][channel].lerp(_sample_a[j][channel], _fraction)
	if _blend == 0.0:
		return a
	return a.lerp(_sample_b[i][channel].lerp(_sample_b[j][channel], _fraction), _blend)

func _gait(actor: Dictionary, driver: TRSAnimation, time: float, ball: Dictionary) -> void:
	var speed: float = actor.sp
	var moving := smoothstep(0.0, 1.05, speed)
	var run := smoothstep(1.65, 3.65, speed)
	var sprint := smoothstep(4.6, 8.2, speed)
	var length := root.scale.y * _leg_scale
	var stride := minf(1.5, minf(0.15, speed) + 0.95 * speed) + 0.395 * maxf(speed - 1.4, 0.0)
	var stance := minf(0.22 - 0.115 * run, 0.325 / maxf(stride, 1.0))
	var delta := root.position - _previous
	var dt := time - _last_time
	_previous = root.position
	_last_time = time
	if delta.length_squared() > 1.0 or dt < 0.0 or dt > 0.2:
		_support.fill(Vector3.INF)
		_strike_time = -INF
		delta = Vector3.ZERO
		dt = 1.0
	var advance := delta.length() / (maxf(stride, 0.15) * length)
	var contact := Vector3.INF
	var inverse := root.transform.affine_inverse()
	if is_same(ball.get("owner"), actor) and actor.nextTouchT > time and ball.y < 0.5:
		# Phase-lock the end of the forward swing to the next impulse, never reset the stride.
		var period: float = actor.nextTouchT - actor.touchT
		var elapsed: float = (time - actor.touchT) / period
		# An early cut can skip a half-step. Use whichever instep is already coming through.
		var target := 0.5 * elapsed - stance - 0.045
		var error := wrapf(target - phase - advance, -0.25, 0.25)
		advance += clampf(error * (1.0 - exp(-12.0 * dt)), -0.34 * advance, 0.34 * advance)
		contact = inverse.basis * Vector3(ball.x - actor.x, 0.0, ball.z - actor.z)
	phase = fposmod(phase + advance, 1.0)
	_frame = floori(phase * 32.0)
	_fraction = phase * 32.0 - _frame
	_sample_a = Gait.WALK if run < 1.0 else Gait.RUN
	_sample_b = Gait.RUN if run < 1.0 else Gait.SPRINT
	_blend = run if run < 1.0 else sprint
	driver.locomotion(pose, 0.0, phase, time, seed, 0.0)
	var velocity := Vector2(actor.vx, actor.vz)
	var intent: Vector2 = actor.get("intent", velocity)
	var acceleration: Vector2 = actor.get("acceleration", Vector2.ZERO)
	var steering := (acceleration + (intent - velocity) * 1.8).rotated(root.rotation.y)
	var bank := steering.x * 0.012 - float(actor.get("turn", 0.0)) * speed * 0.004
	var target := Vector2(clampf(bank, -0.28, 0.28), clampf(steering.y * 0.011, -0.19, 0.24))
	_lean = _lean.lerp(target, 1.0 - exp(-19.0 * dt))
	var pelvis := _sample(0) * moving if moving > 0.0 else Vector3.ZERO
	var chest := _sample(1) * moving if moving > 0.0 else Vector3.ZERO
	var motion := _sample(2) * moving if moving > 0.0 else Vector3.ZERO
	pelvis.x *= 0.48
	pelvis.z *= 0.68
	pose[A.RP] = pelvis.x
	pose[A.RW] = pelvis.y
	pose[A.RR] = pelvis.z
	pose[A.RS] = motion.x - _lean.x * 0.09
	pose[A.RY] = (-0.02 + motion.y * (1.0 + 0.55 * sprint) - moving * (0.026 + 0.03 * run) - 0.11 * _lean.length()) * _leg_scale
	# Calibrate the captures' different neutral spine angles to a playing stance.
	pose[A.SB] = pose[A.SB] * (1.0 - moving) + chest.x - pelvis.x + moving * (0.11 - 0.05 * run - 0.17 * sprint) + _lean.y
	pose[A.ST] = chest.y - pelvis.y
	pose[A.SS] = chest.z - pelvis.z - _lean.x
	pose[A.HP] = -0.7 * (pelvis.x + pose[A.SB])
	pose[A.HR] = -0.65 * (pelvis.z + pose[A.SS])
	pose[A.HY] = pose[A.HY] * (1.0 - moving) - chest.y
	var direction := delta.normalized() if not delta.is_zero_approx() else Vector3(velocity.x, 0, velocity.y).normalized()
	var travel := inverse.basis * direction * length
	var pelvis_rotation := Quaternion.from_euler(pelvis)
	var hip_axis := pelvis_rotation * Vector3(0.096, 0, 0)
	for side in 2:
		if moving > 0.0:
			var arm := _sample(3, side)
			var joint := A.LSF + side * 3
			pose[joint] = (arm.x * (1.0 + 0.22 * run) + 0.11 + 0.14 * run) * moving
			pose[joint+1] = lerpf(pose[joint+1], maxf(0.12, arm.y + 0.09), moving)
			pose[joint+2] = lerpf(pose[joint+2], arm.z, moving)
		_step(side, travel, inverse, stride, moving, stance, sprint, actor, time, contact)
		# Lower the hips before extending a support leg beyond its reach.
		var offset: Vector3 = _ankles[side] - (hip_axis if side == 0 else -hip_axis)
		var reach := (THIGH + SHIN) * _leg_scale
		var dx := offset.x - pose[A.RS]
		var height := sqrt(maxf(0.0, reach * reach - dx * dx - offset.z * offset.z))
		var limit := offset.y + height - _hip_y - 0.003 * _leg_scale
		if _ankles[side].y > SOLE + 0.002:
			_ankles[side].y += maxf(0.0, pose[A.RY] - limit)
		else:
			pose[A.RY] = minf(pose[A.RY], limit)
	var pelvis_inv := pelvis_rotation.inverse()
	for side in 2:
		_solve_leg(side, pelvis_inv)

func _step(side: int, travel: Vector3, inverse: Transform3D, stride: float, moving: float, stance: float, sprint: float, actor: Dictionary, time: float, ball_offset: Vector3) -> void:
	var s := 1.0 if side == 0 else -1.0
	var t := wrapf(phase + 0.5 * side, -0.5, 0.5)
	var step_size := minf(1.0, stride / 1.5)
	var swing := smoothstep(stance, stance + 0.115, absf(t))
	var ankle := Vector3(s * lerpf(0.12, 0.084, moving), SOLE, 0.0)
	ankle -= travel * clampf(t * stride, -0.37, 0.37)
	if actor.sp == 0.0:
		_support[side] = Vector3.INF
	elif swing == 0.0 and not _support[side].is_finite():
		_support[side] = root.transform * ankle
		_plant_heading[side] = root.rotation.y
	elif t < -stance or swing == 1.0:
		_support[side] = Vector3.INF
	_foot_yaw[side] = 0.0
	if _support[side].is_finite():
		ankle = inverse * _support[side]
		_foot_yaw[side] = clampf(angle_difference(root.rotation.y, _plant_heading[side]), -0.48, 0.48) * (1.0 - swing)
	_tilt[side] = 0.0
	if swing > 0.0 and moving > 0.0:
		var path := _sample(4, side)
		var lift := maxf(0.0, path.y) * step_size * (1.0 + 0.42 * sprint)
		var foot := Vector3(s * lerpf(0.12, path.x + 0.04, moving), SOLE + lift * _leg_scale, 0.0)
		foot += travel * path.z * step_size
		ankle = ankle.lerp(foot, swing)
		_tilt[side] = clampf(_sample(2, side).z * 0.55, -lift * 9.0, lift * 5.5) * swing
	if ball_offset.is_finite() and t < -stance:
		var reach := smoothstep(-0.23, -0.045, t + stance) * smoothstep(0.0, 0.045, -t - stance) * moving
		var instep := Vector3(s * clampf(s * ball_offset.x, 0.055, 0.18), SOLE + 0.03, clampf(ball_offset.z - 0.22, 0.08, 0.44))
		ankle = ankle.lerp(instep, reach)
		_tilt[side] *= 1.0 - reach
	var elapsed := time - float(actor.get("touchT", -1.0))
	var contact: bool = actor.get("touchFoot", 0) == -s and moving < 1.0
	var strength := 1.0 - moving
	if actor.act != null and A.KICK_CONFIG.has(actor.act.clip):
		elapsed = time - actor.act.t0
		contact = (actor.act.p.get("foot", "R") == "L") == (side == 0)
		strength = 1.0
		if not contact and elapsed >= 0.0 and elapsed < 0.18:
			if _strike_time != actor.act.t0:
				_strike_time = actor.act.t0
				_strike_plant = root.transform * (Vector3(s * 0.12, SOLE, 0.0) + travel * 0.12 * moving)
			var plant := inverse * _strike_plant
			var release := maxf(smoothstep(0.08, 0.18, elapsed), smoothstep(0.28, 0.5, plant.length() / _leg_scale))
			ankle = plant.lerp(ankle, release)
			_tilt[side] *= release
	if contact and elapsed >= 0.0 and elapsed < 0.16:
		var release := 1.0 - strength * (1.0 - smoothstep(0.0, 0.16, elapsed))
		var impact := Vector3(s * 0.096, SOLE + 0.045, 0.355)
		if actor.act != null and actor.act.p.has("contact") and A.KICK_CONFIG.has(actor.act.clip):
			var offset: Vector2 = actor.act.p.contact
			var local := inverse.basis * Vector3(offset.x, 0.0, offset.y)
			impact.x = s * clampf(s * local.x, 0.055, 0.24)
			impact.z = clampf(local.z - 0.16, 0.02, 0.49)
		ankle = impact.lerp(ankle, release)
		_tilt[side] *= release
		_foot_yaw[side] *= release
	_ankles[side] = ankle

func _solve_leg(side: int, pelvis_inv: Quaternion) -> void:
	var s := 1.0 if side == 0 else -1.0
	var offset: Vector3 = _ankles[side] - Vector3(pose[A.RS], _hip_y + pose[A.RY], 0)
	var goal := (pelvis_inv * offset - Vector3(s * 0.096, 0, 0)) / _leg_scale
	var reach := clampf(goal.length(), absf(THIGH - SHIN) + 0.001, THIGH + SHIN - 0.0001)
	# The shin inherits non-uniform thigh scale. Solve the resulting ellipse,
	# rather than applying a circular knee arc that slides on tall/stocky rigs.
	var radius := SHIN * _shin_ratio
	var a := SHIN * SHIN - radius * radius
	var b := THIGH * SHIN
	var c := reach * reach - THIGH * THIGH - radius * radius
	var knee_cos := clampf(c / (b + sqrt(maxf(0.0, b * b + a * c))), -1.0, 1.0)
	var flex := acos(knee_cos)
	var thigh := asin(clampf(goal.z / reach, -1.0, 1.0)) + atan2(radius * sin(flex), THIGH + SHIN * knee_cos)
	var joint := A.LHF + 4 * side
	pose[joint] = thigh
	pose[joint+1] = s * atan2(goal.x, -goal.y)
	pose[joint+2] = flex
	pose[joint+3] = flex - thigh + pose[A.RP] - _tilt[side]

func _capture_rotation(frames: Array, sample: float, key: String) -> Quaternion:
	var first := mini(floori(sample), frames.size() - 2)
	var a: Array = frames[first][key]
	var b: Array = frames[first + 1][key]
	return Quaternion(a[0], a[1], a[2], a[3]).normalized().slerp(Quaternion(b[0], b[1], b[2], b[3]).normalized(), sample - first)

func _blend_gait_capture(motions: Dictionary, speed: float, time: float) -> void:
	var low := "Idle" if speed < 1.7 else "Walk" if speed < 5.8 else "Jog_Fwd"
	var high := "Walk" if speed < 1.7 else "Jog_Fwd" if speed < 5.8 else "Sprint"
	var weight := smoothstep(0.0, 1.7, speed) if speed < 1.7 else smoothstep(1.7, 5.8, speed) if speed < 5.8 else smoothstep(5.8, 8.0, speed)
	var cycle := fposmod(phase + 0.25, 1.0) * 32.0
	var a: Array = motions["capture_" + low]
	var b: Array = motions["capture_" + high]
	# Keep the distance-driven legs and procedural torso lean authoritative.
	for i in [3, 4, 8, 9]:
		var q := _capture_rotation(a, fposmod(time * 0.4 + seed, 1.0) * 32.0 if low == "Idle" else cycle, MOTION_KEYS[i])
		q = q.slerp(_capture_rotation(b, cycle, MOTION_KEYS[i]), weight)
		_rotation[i] = _rotation[i].slerp(q, 0.55)

func _blend_action(action: Dictionary, time: float, motions: Dictionary) -> void:
	var clip: String = action.clip
	var source := ""
	if clip.begins_with("shot_") or clip in ["penalty_kick", "chip", "freekick"]:
		source = "shot"
	elif clip in ["pass", "pass_first", "pass_long", "cross", "cross_low", "clear"]:
		source = "pass"
	elif clip == "volley":
		source = "volley"
	if source.is_empty() or time <= action.t0 or time >= action.t1:
		return
	var captured := motions.has("capture_" + source)
	var frames: Array = motions["capture_" + source] if captured else motions[source]
	var elapsed: float = time - action.t0
	# Passes and shots have already launched at t0. Start at contact, not the backswing.
	var impact := (0.18 if source == "pass" else 0.14) if captured else (0.47 if source == "pass" else 0.39)
	var sample: float = lerpf(impact, 1.0, elapsed / (action.t1 - action.t0)) * (frames.size() - 1)
	var weight := minf(smoothstep(0, 0.085, elapsed), smoothstep(0, 0.16, action.t1 - time))
	# Mirror in character space before changing bind frames.
	var source_foot := "R" if captured and source == "pass" else "L"
	var mirror: bool = action.get("p", {}).get("foot", "R") != source_foot
	var left_strike: bool = action.get("p", {}).get("foot", "R") == "L"
	for i in BONES.size():
		if i == 2:
			continue
		var key: String = MOTION_KEYS[i + (5 if i < 8 else -5) if mirror and i >= 3 else i]
		var q := _capture_rotation(frames, sample, key)
		if mirror:
			q = Quaternion(q.x, -q.y, -q.z, q.w)
		var influence := weight
		if i in [5, 6, 7, 10, 11, 12]:
			if (i < 8) != left_strike:
				continue
			if i in [6, 11]:
				q = Quaternion(Vector3.RIGHT, absf(q.get_euler().x))
			influence *= 0.68
		var blended := _rotation[i].slerp(q, influence)
		if i == 0 and A.KICK_CONFIG.has(clip):
			# Pivot the strike about the supporting hip, not the pelvis centre.
			var support := 10 if left_strike else 5
			var pivot := Vector3(-0.096 if left_strike else 0.096, 0, 0)
			var shift := _rotation[0] * pivot - blended * pivot
			pose[A.RS] += shift.x
			pose[A.RY] += shift.y
			pose[A.RF] += shift.z
			_rotation[support] = blended.inverse() * _rotation[0] * _rotation[support]
		_rotation[i] = blended
