extends RefCounted
class_name TRSPhysics

const GRAVITY: float = 9.81
const BALL_RADIUS: float = 0.11
const AIR_DRAG: float = 0.0075
const ROLL_DECELERATION: float = 2.35
const ROLL_SPEED_DRAG: float = 0.035
const SPIN_REFERENCE_SPEED: float = 20.0
const AIR_SPIN_DECAY: float = 0.6
const GROUND_SPIN_DECAY: float = 2.0
const GROUND_SPIN_FACTOR: float = 0.25
const BOUNCE: float = 0.52
const BOUNCE_MIN_VERTICAL_SPEED: float = 1.4
const BOUNCE_FRICTION: float = 0.86
const SUB_STEP: float = 0.08
const SUB_MAX: int = 12
const POST_RESTITUTION: float = 0.6
const BODY_RADIUS: float = 0.3
const FOOT_REACH: float = 1.0
const TARGET_TOLERANCE := 0.35

var _body_players: Array[Dictionary] = []

func player_speeds(attributes: Dictionary, stamina: float) -> Dictionary:
	var fatigue: float = 0.8 + 0.2 * stamina
	return {
		"walk": 1.7,
		"jog": 3.9 + float(attributes["pace"]) * 0.6,
		"run": (5.6 + float(attributes["pace"]) * 1.6) * fatigue,
		"sprint": (6.9 + float(attributes["pace"]) * 2.4) * fatigue,
		"acc": (4.6 + float(attributes["accel"]) * 4.2) * (0.85 + 0.15 * stamina),
		"turn": 7.0 + float(attributes["agility"]) * 5.0,
	}

func integrate_ball(ball: Dictionary, step: float) -> void:
	var airborne: bool = float(ball["y"]) > BALL_RADIUS + 0.005 or float(ball["vy"]) > 0.05
	var vx: float = float(ball["vx"])
	var vy: float = float(ball["vy"])
	var vz: float = float(ball["vz"])
	var spin: float = float(ball.get("spin", 0.0))
	var topspin: float = float(ball.get("topspin", 0.0))
	if airborne:
		vy -= GRAVITY * step
		var speed: float = sqrt(vx * vx + vy * vy + vz * vz)
		var drag: float = maxf(0.0, 1.0 - AIR_DRAG * speed * step)
		vx *= drag
		vy *= drag
		vz *= drag
		if spin != 0.0:
			ball["vx"] = vx
			ball["vz"] = vz
			_turn_ball(spin * step / SPIN_REFERENCE_SPEED, ball)
			spin *= 1.0 - step * AIR_SPIN_DECAY
			vx = float(ball["vx"])
			vz = float(ball["vz"])
		if topspin != 0.0:
			vy -= topspin * sqrt(vx * vx + vz * vz) / SPIN_REFERENCE_SPEED * step
			topspin *= 1.0 - step * AIR_SPIN_DECAY
	else:
		var horizontal_speed: float = sqrt(vx * vx + vz * vz)
		if horizontal_speed > 0.0:
			var next_speed: float = maxf(0.0, horizontal_speed - (ROLL_DECELERATION + ROLL_SPEED_DRAG * horizontal_speed) * step)
			vx *= next_speed / horizontal_speed
			vz *= next_speed / horizontal_speed
		vy = 0.0
		ball["y"] = BALL_RADIUS
		topspin = 0.0
		if spin != 0.0:
			ball["vx"] = vx
			ball["vz"] = vz
			_turn_ball(spin * GROUND_SPIN_FACTOR * step / SPIN_REFERENCE_SPEED, ball)
			spin *= 1.0 - step * GROUND_SPIN_DECAY
			vx = float(ball["vx"])
			vz = float(ball["vz"])
	ball["vx"] = vx
	ball["vy"] = vy
	ball["vz"] = vz
	ball["spin"] = spin
	ball["topspin"] = topspin
	ball["x"] = float(ball["x"]) + vx * step
	ball["y"] = float(ball["y"]) + vy * step
	ball["z"] = float(ball["z"]) + vz * step
	if float(ball["y"]) < BALL_RADIUS:
		ball["y"] = BALL_RADIUS
		if vy < -BOUNCE_MIN_VERTICAL_SPEED:
			ball["vy"] = -vy * BOUNCE
			ball["vx"] = float(ball["vx"]) * BOUNCE_FRICTION
			ball["vz"] = float(ball["vz"]) * BOUNCE_FRICTION
			ball["topspin"] = float(ball["topspin"]) * 0.5
		else:
			ball["vy"] = 0.0

