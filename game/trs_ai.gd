extends RefCounted
class_name TRSAI

const PREDICTION_STEP: float = 0.15
const PREDICTION_DURATION: int = 20
const CELEBRATIONS := ["griddy", "shush", "siuuu", "arms_wide", "knee_slide", "punch_air"]
const GUEST_SPOTS := [Vector2(-1.55, -0.9), Vector2(1.55, -0.9), Vector2(-3.05, -1.5), Vector2(3.05, -1.5), Vector2(0.55, -2.85)]

var _world_ref: WeakRef
var world: TRSMatch:
	get:
		return _world_ref.get_ref() as TRSMatch
var tick := 0
var team_state: Array[Dictionary] = [{}, {}]
var tactics_time := 0.0
var prediction: Array[Dictionary] = []
var prediction_time := -1.0
var scale: float
var cel: Variant = null

func _init(match_state: TRSMatch) -> void:
	_world_ref = weakref(match_state)
	scale = match_state.P["L"] / 54.0

func difficulty(team_index: int) -> Dictionary:
	return world.diff[world.teams[team_index]["side"]]

func predict() -> Array[Dictionary]:
	if prediction_time == world.time:
		return prediction
	prediction_time = world.time
	var result: Array[Dictionary] = []
	var ball: Dictionary = world.ball
	if ball["owner"] != null:
		var owner: Dictionary = ball["owner"]
		for index in range(PREDICTION_DURATION + 1):
			var elapsed := index * PREDICTION_STEP
			result.append({
				"t": elapsed,
				"x": owner["x"] + owner["vx"] * elapsed,
				"y": 0.11,
				"z": owner["z"] + owner["vz"] * elapsed
			})
		prediction = result
		return prediction
	var simulated_ball := ball.duplicate()
	for index in range(211):
		if index % 9 == 0:
			result.append({"t": index / 60.0, "x": simulated_ball["x"], "y": simulated_ball["y"], "z": simulated_ball["z"]})
		world._physics.integrate_ball(simulated_ball, 1.0 / 60.0)
	prediction = result
	return prediction

func intercept(player: Dictionary, max_height: float = 1.2) -> Dictionary:
	var predictions := predict()
	var speeds: Dictionary = world._physics.player_speeds(player["a"], player["stamina"])
	var reaction := 0.0 if player["human"] != null else float(difficulty(player["team"])["react"]) * 0.6
	for point: Dictionary in predictions:
		if point["y"] > max_height:
			continue
		var distance: float = Vector2(point["x"] - player["x"], point["z"] - player["z"]).length() - 0.6
		var time_to_reach := maxf(0.0, distance) / (float(speeds["sprint"]) * 0.92) + reaction + maxf(0.0, player["down"] - world.time)
		if time_to_reach <= point["t"] + 0.05:
			return {"t": point["t"], "x": point["x"], "z": point["z"]}
	var last_point: Dictionary = predictions.back()
	return {"t": 9.0 + Vector2(last_point["x"] - player["x"], last_point["z"] - player["z"]).length() / 7.0, "x": last_point["x"], "z": last_point["z"]}

func tactics(team_index: int) -> void:
	var state: Dictionary = team_state[team_index]
	var team: Dictionary = world.teams[team_index]
	var ball: Dictionary = world.ball
	var length: float = world.P["L"]
	var direction: float = team["dir"]
	var tactics_data: Dictionary = team["tactics"]
	var owner: Variant = ball["owner"]
	var friendly_pass: bool = world.intended != null and world.intended["team"] == team_index and world.intended.get("to") != null and not world.intended["to"]["off"]
	var in_possession: bool = owner["team"] == team_index if owner != null else ball["lastTeam"] == team_index and (friendly_pass or world.time - float(ball.get("lastTouchT", 0.0)) < 1.2)
	state["inPoss"] = in_possession
	state["ballRel"] = direction * ball["x"]
	state["ballZ"] = ball["z"]
	var mentality: float = float({"park": -9.0, "defensive": -5.0, "balanced": 0.0, "attacking": 5.0, "allout": 9.0}.get(tactics_data.get("mentality"), 0.0))
	var pressing: float = float({"low": -8.0, "mid": 0.0, "high": 8.0}.get(tactics_data.get("pressing"), 0.0))
	var last_period: Dictionary = world.periods.back()
	var late: bool = world.clock > (float(last_period["start"]) + float(last_period["len"])) * 0.8
	var score_difference: int = world.score[team_index] - world.score[1 - team_index]
	var urgency := (6.0 if score_difference < 0 else -5.0 if score_difference > 0 else 0.0) if late else 0.0
	state["ment"] = mentality + urgency
	state["press"] = pressing
	if in_possession:
		state["line"] = clampf(float(state["ballRel"]) - 26.0 * scale + float(state["ment"]) * scale, -40.0 * scale, 10.0 * scale)
		state["depthK"] = 0.88
		state["widthK"] = 1.2 if tactics_data.get("width") == "wide" else 0.9 if tactics_data.get("width") == "narrow" else 1.08
	else:
		state["line"] = clampf(float(state["ballRel"]) - 17.0 * scale + float(state["press"]) * scale * 0.8 + float(state["ment"]) * 0.5 * scale, -45.0 * scale, -2.0 * scale)
		state["depthK"] = 0.66
		state["widthK"] = 0.88 if tactics_data.get("width") == "wide" else 0.78
	state["presser"] = null
	state["presser2"] = null
	state["cover"] = null
	state["marks"] = []
	state["chaser"] = null
	state["interceptor"] = null
	state["supporters"] = []
	state["lanes"] = {}
	var available: Array[Dictionary] = []
	for player: Dictionary in world.on_pitch(team_index):
		if player["gk"] or player["human"] != null:
			continue
		if not in_possession or player == owner:
			player["ai"]["run"] = 0.0
			player["ai"]["called"] = 0.0
		if player != owner and player["down"] <= world.time and player["beaten"] <= world.time:
			available.append(player)
	if owner == null:
		var quickest := INF
		if not friendly_pass:
			for player: Dictionary in available:
				var point := intercept(player)
				if point["t"] < quickest:
					quickest = point["t"]
					state["chaser"] = player
			if state["chaser"] != null:
				available.erase(state["chaser"])
				if world.intended != null and world.intended["team"] != team_index and quickest < 1.8:
					state["interceptor"] = state["chaser"]
					state["chaser"] = null
		state["chaseT"] = quickest
	elif not in_possession and not available.is_empty():
		var press_factor: float = difficulty(team_index)["press"]
		var future := _ahead(owner, 0.25)
		available.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _ahead(a, 0.15).distance_squared_to(future) < _ahead(b, 0.15).distance_squared_to(future))
		var zone := (60.0 if pressing > 0.0 else 32.0 if pressing < 0.0 else 44.0) * scale
		var called: bool = state.get("call", {}).get("until", 0.0) > world.time
		if called or direction * owner["x"] <= -length + zone or _ahead(available[0], 0.15).distance_to(future) < 14.0 * scale * press_factor:
			state["presser"] = available.pop_front()
			if called and not available.is_empty():
				state["presser2"] = available.pop_front()
	if not in_possession:
		_mark_runs(team_index, available, tactics_data.get("marking") == "man")
		if state["presser"] != null and not available.is_empty() and _ahead(available[0], 0.0).distance_to(_ahead(owner, 0.0)) < 20.0 * scale:
			state["cover"] = available[0]
	elif owner != null:
		var origin := _ahead(owner, 0.0)
		available.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _ahead(a, 0.0).distance_squared_to(origin) < _ahead(b, 0.0).distance_squared_to(origin))
		for player: Dictionary in available:
			if player["ai"]["run"] > world.time:
				continue
			state["supporters"].append(player)
			if state["supporters"].size() >= (2 if world.small else 4 if owner.human != null else 3):
				break
		for player: Dictionary in state["supporters"]:
			state["lanes"][player["slot"]] = support_spot(player, owner)

func _ahead(player: Dictionary, seconds: float) -> Vector2:
	return Vector2(player["x"] + player["vx"] * seconds, player["z"] + player["vz"] * seconds)

