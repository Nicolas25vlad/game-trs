extends RefCounted
class_name TRSAI

const PREDICTION_STEP: float = 0.15
const PREDICTION_DURATION: int = 20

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
	var simulated_ball := ball.duplicate(true)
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
	var in_possession: bool = owner != null and owner["team"] == team_index or owner == null and ball["lastTeam"] == team_index and world.time - float(ball.get("lastTouchT", 0.0)) < 1.2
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
	state["cover"] = null
	state["marks"] = []
	state["chaser"] = null
	state["interceptor"] = null
	var on_field: Array[Dictionary] = []
	for player: Dictionary in world.on_pitch(team_index):
		if not player["gk"]:
			on_field.append(player)
	var opponents := world.on_pitch(1 - team_index)
	if owner == null or not in_possession:
		if owner == null:
			var quickest := INF
			for player: Dictionary in on_field:
				if player["human"] != null:
					continue
				var intercept_point := intercept(player)
				if intercept_point["t"] < quickest:
					quickest = intercept_point["t"]
					state["chaser"] = player
			state["chaseT"] = quickest
		else:
			var carrier: Dictionary = owner
			var press_factor: float = difficulty(team_index)["press"]
			var pressers: Array[Dictionary] = []
			for player: Dictionary in on_field:
				if player["human"] != null or player["beaten"] >= world.time:
					continue
				pressers.append({"p": player, "d": Vector2(player["x"] - carrier["x"], player["z"] - carrier["z"]).length()})
			pressers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["d"] < b["d"])
			var zone_ok: bool = direction * carrier["x"] > -length + (60.0 if pressing > 0.0 else 32.0 if pressing < 0.0 else 44.0) * scale
			if not pressers.is_empty() and (pressers[0]["d"] < 14.0 * scale * press_factor or not zone_ok or direction * carrier["x"] < -length * 0.25):
				state["presser"] = pressers[0]["p"]
			if pressers.size() > 1:
				state["cover"] = pressers[1]["p"]
			state["presser2"] = pressers[1]["p"] if state.get("call", {}).get("until", 0.0) > world.time and pressers.size() > 1 else null
			var danger: Array[Dictionary] = []
			for opponent: Dictionary in opponents:
				if not opponent["gk"] and opponent != carrier and -direction * opponent["x"] > length - (60.0 if tactics_data.get("marking") == "man" else 34.0) * scale:
					danger.append(opponent)
			danger.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return -direction * a["x"] > -direction * b["x"])
			var free_markers: Array[Dictionary] = []
			for player: Dictionary in on_field:
				if player != state["presser"] and player != state["cover"] and player != state["presser2"] and player["human"] == null and (player["group"] in ["CB", "FB", "DM", "CM"] or tactics_data.get("marking") == "man"):
					free_markers.append(player)
			for opponent: Dictionary in danger:
				var best: Variant = null
				var best_distance := INF
				for marker: Dictionary in free_markers:
					var already_assigned := false
					for mark: Dictionary in state["marks"]:
						if mark["p"] == marker:
							already_assigned = true
							break
					if already_assigned:
						continue
					var distance := Vector2(marker["x"] - opponent["x"], marker["z"] - opponent["z"]).length()
					if distance < best_distance:
						best_distance = distance
						best = marker
				if best != null and best_distance < (30.0 if tactics_data.get("marking") == "man" else 16.0) * scale:
					state["marks"].append({"q": opponent, "p": best})
		if world.intended != null and world.intended["team"] != team_index and owner == null:
			var best_interceptor: Variant = null
			var fastest := INF
			for player: Dictionary in on_field:
				if player["human"] != null:
					continue
				var intercept_point := intercept(player, 2.0)
				if intercept_point["t"] < fastest:
					fastest = intercept_point["t"]
					best_interceptor = player
			if best_interceptor != null and fastest < 1.8:
				state["interceptor"] = best_interceptor
	if in_possession and owner != null:
		var supporters: Array[Dictionary] = []
		for player: Dictionary in on_field:
			if player != owner and player["human"] == null:
				supporters.append({"p": player, "d": Vector2(player["x"] - owner["x"], player["z"] - owner["z"]).length()})
		supporters.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["d"] < b["d"])
		state["supporters"] = []
		for index in range(mini(3, supporters.size())):
			state["supporters"].append(supporters[index]["p"])
	else:
		state["supporters"] = []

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
	elif state.get("interceptor") == player:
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
	elif state.get("inPoss", false) and ball["owner"] != null:
		var carrier: Dictionary = ball["owner"]
		if player["ai"].get("oneTwo") != null and now - player["ai"]["oneTwo"]["t"] < 3.0 and carrier == player["ai"]["oneTwo"]["back"]:
			pass
		if float(player["ai"].get("run", 0.0)) > now and player["ai"].get("runTo") != null:
			target_x = player["ai"]["runTo"]["x"]
			target_z = player["ai"]["runTo"]["z"]
			speed = "sprint"
		else:
			var relative_ball := float(team["dir"]) * float(carrier["x"])
			var can_run: bool = player["group"] in ["ST", "W", "AM"] or player["group"] == "FB" and relative_ball > world.P["L"] * 0.3 or player["group"] == "CM" and relative_ball > world.P["L"] * 0.35
			var offside_line := offside_rel(team_index)
			var relative_player := float(team["dir"]) * float(player["x"])
			if can_run and relative_ball > -world.P["L"] * 0.25 and absf(relative_player - offside_line) < 6.0 * scale and world.random_value() < (0.05 + 0.07 * float(player["a"]["pace"]) + (0.6 if float(player["ai"].get("called", 0.0)) > now else 0.0)) * (1.0 - float(difficulty(team_index)["noise"]) * 0.5):
				player["ai"]["run"] = now + 2.2 + float(player["a"]["pace"])
				var run_z := clampf(float(player["z"]) + (world.random_value() - 0.5) * 10.0 * scale, -world.P["W"] + 3.0, world.P["W"] - 3.0)
				var run_position := {"x": float(team["dir"]) * minf(world.P["L"] - 3.0, offside_line + (10.0 + float(player["a"]["pace"]) * 8.0) * scale), "z": run_z}
				player["ai"]["runTo"] = run_position
				target_x = run_position["x"]
				target_z = run_position["z"]
				speed = "sprint"
			elif player in state.get("supporters", []):
				var support := support_spot(player, carrier)
				target_x = support["x"]
				target_z = support["z"]
				speed = "run" if Vector2(target_x - player["x"], target_z - player["z"]).length() > 6.0 else "jog"
	elif not state.get("inPoss", false) and ball["owner"] != null:
		var carrier: Dictionary = ball["owner"]
		if state.get("presser") == player or state.get("presser2") == player:
			var own_goal: float = world.own_goal_x(team_index)
			var angle := atan2(-carrier["z"], own_goal - carrier["x"])
			target_x = carrier["x"] + cos(angle) * 1.15 + carrier["vx"] * 0.25
			target_z = carrier["z"] + sin(angle) * 1.15 + carrier["vz"] * 0.25
			speed = "sprint" if Vector2(target_x - player["x"], target_z - player["z"]).length() > 4.0 else "run"
			player["ai"]["face"] = atan2(carrier["z"] - player["z"], carrier["x"] - player["x"])
			var distance := Vector2(carrier["x"] - player["x"], carrier["z"] - player["z"]).length()
			var decision_difficulty := difficulty(team_index)
			if distance < 1.7 and now > player["tackleCool"] and world.random_value() < (0.05 + player["a"]["tackling"] * 0.09) * decision_difficulty["press"] * (3.0 if carrier["touchCool"] > now else 1.0) * (0.0 if carrier["beaten"] > now else 1.0) * (1.0 - decision_difficulty["react"] * 0.6):
				world.tackle_player(player)
			elif distance < 2.6 and distance > 1.5 and carrier["sp"] > 5.0 and world.random_value() < 0.012 * player["a"]["aggression"] * decision_difficulty["press"] and not world.in_own_box(player, carrier["x"], carrier["z"]):
				world.slide_player(player)
		elif state.get("cover") == player:
			var own_goal: float = world.own_goal_x(team_index)
			var angle := atan2(-carrier["z"], own_goal - carrier["x"])
			target_x = carrier["x"] + cos(angle) * 6.0 * scale
			target_z = carrier["z"] + sin(angle) * 6.0 * scale
			speed = "run"
		else:
			for mark: Dictionary in state.get("marks", []):
				if mark["p"] != player:
					continue
				var marked_opponent: Dictionary = mark["q"]
				var own_goal: float = world.own_goal_x(team_index)
				var angle := atan2(-marked_opponent["z"], own_goal - marked_opponent["x"])
				target_x = marked_opponent["x"] + cos(angle) * 1.6 + (carrier["x"] - marked_opponent["x"]) * 0.08
				target_z = marked_opponent["z"] + sin(angle) * 1.6 + (carrier["z"] - marked_opponent["z"]) * 0.08
				speed = "run" if Vector2(target_x - player["x"], target_z - player["z"]).length() > 3.0 else "jog"
				player["ai"]["face"] = atan2(carrier["z"] - player["z"], carrier["x"] - player["x"])
				break
	var positioning_error := 1.0 - float(difficulty(team_index)["pos"])
	if positioning_error > 0.0:
		target_x += sin(float(player["slot"]) * 7.1 + now * 0.3) * positioning_error * 4.0
		target_z += cos(float(player["slot"]) * 3.3 + now * 0.27) * positioning_error * 4.0
	player["ai"]["tx"] = target_x
	player["ai"]["tz"] = target_z
	player["ai"]["speed"] = speed

