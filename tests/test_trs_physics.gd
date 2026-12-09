extends SceneTree

var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	var physics: Variant = null
	var script: Script = load("res://game/trs_physics.gd")
	if script == null:
		fail("source physics module is loadable")
	else:
		physics = script.new()
		var speeds: Dictionary = physics.player_speeds({"pace": 0.5, "accel": 0.5, "agility": 0.5}, 1.0)
		check_approx(float(speeds["jog"]), 4.2, "jog speed uses original pace formula")
		check_approx(float(speeds["run"]), 6.4, "run speed uses original pace formula")
		check_approx(float(speeds["sprint"]), 8.1, "sprint speed uses original pace formula")
		check_approx(float(speeds["acc"]), 6.7, "acceleration uses original attribute formula")
		check_approx(float(speeds["turn"]), 9.5, "turn rate uses original agility formula")
		var tired: Dictionary = physics.player_speeds({"pace": 0.5, "accel": 0.5, "agility": 0.5}, 0.5)
		check_approx(float(tired["run"]), 5.76, "stamina scales running speed")
		var ball: Dictionary = {"x": 0.0, "y": 0.11, "z": 0.0, "vx": 10.0, "vy": 0.0, "vz": 0.0, "spin": 0.0, "topspin": 0.0}
		physics.integrate_ball(ball, 1.0 / 60.0)
		check_approx(float(ball["vx"]), 9.955, "ground rolling friction matches original step")
		check_approx(float(ball["x"]), 9.955 / 60.0, "ground ball position uses updated velocity")
		var spinning: Dictionary = {"x": 0.0, "y": 0.11, "z": 0.0, "vx": 10.0, "vy": 0.0, "vz": 0.0, "spin": 20.0, "topspin": 0.0}
		physics.integrate_ball(spinning, 1.0 / 60.0)
		check_approx(float(spinning["vz"]), 9.955 * sin(0.25 / 60.0), "ground spin curves the friction-adjusted velocity")
		check_approx(float(spinning["spin"]), 20.0 * (1.0 - 2.0 / 60.0), "ground spin decays at the original rate")
		var airborne: Dictionary = {"x": 0.0, "y": 2.0, "z": 0.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "spin": 0.0, "topspin": 0.0}
		physics.integrate_ball(airborne, 1.0 / 60.0)
		check_approx(float(airborne["vy"]), -9.81 / 60.0 * (1.0 - 0.0075 * 9.81 / 3600.0), "airborne gravity and drag match original step")
		if physics.has_method("step_free_ball"):
			var pitch: Dictionary = {"L": 54.0, "goalHalfW": 3.66, "goalH": 2.44, "netDepth": 1.7}
			var fast_ball: Dictionary = {"x": 54.11 - 30.0 / 600.0, "y": 1.0, "z": 3.46 - 30.0 / 600.0, "vx": 30.0, "vy": 0.0, "vz": 30.0, "spin": 0.0, "topspin": 0.0, "inNet": false, "frozen": false}
			physics.step_free_ball(fast_ball, pitch, 1.0 / 60.0)
			check_approx(float(fast_ball["cross"]["z"]), 3.46, "substeps preserve exact ball crossing position at goal line")
			check_true(float(fast_ball["z"]) > float(pitch["goalHalfW"]), "fast diagonal ball can finish outside the posts after crossing inside")
			var frozen_ball: Dictionary = {"x": 1.0, "y": 2.0, "z": 3.0, "vx": 4.0, "vy": 5.0, "vz": 6.0, "spin": 0.0, "topspin": 0.0, "frozen": true}
			physics.step_free_ball(frozen_ball, pitch, 1.0 / 60.0)
			check_true(float(frozen_ball["x"]) == 1.0 and float(frozen_ball["y"]) == 2.0, "frozen ball does not advance")
			var post_hits: int = 0
			var bar_hits: int = 0
			for phase: int in range(40):
				var offset: float = float(phase) / 40.0 * (1.0 / 60.0) * 30.0
				var post_ball: Dictionary = {"x": 54.0 - 6.0 - offset, "y": 0.6, "z": 3.66, "vx": 30.0, "vy": 0.0, "vz": 0.0, "spin": 0.0, "topspin": 0.0, "inNet": false}
				var bar_time: float = (1.5 + offset) / 30.0
				var bar_ball: Dictionary = {"x": 54.0 - 1.5 - offset, "y": 2.44 + 4.905 * bar_time * bar_time, "z": 0.0, "vx": 30.0, "vy": 0.0, "vz": 0.0, "spin": 0.0, "topspin": 0.0, "inNet": false}
				for _frame: int in range(60):
					physics.step_free_ball(post_ball, pitch)
					physics.step_free_ball(bar_ball, pitch)
					if float(post_ball["vx"]) < 0.0 or float(post_ball["x"]) > 55.0:
						if float(post_ball["vx"]) < 0.0:
							post_hits += 1
						break
				if float(bar_ball["vx"]) < 0.0:
					bar_hits += 1
			check_true(post_hits == 40, "fast ball consistently collides with the goal post across frame phases")
			check_true(bar_hits == 40, "fast ball consistently collides with the crossbar across frame phases")
		else:
			fail("free-ball fixed step and goal-line substeps are available")
	if physics.has_method("ground_pass"):
		var ground_pass: Dictionary = physics.ground_pass("ground", 20.0, 1.0)
		check_approx(float(ground_pass["v0"]), 13.826889443227696, "ground pass start speed matches source fixture")
		check_approx(float(ground_pass["ve"]), 9.0, "ground pass arrival speed matches source fixture")
		check_approx(float(ground_pass["T"]), 1.7561231673309334, "ground pass flight time matches source fixture")
		check_approx(float(physics.roll_dist(10.0, 5.0)), 14.305984355137383, "closed-form rolling distance matches source fixture")
		check_approx(float(physics.roll_time_to(10.0, 10.0)), 1.1878802890053206, "rolling time inversion matches source fixture")
		check_true(is_inf(float(physics.roll_time_to(5.0, 100.0))), "unreachable rolling distance returns infinity")
		check_approx(float(physics.loft_time("cross", 20.0)), 1.7023809523809523, "crossing pass flight time matches source formula")
		var loft: Dictionary = physics.loft_for(-10.0, 1.0, 0.0, 10.0, 3.0, 1.8)
		check_approx(float(loft["ang"]), 0.14888994760949725, "loft pass direction matches source fixture")
		check_approx(float(loft["vh"]), 12.21522582897586, "loft pass horizontal speed matches source fixture")
		check_approx(float(loft["vy"]), 8.579805555555653, "loft pass vertical speed matches source fixture")
	else:
		fail("rolling pass model and loft timing are available")
	if physics.has_method("move_player"):
		var moving_player: Dictionary = {
			"x": 0.0, "z": 0.0, "vx": 0.0, "vz": 0.0, "f": 0.0, "sp": 0.0, "dist": 0.0, "turn": 0.0,
			"stamina": 1.0, "down": 0.0, "lock": 0.0, "act": null,
			"a": {"pace": 0.77, "accel": 0.76, "agility": 0.85, "dribbling": 0.71},
			"ai": {"tx": 0.0, "tz": 0.0, "want": {"vx": 6.0, "vz": 2.0}, "face": null},
		}
		for frame: int in range(60):
			physics.move_player(moving_player, {"x": 0.0, "z": 0.0}, {"L": 54.0, "W": 34.0}, float(frame) / 60.0, 1.0 / 60.0)
		check_approx(float(moving_player["x"]), 3.6147658177471382, "player x displacement matches source movement fixture")
		check_approx(float(moving_player["z"]), 1.204921939249046, "player z displacement matches source movement fixture")
		check_approx(float(moving_player["f"]), 0.32175055439664213, "player facing tracks velocity")
		check_approx(float(moving_player["dist"]), 3.810297730734016, "player distance accumulation matches source fixture")
	else:
		fail("inertial player movement is available")
	if physics.has_method("resolve_bodies"):
		var player_a: Dictionary = {"x": -0.2, "z": 0.0, "vx": 4.0, "vz": 0.0, "sp": 4.0, "f": 0.0, "down": 0.0, "off": false, "shield": 0.0, "a": {"strength": 0.86, "balance": 0.66}}
		var player_b: Dictionary = {"x": 0.2, "z": 0.0, "vx": -4.0, "vz": 0.0, "sp": 4.0, "f": 0.0, "down": 0.0, "off": false, "shield": 0.0, "a": {"strength": 0.83, "balance": 0.74}}
		physics.resolve_bodies([player_a, player_b], 0.0)
		check_approx(float(player_a["x"]), -0.29995739241585, "body overlap resolution accounts for relative player mass")
		check_approx(float(player_b["x"]), 0.30004260758414997, "body collision separates both players")
		check_approx(float(player_a["vx"]), 0.001704303365999138, "inelastic contact removes approach velocity")
		check_approx(float(player_b["vx"]), 0.001704303365999138, "inelastic response is shared by both players")
		var coincident_a: Dictionary = {"x": 0.0, "z": 0.0, "vx": 0.0, "vz": 0.0, "sp": 0.0, "f": 0.0, "down": 0.0, "off": false, "shield": 0.0, "a": {"strength": 0.5, "balance": 0.5}}
		var coincident_b: Dictionary = coincident_a.duplicate(true)
		physics.resolve_bodies([coincident_a, coincident_b], 0.0)
		check_true(is_finite(float(coincident_a["x"])) and is_finite(float(coincident_b["x"])) and absf(float(coincident_b["x"]) - float(coincident_a["x"])) > 0.59, "coincident players separate deterministically without NaN")
	else:
		fail("player body collisions are available")
	if physics.has_method("dribble_ball"):
		var carrier: Dictionary = {"x": 1.0, "z": 2.0, "f": 0.0, "sp": 5.0, "vx": 3.0, "vz": 0.0, "touchCool": 0.0, "gk": false, "a": {"ballControl": 0.77, "dribbling": 0.64}}
		var carried_ball: Dictionary = {"x": 1.3, "y": 0.11, "z": 2.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "roll": 0.0}
		physics.dribble_ball(carried_ball, carrier, 1.0, "play", false, 1.0 / 60.0)
		check_approx(float(carried_ball["x"]), 1.5002433333333334, "dribble spring position matches original")
		check_approx(float(carried_ball["vx"]), 12.0146, "dribble spring velocity matches original")
		check_approx(float(carried_ball["roll"]), 1.8203939393939395, "dribble rotation follows ball travel")
	else:
		fail("ball possession and dribble following are available")
	if physics.has_method("update_fatigue"):
		var tired_player: Dictionary = {"sp": 4.0, "stamina": 0.5, "off": false, "a": {"stamina": 0.81}}
		physics.update_fatigue([tired_player], 600.0, 1.0 / 60.0)
		check_approx(float(tired_player["stamina"]), 0.49999285, "fatigue uses original player stamina attribute")
	else:
		fail("player fatigue update is available")
	print("TRS physics tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)

func check_approx(actual: float, expected: float, label: String) -> void:
	if is_equal_approx(actual, expected):
		passed += 1
	else:
		fail("%s (expected %.8f, got %.8f)" % [label, expected, actual])

func check_true(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		fail(label)

func fail(label: String) -> void:
	failed += 1
	push_error("FAIL: " + label)
