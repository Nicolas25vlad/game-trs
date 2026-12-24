extends SceneTree

var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var path := "res://game/trs_audio.gd"
	if not ResourceLoader.exists(path):
		_check(false, "live match has a sound player")
		_finish()
		return
	var audio: Node = load(path).new()
	root.add_child(audio)
	var clubs: Array = TRSData.new().load_catalog()["clubs"]
	var state := TRSMatch.new(clubs[0], clubs[1], {"seed": 147})
	_check(_playing(audio).is_empty(), "mounting without a live tick is silent")
	for i in 80:
		state.fx_add("touch")
	state.step()
	audio.tick(state, TRSMatch.DT)
	var bed: AudioStreamPlayer = _playing(audio).get("stadium")
	_check(bed != null and bed.stream.loop, "live play starts a looping stadium recording")
	_check(not _playing(audio).has("touch"), "mounting mid-match does not replay historical touches")
	if bed == null:
		audio.free()
		_finish()
		return
	paused = true
	_check(bed.stream_paused, "tree pause suspends stadium sound")
	paused = false
	_check(not bed.stream_paused, "unpausing resumes the recording")
	var quiet := bed.volume_db
	state.phase = "play"
	state.ball["x"] = -state.P["L"] + 2.0
	for frame in 90:
		audio.tick(state, TRSMatch.DT)
	_check(bed.volume_db > quiet + 3.0, "approaching the away end raises the crowd")
	_check(_playing(audio).size() == 1, "no phantom steps when nobody carries or controls")

	var runner: Dictionary = state.teams[0]["players"][3]
	state.ball["owner"] = runner
	runner["sp"] = 7.0
	for frame in 30:
		audio.tick(state, TRSMatch.DT)
	_check(_playing(audio).has("stride_l") and _playing(audio).has("stride_r"), "a sprint produces alternating grass steps")
	state.ball["owner"] = null
	state.fx_add("kick", {"power": 0.25})
	state.fx_add("whistle")
	audio.tick(state, TRSMatch.DT)
	var playing := _playing(audio)
	_check(playing.has("kick") and playing.has("whistle"), "two same-frame cues survive a full rolling FX buffer")
	if playing.has("kick"):
		var kick: AudioStreamPlayer = playing["kick"]
		var pass_db := kick.volume_db
		var first := kick.get_stream_playback()
		audio.tick(state, TRSMatch.DT)
		_check(kick.get_stream_playback() == first, "an old kick is not retriggered")
		state.fx_add("kick", {"power": 1.0, "shot": true})
		audio.tick(state, TRSMatch.DT)
		_check(kick.get_stream_playback() != first and kick.volume_db > pass_db, "a new shot hits harder than a pass")
	state.fx_add("tackle")
	audio.tick(state, TRSMatch.DT)
	_check(_playing(audio).has("tackle"), "tackles make contact")
	state.event("miss")
	state.event("added", {"min": 1})
	audio.tick(state, TRSMatch.DT)
	_check(_playing(audio).has("reaction"), "added time does not swallow a same-frame missed chance")
	for player: AudioStreamPlayer in _playing(audio).values():
		if player != bed:
			player.stop()
	state.ball["lastKick"] = {"by": runner["id"], "shot": true, "team": 0, "t": state.time}
	state.gk_catch(state.teams[1]["players"][0])
	audio.tick(state, TRSMatch.DT)
	playing = _playing(audio)
	_check(playing.has("gloves") and playing.has("reaction"), "keeper save layers a catch with the crowd")
	state.score_goal(0)
	audio.tick(state, TRSMatch.DT)
	playing = _playing(audio)
	_check(playing.has("goal") and not playing.has("reaction"), "a rebound goal replaces the shorter crowd reaction")
	state.pi = 1
	state.end_period()
	audio.tick(state, TRSMatch.DT)
	_check(_playing(audio).keys() == ["interval"], "fulltime kills the loop and leaves one closing whistle")
	var closing: WeakRef
	for player: AudioStreamPlayer in _playing(audio).values():
		closing = weakref(player.get_stream_playback())
		player.stop()
	audio.tick(state, TRSMatch.DT)
	_check(_playing(audio).is_empty(), "finished matches stay silent")
	audio.free()
	# Let the mixer consume the stop before shutting down the audio server.
	var deadline := Time.get_ticks_msec() + 1000
	while closing != null and closing.get_ref() != null and Time.get_ticks_msec() < deadline:
		await process_frame
	_finish()

func _playing(audio: Node) -> Dictionary:
	var playing := {}
	for child in audio.get_children():
		if child is AudioStreamPlayer and child.playing:
			playing[child.stream.resource_path.get_file().get_basename()] = child
	return playing

func _finish() -> void:
	print("TRS audio tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
