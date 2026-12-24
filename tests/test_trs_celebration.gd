extends SceneTree

const A := preload("res://game/trs_animation.gd")
var checks := 0
var failed := 0
var animation := A.new()

func _initialize() -> void:
	var clubs: Array = TRSData.new().load_catalog().clubs
	var game := TRSMatch.new(clubs[0], clubs[1], {"seed": 724})
	var home := game.on_pitch(0)
	var scorer := home.back() as Dictionary
	var origin := Vector2(41, 2)
	_place(scorer, origin)
	scorer.vx = 5.0
	for i in 6:
		_place(home[i + 1], origin + Vector2(-3.0 - 1.7 * i, 2.0 if i % 2 else -2.0))
	_place(home[0], origin + Vector2(3, 0))
	var rival := game.on_pitch(1)[1]
	_place(rival, origin + Vector2(-4, 0))
	game.ball.last = scorer
	game.score_goal(0)
	var stage: Dictionary = game.ai.cel
	_check(stage.get("guests", []) == home.slice(1, 6), "only the five nearest outfield teammates join, not the closer keeper")
	if stage.has("guests"):
		_check(stage.scorer == scorer and not stage.chosen and Vector2.from_angle(stage.facing).x < -0.7, "focus faces the open pitch")
		game.ai.choose_celebration("griddy")
		_advance(game, 35)
		_check(scorer.act == null and _at(scorer).distance_to(origin) < 3.0, "scorer brakes and turns before the gesture")
		_advance(game, 40)
		_check(stage.chosen and scorer.act == null, "the early command is queued without starting the gesture")
		game.ai.choose_celebration("shush")
		_advance(game, 170)
		game.ai.choose_celebration("punch_air")
		var blocked := false
		for tick in 130:
			game.step()
			for guest: Dictionary in stage.guests:
				var offset := _at(guest) - _at(scorer)
				var sightline := Vector2.from_angle(stage.facing)
				if offset.dot(sightline) > 0.0 and offset.dot(sightline) < 4.5 and absf(offset.cross(sightline)) < 0.65:
					blocked = true
		_check(not blocked, "approaching teammates leave a clear shot of the scorer")
		_check(scorer.act.clip == "shush" and absf(angle_difference(scorer.f, stage.facing)) < 0.1, "in-window override wins, late input cannot redirect the scorer")
		_check(game.ai.tick == 0 and rival.emos.back().e == "sad", "no live play tactics during opponents' reaction")
		var forward := Vector2.from_angle(stage.facing)
		var closest := INF
		for guest: Dictionary in stage.guests:
			var offset := _at(guest) - _at(scorer)
			_check(offset.dot(forward) < 0.3 and offset.length() < 4.5, "guests frame the scorer from behind or beside")
			for other: Dictionary in stage.guests + [scorer]:
				if guest != other:
					closest = minf(closest, _at(guest).distance_to(_at(other)))
		_check(closest > 1.0, "teammates hold distinct positions")
		_check(absf((_at(rival) - _at(scorer)).cross(forward)) > 1.0, "a nearby opponent clears the camera lane")
		_advance(game, 235)
		_check(scorer.act == null and scorer.sp > 0.5, "scorer releases the pose and starts back before kickoff")
		game.kickoff_after_goal()
		game.ball.last = scorer
		game.score_goal(0)
		_advance(game, 251)
		_check(not game.ai.cel.chosen and scorer.act.clip == game.ai.cel.clip and scorer.act.t0 > stage.t + 6.0, "repeat goal gets a fresh automatic gesture")
		game.kickoff_after_goal()
		_place(scorer, Vector2(46, 0))
		for teammate: Dictionary in home:
			if teammate != scorer:
				_place(teammate, Vector2(-12, teammate.slot * 2.0))
		game.ball.last = scorer
		game.score_goal(0)
		_advance(game, 251)
		_check(game.ai.cel.guests.is_empty() and scorer.act != null and home[1].x < -10.0, "isolated scorer celebrates without calling in the distant team")
		_small_field(TRSMatch.new(clubs[0], clubs[1], {"mode": "germinare", "seed": 725}))
	_gestures()
	print("TRS celebrations: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed else 0)

func _small_field(game: TRSMatch) -> void:
	var away := game.on_pitch(1)
	for i in range(1, 5):
		_place(away[i], Vector2(-20.0 + i * 0.7, 12.5 - i * 1.1))
	away[1].off = true
	game.ball.last = game.goalkeeper(0)
	game.ball.x = -20.2
	game.score_goal(1)
	var stage: Dictionary = game.ai.cel
	_check(stage.scorer == away[4] and stage.guests.size() == 2 and game.lastGoal.own, "own goal celebrates nearest eligible attacker without changing credit")
	game.ai.choose_celebration("knee_slide")
	_advance(game, 235)
	var start := _at(stage.scorer)
	_advance(game, 145)
	_check((_at(stage.scorer) - start).dot(Vector2.from_angle(stage.facing)) > 0.7, "knee slide moves the player, not just the rendered hips")
	for player: Dictionary in stage.guests + [stage.scorer]:
		_check(absf(player.x) < game.P.L and absf(player.z) < game.P.W, "corner celebration stays on small pitch")

func _gestures() -> void:
	var skip := _pose("griddy", 0.2)
	var switch := _pose("griddy", 0.6)
	_check((skip[A.LHF] - skip[A.RHF]) * (switch[A.LHF] - switch[A.RHF]) < -0.25, "high stepping dance swaps raised legs")
	var quiet := _pose("shush", 1.0)
	# Arm_R is 293 mm long, fingers reach 388 mm past Elbow_R in the neutral rig.
	var reach := Vector3.DOWN.rotated(Vector3.RIGHT, -quiet[A.RSF]) * 0.293 + Vector3.DOWN.rotated(Vector3.RIGHT, -quiet[A.RSF] - quiet[A.RE]) * 0.388
	reach = reach.rotated(Vector3.BACK, -quiet[A.RSA])
	_check(reach.distance_to(Vector3(0.224, 0.16, 0.14)) < 0.05, "right fingertips reach the lips rather than the temple or chest")
	var rise := _pose("siuuu", 0.52)
	var land := _pose("siuuu", 1.3)
	_check(rise[A.RY] - land[A.RY] > 0.32 and rise[A.RSF] - land[A.RSF] > 1.8 and land[A.LHA] > 0.2, "jump sweeps both arms down into a broad landing")
	var slide := _pose("knee_slide", 1.0)
	_check(slide[A.RY] < -0.38 and slide[A.LK] > 1.4 and slide[A.RK] > 1.4 and absf(slide[A.RF]) < 0.25, "knees plant without a backwards root snap")
	var lowest_toe := INF
	for frame in 240:
		var pose := _pose("knee_slide", frame / 60.0)
		var shin := pose[A.RK] - pose[A.RHF]
		var ankle := 0.94 + pose[A.RY] - (0.445 * cos(pose[A.RHF]) + 0.408 * cos(shin)) * cos(pose[A.RHA])
		var foot := shin - pose[A.RA]
		lowest_toe = minf(lowest_toe, ankle - 0.045 * cos(foot) - 0.168 * sin(foot))
	_check(lowest_toe > -0.03, "boots stay above turf through the knee drop and recovery")
	var wide := _pose("arms_wide", 1.0)
	_check(wide[A.LSA] > 1.25 and wide[A.RSA] > 1.25 and wide[A.LK] > 0.1, "open silhouette spreads both arms over a braced stance")
	var punch := _pose("punch_air", 0.25)
	_check(punch[A.RSF] > 2.7 and punch[A.RE] < 0.25 and punch[A.RHF] > 0.3, "upward punch drives through the right knee")

func _pose(clip: String, t: float) -> Array[float]:
	var pose: Array[float] = []
	animation.locomotion(pose, 0.0, 0.0, t, 0.0, 0.0)
	animation.apply_action(pose, {"clip": clip, "t0": 0.0, "t1": 4.0}, t)
	return pose

func _place(player: Dictionary, pos: Vector2) -> void:
	player.x = pos.x
	player.z = pos.y

func _at(player: Dictionary) -> Vector2:
	return Vector2(player.x, player.z)

func _advance(game: TRSMatch, frames: int) -> void:
	for tick in frames:
		game.step()

func _check(passed: bool, message: String) -> void:
	checks += 1
	if not passed:
		failed += 1
		push_error("FAIL: " + message)