func step_free_ball(ball: Dictionary, pitch: Dictionary, step: float = 1.0 / 60.0) -> void:
	ball["cross"] = null
	if bool(ball.get("frozen", false)):
		return
	var speed: float = sqrt(pow(float(ball["vx"]), 2.0) + pow(float(ball["vy"]), 2.0) + pow(float(ball["vz"]), 2.0))
	var substeps: int = mini(SUB_MAX, maxi(1, ceili(speed * step / SUB_STEP)))
	var substep: float = step / substeps
	for _i: int in range(substeps):
		var x0: float = float(ball["x"])
		var y0: float = float(ball["y"])
		var z0: float = float(ball["z"])
		integrate_ball(ball, substep)
		_record_line_cross(ball, pitch, x0, y0, z0)
		_collide_goal_frame(ball, pitch)
	var horizontal_speed: float = sqrt(pow(float(ball["vx"]), 2.0) + pow(float(ball["vz"]), 2.0))
	if horizontal_speed > 0.05:
		ball["heading"] = atan2(float(ball["vz"]), float(ball["vx"]))
	ball["roll"] = float(ball.get("roll", 0.0)) + horizontal_speed * step / BALL_RADIUS

func _record_line_cross(ball: Dictionary, pitch: Dictionary, x0: float, y0: float, z0: float) -> void:
	var limit: float = float(pitch["L"]) + BALL_RADIUS
	var x: float = float(ball["x"])
	if ball["cross"] != null or absf(x0) > limit or absf(x) <= limit:
		return
	var goal_x: float = signf(x) * limit
	var fraction: float = (goal_x - x0) / (x - x0 if x != x0 else 1e-9)
	ball["cross"] = {
		"x": goal_x,
		"y": y0 + (float(ball["y"]) - y0) * fraction,
		"z": z0 + (float(ball["z"]) - z0) * fraction,
	}

func _collide_goal_frame(ball: Dictionary, pitch: Dictionary) -> void:
	var length: float = float(pitch["L"])
	var half_width: float = float(pitch["goalHalfW"])
	var goal_height: float = float(pitch["goalH"])
	var collision_radius: float = 0.06 + BALL_RADIUS
	for side: float in [-1.0, 1.0]:
		var goal_x: float = side * length
		if absf(float(ball["x"]) - goal_x) > 2.2:
			continue
		for post_z: float in [-half_width, half_width]:
			var dx: float = float(ball["x"]) - goal_x
			var dz: float = float(ball["z"]) - post_z
			var distance: float = sqrt(dx * dx + dz * dz)
			if distance < collision_radius and float(ball["y"]) < goal_height + 0.06:
				var nx: float = dx / distance
				var nz: float = dz / distance
				var normal_speed: float = float(ball["vx"]) * nx + float(ball["vz"]) * nz
				if normal_speed < 0.0:
					var restitution: float = 1.0 + POST_RESTITUTION
					ball["vx"] = float(ball["vx"]) - restitution * normal_speed * nx
					ball["vz"] = float(ball["vz"]) - restitution * normal_speed * nz
					ball["x"] = goal_x + nx * collision_radius
					ball["z"] = post_z + nz * collision_radius
		if absf(float(ball["z"])) < half_width:
			var dx: float = float(ball["x"]) - goal_x
			var dy: float = float(ball["y"]) - goal_height
			var distance: float = sqrt(dx * dx + dy * dy)
			if distance < collision_radius:
				var nx: float = dx / distance
				var ny: float = dy / distance
				var normal_speed: float = float(ball["vx"]) * nx + float(ball["vy"]) * ny
				if normal_speed < 0.0:
					var restitution: float = 1.0 + POST_RESTITUTION
					ball["vx"] = float(ball["vx"]) - restitution * normal_speed * nx
					ball["vy"] = float(ball["vy"]) - restitution * normal_speed * ny
					ball["x"] = goal_x + nx * collision_radius
					ball["y"] = goal_height + ny * collision_radius
		if side * float(ball["x"]) > length and absf(float(ball["z"])) < half_width + 0.2 and float(ball["y"]) < goal_height + 0.1 and bool(ball.get("inNet", false)):
			var net_depth: float = float(pitch.get("netDepth", 1.8))
			if side * float(ball["x"]) > length + net_depth - BALL_RADIUS:
				ball["x"] = side * (length + net_depth - BALL_RADIUS)
				ball["vx"] = float(ball["vx"]) * -0.15
				ball["vz"] = float(ball["vz"]) * 0.5
			if absf(float(ball["z"])) > half_width - BALL_RADIUS:
				ball["z"] = signf(float(ball["z"])) * (half_width - BALL_RADIUS)
				ball["vz"] = float(ball["vz"]) * -0.2
			if float(ball["y"]) > goal_height - BALL_RADIUS:
				ball["y"] = goal_height - BALL_RADIUS
				ball["vy"] = float(ball["vy"]) * -0.1

