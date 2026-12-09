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
func move_player(player: Dictionary, ball: Dictionary, pitch: Dictionary, now: float, step: float = 1.0 / 60.0, owns_ball: bool = false) -> void:
	var ai: Dictionary = player["ai"]
	var attributes: Dictionary = player["a"]
	var speeds: Dictionary = player_speeds(attributes, float(player["stamina"]))
	var dx: float = float(ai["tx"]) - float(player["x"])
	var dz: float = float(ai["tz"]) - float(player["z"])
	var vx: float = 0.0
	var vz: float = 0.0
	var requested_speed: float = 0.0
	var requested_direction: float = 0.0
	var has_requested_direction: bool = false
	if float(player["down"]) > now or float(player["lock"]) > now:
		var braking: float = 1.6 if player.get("act") != null and player["act"].get("clip") == "slide" else 6.0
		vx = float(player["vx"]) * maxf(0.0, 1.0 - step * braking)
		vz = float(player["vz"]) * maxf(0.0, 1.0 - step * braking)
		player["vx"] = vx
		player["vz"] = vz
	else:
		var stored_want: Variant = ai.get("want")
		var want_x: float
		var want_z: float
		if stored_want == null:
			var distance: float = sqrt(dx * dx + dz * dz)
			var urgency: String = str(ai.get("speed", "jog"))
			var top_speed: float = float(speeds["jog"])
			if urgency == "sprint":
				top_speed = float(speeds["sprint"])
			elif urgency == "run":
				top_speed = float(speeds["run"])
			elif urgency == "walk":
				top_speed = float(speeds["walk"])
			var target_speed: float = 0.0 if distance < 0.35 else minf(top_speed, distance * 2.2)
			want_x = dx / distance * target_speed if distance > 0.0 else 0.0
			want_z = dz / distance * target_speed if distance > 0.0 else 0.0
		else:
			want_x = float(stored_want["vx"])
			want_z = float(stored_want["vz"])
		var want_speed: float = sqrt(want_x * want_x + want_z * want_z)
		var carry_factor: float = 0.86 + 0.08 * float(attributes["dribbling"]) if owns_ball else 1.0
		var cap: float = float(speeds["sprint"]) * carry_factor
		if want_speed > cap:
			want_x *= cap / want_speed
			want_z *= cap / want_speed
			want_speed = cap
		requested_speed = want_speed
		if want_speed > 0.5:
			requested_direction = atan2(want_z, want_x)
			has_requested_direction = true
			var offset: float = absf(_angle_diff(requested_direction, float(player["f"])))
			var direction_cap: float = float(speeds["sprint"]) * (1.0 - (1.0 - 0.58) * _smooth((offset - 0.5) / (PI - 0.5)))
			if want_speed > direction_cap:
				want_x *= direction_cap / want_speed
				want_z *= direction_cap / want_speed
				want_speed = direction_cap
		var difference_x: float = want_x - float(player["vx"])
		var difference_z: float = want_z - float(player["vz"])
		var difference_length: float = sqrt(difference_x * difference_x + difference_z * difference_z)
		var is_braking: bool = want_speed < float(player["sp"]) - 0.3
		var max_acceleration: float = float(speeds["acc"]) * (1.6 if is_braking else 1.0) * step
		if difference_length > max_acceleration:
			vx = float(player["vx"]) + difference_x / difference_length * max_acceleration
			vz = float(player["vz"]) + difference_z / difference_length * max_acceleration
		else:
			vx = want_x
			vz = want_z
		player["vx"] = vx
		player["vz"] = vz
	player["x"] = clampf(float(player["x"]) + float(player["vx"]) * step, -float(pitch["L"]) - 4.0, float(pitch["L"]) + 4.0)
	player["z"] = clampf(float(player["z"]) + float(player["vz"]) * step, -float(pitch["W"]) - 3.0, float(pitch["W"]) + 3.0)
	player["sp"] = sqrt(pow(float(player["vx"]), 2.0) + pow(float(player["vz"]), 2.0))
	player["dist"] = float(player["dist"]) + float(player["sp"]) * step
	var face_value: Variant = ai.get("face")
	var face_velocity: bool = has_requested_direction and requested_speed > float(speeds["run"]) * 0.8 and absf(_angle_diff(float(face_value) if face_value != null else 0.0, requested_direction)) > 1.9
	var has_facing_target: bool = face_value != null and not face_velocity
	var target_facing: float
	if has_facing_target:
		target_facing = float(face_value)
	elif float(player["sp"]) > 0.6:
		target_facing = atan2(float(player["vz"]), float(player["vx"]))
	else:
		target_facing = atan2(float(ball["z"]) - float(player["z"]), float(ball["x"]) - float(player["x"]))
	var turn_rate: float = float(speeds["turn"]) * (0.55 if float(player["sp"]) > 6.5 else 1.0) * (0.8 if owns_ball else 1.0) * step
	var angle_difference: float = _angle_diff(target_facing, float(player["f"]))
	var turn_step: float = clampf(angle_difference, -turn_rate, turn_rate)
	player["f"] = _wrap_angle(float(player["f"]) + turn_step)
	player["turn"] = turn_step / step
	var action: Variant = player.get("act")
	if action != null and now > float(action["t1"]):
		player["act"] = null

