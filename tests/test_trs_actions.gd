extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	var data_script := load("res://game/trs_data.gd")
	var modes_script := load("res://game/trs_modes.gd")
	var match_script := load("res://game/trs_match.gd")
	_check(data_script != null and modes_script != null and match_script != null, "match action dependencies load")
	if data_script == null or modes_script == null or match_script == null:
		quit(1)
		return
	var data: Variant = data_script.new()
	var clubs: Array = data.load_catalog().get("clubs", [])
	var home := _club(clubs, "br-flamengo")
	var away := _club(clubs, "br-corinthians")
	var match_state: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(match_state.has_method("pass_ball"), "native match exposes source pass action")
	if not match_state.has_method("pass_ball"):
		quit(1)
		return

	var passer: Dictionary = match_state.teams[0].players[9]
	var receiver: Dictionary = match_state.teams[0].players[8]
	passer["x"] = -18.0
	passer["z"] = 4.0
	passer["f"] = 0.0
	passer["vx"] = 1.2
	passer["vz"] = 0.3
	receiver["x"] = -2.0
	receiver["z"] = 8.0
	receiver["vx"] = 1.2
	receiver["vz"] = -0.4
	match_state.ball["owner"] = passer
	match_state.ball["x"] = -17.6
	match_state.ball["z"] = 4.0
	match_state.ball["y"] = 0.11
	var selection: Dictionary = match_state.pass_target(passer, 0.0, "ground", true, 0.55)
	_check(selection["to"]["id"] == "br-flamengo-19" and selection["x"] == -1.6 and selection["z"] == 6.0, "assisted pass target matches official risk scoring")
	var lead: Dictionary = match_state.lead_point(passer, receiver, "through")
	_check(is_equal_approx(lead["x"], 5.867578337374395) and is_equal_approx(lead["z"], 7.444140554208535), "through-pass lead matches official flight-time prediction")

	var offside_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var offside_passer: Dictionary = offside_match.teams[0].players[9]
	var offside_receiver: Dictionary = offside_match.teams[0].players[8]
	for teammate: Dictionary in offside_match.teams[0].players:
		teammate["x"] = -5.0
	for defender: Dictionary in offside_match.teams[1].players:
		defender["x"] = 0.0
	offside_passer["x"] = 10.0
	offside_receiver["x"] = 20.0
	offside_match.ball["x"] = 10.0
	offside_match.snap_offside(offside_passer)
	_check(offside_match.offsideSnap["ids"].has(offside_receiver["id"]), "offside positions are snapshotted at pass time")
	offside_match.snap_offside(offside_passer, true)
	_check(offside_match.offsideSnap == null, "exempt restart clears the offside snapshot")
	var sent: bool = match_state.pass_ball(passer, {"kind": "ground", "to": receiver, "x": -2.0, "z": 8.0, "power": 0.55})
	_check(sent and match_state.ball["owner"] == null, "owned ball becomes a free ball on pass")
	_check(match_state.ball.vx > 10.0 and match_state.ball.vz > 2.0 and match_state.ball.vy == 0.0, "ground pass rolls toward the requested receiver")
	_check(match_state.ball["lastKick"]["by"] == passer["id"] and match_state.ball["lastTeam"] == 0, "pass attribution matches source")
	_check(match_state.stats[0]["passes"] == 1 and passer["st"]["passes"] == 1, "team and player pass statistics increment once")
	_check(match_state.intended["from"] == passer and match_state.intended["to"] == receiver and match_state.intended["x"] == -2.0, "intended receiver and target are retained")
	_check(passer["act"]["clip"] == "pass" and passer["lock"] == 0.22 and passer["touchCool"] == 0.28, "pass action timing matches source")
	_check(match_state.has_method("gain_ball"), "native match exposes source possession transition")
	if not match_state.has_method("gain_ball"):
		quit(1)
		return
	match_state.ball.x = receiver.x - 0.35
	match_state.ball.z = receiver.z
	receiver.ai.want = {"vx": 0.0, "vz": 5.0}
	match_state.gain_ball(receiver, "receive")
	_check(match_state.ball["owner"] == receiver and match_state.intended == null, "reception transfers possession and clears pass intent")
	_check(match_state.ball.vz > 0.0 and absf(match_state.ball.vx) < 3.0 and match_state.ball.x == receiver.x - 0.35, "receiver cushions the incoming pass into the requested direction without snapping")
	_check(match_state.stats[0]["passOk"] == 1 and passer["st"]["passOk"] == 1 and receiver["lastPassFrom"] == passer, "completed pass credits passer and receiver")
	_check(receiver["act"]["clip"] == "receive" and not match_state.events.any(func(item: Dictionary) -> bool: return item["type"] == "turnover"), "same-team reception does not count as turnover")

	var turnover_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var interceptor: Dictionary = turnover_match.teams[0].players[9]
	var opponent_player: Dictionary = turnover_match.teams[1].players[9]
	turnover_match.ball["lastTeam"] = 1
	turnover_match.ball["last"] = opponent_player
	turnover_match.intended = {"team": 1}
	turnover_match.advantage = {"offTeam": 1, "t": 0.0}
	turnover_match.time = 1.0
	turnover_match.gain_ball(interceptor, "touch")
	_check(interceptor["st"]["inter"] == 1 and turnover_match.intended == null, "opponent pass interception is credited and clears intent")
	_check(turnover_match.events.back()["type"] == "turnover" and turnover_match.advantage["kept"], "possession change records turnover and advantage")

	var contact_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(contact_match.has_method("contacts"), "native match exposes source ball-contact search")
	if not contact_match.has_method("contacts"):
		quit(1)
		return
	var first_touch: Dictionary = contact_match.teams[0].players[9]
	for player: Dictionary in contact_match.all_players():
		player["x"] = -30.0 if player["team"] == 0 else 30.0
		player["z"] = float(player["slot"]) * 2.0
	first_touch["x"] = 0.0
	first_touch["z"] = 0.0
	first_touch["f"] = 0.0
	first_touch["vx"] = 0.0
	first_touch["vz"] = 0.0
	contact_match.ball["x"] = 0.7
	contact_match.ball["z"] = 0.0
	contact_match.ball["y"] = 0.11
	contact_match.ball["vx"] = 0.4
	contact_match.ball["lastTeam"] = -1
	contact_match.phase = "play"
	contact_match.restart = null
	contact_match.contacts()
	_check(contact_match.ball["owner"] == first_touch and contact_match.ball["lastTeam"] == 0, "free ball within player reach produces source first touch")
	var contact_time: float = contact_match.ball.lastTouchT
	contact_match.time += 1.0 / 60.0
	contact_match.contacts()
	_check(contact_match.ball.lastTouchT == contact_time, "standing over the ball is not a new contact every tick")
	var challenger: Dictionary = contact_match.teams[1].players[5]
	challenger.x = 0.92
	challenger.z = 0.0
	challenger.f = PI
	contact_match.contacts()
	_check(contact_match.ball.owner != first_touch and contact_match.ball.x == 0.7, "an opponent can cut out an exposed dribble without teleporting it")
	var instant: Variant = match_script.new(home, away, {"seed": 4242})
	var forward: Dictionary = instant.teams[0].players[9]
	var local: Dictionary = instant.add_human({"id": "pad", "side": "home", "shotAssist": false})
	instant.controlled(local, forward)
	instant.phase = "play"
	instant.restart = null
	forward.x = 35.0
	forward.z = 0.0
	forward.f = 0.0
	instant.intended = {"from": instant.teams[0].players[7], "to": forward, "team": 0}
	instant.ball.x = 35.3
	instant.set_command("pad", {"shoot": true, "mx": 1.0, "mz": 0.7})
	instant.apply_human(local)
	local.prev = local.cmd
	instant.time += 0.25
	instant.set_command("pad", {})
	instant.apply_human(local)
	instant.contacts()
	_check(instant.stats[0].shots == 1 and instant.ball.vz > instant.ball.vx * 0.45 and forward.act.clip == "shot_first", "queued first-time shots respect manual shot assist independently of pass assist")
	var aimed: TRSMatch = match_script.new(home, away, {"seed": 4242})
	var sender: Dictionary = aimed.add_human({"id": "user", "side": "home"}).player
	aimed.phase = "play"
	aimed.restart = null
	aimed.ball.owner = sender
	sender.f = 0.0
	var wing: Dictionary = aimed.teams[0].players[6]
	wing.x = aimed.ball.x
	wing.z = -10.0
	aimed.set_command("user", {"pass": true, "mz": -1.0})
	aimed.step()
	aimed.set_command("user", {})
	aimed.step()
	_check(aimed.intended.to == wing and aimed.ball.vz < -6.0 and absf(aimed.ball.vx) < 1.5, "releasing aim together with pass remembers the lane and reaches the runner")

	var violation_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var flagged_player: Dictionary = violation_match.teams[0].players[9]
	var kick_player: Dictionary = violation_match.teams[0].players[7]
	violation_match.offsideSnap = {"team": 0, "ids": {flagged_player["id"]: true}, "from": kick_player, "t": 0.0, "x": 10.0}
	violation_match.ball["lastTeam"] = 0
	violation_match.touch_ball(flagged_player)
	_check(violation_match.stats[0]["offsides"] == 1 and violation_match.phase == "dead", "offside player touch stops play")
	_check(violation_match.pendingRestart["type"] == "freekick" and violation_match.pendingRestart["team"] == 1, "offside awards indirect restart to defenders")

	var shot_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(shot_match.has_method("shoot_ball"), "native match exposes source shot action")
	if not shot_match.has_method("shoot_ball"):
		quit(1)
		return
	var shooter: Dictionary = shot_match.teams[0].players[9]
	shooter["x"] = -18.0
	shooter["z"] = 4.0
	shooter["f"] = 0.0
	shot_match.ball["owner"] = shooter
	shot_match.ball["x"] = -17.6
	shot_match.ball["z"] = 4.0
	shot_match.ball["y"] = 0.11
	var shot: bool = shot_match.shoot_ball(shooter, {"kind": "shot", "power": 0.65, "dirx": 1.0, "dirz": 0.6})
	_check(shot and shot_match.ball["owner"] == null, "shot releases ball from possession")
	_check(shot_match.ball.vx > 20.0 and shot_match.ball.vz < 0.0, "a directed long shot travels toward the goal mouth")
	_check(shot_match.ball.vy > 0.0 and shot_match.ball.topspin > 0.0, "a power shot lifts with forward spin")
	_check(shot_match.ball["lastKick"]["shot"] and is_equal_approx(shot_match.ball["lastKick"]["xg"], 0.01), "shot metadata and expected-goal value are recorded")
	_check(shot_match.stats[0]["shots"] == 1 and shooter["act"]["clip"] == "shot_power", "shot statistics and animation state update")
	var soft := _strike(match_script, home, away, "shot", 0.1, 0.35)
	var firm := _strike(match_script, home, away, "shot", 0.9, 0.35)
	var wide := _strike(match_script, home, away, "shot", 0.9, 0.95)
	var chip := _strike(match_script, home, away, "chip", 0.6, 0.35)
	var low := _strike(match_script, home, away, "low", 0.6, 0.35)
	_check(firm.x > soft.x + 6.0 and firm.z / firm.x < wide.z / wide.x - 0.055, "charge changes pace and analogue placement distinguishes nearby from wide aim")
	_check(chip.y > low.y + 2.0 and chip.x < low.x, "chips arc above low drives at a lower speed")
	var short_pass := _strike(match_script, home, away, "ground", 0.1, 0.35)
	var driven_pass := _strike(match_script, home, away, "ground", 0.9, 0.35)
	_check(driven_pass.x > short_pass.x + 3.0 and short_pass.z > 0.0, "manual ground-pass charge and direction govern travel")

	var header_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var header_player: Dictionary = header_match.teams[0].players[9]
	header_player["x"] = 40.0
	header_player["z"] = 0.0
	header_player["f"] = 0.0
	header_match.ball["x"] = 40.0
	header_match.ball["z"] = 0.0
	header_match.ball["y"] = 2.0
	header_match.header_ball(header_player, {"kind": "shot"})
	_check(is_equal_approx(header_match.ball["vx"], 14.9395301066397) and is_equal_approx(header_match.ball["vz"], 3.1692939580931925), "header-shot trajectory matches official source")
	_check(is_equal_approx(header_match.ball["vy"], 2.6675995147133285) and header_match.ball["lastKick"]["header"], "header height and shot metadata match source")
	_check(header_player["act"]["clip"] == "jump_header" and header_player["lock"] == 0.45, "header action timing matches source")

	var tackle_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(tackle_match.has_method("tackle_player"), "native match exposes source standing tackle")
	if not tackle_match.has_method("tackle_player"):
		quit(1)
		return
	var tackler: Dictionary = tackle_match.teams[0].players[5]
	var carrier: Dictionary = tackle_match.teams[1].players[9]
	tackler["x"] = 0.0
	tackler["z"] = 0.0
	tackler["f"] = 0.0
	carrier["x"] = 1.0
	carrier["z"] = 0.0
	carrier["f"] = PI
	tackle_match.ball["owner"] = carrier
	tackle_match.ball["x"] = 0.5
	tackle_match.ball["z"] = 0.0
	var tackle_result: bool = tackle_match.tackle_player(tackler)
	_check(tackle_result and tackle_match.ball["owner"] == tackler, "fixed-seed standing tackle wins the source challenge")
	_check(tackle_match.stats[0]["tackleOk"] == 1 and tackler["act"]["clip"] == "tackle", "successful tackle increments team statistics and action")
	_check(carrier["act"]["clip"] == "stumble" and carrier["lock"] == 0.35, "beaten carrier receives source stumble timing")

	var slide_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(slide_match.has_method("slide_player") and slide_match.has_method("resolve_slide_contacts"), "native match exposes source slide actions")
	if not slide_match.has_method("slide_player") or not slide_match.has_method("resolve_slide_contacts"):
		quit(1)
		return
	var slider: Dictionary = slide_match.teams[0].players[5]
	var slide_carrier: Dictionary = slide_match.teams[1].players[9]
	slider["x"] = 0.0
	slider["z"] = 0.0
	slider["f"] = 0.0
	slider["sp"] = 0.0
	slide_carrier["x"] = 1.05
	slide_carrier["z"] = 0.0
	slide_carrier["f"] = PI
	slide_match.ball["owner"] = slide_carrier
	slide_match.ball["x"] = 1.3
	slide_match.ball["z"] = 0.0
	slide_match.ball["y"] = 0.11
	_check(slide_match.slide_player(slider), "eligible player starts source slide")
	_check(slider["vx"] == 5.7 and slider["down"] == 1.35 and slider["tackleCool"] == 1.6, "slide movement and recovery timing match source")
	slide_match.time = 0.1
	slide_match.resolve_slide_contacts()
	_check(slide_match.ball["owner"] == null and is_equal_approx(slide_match.ball["vx"], 6.868028620248238) and is_equal_approx(slide_match.ball["vz"], -1.8561709166633429), "fixed-seed slide contact produces source loose-ball velocity")
	_check(slide_carrier["act"]["clip"] == "fall_slide" and slide_carrier["down"] == 1.0 and slide_match.stats[0]["tackleOk"] == 1, "slide contact knocks carrier down and records tackle")

	var skill_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(skill_match.has_method("dribble_skill") and skill_match.has_method("shield_player"), "native match exposes source shielding and dribble skills")
	if not skill_match.has_method("dribble_skill") or not skill_match.has_method("shield_player"):
		quit(1)
		return
	var skilled_player: Dictionary = skill_match.teams[0].players[5]
	var skill_opponent: Dictionary = skill_match.teams[1].players[9]
	skilled_player["x"] = 0.0
	skilled_player["z"] = 0.0
	skilled_player["f"] = 0.0
	skill_opponent["x"] = 0.8
	skill_opponent["z"] = 0.0
	skill_opponent["f"] = PI
	for opponent: Dictionary in skill_match.teams[1]["players"]:
		if opponent != skill_opponent:
			opponent["x"] = -40.0
			opponent["z"] = 30.0
	skill_match.ball["owner"] = skilled_player
	skill_match.ball["x"] = 0.2
	skill_match.ball["y"] = 0.11
	_check(skill_match.dribble_skill(skilled_player, "nutmeg", 1.0, 0.0), "eligible player executes source nutmeg")
	_check(skill_match.ball["owner"] == null and skill_match.ball["vx"] == 7.0 and skill_match.ball["vy"] == 0.0, "successful nutmeg sends ball forward at source speed")
	_check(skill_opponent["act"]["clip"] == "beaten_nutmeg" and skill_opponent["lock"] == 0.55, "successful close skill beats opponent with source timing")
	_check(skilled_player["st"]["dribbles"] == 1 and skill_match.events.back()["name"] == "nutmeg", "successful skill records dribble and event")
	skill_match.shield_player(skilled_player)
	_check(skilled_player["shield"] == 0.35, "shield applies source protection window")

	var keeper_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	_check(keeper_match.has_method("gk_distribute") and keeper_match.has_method("plan_save"), "native match exposes goalkeeper release and save planning")
	if not keeper_match.has_method("gk_distribute") or not keeper_match.has_method("plan_save"):
		quit(1)
		return
	var keeper: Dictionary = keeper_match.teams[0].players[0]
	keeper_match.ball["owner"] = keeper
	keeper["x"] = -0.3
	keeper["z"] = 0.0
	keeper_match.gkHolding = keeper
	keeper_match.ball["x"] = 0.0
	keeper_match.ball["y"] = 0.11
	_check(keeper_match.gk_distribute(keeper, {"kind": "throw", "x": 15.0, "z": 0.0}), "keeper can distribute a throw")
	_check(keeper_match.ball.vx > 8.0 and keeper_match.ball.y > 1.0, "keeper throws forward from hand height")
	_check(keeper["act"]["clip"] == "gk_throw" and keeper_match.gkHolding == null, "throw clears keeper hold and starts release animation")
	keeper_match.phase = "play"
	keeper_match.gk_catch(keeper)
	keeper_match.ball_step()
	var late_slider: Dictionary = keeper_match.teams[1].players[8]
	late_slider.x = keeper.x - 0.3
	late_slider.z = keeper.z
	late_slider.f = 0.0
	keeper_match.slide_player(late_slider)
	keeper_match.time = 0.12
	keeper_match.slide_contacts()
	_check(keeper_match.gkHolding == keeper and keeper_match.ball.owner == keeper and keeper_match.ball.y > 0.95 and keeper_match.phase == "play", "a keeper with the ball secured cannot be slide-tackled")

	var save_match: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var save_keeper: Dictionary = save_match.teams[0].players[0]
	save_match.plan_save(save_keeper, true, 0.3, 2.0)
	_check(save_match.save["gk"] == save_keeper and save_match.save["t"] == 0.3 and save_match.save["dz"] == 2.0, "planned save preserves goalkeeper and timing")
	_check(save_match.save["k"] == null and not save_match.save["catch"], "planned catch chance follows source seed and shot snapshot")

	var untouched: Variant = match_script.new(home, away, {"minutes": 10, "seed": 4242})
	var unowned: Dictionary = untouched.teams[0].players[9]
	untouched.ball["vx"] = 3.0
	_check(not untouched.pass_ball(unowned, {"kind": "ground", "x": 8.0, "z": 0.0}), "player without possession cannot pass")
	_check(untouched.ball["vx"] == 3.0 and untouched.stats[0]["passes"] == 0, "rejected pass leaves match state unchanged")
	untouched.phase = "play"
	untouched.restart = null
	untouched.ball.owner = unowned
	untouched.ball.x = unowned.x + 4.0
	_check(not untouched.shoot_ball(unowned, {"kind": "shot"}) and not untouched.pass_ball(unowned, {"kind": "ground"}), "stale possession cannot strike a distant ball")
	untouched.ball.owner = null
	_check(not untouched.shoot_ball(unowned, {"first": true}) and not untouched.pass_ball(unowned, {"first": true}), "first-time actions also require physical contact")
	untouched.ball.y = 1.9
	untouched.header_ball(unowned, {"kind": "shot"})
	_check(untouched.stats[0].shots == 0 and untouched.ball.vx == 3.0, "a header cannot strike a distant ball")
	untouched.ball.y = TRSMatch.BALL_RADIUS
	var other_carrier: Dictionary = untouched.teams[1].players[8]
	untouched.ball.owner = other_carrier
	unowned.f = 0.0
	untouched.ball.x = unowned.x + 1.8
	untouched.ball.z = unowned.z
	untouched.tackle_player(unowned)
	_check(untouched.ball.owner == other_carrier and untouched.ball.vx == 3.0, "a standing tackle cannot steal a ball beyond leg reach")

	for side in [-1.0, 1.0]:
		untouched.ball.owner = unowned
		untouched.ball.x = unowned.x + 0.38
		untouched.ball.z = unowned.z + side * 0.25
		var at := Vector2(untouched.ball.x, untouched.ball.z)
		var kicked: bool = untouched.pass_ball(unowned, {"kind": "ground", "dirx": 1.0})
		_check(kicked and untouched.ball.owner == null and Vector2(untouched.ball.x, untouched.ball.z) == at
			and unowned.act.p.foot == ("R" if side > 0.0 else "L")
			and unowned.act.p.contact.is_equal_approx(Vector2(0.38, side * 0.25)),
			"lateral pass uses the near foot at the impulse position without moving the ball")

	for shot_case in [["shot", false, false], ["shot", true, false], ["placed", true, false], ["power", true, false], ["flair", true, false], ["shot", false, true]]:
		var shot_kind: String = shot_case[0]
		var double_tap: bool = shot_case[1]
		var feint: bool = shot_case[2]
		var shot_game := TRSMatch.new(home, away, {"seed": 724})
		var pad := shot_game.add_human({"id": "tap", "side": "home", "device": "pad-0"})
		var tap_player: Dictionary = pad.player
		shot_game.phase = "play"
		tap_player.x = 39.0
		tap_player.z = 0.0
		tap_player.f = 0.0
		shot_game.ball.x = 39.4
		shot_game.ball.z = 0.0
		shot_game.ball.owner = tap_player
		shot_game.set_command("tap", {"shoot": true, "shotModifier": shot_kind})
		shot_game.apply_human(pad)
		pad.prev = pad.cmd
		shot_game.time += 0.06
		shot_game.set_command("tap", {})
		shot_game.apply_human(pad)
		pad.prev = pad.cmd
		_check(shot_game.stats[0].shots == 0, "a short tap leaves time for a second press")
		shot_game.time += 0.08 if double_tap or feint else 0.15
		shot_game.set_command("tap", {"shoot": double_tap, "shotModifier": "shot", "pass": feint})
		shot_game.apply_human(pad)
		if feint:
			_check(shot_game.stats[0].shots == 0 and shot_game.ball.owner == tap_player and tap_player.act.clip == "skill_shotFeint"
				and not pad.has("tapShot"), "shoot then pass cancels the shot and keeps the ball in a fake shot")
			continue
		var expected_pose := "shot_placed" if shot_kind == "placed" else "shot_low" if double_tap else "shot_power"
		_check(shot_game.stats[0].shots == 1 and tap_player.act.clip == expected_pose
			and (not double_tap or shot_game.ball.vy <= 1.5), "double tap flattens the selected shot")
	var impact := TRSMatch.new(home, away, {"seed": 724})
	var defender: Dictionary = impact.on_pitch(1)[1]
	defender.x = 35.0
	defender.z = 0.0
	defender.lock = impact.time + 1.0
	impact.ball.x = 34.7
	impact.ball.z = 0.0
	impact.ball.y = 1.35
	impact.ball.vx = 18.0
	impact.contacts()
	_check(impact.ball.vx < 0.0 and impact.ball.owner == null and is_equal_approx(impact.ball.x, 34.7),
		"a chest-high ball deflects off a locked outfield player without snapping into possession")
	print("TRS action tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _strike(script: Script, home: Dictionary, away: Dictionary, kind: String, power: float, lateral: float) -> Vector3:
	var state: Variant = script.new(home, away, {"seed": 4242})
	var player: Dictionary = state.teams[0].players[9]
	player.x = 38.0
	player.z = 0.0
	player.f = 0.0
	state.phase = "play"
	state.ball.x = 38.4
	state.ball.owner = player
	var options := {"kind": kind, "power": power, "dirx": 1.0, "dirz": lateral, "assist": kind != "ground"}
	if kind == "ground":
		state.pass_ball(player, options)
	else:
		state.shoot_ball(player, options)
	return Vector3(state.ball.vx, state.ball.vy, state.ball.vz)

func _club(clubs: Array, identifier: String) -> Dictionary:
	for club: Dictionary in clubs:
		if club.get("id") == identifier:
			return club
	return {}

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