func _mark_runs(team_index: int, available: Array[Dictionary], man: bool) -> void:
	var goal := Vector2(world.own_goal_x(team_index), 0)
	var threats: Array[Dictionary] = []
	for rival: Dictionary in world.on_pitch(1 - team_index):
		if rival["gk"] or rival == world.ball["owner"]:
			continue
		var run := _ahead(rival, 0.4)
		var danger := run.distance_to(goal)
		var ball_position := _ahead(world.ball, 0.0)
		var outlet_distance := run.distance_to(ball_position)
		if danger < (60.0 if man else 36.0) * scale or outlet_distance < 13.0 * scale:
			threats.append({"q": rival, "run": run, "d": danger + 0.65 * outlet_distance})
	threats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["d"] < b["d"])
	for threat: Dictionary in threats:
		var best := -1
		var cost := (30.0 if man else 18.0) * scale
		for index in range(available.size()):
			var marker := available[index]
			var distance := _ahead(marker, 0.2).distance_to(threat["run"])
			if not man and marker["group"] not in ["CB", "FB", "DM", "CM"]:
				distance += 4.0 * scale
			if distance < cost:
				best = index
				cost = distance
		if best >= 0:
			team_state[team_index]["marks"].append({"q": threat["q"], "p": available.pop_at(best)})

func shape(player: Dictionary) -> Dictionary:
	var team_index: int = player["team"]
	var team: Dictionary = world.teams[team_index]
	var state: Dictionary = team_state[team_index]
	var direction: float = team["dir"]
	var length: float = world.P["L"]
	var width: float = world.P["W"]
	var slot: Dictionary = team["slots"][player["slot"]] if player["slot"] < team["slots"].size() else team["slots"][0]
	var center_back := -38.0 * scale
	var depth: float = float(state.get("depthK", 0.0))
	if depth == 0.0:
		depth = 0.8
	var width_factor: float = float(state.get("widthK", 0.0))
	if width_factor == 0.0:
		width_factor = 1.0
	var line: float = float(state.get("line", center_back))
	var x: float = float(slot["x"]) * depth + (line - center_back * depth)
	var in_possession: bool = state.get("inPoss", false)
	if in_possession:
		if player["group"] == "FB" and team["tactics"].get("style") != "counter":
			x += 6.0 * scale
		if player["group"] in ["ST", "W"]:
			x = maxf(x, float(state.get("ballRel", 0.0)) - 2.0 * scale)
	if player["instr"] == "attack":
		x += (7.0 if in_possession else 3.0) * scale
	elif player["instr"] == "defend":
		x -= (7.0 if in_possession else 2.0) * scale
	var z: float = float(slot["z"]) * width_factor + float(state.get("ballZ", 0.0)) * direction * (0.18 if in_possession else 0.38)
	x = clampf(x, -length + 3.0 * scale, length - 3.0 * scale)
	z = clampf(z, -width + 1.2, width - 1.2)
	if in_possession and world.offsideOn:
		var offside_line := offside_rel(team_index)
		if x > offside_line - 0.8 and player["ai"]["run"] <= world.time:
			x = offside_line - 0.8
	return {"x": direction * x, "z": direction * z}

func offside_rel(team_index: int) -> float:
	var direction: float = world.teams[team_index]["dir"]
	var second := 0.0
	var first := 0.0
	for defender: Dictionary in world.on_pitch(1 - team_index):
		var position := direction * float(defender["x"])
		if position >= first:
			second = first
			first = position
		elif position > second:
			second = position
	return maxf(maxf(second, direction * float(world.ball["x"])), 0.0)

func think(player: Dictionary) -> void:
	player["ai"]["thought"] = true
	if player["human"] != null:
		return
	if player["gk"] and player["ai"].get("setTarget") == null:
		return
	var ball: Dictionary = world.ball
	var team_index: int = player["team"]
	var state: Dictionary = team_state[team_index]
	var team: Dictionary = world.teams[team_index]
	var now: float = world.time
	player["ai"]["want"] = null
	player["ai"]["face"] = null
	player["ai"]["speed"] = "jog"
	if world.phase in ["goal", "fulltime", "break"]:
		return
	if world.phase in ["restart", "kickoff", "dead"]:
		if world.restart != null and world.restart["taker"] == player:
			player["ai"]["speed"] = "run"
			return
		var set_target: Variant = player["ai"].get("setTarget")
		if set_target != null and world.restart != null:
			player["ai"]["tx"] = set_target["x"]
			player["ai"]["tz"] = set_target["z"]
			player["ai"]["speed"] = "run" if Vector2(set_target["x"] - player["x"], set_target["z"] - player["z"]).length() > 8.0 else "jog"
			return
		var kickoff_shape := shape(player)
		var shape_x: float = kickoff_shape["x"]
		var shape_z: float = kickoff_shape["z"]
		if world.phase == "kickoff" and world.restart != null:
			var kickoff_position: Dictionary = world.kickoff_spot(player, shape_x, shape_z, world.restart["team"])
			shape_x = kickoff_position["x"]
			shape_z = kickoff_position["z"]
		player["ai"]["tx"] = shape_x
		player["ai"]["tz"] = shape_z
		return
	if ball["owner"] == player:
		return
	var target: Dictionary = shape(player)
	var target_x: float = target["x"]
	var target_z: float = target["z"]
	var speed := "jog"
	if player["beaten"] > now:
		speed = "sprint"
	if state.get("chaser") == player and ball["owner"] == null:
		var intercept_point := intercept(player)
		target_x = intercept_point["x"]
		target_z = intercept_point["z"]
		speed = "sprint"
	elif state.get("interceptor") == player and ball["owner"] == null:
		var intercept_point := intercept(player, 2.0)
		target_x = intercept_point["x"]
		target_z = intercept_point["z"]
		speed = "sprint"
	elif world.intended != null and world.intended["to"] == player and ball["owner"] == null:
		var intercept_point := intercept(player, 2.2)
		target_x = intercept_point["x"]
		target_z = intercept_point["z"]
		speed = "sprint" if Vector2(target_x - player["x"], target_z - player["z"]).length() > 3.0 else "run"
		player["ai"]["face"] = atan2(ball["z"] - player["z"], ball["x"] - player["x"])
	elif state.get("inPoss", false):
		var ai: Dictionary = player["ai"]
		var direction: float = team["dir"]
		var forward: bool = player["group"] in ["ST", "W", "AM"]
		var on_run: bool = ai["run"] > now
		if not on_run and ball["owner"] != null:
			var relative_ball: float = direction * ball["x"]
			var can_run: bool = forward or player["group"] == "FB" and relative_ball > world.P["L"] * 0.3 or player["group"] == "CM" and relative_ball > world.P["L"] * 0.35
			var near_line := absf(direction * player["x"] - offside_rel(team_index)) < 6.0 * scale
			var requested: bool = forward and ai.get("called", 0.0) > now
			var human_attack: bool = ball.owner.human != null
			var run_chance := (0.11 if human_attack else 0.05) + 0.07 * float(player["a"]["pace"])
			if requested or can_run and relative_ball > -world.P["L"] * 0.25 and near_line and world.random_value() < run_chance * (1.0 - float(difficulty(team_index)["noise"]) * 0.5):
				ai["run"] = now + 2.2 + float(player["a"]["pace"])
				ai["called"] = 0.0
				var flank := signf(player["z"] - ball["z"])
				if flank == 0.0:
					flank = 1.0 if player["slot"] % 2 == 0 else -1.0
				var depth := maxf(relative_ball, direction * player["x"]) + (10.0 + float(player["a"]["pace"]) * 8.0) * scale
				ai["runTo"] = {"x": direction * minf(world.P["L"] - 3.0 * scale, depth), "z": player["z"] + flank * 4.0 * scale}
				on_run = true
		if on_run:
			target_x = ai["runTo"]["x"]
			target_z = ai["runTo"]["z"]
			speed = "sprint"
		elif state["lanes"].has(player["slot"]):
			var support: Dictionary = state["lanes"][player["slot"]]
			target_x = support["x"]
			target_z = support["z"]
			speed = "run" if Vector2(target_x - player["x"], target_z - player["z"]).length() > 6.0 * scale else "jog"
	else:
		var carrier: Variant = ball["owner"]
		if carrier != null and (state.get("presser") == player or state.get("presser2") == player):
			var own_goal: float = world.own_goal_x(team_index)
			var angle := atan2(-carrier["z"], own_goal - carrier["x"])
			var offset := Vector2.from_angle(angle) * 0.78
			if state.get("presser2") == player:
				offset = offset.orthogonal() * (1.8 if player["z"] * team["dir"] > carrier["z"] * team["dir"] else -1.8)
			target_x = carrier["x"] + offset.x + carrier["vx"] * 0.25
			target_z = carrier["z"] + offset.y + carrier["vz"] * 0.25
			speed = "sprint" if Vector2(target_x - player["x"], target_z - player["z"]).length() > 4.0 else "run"
			player["ai"]["face"] = atan2(carrier["z"] - player["z"], carrier["x"] - player["x"])
			var distance := Vector2(carrier["x"] - player["x"], carrier["z"] - player["z"]).length()
			var decision_difficulty := difficulty(team_index)
			if distance < 1.7 and now > player["tackleCool"] and world.random_value() < (0.05 + player["a"]["tackling"] * 0.09) * decision_difficulty["press"] * (3.0 if carrier["touchCool"] > now else 1.0) * (0.0 if carrier["beaten"] > now else 1.0) * (1.0 - decision_difficulty["react"] * 0.6):
				world.tackle_player(player)
			elif distance < 2.6 and distance > 1.5 and carrier["sp"] > 5.0 and world.random_value() < 0.012 * player["a"]["aggression"] * decision_difficulty["press"] and not world.in_own_box(player, carrier["x"], carrier["z"]):
				world.slide_player(player)
		elif carrier != null and state.get("cover") == player:
			var own_goal: float = world.own_goal_x(team_index)
			var angle := atan2(-carrier["z"], own_goal - carrier["x"])
			target_x = carrier["x"] + cos(angle) * 6.0 * scale
			target_z = carrier["z"] + sin(angle) * 6.0 * scale
			speed = "run"
		else:
			for mark: Dictionary in state.get("marks", []):
				if mark["p"] != player:
					continue
				var run := _ahead(mark["q"], 0.35)
				var goal := Vector2(world.own_goal_x(team_index), 0.0)
				var position := run.move_toward(goal, 0.9 * scale) + (_ahead(ball, 0.0) - run).limit_length(0.85 * scale)
				target_x = position.x
				target_z = position.y
				speed = "sprint" if position.distance_to(_ahead(player, 0.0)) > 5.0 * scale else "run"
				player["ai"]["face"] = atan2(ball["z"] - player["z"], ball["x"] - player["x"])
				break
	var positioning_error := 1.0 - float(difficulty(team_index)["pos"])
	if positioning_error > 0.0:
		target_x += sin(float(player["slot"]) * 7.1 + now * 0.3) * positioning_error * 4.0
		target_z += cos(float(player["slot"]) * 3.3 + now * 0.27) * positioning_error * 4.0
	if world.offsideOn and ball["owner"] != null and ball["owner"]["team"] == team_index:
		target_x = team["dir"] * minf(team["dir"] * target_x, offside_rel(team_index) - 0.8)
	player["ai"]["tx"] = clampf(target_x, -world.P["L"] + 0.5, world.P["L"] - 0.5)
	player["ai"]["tz"] = clampf(target_z, -world.P["W"] + 0.5, world.P["W"] - 0.5)
	player["ai"]["speed"] = speed

