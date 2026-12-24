extends Node
class_name TRSAudio

@onready var _stadium := _voice(preload("res://assets/audio/stadium.ogg"), -22.0)
@onready var _goal := _voice(preload("res://assets/audio/goal.ogg"), -5.0)
@onready var _reaction := _voice(preload("res://assets/audio/reaction.ogg"), -8.0)
@onready var _whistle := _voice(preload("res://assets/audio/whistle.wav"), -16.0)
@onready var _interval := _voice(preload("res://assets/audio/interval.wav"), -14.0)
@onready var _kick := _voice(preload("res://assets/audio/kick.wav"), -8.0)
@onready var _touch := _voice(preload("res://assets/audio/touch.wav"), -14.0)
@onready var _gloves := _voice(preload("res://assets/audio/gloves.wav"), -5.0)
@onready var _tackle := _voice(preload("res://assets/audio/tackle.wav"), -10.0)
@onready var _left := _voice(preload("res://assets/audio/stride_l.wav"), -14.0)
@onready var _right := _voice(preload("res://assets/audio/stride_r.wav"), -19.0)

var _last_fx: Dictionary
var _last_event: Dictionary
var _stride := 0.0
var _left_foot := true

func _voice(stream: AudioStream, gain: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = gain
	add_child(player)
	return player

func tick(state: TRSMatch, delta: float) -> void:
	if state.done:
		if _stadium.playing:
			for player: AudioStreamPlayer in get_children():
				player.stop()
			_interval.play()
		return
	if not _stadium.playing:
		_stadium.play()
	var pressure := smoothstep(0.48, 0.92, absf(state.ball["x"]) / state.P["L"])
	var target := lerpf(-15.0, -8.0, pressure) if state.phase == "play" else -18.0
	_stadium.volume_db = move_toward(_stadium.volume_db, target, 10.0 * delta)

	if not state.fx.is_empty() and not is_same(state.fx.back(), _last_fx):
		for i in range(_first_new(state.fx, _last_fx, state.time), state.fx.size()):
			_play_effect(state.fx[i])
		_last_fx = state.fx.back()
	if not state.events.is_empty() and not is_same(state.events.back(), _last_event):
		for i in range(_first_new(state.events, _last_event, state.time), state.events.size()):
			if state.events[i]["type"] == "miss":
				_reaction.play()
		_last_event = state.events.back()
	_footsteps(state, delta)

# Both queues evict old entries. Timestamps alone cannot separate same-tick events.
func _first_new(queue: Array[Dictionary], last: Dictionary, now: float) -> int:
	var first := queue.size()
	while first > 0:
		var item := queue[first - 1]
		if is_same(item, last) or (last.is_empty() and item["t"] < now):
			break
		first -= 1
	return first

func _play_effect(fx: Dictionary) -> void:
	match fx["type"]:
		"whistle":
			if fx.get("long", false):
				_interval.play()
			elif not _whistle.playing:
				_whistle.play()
		"kick":
			var power := clampf(fx["power"], 0.0, 1.0)
			_kick.volume_db = lerpf(-13.0, -4.0, power)
			_kick.pitch_scale = lerpf(1.1, 0.91, power)
			_kick.play()
		"touch", "header":
			_touch.pitch_scale = 0.86 if fx["type"] == "header" else 1.12
			_touch.play()
		"tackle":
			_tackle.play()
		"save":
			_gloves.play()
			_reaction.play()
		"card":
			_reaction.play()
		"goal":
			_reaction.stop()
			_goal.play()

func _footsteps(state: TRSMatch, delta: float) -> void:
	# Keep only the foreground runner audible, not all 22 players at once.
	var runner: Variant = state.ball["owner"]
	if not state.humans.is_empty():
		runner = state.humans[0]["player"]
	if state.phase != "play" or runner == null or runner["sp"] < 1.5 or runner["down"] > state.time:
		_stride = 0.0
		return
	var speed: float = runner["sp"]
	_stride += delta * minf(4.6, 1.6 + speed * 0.38)
	if _stride >= 1.0:
		_stride -= 1.0
		var foot := _left if _left_foot else _right
		foot.pitch_scale = 0.86 + speed * 0.025
		foot.play()
		_left_foot = not _left_foot