func support_spot(player: Dictionary, carrier: Dictionary) -> Dictionary:
	var team_index: int = player["team"]
	var direction: float = world.teams[team_index]["dir"]
	var opponents := world.on_pitch(1 - team_index)
	var best: Variant = null
	var best_score := -INF
	for angle_offset: float in [-1.9, -1.1, -0.5, 0.0, 0.5, 1.1, 1.9]:
		for radius: float in [9.0, 14.0]:
			var angle := (0.0 if direction > 0.0 else PI) + angle_offset + (0.25 if player["z"] > carrier["z"] else -0.25)
			var x: float = carrier["x"] + cos(angle) * radius * scale
			var z: float = carrier["z"] + sin(angle) * radius * scale
			if absf(z) > world.P["W"] - 1.5 or absf(x) > world.P["L"] - 2.0:
				continue
			var open_space := 9.0
			var nearest_opponent := 9.0
			for opponent: Dictionary in opponents:
				open_space = minf(open_space, _distance_to_segment(opponent["x"], opponent["z"], carrier["x"], carrier["z"], x, z))
				nearest_opponent = minf(nearest_opponent, Vector2(opponent["x"] - x, opponent["z"] - z).length())
			var score_value: float = open_space * 1.2 + nearest_opponent * 0.6 + direction * (x - carrier["x"]) * 0.25 - Vector2(x - player["x"], z - player["z"]).length() * 0.25
			if score_value > best_score:
				best_score = score_value
				best = {"x": x, "z": z}
	return best if best != null else {"x": player["x"], "z": player["z"]}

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
		options.append({"k": "shoot", "u": expected_goals * 2.3 * long_factor - blocked * 0.06 + (player["a"]["finishing"] - 0.5) * 0.08 + noise.call()})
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
			var utility: float = gain * 1.15 + 0.07 - risk * (0.55 + (0.35 if relative_x < 0.0 else 0.0)) + noise.call()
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
		var opponent_time := maxf(0.0, projection["d"] - reach) / 6.8 + (0.15 if opponent["gk"] else 0.25)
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
	if ball["owner"] == goalkeeper:
		return
	keeper_react(goalkeeper)
	if goalkeeper["lock"] > now:
		return
	var ball_distance := Vector2(ball["x"] - own_goal, ball["z"]).length()
	var carrier: Variant = ball["owner"]
	if carrier != null and carrier["team"] != team_index and world.in_own_box(goalkeeper, carrier["x"], carrier["z"]) and ball_distance < 12.0 * scale and Vector2(carrier["x"] - goalkeeper["x"], carrier["z"] - goalkeeper["z"]).length() < 9.0 * scale or goalkeeper["ai"].get("rushUntil", 0.0) > now:
		var target: Dictionary = carrier if carrier != null else ball
		goalkeeper["ai"]["want"] = null
		goalkeeper["ai"]["tx"] = target["x"]
		goalkeeper["ai"]["tz"] = target["z"]
		goalkeeper["ai"]["speed"] = "sprint"
		if carrier != null and Vector2(carrier["x"] - goalkeeper["x"], carrier["z"] - goalkeeper["z"]).length() < 1.7 and now > goalkeeper["tackleCool"]:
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
	if ball["owner"] == null and ball["y"] > 1.0 and ball["vy"] < 3.0:
		var high_intercept := intercept(goalkeeper, 2.4)
		if world.in_own_box(goalkeeper, high_intercept["x"], high_intercept["z"]) and high_intercept["t"] < 1.6 and Vector2(high_intercept["x"] - own_goal, high_intercept["z"]).length() < 14.0:
			goalkeeper["ai"]["tx"] = high_intercept["x"]
			goalkeeper["ai"]["tz"] = high_intercept["z"]
			goalkeeper["ai"]["speed"] = "sprint"
			goalkeeper["ai"]["want"] = null
			return
	if ball["owner"] == null and world.in_own_box(goalkeeper, ball["x"], ball["z"]) and Vector2(ball["vx"], ball["vz"]).length() < 9.0 and ball["lastTeam"] != team_index:
		var loose_intercept := intercept(goalkeeper, 2.2)
		goalkeeper["ai"]["tx"] = loose_intercept["x"]
		goalkeeper["ai"]["tz"] = loose_intercept["z"]
		goalkeeper["ai"]["speed"] = "sprint"
		return
	var depth := clampf(ball_distance * 0.1, 0.5, 4.5)
	if direction * ball["x"] > world.P["L"] * 0.1:
		depth += 5.0 * (1.0 - float(difficulty(team_index)["noise"]))
	var angle := atan2(ball["z"], ball["x"] - own_goal)
	goalkeeper["ai"]["tx"] = own_goal + cos(angle) * depth
	goalkeeper["ai"]["tz"] = clampf(sin(angle) * depth, -world.P["goalHalfW"], world.P["goalHalfW"])
	goalkeeper["ai"]["speed"] = "run" if ball_distance < 25.0 else "jog"
	goalkeeper["ai"]["want"] = null
	goalkeeper["ai"]["face"] = atan2(ball["z"] - goalkeeper["z"], ball["x"] - goalkeeper["x"])