func support_spot(player: Dictionary, carrier: Dictionary) -> Dictionary:
	var team_index: int = player["team"]
	var direction: float = world.teams[team_index]["dir"]
	var opponents := world.on_pitch(1 - team_index)
	var origin := _ahead(carrier, 0.0)
	var current := _ahead(player, 0.2)
	var lanes: Dictionary = team_state[team_index].get("lanes", {})
	var reset := lanes.size() == 1
	var limit := offside_rel(team_index) - 0.8 if world.offsideOn else INF
	var best := current
	var best_score := -INF
	for angle: float in [-2.5, -1.95, -1.15, -0.65, 0.0, 0.65, 1.15, 1.95, 2.5]:
		var axis := Vector2(cos(angle) * direction, sin(angle))
		for radius: float in [9.0, 14.0]:
			var target := origin + axis * radius * scale
			if absf(target.y) > world.P["W"] - 1.0 or absf(target.x) > world.P["L"] - 1.0 or direction * target.x > limit:
				continue
			var score := -current.distance_to(target) * 0.3
			if (axis.x * direction < 0) == reset:
				score += 6.0 * scale
			for slot: int in lanes:
				if slot != player["slot"]:
					var other := Vector2(lanes[slot]["x"], lanes[slot]["z"])
					score -= maxf(0.0, axis.dot(origin.direction_to(other)) - 0.45) * 16.0 * scale
			var clearance := 5.0 * scale
			var space := 7.0 * scale
			for opponent: Dictionary in opponents:
				var position := _ahead(opponent, 0.32)
				var along := clampf((position - origin).dot(axis), 0.0, radius * scale)
				clearance = minf(clearance, position.distance_to(origin + axis * along))
				space = minf(space, position.distance_to(target))
			score += clearance * 1.5 + space * 0.75
			if not reset:
				score += direction * (target.x - origin.x) * 0.22
			if score > best_score:
				best_score = score
				best = target
	return {"x": best.x, "z": best.y}

