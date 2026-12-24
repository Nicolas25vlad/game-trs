extends SceneTree

const PITCH := {"L": 54.0, "W": 34.0, "goalHalfW": 3.66, "goalH": 2.44}
const DT := 1.0 / 60.0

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
		_test_traction(physics, moving_player.duplicate(true))
		_test_dribble(physics, moving_player.duplicate(true))
		for frame: int in range(60):
			physics.move_player(moving_player, {"x": 0.0, "z": 0.0}, {"L": 54.0, "W": 34.0}, float(frame) / 60.0, 1.0 / 60.0)
		check_true(moving_player.dist > 4.0 and moving_player.dist < 6.3, "launch accelerates progressively to the requested run")
		check_approx(moving_player.dist, Vector2(moving_player.x, moving_player.z).length(), "distance counts metres travelled")
		check_approx(moving_player.f, atan2(2.0, 6.0), "body settles into run direction")
		var pitch := {"L": 54.0, "W": 34.0}
		var ball_pos := {"x": 12.0, "z": 0.0}
		moving_player.ai.want = {"vx": 10.0, "vz": 0.0}
		for tick in range(40):
			physics.move_player(moving_player, ball_pos, pitch, 1.0 + tick / 60.0)
		var sprint: float = moving_player.sp
		var runner := moving_player.duplicate(true)
		runner.ai.want = {"vx": 0.0, "vz": 8.0}
		var walker := runner.duplicate(true)
		walker.vx = 2.0
		walker.sp = 2.0
		for tick in range(8):
			physics.move_player(runner, ball_pos, pitch, 2.0 + tick / 60.0)
			physics.move_player(walker, ball_pos, pitch, 2.0 + tick / 60.0)
		check_true(runner.vx > 4.0 and runner.vz > 1.0 and walker.f > runner.f, "a sprint carves a wider arc than a low-speed cut")
		moving_player.ai.want.vx = -10.0
		physics.move_player(moving_player, ball_pos, pitch, 2.0)
		check_true(moving_player.vx > 0.0 and moving_player.sp < sprint and absf(moving_player.f) < 0.25, "reversal brakes before pivoting")
		var min_speed: float = moving_player.sp
		var max_turn := 0.0
		for tick in range(48):
			var previous: float = moving_player.f
			physics.move_player(moving_player, ball_pos, pitch, 2.0 + (tick + 1) / 60.0)
			min_speed = minf(min_speed, moving_player.sp)
			max_turn = maxf(max_turn, absf(angle_difference(previous, moving_player.f)))
		check_true(min_speed < 0.4 and moving_player.vx < -2.0, "a full reversal plants then accelerates out without a tank turn")
		check_true(max_turn < 0.25 and cos(moving_player.f) < -0.9, "facing stays continuous throughout a reversal")
		moving_player.human = "local"
		moving_player.ai.want.vx = 0.0
		for tick in range(30):
			physics.move_player(moving_player, ball_pos, pitch, 3.0 + tick / 60.0)
		check_true(moving_player.sp == 0.0, "released stick brakes to rest")
		check_true(cos(moving_player.f) < -0.99, "resting feet do not pivot toward a ball behind the controlled player")
	else:
		fail("inertial player movement is available")
	if physics.has_method("resolve_bodies"):
		var player_a: Dictionary = {"x": -0.2, "z": 0.0, "vx": 4.0, "vz": 0.0, "sp": 4.0, "f": 0.0, "down": 0.0, "off": false, "shield": 0.0, "a": {"strength": 0.86, "balance": 0.66}}
		var player_b: Dictionary = {"x": 0.2, "z": 0.0, "vx": -4.0, "vz": 0.0, "sp": 4.0, "f": 0.0, "down": 0.0, "off": false, "shield": 0.0, "a": {"strength": 0.83, "balance": 0.74}}
		player_a.acceleration = Vector2(3.0, 0.0)
		physics.resolve_bodies([player_a, player_b], 0.0)
		check_approx(float(player_a["x"]), -0.29995739241585, "body overlap resolution accounts for relative player mass")
		check_approx(float(player_b["x"]), 0.30004260758414997, "body collision separates both players")
		check_approx(float(player_a["vx"]), 0.001704303365999138, "inelastic contact removes approach velocity")
		check_approx(float(player_b["vx"]), 0.001704303365999138, "inelastic response is shared by both players")
		check_approx(player_a.acceleration.x, 3.0 + (player_a.vx - 4.0) / DT, "acceleration includes the collision impulse")
		var coincident_a: Dictionary = {"x": 0.0, "z": 0.0, "vx": 0.0, "vz": 0.0, "sp": 0.0, "f": 0.0, "down": 0.0, "off": false, "shield": 0.0, "a": {"strength": 0.5, "balance": 0.5}}
		var glancing_a := coincident_a.duplicate(true)
		var glancing_b := coincident_a.duplicate(true)
		glancing_a.x = -0.2
		glancing_b.x = 0.2
		glancing_a.vx = 4.0
		glancing_a.vz = 5.0
		physics.resolve_bodies([glancing_a, glancing_b], 0.0)
		check_true(glancing_a.vz > glancing_b.vz and glancing_b.vz > 0.0 and is_equal_approx(glancing_a.vz + glancing_b.vz, 5.0), "glancing shoulder contact transfers some lateral momentum without sticking")
		var coincident_b: Dictionary = coincident_a.duplicate(true)
		physics.resolve_bodies([coincident_a, coincident_b], 0.0)
		check_true(is_finite(float(coincident_a["x"])) and is_finite(float(coincident_b["x"])) and absf(float(coincident_b["x"]) - float(coincident_a["x"])) > 0.59, "coincident players separate deterministically without NaN")
	else:
		fail("player body collisions are available")
	if physics.has_method("dribble_ball"):
		var carrier: Dictionary = {"x": 1.0, "z": 2.0, "f": 0.0, "sp": 5.0, "vx": 3.0, "vz": 0.0, "touchCool": 0.0, "gk": false, "a": {"ballControl": 0.77, "dribbling": 0.64}}
		var carried_ball: Dictionary = {"x": 1.3, "y": 0.11, "z": 2.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "roll": 0.0}
		physics.dribble_ball(carried_ball, carrier, 1.0, "play", false, 1.0 / 60.0)
		check_true(carried_ball.x == 1.3 and carried_ball.vx > 3.0 and carried_ball.vx < 6.0, "foot contact imparts a controlled impulse without repositioning the ball")
		var push := Vector2(carried_ball.vx, carried_ball.vz)
		physics.step_free_ball(carried_ball, {"L": 54.0, "goalHalfW": 3.66, "goalH": 2.44})
		var roll: float = carried_ball.roll
		carrier.f = PI / 2.0
		physics.dribble_ball(carried_ball, carrier, 1.0 + 1.0 / 60.0, "play", false)
		var coasting := Vector2(carried_ball.vx, carried_ball.vz)
		check_true(coasting.length() < push.length() and coasting.length() > push.length() - 0.1 and absf(coasting.angle_to(push)) < 0.00001 and roll > 0.0, "friction, not body rotation, governs the ball between touches")
		carried_ball.owner = carrier
		carried_ball.x = 3.0
		physics.dribble_ball(carried_ball, carrier, 1.5, "play", false)
		check_true(carried_ball.owner == null and carried_ball.x == 3.0 and carried_ball.vx > 0.0, "an out-of-reach ball escapes without a pullback")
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