func keeper_react(goalkeeper: Dictionary) -> void:
	var ball: Dictionary = world.ball
	var now: float = world.time
	var team_index: int = goalkeeper["team"]
	var kick: Variant = ball["lastKick"]
	if kick == null or not kick.get("shot", false) or kick["team"] == team_index or ball["owner"] != null:
		return
	if world.save != null and world.save["gk"] == goalkeeper and not world.save["done"]:
		return
	if goalkeeper["ai"].get("plannedFor") == kick:
		return
	var reaction: float = (0.09 + (1.0 - goalkeeper["a"]["gkReflexes"]) * 0.16) * (1.0 if goalkeeper["human"] != null else 2.0 - float(difficulty(team_index)["gk"]))
	if now - kick["t"] < reaction:
		return
	goalkeeper["ai"]["plannedFor"] = kick
	var own_goal: float = world.own_goal_x(team_index)
	if signf(float(ball["vx"])) != signf(own_goal) and absf(ball["vx"]) > 0.5:
		return
	var keeper_x: float = goalkeeper["x"]
	var simulated_ball: Dictionary = ball.duplicate(true)
	var timestep := 1.0 / 120.0
	var elapsed := 0.0
	var hit: Variant = null
	for _index in range(360):
		world._physics.integrate_ball(simulated_ball, timestep)
		elapsed += timestep
		if (simulated_ball["x"] - keeper_x) * signf(own_goal) >= 0.0:
			hit = {"t": elapsed, "y": simulated_ball["y"], "z": simulated_ball["z"]}
			break
	if hit == null:
		return
	var on_target: bool = absf(hit["z"]) < world.P["goalHalfW"] + 0.25 and hit["y"] < world.P["goalH"] + 0.15
	if not on_target and absf(hit["z"] - goalkeeper["z"]) > 1.2:
		return
	var delta_z: float = hit["z"] - goalkeeper["z"]
	var available_time: float = maxf(0.0, hit["t"] - 0.06)
	var reach: float = minf(3.0, 0.85 + maxf(0.0, available_time - 0.1) * (5.2 + goalkeeper["a"]["agility"] * 1.6))
	var height_reach: float = 2.0 + goalkeeper["a"]["jumping"] * 0.5
	var shot_speed := Vector3(ball["vx"], ball["vy"], ball["vz"]).length()
	var saves := false
	if absf(delta_z) < reach and hit["y"] < height_reach + 0.3:
		var hard: float = pow(absf(delta_z) / reach, 2.0)
		var probability: float = clampf((0.32 + goalkeeper["a"]["gkReflexes"] * 0.42 + goalkeeper["a"]["gkPositioning"] * 0.22) - hard * 0.62 - maxf(0.0, shot_speed - 22.0) * 0.012 - (0.12 if hit["y"] > 1.9 else 0.0), 0.04, 0.97) * (1.0 if goalkeeper["human"] != null else float(difficulty(team_index)["gk"]))
		saves = world.random_value() < probability
	if not on_target:
		saves = false
	var side := signf(delta_z)
	if side == 0.0:
		side = 1.0
	var facing := 1.0 if signf(own_goal) < 0.0 else -1.0
	if absf(delta_z) > 0.85:
		goalkeeper["act"] = {"clip": "gk_dive", "t0": now, "t1": now + 1.4, "p": {"side": side * facing * -1.0, "height": hit["y"]}}
		goalkeeper["lock"] = now + 1.2
		goalkeeper["down"] = now + 1.25
		goalkeeper["vz"] = side * minf(6.5, absf(delta_z) / maxf(0.2, available_time))
		goalkeeper["vx"] = 0.0
	else:
		var clip := "gk_low" if hit["y"] < 0.5 else "gk_high" if hit["y"] > 1.6 else "gk_catch"
		goalkeeper["act"] = {"clip": clip, "t0": now, "t1": now + 0.8, "p": {}}
		goalkeeper["lock"] = now + 0.5
		goalkeeper["vz"] = delta_z / maxf(0.15, available_time) * 0.8
	var catch_ball: bool = saves and shot_speed < 21.0 and absf(delta_z) < 1.3 and hit["y"] < 1.9 and world.random_value() < 0.35 + goalkeeper["a"]["gkPositioning"] * 0.5
	world.save = {"gk": goalkeeper, "ok": saves, "t": now + available_time, "catch": catch_ball, "k": kick, "done": false}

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
	if distance > 4.0 or absf(ball["x"]) > world.P["L"] + 0.2:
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
	var clips: Dictionary = {
		"showman": ["run_airplane", "knee_slide", "dance", "robot"],
		"passionate": ["scream", "knee_slide", "badge", "punch_air"],
		"humble": ["point_sky", "arms_wide", "applaud"],
		"cool": ["arms_crossed", "pose", "point"],
		"funny": ["dance", "robot", "run_airplane"],
		"leader": ["badge", "punch_air", "arms_wide"]
	}
	var corner := {"x": signf(float(world.ball["x"])) * (world.P["L"] - 1.0), "z": signf(float(world.ball["z"])) * (world.P["W"] - 1.0)}
	if corner["x"] == 0.0:
		corner["x"] = world.P["L"] - 1.0
	if corner["z"] == 0.0:
		corner["z"] = world.P["W"] - 1.0
	cel = {"team": team_index, "scorer": scorer, "t": world.time, "corner": corner}
	if scorer != null:
		var personality: String = scorer["data"].get("personality", "")
		var options: Array = clips.get(personality, ["arms_up", "run_celebrate", "jump_joy"])
		scorer["ai"]["celClip"] = options[floori(world.random_value() * options.size())]
		scorer["emos"].append({"e": "euphoric", "t0": world.time, "t1": world.time + 6.0, "k": 1.0})
	for player: Dictionary in world.on_pitch(team_index):
		if player != scorer:
			player["emos"].append({"e": "veryhappy", "t0": world.time + 0.3, "t1": world.time + 5.0, "k": 1.0})
	for player: Dictionary in world.on_pitch(1 - team_index):
		player["emos"].append({"e": "sad", "t0": world.time + 0.3, "t1": world.time + 5.0, "k": 0.9})