func _angle_diff(a: float, b: float) -> float:
	return _wrap_angle(a - b)

func _wrap_angle(angle: float) -> float:
	return fposmod(angle + PI * 3.0, TAU) - PI

func _smooth(value: float) -> float:
	var t: float = clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
func resolve_bodies(players: Array, now: float) -> void:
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
				a["vx"] = float(a["vx"]) - impulse / mass_a * nx
				a["vz"] = float(a["vz"]) - impulse / mass_a * nz
				b["vx"] = float(b["vx"]) + impulse / mass_b * nx
				b["vz"] = float(b["vz"]) + impulse / mass_b * nz
				a["sp"] = sqrt(pow(float(a["vx"]), 2.0) + pow(float(a["vz"]), 2.0))
				b["sp"] = sqrt(pow(float(b["vx"]), 2.0) + pow(float(b["vz"]), 2.0))

func _body_mass(player: Dictionary, now: float) -> float:
	var attributes: Dictionary = player["a"]
	var shield_factor: float = 1.35 if float(player.get("shield", 0.0)) > now else 1.0
	return (68.0 + 24.0 * float(attributes["strength"]) + 8.0 * float(attributes["balance"])) * shield_factor
func dribble_ball(ball: Dictionary, player: Dictionary, now: float, phase: String, goalkeeper_holding: bool, step: float = 1.0 / 60.0) -> void:
	var attributes: Dictionary = player["a"]
	var control: float = float(attributes["ballControl"]) * 0.6 + float(attributes["dribbling"]) * 0.4
	var ahead: float = 0.42 + minf(0.55, float(player["sp"]) * 0.07)
	var target_x: float = float(player["x"]) + cos(float(player["f"])) * ahead
	var target_z: float = float(player["z"]) + sin(float(player["f"])) * ahead
	if float(player["sp"]) > 6.6 and now > float(player["touchCool"]) and not bool(player["gk"]) and phase == "play":
		var push: float = 1.22 + (1.0 - control) * 0.35
		ball["owner"] = null
		ball["vx"] = float(player["vx"]) * push
		ball["vz"] = float(player["vz"]) * push
		ball["y"] = BALL_RADIUS
		ball["vy"] = 0.0
		player["touchCool"] = now + 0.42 + control * 0.35
		ball["lastTouchT"] = now
		return
	var spring: float = 12.0 + control * 10.0
	ball["vx"] = float(player["vx"]) + (target_x - float(ball["x"])) * spring
	ball["vz"] = float(player["vz"]) + (target_z - float(ball["z"])) * spring
	ball["vy"] = 0.0
	ball["y"] = BALL_RADIUS
	ball["x"] = float(ball["x"]) + float(ball["vx"]) * step
	ball["z"] = float(ball["z"]) + float(ball["vz"]) * step
	ball["roll"] = float(ball.get("roll", 0.0)) + sqrt(pow(float(ball["vx"]), 2.0) + pow(float(ball["vz"]), 2.0)) * step / BALL_RADIUS
	if bool(player["gk"]) and goalkeeper_holding:
		ball["x"] = float(player["x"]) + cos(float(player["f"])) * 0.3
		ball["z"] = float(player["z"]) + sin(float(player["f"])) * 0.3
		ball["y"] = 1.05
		ball["vx"] = 0.0
		ball["vz"] = 0.0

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
