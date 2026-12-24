extends SceneTree

const Athlete := preload("res://game/trs_athlete.gd")
const DT := 1.0 / 60.0
var driver := TRSAnimation.new()
var failed := 0
var actor := {"x": 0.0, "z": 0.0, "f": PI / 2.0, "vx": 0.0, "vz": 0.0, "sp": 0.0, "emos": [], "act": null}
var ball := {"x": 0.0, "z": 40.0}

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for speed in [0.45, 1.5, 4.2, 8.0]:
		_stride(speed)
	_stride(4.2, {"legLength": 1.12, "legThick": 0.95})
	_change_pace()
	_carry()
	_kick_support()
	_turn_support()
	var launch := _lean(Vector2(0, 18))
	var brake := _lean(Vector2(0, -18))
	_check(launch.z - brake.z > 0.10, "chest drives forward on acceleration, sits back under braking")
	_check(_lean(Vector2(18, 0)).x - _lean(Vector2(-18, 0)).x > 0.1, "body banks into world-space cuts")
	var rig := Athlete.new({}, 0.0)
	root.add_child(rig.root)
	actor.act = {"clip": "arms_wide", "t0": 0.0, "t1": 2.0, "p": {"celebration": true}}
	rig.animate(actor, 0.5, ball, driver, {})
	var face := rig.head.quaternion
	rig.animate(actor, 0.5, {"x": -10.0, "z": 0.0}, driver, {})
	_check(face.angle_to(rig.head.quaternion) < 0.01, "ball tracking must not turn the head away from a celebration gesture")
	rig.root.free()
	print("TRS stride tests: %d failures" % failed)
	quit(1 if failed else 0)

func _lean(acceleration: Vector2) -> Vector3:
	var rig := Athlete.new({}, 0.0)
	root.add_child(rig.root)
	actor.sp = 4.2
	actor.vz = actor.sp
	actor.acceleration = acceleration
	actor.intent = Vector2(0, actor.sp) + acceleration * 0.15
	rig.animate(actor, 0.0, ball, driver, {})
	var head := rig.head.position
	rig.root.free()
	return head

func _turn_support() -> void:
	var rig := Athlete.new({}, 0.92 * TAU)
	root.add_child(rig.root)
	var foot := rig.skeleton.find_bone("Foot_L")
	actor.sp = 4.2
	actor.vz = actor.sp
	actor.turn = -2.5
	var planted: Transform3D
	for tick in 6:
		rig.root.position.z = actor.sp * DT * tick
		rig.root.rotation.y = -actor.turn * DT * tick
		rig.animate(actor, tick * DT, ball, driver, {})
		var boot := rig.root.transform * rig.skeleton.get_bone_global_pose(foot)
		if tick == 0:
			planted = boot
		if tick == 5:
			_check(boot.origin.distance_to(planted.origin) < 0.01, "cut drags the plant sideways")
			_check(boot.basis.get_rotation_quaternion().angle_to(planted.basis.get_rotation_quaternion()) < 0.04, "cut rotates the planted boot with the hips")
	actor.turn = 0.0
	rig.root.free()

func _carry() -> void:
	var physics := TRSPhysics.new()
	var rig := Athlete.new({}, 0.17 * TAU)
	root.add_child(rig.root)
	var runner := {"x": 0.0, "z": 0.0, "f": PI / 2.0, "vx": 0.0, "vz": 0.0, "sp": 0.0, "emos": [], "act": null,
		"a": {"ballControl": 0.8, "dribbling": 0.82}, "touchT": -1.0, "touchCool": 0.0, "touchFoot": -1.0, "carryTop": 8.0}
	var rolling := {"owner": runner, "x": 0.0, "z": 0.4, "y": 0.11, "vx": 0.0, "vz": 0.0, "vy": 0.0, "roll": 0.0}
	var previous := [Vector3.ZERO, Vector3.ZERO]
	var peak := 0.0
	var misses := 0
	var touches := 0
	for tick in 360:
		var target := 1.55 if tick < 90 else 6.3 if tick < 205 else 8.0
		runner.intent = Vector2(0, target)
		runner.sp = move_toward(runner.sp, target, 14.0 * DT)
		runner.vz = runner.sp
		runner.z += runner.sp * DT
		rig.root.position.z = runner.z
		var now := tick * DT
		physics.dribble_ball(rolling, runner, now, "play", false)
		physics.integrate_ball(rolling, DT)
		rig.animate(runner, now, rolling, driver, {})
		var nearest := INF
		for side in 2:
			var foot := rig.skeleton.find_bone("Foot_L" if side == 0 else "Foot_R")
			var pos := rig.root.transform * rig.skeleton.get_bone_global_pose(foot).origin
			if tick > 0:
				peak = maxf(peak, pos.distance_to(previous[side]))
			previous[side] = pos
			nearest = minf(nearest, pos.distance_to(Vector3(rolling.x, rolling.y, rolling.z)))
		if runner.touchT == now and tick > 50 and runner.sp == target:
			touches += 1
			if nearest > 0.35:
				misses += 1
	print("carry: %.3f m peak boot travel at 60 Hz, %d/%d contacts out of range" % [peak, misses, touches])
	_check(peak < 0.36, "a carry touch cannot snap the trailing boot past the planted leg")
	_check(rolling.owner == runner and touches > 10 and misses == 0, "every steady dribble impulse has a boot within striking distance")
	rig.root.free()