func celebration_step() -> void:
	if cel == null:
		return
	var elapsed: float = world.time - cel["t"]
	var scorer: Variant = cel["scorer"]
	for player: Dictionary in world.all_players():
		if player["off"]:
			continue
		player["ai"]["want"] = null
		if player["team"] == cel["team"]:
			if player == scorer:
				player["ai"]["tx"] = cel["corner"]["x"]
				player["ai"]["tz"] = cel["corner"]["z"]
				player["ai"]["speed"] = "sprint"
				if Vector2(player["x"] - cel["corner"]["x"], player["z"] - cel["corner"]["z"]).length() < 4.0 and not player["ai"].get("celDone", false):
					player["ai"]["celDone"] = true
					player["act"] = {"clip": player["ai"].get("celClip", "arms_up"), "t0": world.time, "t1": world.time + 2.4, "p": {}}
			elif scorer != null and not player["gk"]:
				player["ai"]["tx"] = scorer["x"] - 1.2 + (player["slot"] * 13 % 5) * 0.5
				player["ai"]["tz"] = scorer["z"] - 1.0 + (player["slot"] * 7 % 4) * 0.6
				player["ai"]["speed"] = "run" if elapsed < 1.0 else "sprint"
				if elapsed > 2.6 and Vector2(player["x"] - scorer["x"], player["z"] - scorer["z"]).length() < 2.4 and not player["ai"].get("hugged", false):
					player["ai"]["hugged"] = true
					player["act"] = {"clip": "hug", "t0": world.time, "t1": world.time + 1.6, "p": {}}
		else:
			if elapsed > 0.4 and not player["ai"].get("sadDone", false):
				player["ai"]["sadDone"] = true
				var choice := world.random_value()
				var clip := "hands_head" if choice < 0.3 else "frustration" if choice < 0.55 else "sad_stand"
				player["act"] = {"clip": clip, "t0": world.time, "t1": world.time + 2.2, "p": {}}
			player["ai"]["tx"] = player["x"] * 0.98
			player["ai"]["tz"] = player["z"]
			player["ai"]["speed"] = "walk"
	if elapsed > float(world.opts.get("goalPause", 7.0)) - 0.2:
		for player: Dictionary in world.all_players():
			player["ai"]["celDone"] = false
			player["ai"]["hugged"] = false
			player["ai"]["sadDone"] = false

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
	tick += 1
	if world.time - tactics_time >= 0.2 or tick == 1:
		tactics_time = world.time
		tactics(0)
		tactics(1)
	var players: Array[Dictionary] = world.all_players()
	for index in range(players.size()):
		var player: Dictionary = players[index]
		if player["off"]:
			continue
		if (tick + index) % 6 == 0 or not player["ai"].get("thought", false):
			think(player)
	for team_index in range(2):
		var keeper_player: Variant = world.goalkeeper(team_index)
		if keeper_player != null and keeper_player["human"] == null:
			keeper(keeper_player)
		elif keeper_player != null:
			keeper_react(keeper_player)
	carrier_step()
	save_step()
	if world.phase == "goal":
		celebration_step()
	if world.pens != null and world.phase == "play":
		world.shootout_step()
	if world.pens != null and world.phase == "restart" and world.shootoutWait and world.time > world.shootoutWait:
		world.shootoutWait = 0.0
		world.next_penalty()