func _distance_to_segment(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> float:
	return float(world._project_segment(px, pz, ax, az, bx, bz)["d"])

func carrier_step() -> void:
	var ball: Dictionary = world.ball
	var player: Variant = ball["owner"]
	var now: float = world.time
	if player == null or player["human"] != null or world.phase != "play":
		return
	if player["gk"] and world.gkHolding == player:
		if now - world.gkHoldT > 1.4 + float((int(player["slot"]) * 37) % 10) / 10.0:
			gk_distribute(player)
		player["ai"]["want"] = {"vx": 0.0, "vz": 0.0}
		return
	var one_two: Variant = player["ai"].get("oneTwo")
	if one_two != null and now - float(one_two["t"]) < 2.5:
		var return_player: Variant = one_two["back"]
		player["ai"]["oneTwo"] = null
		if return_player != null and not return_player["off"]:
			world.pass_ball(player, {"kind": "through", "to": return_player})
			return
	var decide_at: float = float(player["ai"].get("decideAt", 0.0))
	var last_decision: float = float(player["ai"].get("lastDecide", 0.0))
	if decide_at == 0.0 or now >= decide_at or world.pressure_on(player) > 0.75 and now - last_decision > 0.18:
		player["ai"]["lastDecide"] = now
		var delay := 0.25 if float(player["ai"].get("gotT", 0.0)) > 0.0 and now - float(player["ai"]["gotT"]) < 0.25 else 0.3 + world.random_value() * 0.35
		player["ai"]["decideAt"] = now + delay
		decide(player)
	var dribble: Variant = player["ai"].get("drib")
	if dribble != null:
		var speeds: Dictionary = world._physics.player_speeds(player["a"], player["stamina"])
		var speed: float = speeds["sprint"] if dribble["speed"] == "sprint" else speeds["walk"] if dribble["speed"] == "walk" else speeds["run"]
		var dx: float = dribble["dx"]
		var dz: float = dribble["dz"]
		if absf(player["z"]) > world.P["W"] - 2.5 and signf(dz) == signf(player["z"]):
			dz *= -0.3
		if absf(player["x"]) > world.P["L"] - 2.0 and signf(dx) == signf(player["x"]):
			dx *= -0.3
		var direction_length := Vector2(dx, dz).length()
		direction_length = 1.0 if direction_length == 0.0 else direction_length
		player["ai"]["want"] = {"vx": dx / direction_length * speed, "vz": dz / direction_length * speed}
	else:
		player["ai"]["want"] = {"vx": 0.0, "vz": 0.0}

func decide(player: Dictionary) -> void:
	var ball: Dictionary = world.ball
	var team_index: int = player["team"]
	var team: Dictionary = world.teams[team_index]
	var direction: float = team["dir"]
	var length: float = world.P["L"]
	var width: float = world.P["W"]
	var decision_difficulty: Dictionary = difficulty(team_index)
	var style: String = team["tactics"].get("style", "balanced")
	var opponents := world.on_pitch(1 - team_index)
	var teammates: Array[Dictionary] = []
	for teammate: Dictionary in world.on_pitch(team_index):
		if teammate != player:
			teammates.append(teammate)
	var pressure: float = world.pressure_on(player)
	var relative_x: float = direction * player["x"]
	var noise := func() -> float: return world.gaussian_value() * decision_difficulty["noise"] * 0.16
	var value_at := func(x: float, z: float) -> float:
		var relative := direction * x
		var progress := clampf((relative + length) / (2.0 * length), 0.0, 1.0)
		var value := progress * progress
		if world.in_box(direction, x, z):
			value += 0.22
		if relative > length * 0.4:
			value += (1.0 - absf(z) / width) * 0.12
		return value
	var current_value: float = value_at.call(player["x"], player["z"])
	var options: Array[Dictionary] = []
	var goal_distance := Vector2(world.goal_x(team_index) - player["x"], player["z"]).length()
	var expected_goals := world.expected_goals(player, player["x"], player["z"])
	if goal_distance < 32.0 and relative_x > 0.0:
		var blocked := 0
		for opponent: Dictionary in opponents:
			if opponent["gk"]:
				continue
			if _distance_to_segment(opponent["x"], opponent["z"], player["x"], player["z"], world.goal_x(team_index), 0.0) < 1.0:
				blocked += 1
		var long_factor := (0.6 if player["a"]["finishing"] > 0.75 else 0.25) if goal_distance > 20.0 * scale else 1.0
		var opening := 0.30 * (1.0 - smoothstep(11.0, 23.0, goal_distance / scale)) if blocked == 0 else 0.0
		options.append({"k": "shoot", "u": expected_goals * 2.3 * long_factor + opening - blocked * 0.09 + (player["a"]["finishing"] - 0.5) * 0.08 + noise.call()})
	for teammate: Dictionary in teammates:
		if teammate["gk"] and (relative_x > -length * 0.2 or pressure < 0.6):
			continue
		var distance := Vector2(teammate["x"] - player["x"], teammate["z"] - player["z"]).length()
		if distance < 4.0 * scale or distance > 58.0 * scale:
			continue
		var kinds: Array[String] = ["ground" if distance < 34.0 * scale else "long"]
		var offside_line := offside_rel(team_index)
		if (teammate["ai"]["run"] > world.time or direction * teammate["x"] > offside_line - 3.0 and teammate["group"] != "CB") and direction * teammate["x"] > direction * player["x"]:
			kinds.append("through")
		if absf(player["z"]) > width * 0.42 and relative_x > length * 0.45 and world.in_box(direction, teammate["x"], teammate["z"]):
			kinds.append("cross")
		if world.offsideOn and direction * teammate["x"] > 0.0 and direction * teammate["x"] > offside_line + 0.15:
			continue
		for kind: String in kinds:
			var target: Dictionary = world.lead_point(player, teammate, kind) if kind == "through" else {"x": teammate["x"] + teammate["vx"] * 0.3, "z": teammate["z"] + teammate["vz"] * 0.3}
			var risk: float = lane_risk(player, target["x"], target["z"], kind, team_index)
			var gain: float = value_at.call(target["x"], target["z"]) - current_value
			var utility: float = gain * 1.35 + 0.07 - risk * (0.55 + (0.35 if relative_x < 0.0 else 0.0)) + noise.call()
			if gain > 0.035:
				utility += (1.0 - clampf(risk, 0.0, 1.0)) * 0.08
			if kind == "long" and style != "direct":
				utility -= 0.06
			if kind == "through" and teammate["ai"]["run"] <= world.time:
				utility -= 0.05
			if style == "possession" and kind == "ground":
				utility += 0.04
			if style == "direct" and kind in ["long", "through"]:
				utility += 0.05
			if style == "counter" and kind == "through":
				utility += 0.06
			if kind == "cross":
				var runners_in_box := 0
				for runner: Dictionary in teammates:
					if world.in_box(direction, runner["x"], runner["z"]):
						runners_in_box += 1
				utility += 0.12 + 0.04 * runners_in_box
			if player["data"].get("personality") == "showman" and kind == "through":
				utility += 0.02
			options.append({"k": "pass", "kind": kind, "to": teammate, "x": target["x"], "z": target["z"], "u": utility})
	var forward_angle := 0.0 if direction > 0.0 else PI
	var best_angle := forward_angle
	var best_space := 0.0
	for angle_offset: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		var angle := forward_angle + angle_offset
		var space := 12.0
		for opponent: Dictionary in opponents:
			var dx: float = opponent["x"] - player["x"]
			var dz: float = opponent["z"] - player["z"]
			var opponent_distance := Vector2(dx, dz).length()
			if opponent_distance > 14.0:
				continue
			if absf(world._angle_difference(atan2(dz, dx), angle)) < 0.7:
				space = minf(space, opponent_distance)
		var candidate_space := space - absf(angle_offset) * 2.0
		if candidate_space > best_space:
			best_space = candidate_space
			best_angle = angle
	var nearest_opponent: Variant = world.nearest(1 - team_index, player["x"], player["z"])
	if not player["gk"]:
		var utility: float = 0.06 + (0.1 if best_space > 6.0 else 0.03 if best_space > 3.0 else -0.06) + float(player["a"]["dribbling"]) * 0.07 - pressure * 0.08 + (0.05 if style == "counter" and best_space > 8.0 else 0.0) + float(noise.call())
		options.append({"k": "dribble", "a": best_angle, "u": utility, "space": best_space})
	if not player["gk"] and nearest_opponent != null and nearest_opponent["d"] < 2.6 and player["a"]["dribbling"] > 0.62 and world.random_value() < 0.12 + player["a"]["dribbling"] * 0.25 + (0.15 if player["data"].get("personality") == "showman" else 0.0):
		options.append({"k": "skill", "u": 0.1 + player["a"]["dribbling"] * 0.12 - (0.15 if relative_x < 0.0 else 0.0) + noise.call()})
	if pressure > 0.55 and world.in_own_box(player, player["x"], player["z"]):
		options.append({"k": "clear", "u": 0.32 + noise.call()})
	if pressure > 0.7:
		options.append({"k": "shield", "u": 0.02 + player["a"]["strength"] * 0.06 + noise.call()})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["u"] > b["u"])
	if options.is_empty():
		return
	var choice: Dictionary = options[0]
	match choice["k"]:
		"shoot":
			var kind := "shot"
			if goal_distance < 11.0 * scale and player["a"]["finishing"] > 0.6 and world.random_value() < 0.45:
				kind = "placed"
			elif world.random_value() < 0.12 and world.goalkeeper(1 - team_index) != null and Vector2(world.goalkeeper(1 - team_index)["x"] - world.goal_x(team_index), 0.0).length() > 5.0 * scale:
				kind = "chip"
			world.shoot_ball(player, {"kind": kind, "power": 0.55 if kind == "placed" else 0.62 + world.random_value() * 0.3})
			player["ai"]["drib"] = null
			return
		"pass":
			world.pass_ball(player, {"kind": choice["kind"], "to": choice["to"], "x": choice["x"], "z": choice["z"]})
			player["ai"]["drib"] = null
			return
		"clear":
			var angle := forward_angle + (-0.5 if player["z"] > 0.0 else 0.5) * world.random_value()
			world.pass_ball(player, {"kind": "long", "x": player["x"] + cos(angle) * 40.0 * scale, "z": clampf(player["z"] + sin(angle) * 40.0 * scale, -width + 3.0, width - 3.0)})
			player["ai"]["drib"] = null
			return
		"skill":
			var skill_names: Array[String] = ["stepover", "cut", "bodyfeint", "elastico", "nutmeg", "drag", "turn", "sombrero"]
			var count := skill_names.size() if player["a"]["dribbling"] > 0.82 else 4
			var skill_name: String = skill_names[floori(world.random_value() * count)]
			var skill_x := cos(best_angle + (world.random_value() - 0.5) * 1.6)
			var skill_z := sin(best_angle + (world.random_value() - 0.5) * 1.6)
			world.dribble_skill(player, skill_name, skill_x, skill_z)
			player["ai"]["drib"] = {"dx": cos(best_angle), "dz": sin(best_angle), "speed": "run"}
			return
		"shield":
			player["shield"] = world.time + 0.6
			var shield_angle := atan2(player["z"] - nearest_opponent["p"]["z"], player["x"] - nearest_opponent["p"]["x"]) if nearest_opponent != null else forward_angle
			player["ai"]["drib"] = {"dx": cos(shield_angle), "dz": sin(shield_angle), "speed": "walk"}
			return
	player["ai"]["drib"] = {"dx": cos(choice["a"]), "dz": sin(choice["a"]), "speed": "sprint" if choice["space"] > 9.0 and player["stamina"] > 0.35 else "run"}

func lane_risk(player: Dictionary, target_x: float, target_z: float, kind: String, team_index: int) -> float:
	var distance := Vector2(target_x - player["x"], target_z - player["z"]).length()
	var ground: bool = kind in ["ground", "through"]
	var ground_pass: Dictionary = world._physics.ground_pass(kind, distance) if ground else {}
	var duration: float = ground_pass["T"] if ground else world._physics.loft_time(kind, distance)
	var risk := 0.0
	for opponent: Dictionary in world.on_pitch(1 - team_index):
		var projection: Dictionary = world._project_segment(opponent["x"], opponent["z"], player["x"], player["z"], target_x, target_z)
		if not ground and projection["u"] < 0.82:
			continue
		var ball_time: float = world._physics.roll_time_to(ground_pass["v0"], distance * projection["u"]) if ground else duration * projection["u"]
		ball_time *= 1.15
		var reach := 1.6 if opponent["gk"] else 0.9
		var reaction := 0.15 if opponent["gk"] else 0.25
		var future := _ahead(opponent, minf(ball_time, reaction))
		var passing_point := Vector2(player["x"], player["z"]).lerp(Vector2(target_x, target_z), projection["u"])
		var opponent_time := maxf(0.0, passing_point.distance_to(future) - reach) / 6.8 + reaction
		var candidate_risk := clampf((ball_time - opponent_time) * 2.2 + 0.25, 0.0, 1.0) * (0.3 if opponent["beaten"] > world.time else 1.0)
		risk = maxf(risk, candidate_risk)
	var nearest_opponent: Variant = world.nearest(1 - team_index, target_x, target_z)
	if nearest_opponent != null and nearest_opponent["d"] < 2.5:
		risk = minf(1.0, risk + 0.18)
	return risk