func _kick_support() -> void:
	var motions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/animation/motions.json"))
	for side in ["L", "R"]:
		var rig := Athlete.new({}, 0.0)
		root.add_child(rig.root)
		var support := rig.skeleton.find_bone("Foot_R" if side == "L" else "Foot_L")
		actor.act = {"clip": "shot_power", "t0": 0.0, "t1": 0.75, "p": {"foot": side}}
		rig.animate(actor, 0.0, ball, driver, motions)
		var plant := rig.skeleton.get_bone_global_pose(support).origin
		rig.animate(actor, 0.10, ball, driver, motions)
		var follow := rig.skeleton.get_bone_global_pose(support).origin
		_check(plant.distance_to(follow) < 0.01, side + " kick pulls the opposite boot off its plant during follow-through")
		rig.root.free()
	actor.act = null

func _change_pace() -> void:
	var rig := Athlete.new({}, 0.0)
	root.add_child(rig.root)
	var sk := rig.skeleton
	var left := sk.find_bone("Foot_L")
	var right := sk.find_bone("Foot_R")
	var last_height := 0.0
	var worst_drop := 0.0
	for tick in 84:
		actor.sp = clampf(minf(tick * 0.26, (72 - tick) * 0.4), 0, 8)
		actor.vz = actor.sp
		rig.root.position.z += actor.sp * DT
		rig.animate(actor, tick * DT, ball, driver, {})
		if tick > 0:
			worst_drop = maxf(worst_drop, last_height - rig.head.position.y)
		last_height = rig.head.position.y
	print("changing pace peak head drop: %.3f m" % worst_drop)
	_check(worst_drop < 0.065, "accelerating or stopping must not suddenly buckle the knees")
	for foot in [left, right]:
		var ankle := sk.get_bone_global_pose(foot).origin
		_check(absf(ankle.y - 0.087) < 0.002 and absf(ankle.z) < 0.01, "both boots settle after braking")
	rig.root.free()

func _stride(speed: float, appearance: Dictionary = {}) -> void:
	var rig := Athlete.new(appearance, 0.0)
	root.add_child(rig.root)
	actor.sp = speed
	actor.vz = speed
	var sk := rig.skeleton
	var foot := sk.find_bone("Foot_L")
	var knee := sk.find_bone("Shin_L")
	var elbow := sk.find_bone("Elbow_L")
	var hip := sk.find_bone("Thigh_L")
	var shoulder := sk.find_bone("Arm_L")
	var last := Vector3.ZERO
	var drift := 0.0
	var lifted := 0.0
	var twist := 0.0
	var opposition := 0.0
	var planted := 0
	var worst_step := 0.0
	for tick in 180:
		rig.root.position.z = speed * DT * tick
		rig.animate(actor, tick * DT, ball, driver, {})
		var ankle := rig.root.transform * sk.get_bone_global_pose(foot).origin
		if tick > 0:
			var step := last.distance_to(ankle)
			worst_step = maxf(worst_step, step)
			if minf(rig.phase, 1.0 - rig.phase) < 0.055 and last.y < 0.09:
				planted += 1
				drift = maxf(drift, step)
		last = ankle
		lifted = maxf(lifted, ankle.y)
		twist = maxf(twist, absf(sk.get_bone_global_pose(hip).origin.z))
		var elbow_swing := sk.get_bone_global_pose(elbow).origin.z - sk.get_bone_global_pose(shoulder).origin.z
		opposition += elbow_swing * (sk.get_bone_global_pose(knee).origin.z - sk.get_bone_global_pose(hip).origin.z)
	print("%.2f m/s: %.1f mm contact drift, %.2f m recovery, %.2f m peak frame travel" % [speed, drift * 1000, lifted, worst_step])
	_check(planted > 3 and drift < 0.006, "%.2f m/s: support boot slides" % speed)
	_check(worst_step < speed * DT * 4.0 + 0.025, "%.2f m/s: stride pops across a contact or loop" % speed)
	if speed > 1.0:
		_check(twist > 0.003 and opposition < 0, "%.2f m/s: pelvis must rotate and elbow oppose same-side knee" % speed)
	if speed > 7.0:
		_check(lifted > 0.48, "sprinting needs a high heel recovery, not a longer walk")
	rig.root.free()