func roll_dist(start_speed: float, end_speed: float) -> float:
	return (start_speed - end_speed) / ROLL_SPEED_DRAG - (ROLL_DECELERATION / pow(ROLL_SPEED_DRAG, 2.0)) * log((ROLL_DECELERATION + ROLL_SPEED_DRAG * start_speed) / (ROLL_DECELERATION + ROLL_SPEED_DRAG * end_speed))

func roll_time(start_speed: float, end_speed: float) -> float:
	return log((ROLL_DECELERATION + ROLL_SPEED_DRAG * start_speed) / (ROLL_DECELERATION + ROLL_SPEED_DRAG * end_speed)) / ROLL_SPEED_DRAG

func roll_speed_for(distance: float, arrival_speed: float) -> float:
	var speed: float = sqrt(arrival_speed * arrival_speed + 2.0 * (ROLL_DECELERATION + ROLL_SPEED_DRAG * arrival_speed) * distance)
	for _i: int in range(6):
		var error: float = roll_dist(speed, arrival_speed) - distance
		speed = maxf(arrival_speed, speed - error * (ROLL_DECELERATION + ROLL_SPEED_DRAG * speed) / speed)
		if absf(error) < 1e-4:
			break
	return speed

func roll_time_to(start_speed: float, distance: float) -> float:
	if distance <= 0.0:
		return 0.0
	var c: float = start_speed + ROLL_DECELERATION / ROLL_SPEED_DRAG
	var stop_time: float = log(c * ROLL_SPEED_DRAG / ROLL_DECELERATION) / ROLL_SPEED_DRAG
	if _roll_distance_at_time(c, stop_time) <= distance:
		return INF
	var time: float = distance / start_speed
	for _i: int in range(5):
		var speed: float = c * exp(-ROLL_SPEED_DRAG * time) - ROLL_DECELERATION / ROLL_SPEED_DRAG
		time = minf(stop_time, time + (distance - _roll_distance_at_time(c, time)) / maxf(speed, 1e-3))
	return time

func ground_pass(kind: String, distance: float, firm: float = 1.0) -> Dictionary:
	var strength: float = firm if firm != 0.0 else 1.0
	var arrival_speed: float
	if kind == "through":
		arrival_speed = maxf(1.5, clampf(2.5 + 0.12 * distance, 2.8, 6.0) * strength)
	else:
		arrival_speed = maxf(1.5, clampf(4.0 + 0.25 * distance, 5.6, 11.0) * strength)
	var start_speed: float = roll_speed_for(distance, arrival_speed)
	return {"v0": start_speed, "ve": arrival_speed, "T": roll_time(start_speed, arrival_speed)}

