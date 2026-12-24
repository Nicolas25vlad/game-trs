extends Node

const BUTTONS := ["pass", "shoot", "cross", "through", "sprint", "switch", "skill", "tackle", "support", "pause"]
var peer := WebSocketPeer.new()
var session := {}
var controllers := {}
var inputs := {}
var status := "Servidor não conectado"
var _create := false

func connect_local() -> void:
	peer.close()
	peer = WebSocketPeer.new()
	session.clear()
	controllers.clear()
	inputs.clear()
	_create = peer.connect_to_url("ws://127.0.0.1:8080/ws") == OK
	status = "Conectando…" if _create else "Não foi possível conectar ao servidor local"

func send(message: Dictionary) -> void:
	if peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
		peer.send_text(JSON.stringify(message))

func _process(_delta: float) -> void:
	peer.poll()
	if peer.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		if _create or not session.is_empty():
			status = "Servidor local desconectado (porta 8080)"
		_create = false
		session.clear()
		controllers.clear()
		inputs.clear()
		return
	if peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if _create:
		_create = false
		send({"t": "host-create"})
	while peer.get_available_packet_count() > 0:
		var message: Variant = JSON.parse_string(peer.get_packet().get_string_from_utf8())
		if not message is Dictionary:
			continue
		var id := str(message.get("cid", ""))
		match message.get("t"):
			"session":
				session = message
				status = "Aguardando celular"
			"pair-request", "ctrl-state":
				var state: String = message.get("state", "pending")
				if state == "gone":
					controllers.erase(id)
				else:
					controllers[id] = {"state": state, "name": str(message.get("name", "Celular"))}
				if state != "connected":
					inputs.erase(id)
			"ctrl-in":
				if controllers.get(id, {}).get("state") == "connected":
					inputs[id] = {"at": Time.get_ticks_msec(), "axis": Vector2(float(message.x), float(message.y)).limit_length(), "bits": int(message.b)}
			"session-ended":
				session.clear()
				controllers.clear()
				inputs.clear()
				status = "Sessão encerrada"
			"error":
				status = str(message.get("msg", "Erro de pareamento"))

func command(id: String, right: Vector2) -> Dictionary:
	var input: Dictionary = inputs.get(id, {})
	if input.is_empty() or Time.get_ticks_msec() - int(input.at) >= 800:
		return {}
	var axis: Vector2 = input.axis
	var move := right * axis.x - right.orthogonal() * axis.y
	var result := {"mx": move.x, "mz": move.y}
	for i in BUTTONS.size():
		result[BUTTONS[i]] = bool(int(input.bits) & (1 << i))
	result.press = result.pass or result.tackle
	result.shield = result.tackle
	result.gkRush = result.through
	return result