func _test_traction(physics: RefCounted, player: Dictionary) -> void:
	var ball := {"x": 10.0, "z": 0.0}
	player.ai.want = {"vx": 6.8, "vz": 0.0}
	for tick in range(6):
		physics.move_player(player, ball, PITCH, tick * DT)
	check_true(player.sp > 1.6 and player.sp < 3.0, "run responds within 100 ms without jumping to speed")
	for tick in range(6, 60):
		physics.move_player(player, ball, PITCH, tick * DT)
	for degrees in [45, 90, 135, 180]:
		var cut := player.duplicate(true)
		var aim := Vector2.from_angle(deg_to_rad(degrees))
		cut.ai.want = {"vx": aim.x * 6.8, "vz": aim.y * 6.8}
		var drift := 0.0
		for tick in range(15):
			physics.move_player(cut, ball, PITCH, 1.0 + tick * DT)
			drift = maxf(drift, cut.x - player.x)
			if degrees == 90 and tick == 0:
				check_true(cut.vz > 0.15 and cut.vx < player.vx, "lateral cut bites on the first tick")
				var delta_v := Vector2(cut.vx - player.vx, cut.vz - player.vz)
				check_true((cut.get("acceleration", Vector2.ZERO) * DT).is_equal_approx(delta_v), "lean follows actual world acceleration")
		var exit := Vector2(cut.vx, cut.vz)
		check_true(absf(exit.angle_to(aim)) < 0.1 and exit.dot(aim) > 0.5, "%d degree cut exits along input within 250 ms" % degrees)
		if degrees >= 90:
			check_true(drift < 0.85, "%d degree cut stays within one step" % degrees)
	var braking := player.duplicate(true)
	braking.vx = 5.8
	braking.sp = 5.8
	braking.ai.want.vx = 0.0
	for tick in 20:
		physics.move_player(braking, ball, PITCH, 1.25 + tick * DT)
	check_true(braking.sp == 0.0 and braking.x - player.x < 0.36, "releasing the stick at 5.8 m/s stops within 36 cm")
	var start: float = player.x
	player.ai.want.vx = 0.0
	for tick in range(15):
		physics.move_player(player, ball, PITCH, 1.0 + tick * DT)
	check_true(player.sp == 0.0 and player.x - start < 0.85, "release stops a run within one step")
	player.ai.want = null
	player.ai.tx = player.x
	player.ai.tz = 10.0
	for tick in range(20):
		physics.move_player(player, ball, PITCH, 1.25 + tick * DT)
	check_true(player.vz > 4.0 and absf(player.vx) < 0.01, "AI targets use the same quick first steps")
	player.ai.want = {"vx": 1.5, "vz": 0.0}
	player.act = {"clip": "skill_drag", "p": {"drive": Vector2(0.0, -3.0)}, "t0": 2.0, "t1": 2.5}
	for tick in range(12):
		physics.move_player(player, ball, PITCH, 2.0 + tick * DT, DT, true)
	check_true(player.vz < -0.5 and absf(player.vx) < 0.01, "a drag takes precedence over stick direction")
	for tick in range(12, 30):
		physics.move_player(player, ball, PITCH, 2.0 + tick * DT, DT, true)
	check_true(player.vx > 1.2 and player.vx < 1.5 and absf(player.vz) < 0.01, "partial stick recovers its pace after a skill")