func loft_time(kind: String, distance: float) -> float:
	var base: float = 0.75 if kind == "cross" else 0.6
	var divisor: float = 24.0 if kind == "long" else 21.0
	return clampf(base + distance / divisor, 0.7, 2.6)

func pass_time(kind: String, distance: float) -> float:
	if kind == "ground" or kind == "through":
		return float(ground_pass(kind, distance)["T"])
	return loft_time(kind, distance)

func loft_for(x0: float, y0: float, z0: float, tx: float, tz: float, flight_time: float, spin: float = 0.0) -> Dictionary:
	var distance: float = maxf(1.0, sqrt(pow(tx - x0, 2.0) + pow(tz - z0, 2.0)))
	var desired_angle: float = atan2(tz - z0, tx - x0)
	var angle: float = desired_angle
	var horizontal_speed: float = distance / flight_time
	var vertical_speed: float = GRAVITY * flight_time / 2.0 - (y0 - BALL_RADIUS) / flight_time
	var half_step: float = 1.0 / 120.0
	for _iteration: int in range(5):
		var sample: Dictionary = {
			"x": x0, "y": y0, "z": z0,
			"vx": cos(angle) * horizontal_speed, "vy": vertical_speed, "vz": sin(angle) * horizontal_speed,
			"spin": spin, "topspin": 0.0,
		}
		var time: float = 0.0
		for _substep: int in range(1200):
			var airborne: bool = float(sample["y"]) > BALL_RADIUS + 0.005 or float(sample["vy"]) > 0.05
			integrate_ball(sample, half_step)
			time += half_step
			if airborne and float(sample["y"]) <= BALL_RADIUS + 1e-9:
				break
		var actual_distance: float = sqrt(pow(float(sample["x"]) - x0, 2.0) + pow(float(sample["z"]) - z0, 2.0))
		actual_distance = actual_distance if actual_distance != 0.0 else 1.0
		horizontal_speed *= distance / actual_distance
		vertical_speed += GRAVITY * (flight_time - time) / 2.0
		var actual_angle: float = atan2(float(sample["z"]) - z0, float(sample["x"]) - x0)
		angle += fposmod(desired_angle - actual_angle + PI * 3.0, TAU) - PI
	return {"ang": angle, "vh": horizontal_speed, "vy": vertical_speed}

func _roll_distance_at_time(c: float, time: float) -> float:
	return c * (1.0 - exp(-ROLL_SPEED_DRAG * time)) / ROLL_SPEED_DRAG - ROLL_DECELERATION * time / ROLL_SPEED_DRAG

func _turn_ball(angle: float, ball: Dictionary) -> void:
	var cosine: float = cos(angle)
	var sine: float = sin(angle)
	var vx: float = float(ball["vx"])
	ball["vx"] = vx * cosine - float(ball["vz"]) * sine
	ball["vz"] = vx * sine + float(ball["vz"]) * cosine

func _grip(attributes: Dictionary) -> float:
	return 25.0 + 10.0 * attributes.get("agility", 0.5)

func _braking_grip(attributes: Dictionary) -> float:
	return _grip(attributes) + 9.0