func header_decision(player: Dictionary) -> void:
	var team_index: int = player["team"]
	var direction: float = world.teams[team_index]["dir"]
	if world.in_box(direction, player["x"], player["z"]) or Vector2(world.goal_x(team_index) - player["x"], player["z"]).length() < 16.0 * scale:
		world.header_ball(player, {"kind": "shot"})
	elif world.in_own_box(player, player["x"], player["z"]):
		var angle := (0.0 if direction > 0.0 else PI) + (0.6 if player["z"] > 0.0 else -0.6)
		world.header_ball(player, {"kind": "clear", "dirx": cos(angle), "dirz": sin(angle)})
	else:
		world.header_ball(player, {"kind": "pass"})

func on_shot(player: Dictionary) -> void:
	var keeper: Variant = world.goalkeeper(1 - player["team"])
	if keeper != null:
		keeper["ai"]["shotT"] = world.time
		keeper["ai"]["planned"] = false

func gk_distribute(keeper: Dictionary, force: bool = false) -> void:
	var team_index: int = keeper["team"]
	var direction: float = world.teams[team_index]["dir"]
	var teammates: Array[Dictionary] = []
	for teammate: Dictionary in world.on_pitch(team_index):
		if not teammate["gk"]:
			teammates.append(teammate)
	var free_options: Array[Dictionary] = []
	for teammate: Dictionary in teammates:
		var nearest_opponent: Variant = world.nearest(1 - team_index, teammate["x"], teammate["z"])
		var free_space: float = nearest_opponent["d"] if nearest_opponent != null else 9.0
		var distance := Vector2(teammate["x"] - keeper["x"], teammate["z"] - keeper["z"]).length()
		if distance < 35.0 * scale and free_space > 6.0 * scale:
			free_options.append({"q": teammate, "f": free_space, "d": distance})
	free_options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["d"] < b["d"])
	var style: String = world.teams[team_index]["tactics"].get("style", "balanced")
	if not free_options.is_empty() and (style != "direct" or world.random_value() < 0.4):
		var target: Dictionary = free_options[0]["q"]
		world.gk_distribute(keeper, {"kind": "throw", "to": target, "x": target["x"], "z": target["z"]})
		return
	var forward: Variant = null
	for teammate: Dictionary in teammates:
		if teammate["group"] not in ["ST", "W"]:
			continue
		if forward == null or direction * teammate["x"] > direction * forward["x"]:
			forward = teammate
	if forward == null and not teammates.is_empty():
		forward = teammates[0]
	if forward != null:
		world.gk_distribute(keeper, {"kind": "long", "to": forward, "x": forward["x"], "z": forward["z"]})

func keeper(goalkeeper: Dictionary) -> void:
	var now: float = world.time
	var team_index: int = goalkeeper["team"]
	var direction: float = world.teams[team_index]["dir"]
	var own_goal: float = world.own_goal_x(team_index)
	var ball: Dictionary = world.ball
	if world.pens:
		if goalkeeper["lock"] <= now and world.restart != null and world.restart["type"] == "penalty" and world.restart["team"] != team_index:
			goalkeeper["ai"]["tx"] = world.P["L"] - 0.3
			goalkeeper["ai"]["tz"] = 0.0
			goalkeeper["ai"]["face"] = PI
			goalkeeper["ai"]["want"] = null
			goalkeeper["ai"]["speed"] = "run"
		elif goalkeeper["lock"] <= now and (world.restart == null or world.restart["team"] == team_index):
			goalkeeper["ai"]["tx"] = world.P["L"] * 0.6
			goalkeeper["ai"]["tz"] = -6.0 + team_index * 12.0
			goalkeeper["ai"]["want"] = null
		return
	if world.phase in ["restart", "kickoff", "dead"]:
		var set_target: Variant = goalkeeper["ai"].get("setTarget")
		goalkeeper["ai"]["tx"] = set_target["x"] if set_target != null else own_goal + direction
		goalkeeper["ai"]["tz"] = set_target["z"] if set_target != null else 0.0
		goalkeeper["ai"]["want"] = null
		goalkeeper["ai"]["speed"] = "jog"
		return
	if world.phase != "play":
		goalkeeper["ai"]["want"] = null
		return
	if ball["owner"] == goalkeeper or goalkeeper["lock"] > now or goalkeeper["down"] > now:
		return
	var ai: Dictionary = goalkeeper["ai"]
	var carrier: Variant = ball["owner"]
	var kick: Variant = ball["lastKick"]
	var shot: bool = carrier == null and kick != null and kick.get("shot", false) and kick["team"] != team_index and now - kick["t"] < 2.2
	ai["want"] = null
	ai["face"] = atan2(ball["z"] - goalkeeper["z"], ball["x"] - goalkeeper["x"])
	if shot:
		keeper_react(goalkeeper)
		if goalkeeper["lock"] > now or ai.get("shotAt") != null and ai.get("plannedFor") == kick:
			return
	var goal := Vector2(own_goal, 0.0)
	var position := _ahead(goalkeeper, 0.0)
	var threat := _ahead(carrier, 0.3) if carrier != null else _ahead(ball, 0.0)
	var ball_distance := goal.distance_to(threat)
	var close: bool = carrier != null and carrier["team"] != team_index and world.in_own_box(goalkeeper, carrier["x"], carrier["z"]) and ball_distance < 12.0 * scale and position.distance_to(threat) < 9.0 * scale
	if not shot and (close or ai.get("rushUntil", 0.0) > now):
		ai["tx"] = threat.x
		ai["tz"] = threat.y
		ai["speed"] = "sprint"
		if carrier != null and carrier["team"] != team_index and position.distance_to(_ahead(ball, 0.0)) <= 1.6 and world.in_own_box(goalkeeper, ball["x"], ball["z"]) and ball["y"] < 2.35 and now > goalkeeper["tackleCool"]:
			goalkeeper["tackleCool"] = now + 1.4
			goalkeeper["act"] = {"clip": "gk_foot", "t0": now, "t1": now + 0.9, "p": {}}
			goalkeeper["lock"] = now + 0.7
			goalkeeper["down"] = now + 0.9
			var probability: float = 0.3 + goalkeeper["a"]["gkReflexes"] * 0.35 + goalkeeper["a"]["gkPositioning"] * 0.15 - carrier["a"]["dribbling"] * 0.25
			if world.random_value() < probability:
				world.gk_catch(goalkeeper)
			elif world.random_value() < 0.25:
				world.foul(goalkeeper, carrier, {"kind": "tackle", "sev": 0.5})
		return
	if carrier == null and not shot and ball["lastTeam"] != team_index and direction * ball["vx"] <= 1.0 and ball_distance < world.P["boxDepth"] + 18.0:
		var meeting := intercept(goalkeeper, 2.35)
		if meeting["t"] < 1.6 and absf(meeting["x"]) < world.P["L"] and world.in_own_box(goalkeeper, meeting["x"], meeting["z"]):
			ai["tx"] = meeting["x"]
			ai["tz"] = meeting["z"]
			ai["speed"] = "sprint"
			return
	var depth := clampf(ball_distance * 0.14, 0.5, 4.5 * scale)
	if direction * ball["x"] > world.P["L"] * 0.1:
		depth += 5.0 * scale * (1.0 - float(difficulty(team_index)["noise"]))
	var line := goal.direction_to(threat) * depth
	ai["tx"] = own_goal + direction * maxf(0.35, direction * line.x)
	ai["tz"] = clampf(line.y, -world.P["goalHalfW"], world.P["goalHalfW"])
	ai["speed"] = "run" if ball_distance < 25.0 * scale else "jog"

func _crossing(x: float, direction: float) -> Variant:
	var path := predict()
	if direction * (path[0]["x"] - x) > 0.0:
		return null
	for i in range(1, path.size()):
		var b := path[i]
		if direction * (b["x"] - x) <= 0.0:
			continue
		var a := path[i - 1]
		var u := inverse_lerp(a["x"], b["x"], x)
		return {"t": world.time + lerpf(a["t"], b["t"], u), "y": lerpf(a["y"], b["y"], u), "z": lerpf(a["z"], b["z"], u)}
	return null