func _test_dribble(physics: RefCounted, player: Dictionary) -> void:
	player.a.ballControl = 0.75
	player.touchCool = 0.0
	player.touchFoot = -1.0
	var receiver := player.duplicate(true)
	receiver.ai.want = {"vx": 0.0, "vz": 6.8}
	receiver.vx = 4.0
	var incoming := {"x": -0.35, "z": 0.0, "y": 0.11, "vx": 12.0, "vz": 0.0, "vy": 0.0}
	physics.first_touch(incoming, receiver, 0.0)
	check_true(incoming.vz > absf(incoming.vx) and incoming.x == -0.35, "moving receiver cushions across the incoming pass into the chosen lane")
	receiver.vx = 0.0
	receiver.ai.want = null
	receiver.intent = Vector2(0.0, -5.0)
	incoming.vx = 7.0
	incoming.vz = 0.0
	physics.first_touch(incoming, receiver, 0.0)
	check_true(incoming.vz < -1.0, "AI reception uses its target run when no direct command is set")
	receiver.vx = 8.75
	receiver.ai.want = {"vx": 8.75, "vz": 0.0}
	var loose := {"owner": receiver, "x": 0.95, "z": 0.0, "y": 0.11, "vx": 1.4, "vz": 0.0, "vy": 0.0}
	physics.first_touch(loose, receiver, 0.0)
	receiver.ai.want.vx = 4.1
	var max_gap := 0.0
	for tick in range(1, 31):
		_carry_tick(physics, receiver, loose, tick)
		max_gap = maxf(max_gap, absf(loose.x - receiver.x))
	check_true(loose.owner == receiver and loose.x > receiver.x and max_gap < 1.0, "collecting a loose ball at full stretch allows an immediate change to half pace")
	for sprint in [false, true]:
		var start := player.duplicate(true)
		var rolling := {"x": 0.4, "z": 0.0, "y": 0.11, "vx": 0.0, "vz": 0.0, "vy": 0.0, "owner": start}
		var speed := 8.75 if sprint else 6.8
		start.ai.want = {"vx": speed, "vz": 0.0}
		for tick in range(75):
			_carry_tick(physics, start, rolling, tick)
		check_true(rolling.owner != null and start.sp > speed * 0.8 and start.sp < speed, "dribble costs pace without losing a straight %s" % ("sprint" if sprint else "run"))
		for degrees in ([180] if sprint else [0, 45, 90, 135, 180]):
			var move := "%d degree cut" % degrees if degrees else "release"
			var aim := Vector2.from_angle(deg_to_rad(degrees)) * speed if degrees else Vector2.ZERO
			for phase in range(20):
				var carrier := start.duplicate(true)
				var ball := rolling.duplicate()
				ball.owner = carrier
				var change := 75 + phase
				var gap := Vector2.ZERO
				var peak := 0.0
				for tick in range(75, change + 40):
					if tick == change:
						carrier.ai.want = {"vx": aim.x, "vz": aim.y}
					_carry_tick(physics, carrier, ball, tick)
					gap = Vector2(ball.x - carrier.x, ball.z - carrier.z)
					peak = maxf(peak, gap.length())
				if sprint:
					check_true(ball.owner == null and gap.x > 1.0 and ball.vx > 0.0, "sprint reversal overruns at phase %d" % phase)
				else:
					var controlled := gap.dot(aim) > 0.0 if degrees else Vector2(ball.vx, ball.vz).length() < 0.1
					check_true(ball.owner != null and controlled and peak < 1.0, "run stays in reach on %s at phase %d" % [move, phase])

func _carry_tick(physics: RefCounted, player: Dictionary, ball: Dictionary, tick: int) -> void:
	physics.move_player(player, ball, PITCH, tick * DT, DT, ball.owner != null)
	if ball.owner != null:
		physics.dribble_ball(ball, player, tick * DT, "play", false)
	physics.step_free_ball(ball, PITCH)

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