func move_player(player: Dictionary, ball: Dictionary, pitch: Dictionary, now: float, step: float = 1.0 / 60.0, owns_ball: bool = false) -> void:
	var ai: Dictionary = player["ai"]
	var speeds := player_speeds(player["a"], player["stamina"])
	var initial := Vector2(player.vx, player.vz)
	var velocity := initial
	var pace := clampf(initial.length() / speeds.sprint, 0.0, 1.0)
	var desired := Vector2.ZERO
	var action: Variant = player.get("act")
	if action != null and now > action.t1:
		player.act = null
		action = null
	var locked: bool = player.down > now or player.lock > now
	if locked:
		var braking := 1.6 if action != null and action.clip in ["slide", "gk_dive"] else 6.0
		velocity *= maxf(0.0, 1.0 - step * braking)
	else:
		if ai.want != null:
			desired = Vector2(ai.want.vx, ai.want.vz)
		else:
			var offset := Vector2(ai.tx - player.x, ai.tz - player.z)
			if offset.length_squared() > TARGET_TOLERANCE * TARGET_TOLERANCE:
				desired = (offset * 2.2).limit_length(speeds[ai.get("speed", "jog")])
		if action != null and action.p.has("drive") and now - action.t0 < 0.2:
			desired = action.p.drive
		desired = desired.limit_length(speeds.sprint)
		if owns_ball:
			var control: float = 0.86 + 0.08 * player.a.dribbling
			desired *= control
			player.carryTop = speeds.sprint * control
		# Plant across the old line of travel while driving into the new one.
		var grip := _grip(player.a)
		var target_speed := desired.length()
		var direction := desired / target_speed if target_speed > 0.0 else Vector2.ZERO
		var forward := velocity.dot(direction)
		if target_speed == 0.0:
			velocity = velocity.move_toward(Vector2.ZERO, _braking_grip(player.a) * step)
		elif forward < 0.0 or forward >= target_speed:
			velocity = velocity.move_toward(desired, grip * step)
		else:
			var drive: float = speeds.acc * lerpf(2.7, 0.65, forward / speeds.sprint)
			var sideways := velocity - direction * forward
			velocity = sideways.move_toward(Vector2.ZERO, grip * step) + direction * move_toward(forward, target_speed, drive * step)
	player.intent = desired
	player.acceleration = (velocity - initial) / step
	player.vx = velocity.x
	player.vz = velocity.y
	player.x = clampf(player.x + velocity.x * step, -pitch.L - 4.0, pitch.L + 4.0)
	player.z = clampf(player.z + velocity.y * step, -pitch.W - 3.0, pitch.W + 3.0)
	player.sp = velocity.length()
	player.dist += player.sp * step
	var facing: float = player.f
	if not locked:
		if ai.get("face") != null and (desired.length() < speeds.run * 0.8 or absf(angle_difference(ai.face, desired.angle())) < 1.9):
			facing = ai.face
		elif not desired.is_zero_approx():
			facing = lerp_angle(velocity.angle(), desired.angle(), 1.0 - pace * 0.7) if velocity.dot(desired) > 0.0 else desired.angle()
		elif player.sp > 0.6:
			facing = velocity.angle()
		elif not owns_ball and player.get("human") == null:
			facing = atan2(ball.z - player.z, ball.x - player.x)
	var turn_rate: float = speeds.turn * (1.2 - 0.58 * pace * pace) * (0.92 if owns_ball else 1.0)
	player.turn = clampf(angle_difference(player.f, facing) / step, -turn_rate, turn_rate)
	player.f = wrapf(player.f + player.turn * step, -PI, PI)