func keeper_react(goalkeeper: Dictionary) -> void:
	var ball: Dictionary = world.ball
	var now: float = world.time
	var team_index: int = goalkeeper["team"]
	var kick: Variant = ball["lastKick"]
	if kick == null or not kick.get("shot", false) or kick["team"] == team_index or ball["owner"] != null:
		return
	if world.save != null and world.save["k"] == kick:
		return
	var reaction: float = (0.09 + (1.0 - goalkeeper["a"]["gkReflexes"]) * 0.16) * (1.0 if goalkeeper["human"] != null else 2.0 - float(difficulty(team_index)["gk"]))
	if now - kick["t"] < reaction:
		return
	var ai: Dictionary = goalkeeper["ai"]
	var own_goal: float = world.own_goal_x(team_index)
	if ai.get("plannedFor") != kick:
		ai["plannedFor"] = kick
		ai["shotAt"] = null
		var goal: Variant = _crossing(own_goal, signf(own_goal))
		if goal == null or absf(goal["z"]) > world.P["goalHalfW"] or goal["y"] > world.P["goalH"]:
			return
		ai["shotAt"] = _crossing(goalkeeper["x"], signf(own_goal))
	elif ai["shotAt"] != null:
		ai["shotAt"] = _crossing(goalkeeper["x"], signf(own_goal))
	var hit: Variant = ai["shotAt"]
	if hit == null:
		return
	var delta_z: float = hit["z"] - goalkeeper["z"]
	var available_time := maxf(0.0, hit["t"] - now - 0.035)
	if available_time > 0.32:
		if goalkeeper["human"] == null:
			ai["tx"] = goalkeeper["x"]
			ai["tz"] = hit["z"]
			ai["speed"] = "sprint"
		return
	ai["shotAt"] = null
	var reach := minf(2.4, 0.85 + available_time * (5.2 + goalkeeper["a"]["agility"] * 1.6))
	var height_reach: float = 2.0 + goalkeeper["a"]["jumping"] * 0.5
	var shot_speed := Vector3(ball["vx"], ball["vy"], ball["vz"]).length()
	var saves := false
	if absf(delta_z) < reach and hit["y"] < height_reach + 0.3:
		var hard: float = pow(absf(delta_z) / reach, 2.0)
		var probability: float = clampf((0.32 + goalkeeper["a"]["gkReflexes"] * 0.42 + goalkeeper["a"]["gkPositioning"] * 0.22) - hard * 0.62 - maxf(0.0, shot_speed - 22.0) * 0.012 - (0.12 if hit["y"] > 1.9 else 0.0), 0.04, 0.97) * (1.0 if goalkeeper["human"] != null else float(difficulty(team_index)["gk"]))
		saves = world.random_value() < probability
		# A routine ball straight at the keeper should not become a random whiff.
		if absf(delta_z) < 0.48 and hit["y"] < 1.75 and shot_speed < 19.0:
			saves = true
	var side := signf(delta_z)
	if side == 0.0:
		side = 1.0
	var facing := 1.0 if signf(own_goal) < 0.0 else -1.0
	if absf(delta_z) > 0.85:
		goalkeeper["act"] = {"clip": "gk_dive", "t0": now, "t1": now + 1.4, "p": {"side": side * facing * -1.0, "height": hit["y"]}}
		goalkeeper["lock"] = now + 1.2
		goalkeeper["down"] = now + 1.25
		goalkeeper["vz"] = side * minf(8.0, absf(delta_z) / maxf(0.12, available_time))
		goalkeeper["vx"] = 0.0
	else:
		var clip := "gk_low" if hit["y"] < 0.5 else "gk_high" if hit["y"] > 1.6 else "gk_catch"
		goalkeeper["act"] = {"clip": clip, "t0": now, "t1": now + 0.8, "p": {}}
		goalkeeper["lock"] = now + 0.5
		goalkeeper["vz"] = delta_z / maxf(0.15, available_time) * 0.8
	var catch_ball: bool = saves and shot_speed < 21.0 and absf(delta_z) < 1.3 and hit["y"] < 1.9 and world.random_value() < 0.35 + goalkeeper["a"]["gkPositioning"] * 0.5
	world.save = {"gk": goalkeeper, "ok": saves, "t": hit["t"], "catch": catch_ball, "k": kick, "done": false}

func save_step() -> void:
	var save: Variant = world.save
	if save == null or save["done"] or world.time < save["t"]:
		return
	save["done"] = true
	var ball: Dictionary = world.ball
	if ball["owner"] != null or ball["lastKick"] != save["k"]:
		return
	var goalkeeper: Dictionary = save["gk"]
	if not save["ok"]:
		world.event("beat_gk", {})
		return
	var distance := Vector2(ball["x"] - goalkeeper["x"], ball["z"] - goalkeeper["z"]).length()
	# Both teams defend the positive end during a shootout.
	var end_sign: float = 1.0 if world.pens != null else -world.teams[goalkeeper["team"]]["dir"]
	if distance > 2.4 or not world.in_box(end_sign, ball["x"], ball["z"]) or ball["y"] > 2.3 + goalkeeper["a"]["jumping"] * 0.5 or absf(ball["x"]) > world.P["L"]:
		return
	if save["catch"]:
		world.gk_catch(goalkeeper)
	else:
		world.parry(goalkeeper)

func set_piece(restart_info: Dictionary) -> void:
	var team_index: int = restart_info["team"]
	var defending_index := 1 - team_index
	var direction: float = world.teams[team_index]["dir"]
	var goal_x: float = direction * world.P["L"]
	for player: Dictionary in world.all_players():
		player["ai"]["setTarget"] = null
	var attackers: Array[Dictionary] = []
	for player: Dictionary in world.on_pitch(team_index):
		if player != restart_info["taker"] and not player["gk"]:
			attackers.append(player)
	var defenders: Array[Dictionary] = []
	for player: Dictionary in world.on_pitch(defending_index):
		if not player["gk"]:
			defenders.append(player)
	var defending_keeper: Variant = world.goalkeeper(defending_index)
	if defending_keeper != null:
		defending_keeper["ai"]["setTarget"] = {"x": -world.teams[defending_index]["dir"] * (world.P["L"] - 0.4), "z": 0.0}
	var attacking_keeper: Variant = world.goalkeeper(team_index)
	if attacking_keeper != null and attacking_keeper != restart_info["taker"]:
		var keeper_retreat := 6.0 if restart_info["type"] == "goalkick" else 12.0 * scale
		attacking_keeper["ai"]["setTarget"] = {"x": -direction * (world.P["L"] - keeper_retreat), "z": 0.0}
	if restart_info["type"] == "corner" or restart_info["type"] == "freekick" and direction * restart_info["x"] > world.P["L"] * 0.45:
		var spots: Array[Vector2] = [
			Vector2(-6.0, -3.0), Vector2(-6.0, 3.0), Vector2(-11.0, 0.0),
			Vector2(-8.0, -6.0), Vector2(-9.0, 6.0), Vector2(-16.0, 0.0), Vector2(-14.0, -9.0)
		]
		attackers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["a"]["heading"] + a["a"]["jumping"] > b["a"]["heading"] + b["a"]["jumping"])
		for index in range(attackers.size()):
			var player: Dictionary = attackers[index]
			player["ai"]["setTarget"] = {"x": goal_x + direction * spots[index].x * scale, "z": spots[index].y * scale * (signf(restart_info["z"]) if signf(restart_info["z"]) != 0.0 else 1.0)} if index < spots.size() and index < 5 else {"x": direction * world.P["L"] * 0.2, "z": ( -1.0 if index % 2 else 1.0) * 8.0 * scale}
		var marks: Array[Dictionary] = attackers.slice(0, mini(5, attackers.size()))
		for index in range(defenders.size()):
			var defender: Dictionary = defenders[index]
			if index < marks.size():
				var marked_target: Dictionary = marks[index]["ai"]["setTarget"]
				defender["ai"]["setTarget"] = {"x": marked_target["x"] + direction * 0.9, "z": marked_target["z"] + (0.5 if index % 2 else -0.5)}
			else:
				defender["ai"]["setTarget"] = {"x": goal_x - direction * (5.0 + index % 3 * 3.0) * scale, "z": (index % 3 - 1) * 4.0 * scale} if index < 8 else {"x": direction * world.P["L"] * 0.1, "z": 0.0}
		if restart_info["type"] == "freekick" and restart_info.get("shootable", false):
			wall(restart_info, defenders)
	elif restart_info["type"] == "freekick" and restart_info.get("shootable", false):
		wall(restart_info, defenders)
	elif restart_info["type"] == "penalty":
		var ring: Array[Dictionary] = attackers.duplicate()
		ring.append_array(defenders)
		for index in range(ring.size()):
			var offset := index - ring.size() / 2.0
			ring[index]["ai"]["setTarget"] = {"x": goal_x - direction * (world.P["boxDepth"] + 1.5 + (index % 2) * 1.2), "z": offset * 1.6 * scale}
	elif restart_info["type"] == "goalkick":
		for player: Dictionary in defenders:
			var target := shape(player)
			player["ai"]["setTarget"] = {"x": clampf(target["x"], -world.P["L"], world.P["L"]), "z": target["z"]}
		for player: Dictionary in attackers:
			player["ai"]["setTarget"] = shape(player)
	for player: Dictionary in world.all_players():
		if player["ai"].get("setTarget") == null and player != restart_info["taker"] and not player["gk"]:
			player["ai"]["setTarget"] = shape(player)
	var minimum_distance := 2.0 if restart_info["type"] == "throw" else float(world.P.get("wallDist", 9.15))
	for defender: Dictionary in defenders:
		var target: Variant = defender["ai"].get("setTarget")
		if target == null or defender.get("inWall", false):
			continue
		var distance := Vector2(target["x"] - restart_info["x"], target["z"] - restart_info["z"]).length()
		if distance < minimum_distance:
			var angle := atan2(target["z"] - restart_info["z"], target["x"] - restart_info["x"])
			target["x"] = restart_info["x"] + cos(angle) * minimum_distance
			target["z"] = restart_info["z"] + sin(angle) * minimum_distance
	for player: Dictionary in world.all_players():
		player["inWall"] = false

