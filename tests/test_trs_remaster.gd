extends SceneTree

const Athlete := preload("res://game/trs_athlete.gd")
var failed := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failed += 1

func _run() -> void:
	var preview := TRSMatchView.new()
	preview.preview_only = true
	root.add_child(preview)
	var team: Dictionary = preview.match_state.teams[0]
	var actor: Dictionary = team.players[1]
	var kits: Dictionary = team.club.kits
	preview.prepare_player_preview(actor.data, team.club, kits.home, kits.gk)
	_check(preview.audio == null and not preview.has_node("Field") and not preview.is_physics_processing(), "studio must not play match sounds or simulate the stadium")
	var rig: Athlete = preview.actor_rigs.values()[0]
	var material := rig.mesh.get_active_material(0) as StandardMaterial3D
	var real_print := material.albedo_texture.get_image().get_data()
	var numbered := actor.duplicate()
	numbered.num = int(actor.num)
	var numbered_kit := preview._source_kit_material(kits.home, numbered)
	_check(real_print == numbered_kit.albedo_texture.get_image().get_data(), "catalog numbers and editor numbers print the same integer on the shirt")
	var other := numbered.duplicate()
	other.team = 1
	var away_print := preview._source_kit_material(kits.home, other).albedo_texture.get_image()
	var front := Rect2i(0, 0, 256, 320)
	_check(away_print.get_region(front).get_data() != material.albedo_texture.get_image().get_region(front).get_data(), "two clubs sharing a uniform retain distinct badges")
	var plain: Dictionary = kits.home.duplicate()
	plain.showCrest = false
	var unmarked := preview._source_kit_material(plain, actor).albedo_texture.get_image()
	_check(unmarked.get_region(front).get_data() == preview._source_kit_texture(plain).get_image().get_region(front).get_data(), "a disabled crest leaves the front panel unprinted")
	var sk := rig.skeleton
	var foot := sk.find_bone("Foot_L")
	var right_foot := sk.find_bone("Foot_R")
	var ball := {"x": 0.0, "z": 0.5}
	actor.sp = 4.2
	actor.x = 0.0
	actor.z = 0.0
	actor.vx = 0.0
	actor.vz = actor.sp
	actor.f = PI * 0.5
	rig.root.rotation.y = 0.0
	rig.phase = 0.92
	var planted := Vector3.ZERO
	var drift := 0.0
	for tick in 6:
		rig.root.position.z = actor.sp * TRSMatch.DT * tick
		rig.animate(actor, tick * TRSMatch.DT, ball, preview.animation_driver, preview.retargeted_motions)
		var ankle := rig.root.transform * sk.get_bone_global_pose(foot).origin
		if tick == 0:
			planted = ankle
		drift = maxf(drift, planted.distance_to(ankle))
	_check(drift < 0.012 and absf(planted.y - 0.087) < 0.01, "planted ankle stays still through phase wrap: %.3f m drift, height %.3f" % [drift, planted.y])
	var swing := 0.0
	var lowest := 1.0
	for tick in range(6, 50):
		rig.root.position.z = actor.sp * TRSMatch.DT * tick
		rig.animate(actor, tick * TRSMatch.DT, ball, preview.animation_driver, preview.retargeted_motions)
		var height := sk.get_bone_global_pose(foot).origin.y
		swing = maxf(swing, height)
		lowest = minf(lowest, height)
	_check(swing > 0.23 and lowest > 0.077, "swinging foot clears the turf, plant does not sink")
	actor.sp = 0.0
	actor.vz = 0.0
	for side in [-1, 1]:
		var striking := foot if side == -1 else right_foot
		var support := right_foot if side == -1 else foot
		actor.touchT = 1.0
		actor.touchFoot = side
		rig.animate(actor, 1.0, ball, preview.animation_driver, preview.retargeted_motions)
		_check(sk.get_bone_global_pose(striking).origin.z > 0.28 and absf(sk.get_bone_global_pose(support).origin.z) < 0.02, "touch uses the indicated foot, not both")
		rig.animate(actor, 1.2, ball, preview.animation_driver, preview.retargeted_motions)
		_check(absf(sk.get_bone_global_pose(striking).origin.z) < 0.02, "dribble releases the foot between contacts")
		actor.act = {"clip": "shot_power", "t0": 1.3, "t1": 2.05, "p": {"foot": "L" if side == -1 else "R"}}
		rig.animate(actor, 1.3, ball, preview.animation_driver, preview.retargeted_motions)
		_check(sk.get_bone_global_pose(striking).origin.z > 0.24, "shot foot reaches forward at launch, not after the ball has gone")
		actor.act = null
	var record: Dictionary = actor.data.duplicate(true)
	record.appearance.height = 1.1
	record.appearance.headSize = 1.3
	record.appearance.bodyWidth = 1.15
	record.appearance.legLength = 1.08
	preview.prepare_player_preview(record, team.club, kits.home, kits.gk)
	var tall: Athlete = preview.actor_rigs.values()[0]
	_check(tall.head.global_position.y > 1.8 and tall.root.scale.x > 1.2 and tall.root.scale.y > 1.05, "height, leg length and body width shape the skinned preview")
	preview.free()
	print("TRS remaster tests: %d passed, %d failed; stance drift %.2f mm" % [checks - failed, failed, drift * 1000.0])
	quit(1 if failed else 0)