func resolve_bodies(players: Array, now: float, step: float = 1.0 / 60.0) -> void:
	_body_players.clear()
	for player: Dictionary in players:
		if not bool(player["off"]) and float(player["down"]) <= now:
			_body_players.append(player)
	var diameter: float = BODY_RADIUS * 2.0
	for i: int in range(_body_players.size()):
		var a: Dictionary = _body_players[i]
		for j: int in range(i + 1, _body_players.size()):
			var b: Dictionary = _body_players[j]
			var dx: float = float(b["x"]) - float(a["x"])
			var dz: float = float(b["z"]) - float(a["z"])
			if dx >= diameter or dx <= -diameter or dz >= diameter or dz <= -diameter:
				continue
			var distance: float = sqrt(dx * dx + dz * dz)
			if distance >= diameter:
				continue
			var penetration: float = diameter - distance
			if distance < 1e-6:
				dx = cos(float(a["f"]))
				dz = sin(float(a["f"]))
				distance = 1.0
				penetration = diameter
			var nx: float = dx / distance
			var nz: float = dz / distance
			var mass_a: float = _body_mass(a, now)
			var mass_b: float = _body_mass(b, now)
			var share_a: float = mass_b / (mass_a + mass_b)
			var share_b: float = mass_a / (mass_a + mass_b)
			a["x"] = float(a["x"]) - nx * penetration * share_a
			a["z"] = float(a["z"]) - nz * penetration * share_a
			b["x"] = float(b["x"]) + nx * penetration * share_b
			b["z"] = float(b["z"]) + nz * penetration * share_b
			var normal_speed: float = (float(b["vx"]) - float(a["vx"])) * nx + (float(b["vz"]) - float(a["vz"])) * nz
			if normal_speed < 0.0:
				var impulse: float = -normal_speed / (1.0 / mass_a + 1.0 / mass_b)
				var normal := Vector2(nx, nz)
				var tangent := normal.orthogonal()
				var relative := Vector2(float(b.vx) - float(a.vx), float(b.vz) - float(a.vz))
				# Shoulder contact takes out some sideways slip without locking players together.
				var friction := clampf(-relative.dot(tangent) / (1.0 / mass_a + 1.0 / mass_b), -impulse * 0.22, impulse * 0.22)
				var transfer := normal * impulse + tangent * friction
				var change_a := transfer / mass_a
				var change_b := transfer / mass_b
				a.acceleration = a.get("acceleration", Vector2.ZERO) - change_a / step
				b.acceleration = b.get("acceleration", Vector2.ZERO) + change_b / step
				a["vx"] = float(a["vx"]) - change_a.x
				a["vz"] = float(a["vz"]) - change_a.y
				b["vx"] = float(b["vx"]) + change_b.x
				b["vz"] = float(b["vz"]) + change_b.y
				a["sp"] = sqrt(pow(float(a["vx"]), 2.0) + pow(float(a["vz"]), 2.0))
				b["sp"] = sqrt(pow(float(b["vx"]), 2.0) + pow(float(b["vz"]), 2.0))

func _body_mass(player: Dictionary, now: float) -> float:
	var attributes: Dictionary = player["a"]
	var shield_factor: float = 1.35 if float(player.get("shield", 0.0)) > now else 1.0
	return (68.0 + 24.0 * float(attributes["strength"]) + 8.0 * float(attributes["balance"])) * shield_factor

func _contact_foot(player: Dictionary, offset: Vector2) -> float:
	var side := Vector2.from_angle(player.f).cross(offset)
	return signf(side) if absf(side) > 0.05 else -float(player.get("touchFoot", -1.0))

func _foot_contact(ball: Dictionary, player: Dictionary, now: float, velocity: Vector2, interval: float) -> void:
	player.touchT = now
	player.nextTouchT = now + interval
	ball.lastTouchT = now
	ball.vx = velocity.x
	ball.vz = velocity.y
	ball.vy = minf(0.0, ball.vy * 0.15)
	ball.spin = 0.0
	ball.topspin = 0.0

func _stride_velocity(velocity: Vector2, desired: Vector2, interval: float) -> Vector2:
	# Estimate average movement until the next footfall, including a faster braking step.
	var braking := velocity.dot(desired - velocity) < 0.0
	return velocity.move_toward(desired, (14.0 if braking else 6.0) * interval)

func first_touch(ball: Dictionary, player: Dictionary, now: float) -> void:
	var velocity := Vector2(player.vx, player.vz)
	var want: Variant = player.ai.want
	var desired: Vector2 = Vector2(want.vx, want.vz) if want != null else player.get("intent", velocity)
	var relative := Vector2(ball.vx, ball.vz) - velocity
	var control: float = player.a.ballControl
	var interval := 0.12 + 0.08 * (1.0 - control)
	var cushion := velocity.lerp(desired.limit_length(velocity.length() + 2.5), 0.5 + 0.2 * control) + relative * (0.16 - 0.14 * control)
	# At full stretch, cushion enough to leave room to brake on the next step.
	var stride := _stride_velocity(velocity, desired, interval)
	var gap := Vector2(ball.x - player.x, ball.z - player.z) + (cushion - stride) * interval
	cushion += (gap.limit_length(0.55) - gap) / interval
	player.sprintTouch = false
	player.touchFoot = _contact_foot(player, Vector2(ball.x - player.x, ball.z - player.z))
	_foot_contact(ball, player, now, cushion, interval)