func wall(restart_info: Dictionary, defenders: Array[Dictionary]) -> void:
	var defending_direction: float = -world.teams[restart_info["team"]]["dir"]
	var goal_x: float = -defending_direction * world.P["L"]
	var angle := atan2(-restart_info["z"], goal_x - restart_info["x"])
	var distance: float = world.P.get("wallDist", 9.15)
	var count := clampi(roundi(5.0 - Vector2(goal_x - restart_info["x"], restart_info["z"]).length() / 8.0), 2, 5)
	var center_x: float = restart_info["x"] + cos(angle) * distance
	var center_z: float = restart_info["z"] + sin(angle) * distance
	var perpendicular_x := -sin(angle)
	var perpendicular_z := cos(angle)
	var side := signf(restart_info["z"])
	if side == 0.0:
		side = 1.0
	defenders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a["x"] - center_x, a["z"] - center_z).length() < Vector2(b["x"] - center_x, b["z"] - center_z).length())
	for index in range(mini(count, defenders.size())):
		var player: Dictionary = defenders[index]
		var offset: float = (index - (count - 1) / 2.0) * 0.62 + side * 0.35
		player["ai"]["setTarget"] = {"x": center_x + perpendicular_x * offset, "z": center_z + perpendicular_z * offset}
		player["inWall"] = true
		player["ai"]["wallUntil"] = world.time + 6.0
	world.wall = {"x": center_x, "z": center_z, "n": count}

func take_restart(taker: Dictionary, restart_info: Dictionary) -> void:
	var team_index: int = taker["team"]
	var direction: float = world.teams[team_index]["dir"]
	var teammates: Array[Dictionary] = []
	for player: Dictionary in world.on_pitch(team_index):
		if player != taker:
			teammates.append(player)
	var nearest_free := func(max_distance: float) -> Variant:
		var options: Array[Dictionary] = []
		for player: Dictionary in teammates:
			if player["gk"]:
				continue
			var distance := Vector2(player["x"] - taker["x"], player["z"] - taker["z"]).length()
			var nearest_opponent: Variant = world.nearest(1 - team_index, player["x"], player["z"])
			var free_space: float = nearest_opponent["d"] if nearest_opponent != null else 9.0
			if distance < max_distance and distance > 3.0:
				options.append({"q": player, "d": distance, "f": free_space})
		options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["f"] * 1.5 - a["d"] * 0.3 > b["f"] * 1.5 - b["d"] * 0.3)
		return options[0] if not options.is_empty() else null
	var type: String = restart_info["type"]
	if type == "penalty":
		var vertical: float = (-1.0 if world.random_value() < 0.5 else 1.0) * (1.0 if world.random_value() < 0.85 else 0.2)
		world.take_restart({"kind": "shot", "dirz": vertical, "power": 0.55 + world.random_value() * 0.35})
		return
	if type == "kickoff":
		var candidates := teammates.filter(func(player: Dictionary) -> bool: return not player["gk"])
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a["x"], a["z"]).length() < Vector2(b["x"], b["z"]).length())
		var target: Variant = candidates[0] if not candidates.is_empty() else null
		world.take_restart({"kind": "ground", "to": target, "x": target["x"] if target != null else -direction * 5.0, "z": target["z"] if target != null else 0.0})
		return
	if type == "corner":
		if world.random_value() < 0.18:
			var option: Variant = nearest_free.call(14.0 * scale)
			if option != null:
				world.take_restart({"kind": "ground", "to": option["q"], "x": option["q"]["x"], "z": option["q"]["z"]})
				return
		var box_players := teammates.filter(func(player: Dictionary) -> bool: return world.in_box(direction, player["x"], player["z"]))
		box_players.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["a"]["heading"] + a["a"]["jumping"] > b["a"]["heading"] + b["a"]["jumping"])
		var target: Variant = null
		if not box_players.is_empty():
			target = box_players[floori(world.random_value() * mini(3, box_players.size()))]
		world.take_restart({"kind": "cross", "to": target, "x": target["x"] if target != null else direction * (world.P["L"] - 8.0 * scale), "z": target["z"] if target != null else 0.0})
		return
	if type == "freekick" and restart_info.get("shootable", false) and taker["a"]["finishing"] + taker["a"]["passing"] > 1.15 and world.random_value() < 0.7:
		world.take_restart({"kind": "shot", "placed": true, "dirz": -1.0 if world.random_value() < 0.5 else 1.0, "power": 0.6})
		return
	if type == "goalkick":
		var option: Variant = nearest_free.call(30.0 * scale)
		if option != null and world.teams[team_index]["tactics"].get("style") != "direct" and world.random_value() < 0.6:
			world.take_restart({"kind": "ground", "to": option["q"], "x": option["q"]["x"], "z": option["q"]["z"]})
			return
		var forwards := teammates.filter(func(player: Dictionary) -> bool: return player["group"] in ["ST", "W"])
		var target: Variant = forwards[0] if not forwards.is_empty() else teammates[0] if not teammates.is_empty() else null
		if target != null:
			world.take_restart({"kind": "long", "to": target, "x": target["x"], "z": target["z"]})
		return
	var max_distance := 22.0 * scale if type == "throw" else 32.0 * scale
	var option: Variant = nearest_free.call(max_distance)
	if option != null:
		var target: Dictionary = option["q"]
		world.take_restart({"kind": "long" if option["d"] > 26.0 * scale else "ground", "to": target, "x": target["x"] + target["vx"] * 0.3, "z": target["z"] + target["vz"] * 0.3, "long": option["d"] > 18.0 * scale})
		return
	teammates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return direction * a["x"] > direction * b["x"])
	if not teammates.is_empty():
		var forward: Dictionary = teammates[0]
		world.take_restart({"kind": "long", "to": forward, "x": forward["x"], "z": forward["z"], "long": true})

func call_support(player: Dictionary, has_ball: bool) -> void:
	var team_index: int = player["team"]
	if has_ball:
		var runners: Array[Dictionary] = []
		for teammate: Dictionary in world.on_pitch(team_index):
			if teammate != player and not teammate["gk"] and teammate["human"] == null:
				runners.append(teammate)
		runners.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a["x"] - player["x"], a["z"] - player["z"]).length() < Vector2(b["x"] - player["x"], b["z"] - player["z"]).length())
		if not runners.is_empty():
			runners[0]["ai"]["called"] = world.time + 2.5
		for runner: Dictionary in runners:
			if runner["group"] in ["ST", "W", "AM"]:
				runner["ai"]["called"] = world.time + 2.5
				runner["ai"]["run"] = 0.0
				break
	else:
		team_state[team_index]["call"] = {"until": world.time + 3.0}

func reshape(team_index: int) -> void:
	tactics(team_index)

func celebrate(team_index: int, scorer: Variant) -> void:
	var teammates := world.on_pitch(team_index)
	var goal := Vector2(world.goal_x(team_index), world.ball.z)
	if scorer == null or scorer.off or scorer.team != team_index:
		scorer = world.goalkeeper(team_index)
		var best := INF
		for player: Dictionary in teammates:
			var distance := _ahead(player, 0.0).distance_squared_to(goal)
			if not player.gk and distance < best:
				scorer = player
				best = distance
	var origin := _ahead(scorer, 0.0)
	var forward := -origin.normalized() if origin.length() > 2.0 else Vector2(-world.teams[team_index].dir, 0.0)
	var side := forward.orthogonal()
	var bounds := Vector2(world.P.L, world.P.W) - Vector2.ONE * 0.65
	var stage := bounds - Vector2.ONE * 3.4
	var center := (origin + forward * 1.25).clamp(-stage, stage)
	var guests: Array[Dictionary] = []
	for player: Dictionary in teammates:
		if player != scorer and not player.gk and _ahead(player, 0.0).distance_to(origin) <= (11.0 if world.small else 17.0):
			guests.append(player)
	guests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _ahead(a, 0.0).distance_squared_to(origin) < _ahead(b, 0.0).distance_squared_to(origin))
	if guests.size() > GUEST_SPOTS.size():
		guests.resize(GUEST_SPOTS.size())
	var spots := GUEST_SPOTS.slice(0, guests.size())
	var options: Array = {
		"showman": ["siuuu", "knee_slide"], "funny": ["griddy", "siuuu"],
		"passionate": ["knee_slide", "punch_air"], "cool": ["shush", "arms_wide"],
		"humble": ["arms_wide", "punch_air"], "leader": ["punch_air", "arms_wide"]
	}.get(scorer.data.get("personality", ""), CELEBRATIONS)
	cel = {"team": team_index, "scorer": scorer, "t": world.time, "guests": guests, "chosen": false,
		"clip": options[floori(world.random_value() * options.size())], "facing": forward.angle(),
		"end": world.time + TRSMatch.GOAL_CHOICE_SECONDS + float(world.opts.get("goalPause", 7.0)) - 1.0, "actors": [],
		"slide": center + forward * 2.15}
	world.save = null
	for player: Dictionary in world.all_players():
		if player.off:
			continue
		var ally: bool = player.team == team_index
		var guest := guests.find(player)
		var target := _ahead(player, 0.16)
		var destination := Vector2.INF
		var clip: String = ["arms_up", "crowd_wave", "applaud"][player.slot % 3] if ally else ["hands_head", "frustration", "sad_stand"][player.slot % 3]
		var delay: float = 0.38 + (player.slot * 7 % 6) * 0.09
		if player == scorer:
			target = center
			delay = 0.9
		elif guest >= 0:
			# Claim a distinct place on the incoming side, leaving the camera lane open.
			var lateral := (target - center).dot(side)
			var best := 0
			for i in range(1, spots.size()):
				if absf(spots[i].x - lateral) < absf(spots[best].x - lateral):
					best = i
			var spot: Vector2 = spots.pop_at(best)
			var depth := (target - center).dot(forward)
			target = center + side * spot.x + forward * spot.y
			# Cross behind the scorer, not between the scorer and the lens.
			if depth > -0.6 and lateral * spot.x < 0.0:
				destination = target
				target = center + side * signf(lateral) * 1.9 - forward * 2.1
			elif depth > 2.0 and absf(lateral) < 1.8:
				destination = target
				target = center + side * signf(spot.x) * 2.15 + forward * 0.7
			delay += 0.6
		else:
			var offset := target - center
			var depth := offset.dot(forward)
			var lateral := offset.dot(side)
			if depth > -3.6 and depth < 8.0 and absf(lateral) < (4.0 if depth < 1.0 else 1.8):
				var clearance := 4.35 if depth < 1.0 else 2.6
				target += side * (clearance * (-1.0 if lateral < 0.0 else 1.0) - lateral)
		player.ai.want = null
		player.ai.face = null
		player.ai.speed = "run" if guest >= 0 else "jog" if player == scorer else "walk"
		target = target.clamp(-bounds, bounds)
		player.ai.tx = target.x
		player.ai.tz = target.y
		if player.act != null and player.act.p.get("celebration", false):
			player.act = null
		var emotion := "euphoric" if player == scorer else "veryhappy" if ally else "sad"
		player.emos.append({"e": emotion, "t0": world.time + 0.15, "t1": cel.end, "k": 1.0})
		# Don't let nearby return paths cut back across the shot during the gesture.
		var in_frame := target.distance_squared_to(center) < 100.0
		var start := world.time + maxf(delay, TRSMatch.GOAL_CHOICE_SECONDS)
		cel.actors.append({"player": player, "clip": clip, "guest": guest >= 0, "destination": destination, "start": start,
			"end": cel.end if in_frame else minf(cel.end, start + 2.8)})

func choose_celebration(clip: String) -> void:
	if cel == null or world.time - cel.t >= TRSMatch.GOAL_CHOICE_SECONDS or clip not in CELEBRATIONS:
		return
	cel.clip = clip
	cel.chosen = true

func celebration_step() -> void:
	if cel == null:
		return
	var now := world.time
	var scorer: Dictionary = cel.scorer
	var focus := _ahead(scorer, 0.0)
	var picking: bool = now - cel.t < TRSMatch.GOAL_CHOICE_SECONDS
	for actor: Dictionary in cel.actors:
		var player: Dictionary = actor.player
		var ai: Dictionary = player.ai
		if player.human != null and picking:
			ai.face = null
			continue
		ai.want = null
		if now >= actor.end:
			var team: Dictionary = world.teams[player.team]
			var slot: Dictionary = team.slots[player.slot]
			ai.tx = minf(slot.x, -1.0) * team.dir
			ai.tz = slot.z * team.dir
			ai.speed = "walk"
			ai.face = null
			continue
		var position := _ahead(player, 0.0)
		var close := position.distance_squared_to(Vector2(ai.tx, ai.tz)) < 1.0
		if close and actor.destination.is_finite():
			ai.tx = actor.destination.x
			ai.tz = actor.destination.y
			actor.destination = Vector2.INF
			close = false
		if player == scorer:
			ai.face = cel.facing
		elif close:
			ai.face = (focus - position).angle() if actor.guest or player.team == cel.team else atan2(-player.z, -player.x)
		if now < actor.start or now < player.down or (actor.guest and not close):
			continue
		var clip: String = cel.clip if player == scorer else actor.clip
		if player.act != null and player.act.clip == clip:
			continue
		var params := {"celebration": true}
		if player.act != null and player.act.p.get("celebration", false):
			params.previous = player.act
		player.act = {"clip": clip, "t0": now, "t1": actor.end, "p": params}
		if clip == "knee_slide":
			ai.tx = cel.slide.x
			ai.tz = cel.slide.y

func fulltime() -> void:
	var winning_side: Variant = world.winner()
	for player: Dictionary in world.all_players():
		if player["off"]:
			continue
		player["ai"]["want"] = {"vx": 0.0, "vz": 0.0}
		var won: bool = winning_side != null and world.teams[player["team"]]["side"] == winning_side
		var clip := ("arms_up" if world.random_value() < 0.5 else "jump_joy") if won else ("sad_stand" if world.random_value() < 0.5 else "hands_head") if winning_side != null else "applaud"
		player["act"] = {"clip": clip, "t0": world.time, "t1": world.time + 3.0, "p": {}}
		player["emos"].append({"e": "veryhappy" if won else "sad" if winning_side != null else "neutral", "t0": world.time, "t1": world.time + 8.0, "k": 1.0})

func update(delta: float) -> void:
	if world.phase == "goal":
		celebration_step()
		return
	tick += 1
	var changed_owner: bool = team_state[0].get("owner") != world.ball["owner"]
	if world.time - tactics_time >= 0.2 or tick == 1 or changed_owner:
		team_state[0]["owner"] = world.ball["owner"]
		tactics_time = world.time
		tactics(0)
		tactics(1)
	var players: Array[Dictionary] = world.all_players()
	for index in range(players.size()):
		var player: Dictionary = players[index]
		if player["off"]:
			continue
		if changed_owner or (tick + index) % 6 == 0 or not player["ai"].get("thought", false):
			think(player)
	for team_index in range(2):
		var keeper_player: Variant = world.goalkeeper(team_index)
		if keeper_player != null and keeper_player["human"] == null:
			keeper(keeper_player)
		elif keeper_player != null:
			keeper_react(keeper_player)
	carrier_step()
	if world.pens != null and world.phase == "play":
		world.shootout_step()
	if world.pens != null and world.phase == "restart" and world.shootoutWait and world.time > world.shootoutWait:
		world.shootoutWait = 0.0
		world.next_penalty()