func dribble_ball(ball: Dictionary, player: Dictionary, now: float, phase: String, goalkeeper_holding: bool, step: float = 1.0 / 60.0) -> void:
	if goalkeeper_holding:
		ball.x = player.x + cos(player.f) * 0.3
		ball.z = player.z + sin(player.f) * 0.3
		ball.y = 1.05
		ball.vx = 0.0
		ball.vy = 0.0
		ball.vz = 0.0
		return
	var offset := Vector2(ball.x - player.x, ball.z - player.z)
	if offset.length_squared() > FOOT_REACH * FOOT_REACH or ball.y > 1.1 or player.get("down", 0.0) > now or player.get("off", false):
		ball.owner = null
		return
	if phase != "play" or player.touchCool > now or ball.y > 0.5:
		return
	var velocity := Vector2(player.vx, player.vz)
	var speed := velocity.length()
	var desired: Vector2 = player.get("intent", velocity)
	var travel := Vector2(ball.vx, ball.vz)
	if speed < 0.1 and travel.length_squared() < 0.01:
		return
	# Braking the runner does not brake a sprint touch already travelling away.
	if player.get("sprintTouch", false) and travel.dot(desired) < -0.6 * travel.length() * desired.length():
		return
	if now + 0.000001 < player.get("nextTouchT", 0.0):
		# A plant or sharp cut allows an early contact, never a continuous pull.
		if now - player.touchT < 0.1 or (travel - desired).length_squared() < 6.25:
			return
	var control: float = player.a.ballControl * 0.6 + player.a.dribbling * 0.4
	var pace := clampf(speed / player.get("carryTop", 8.0), 0.0, 1.0)
	player.sprintTouch = pace > 0.85 and velocity.dot(desired) > 0.0
	# Short walking steps take longer than a running footfall.
	var interval := 0.18 + 0.1 * pace * pace + 0.04 * (1.0 - control)
	interval = maxf(interval, lerpf(0.43, 0.25, smoothstep(1.5, 5.0, speed)))
	interval = roundf(interval / step) * step
	player.touchFoot = _contact_foot(player, offset)
	var push := Vector2.ZERO
	if desired.is_zero_approx():
		# A sole trap leaves just enough roll for the runner's braking distance.
		push = velocity * minf(0.5, speed / (2.0 * _braking_grip(player.a) * interval))
	else:
		var stride := _stride_velocity(velocity, desired, interval)
		var forward := desired.normalized()
		var lead := 0.33 + 0.16 * pace * pace + 0.07 * (1.0 - control)
		if player.sprintTouch:
			lead += 0.08
		# Push across the body with less lateral roll at sprint speed.
		var across := lerpf(0.09, 0.04, pace * pace)
		var target := forward * lead + forward.orthogonal() * float(player.touchFoot) * across
		# Solve one rolling impulse for the next stride. The ball is never parented.
		push = stride + (target - offset) / interval
		push += push.normalized() * (ROLL_DECELERATION + ROLL_SPEED_DRAG * speed) * interval * 0.5
		push = push.limit_length(speed + 2.6)
	_foot_contact(ball, player, now, push, interval)

func update_fatigue(players: Array, real_length: float, step: float = 1.0 / 60.0) -> void:
	var duration_scale: float = 1.0 / maxf(240.0, real_length)
	for player: Dictionary in players:
		if bool(player["off"]):
			continue
		var speed: float = float(player["sp"])
		var stamina_attribute: float = float(player["a"]["stamina"])
		var stamina_factor: float = 0.4 + 0.6 * (1.0 - stamina_attribute)
		var drain: float
		if speed > 7.0:
			drain = 3.2
		elif speed > 5.0:
			drain = 1.5
		elif speed > 3.0:
			drain = 0.55
		else:
			drain = -0.35
		player["stamina"] = clampf(float(player["stamina"]) - drain * duration_scale * stamina_factor * step * 0.9, 0.0, 1.0)
