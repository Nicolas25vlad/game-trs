extends Node3D
class_name TRSMatchView

const HOME_ID := "br-flamengo"
const AWAY_ID := "br-corinthians"
const MATCH_MINUTES := 10.0
const Athlete := preload("res://game/trs_athlete.gd")
const Portrait := preload("res://game/trs_portrait.gd")
const Shirt := preload("res://game/trs_shirt.gd")

var _pause_panel: ColorRect
var _resume_button: Button
var _landing_marker: MeshInstance3D
var _pause_held := {}
var match_state: TRSMatch
var human_controllers: Array[Dictionary] = []
var control_markers: Dictionary = {}
var actor_nodes: Dictionary = {}
var actor_rigs: Dictionary = {}
var materials: Dictionary = {}
var preview_only := false
var portraits := Portrait.new()
var audio: TRSAudio
var actor_root: Node3D
var _kit_images: Dictionary = {}
var _official_kit: StandardMaterial3D
var ball_node: Node3D
var camera: Camera3D
var animation_driver: TRSAnimation
var retargeted_motions: Dictionary = {}
var hud: Label
var power_bar: ProgressBar
var _goal_camera := false
var camera_target := Vector3.ZERO
var launch_home_id := HOME_ID
var launch_away_id := AWAY_ID
var launch_mode_id := "pro"
var launch_minutes := MATCH_MINUTES
var launch_humans: Array[Dictionary] = []
var launch_custom_home: Dictionary = {}
var launch_custom_away: Dictionary = {}
var launch_mode_options: Dictionary = {}
var launch_difficulty := "pro"

func configure_launch(home_id: String, away_id: String, mode: String, human_assignments: Array[Dictionary], minutes: float = MATCH_MINUTES, difficulty: String = "pro") -> void:
	launch_home_id = home_id
	launch_away_id = away_id
	launch_mode_id = mode
	launch_humans = human_assignments
	launch_minutes = minutes
	launch_difficulty = difficulty

func configure_germinare_launch(home: Dictionary, away: Dictionary, settings: Dictionary, human_assignments: Array[Dictionary]) -> void:
	launch_custom_home = home.duplicate(true)
	launch_custom_away = away.duplicate(true)
	launch_home_id = str(home.get("id", "germinare-home"))
	launch_away_id = str(away.get("id", "germinare-away"))
	launch_mode_id = "germinare"
	launch_mode_options = settings.duplicate(true)
	launch_humans = human_assignments.duplicate(true)
	launch_minutes = 5.0
	launch_difficulty = "pro"


func _ready() -> void:
	var catalog: Dictionary = TRSClubStore.new().apply_to_catalog(TRSData.new().load_catalog())
	var clubs: Array = catalog.get("clubs", [])
	var home: Dictionary = launch_custom_home.duplicate(true) if not launch_custom_home.is_empty() else _club_by_id(clubs, launch_home_id)
	var away: Dictionary = launch_custom_away.duplicate(true) if not launch_custom_away.is_empty() else _club_by_id(clubs, launch_away_id)
	if home.is_empty() or away.is_empty():
		push_error("Native match launch clubs are missing from the pinned TRS catalog.")
		set_process(false)
		set_physics_process(false)
		return
	match_state = TRSMatch.new(home, away, {
		"minutes": launch_minutes,
		"mode": launch_mode_id,
		"difficulty": launch_difficulty,
		"germ": launch_mode_options,
	})
	animation_driver = TRSAnimation.new()
	retargeted_motions = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/animation/motions.json"))
	var captures: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/players/animation/gameplay_motions.json"))
	for clip in captures:
		retargeted_motions["capture_" + clip] = captures[clip]
	human_controllers.clear()
	for assignment: Dictionary in launch_humans:
		var device_id := str(assignment.get("device", assignment.get("id", "")))
		var controller := match_state.add_human({
			"id": "local-" + device_id,
			"device": device_id,
			"side": str(assignment.get("side", "home"))
		})
		human_controllers.append({"id": str(controller["id"]), "device": device_id, "taps": {}})
	actor_root = Node3D.new()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	actor_root.name = "Actors"
	actor_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(actor_root)
	_build_camera()
	var stadium := TRSStadium.new()
	if preview_only:
		set_process(false)
		set_physics_process(false)
		stadium.build_lighting(self)
		var environment: Environment = $WorldEnvironment.environment
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color.TRANSPARENT
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		return
	audio = TRSAudio.new()
	audio.name = "MatchAudio"
	add_child(audio)
	stadium.build(self, match_state)
	_build_actors()
	_build_ball()
	_build_hud()
	_sync_actors(1.0)
	_sync_ball(1.0)
	_update_hud()

func prepare_versus_preview() -> void:
	var selected_players: Array[Dictionary] = []
	for team_index in range(2):
		var players: Array = match_state.teams[team_index]["players"]
		if players.size() > 1:
			selected_players.append(players[1])
		elif not players.is_empty():
			selected_players.append(players[0])
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := float(viewport_size.x) / maxf(1.0, viewport_size.y)
	camera.size = maxf(3.4, 4.9 / aspect)
	var actor_offset := minf(2.15, maxf(1.5, camera.size * aspect * 0.5 - 0.42))
	for index in range(selected_players.size()):
		var player: Dictionary = selected_players[index]
		var actor_node := _create_actor_visual(player, true)
		actor_node.position.x = -actor_offset if index == 0 else actor_offset
		actor_node.rotation.y = 0.32 if index == 0 else -0.32
		_update_actor_animation(player, 0.0)
	camera.position = Vector3(0.0, 1.7, 5.6)
	camera.look_at(Vector3(0.0, 0.85, 0.0), Vector3.UP)
	camera.current = true

func prepare_player_preview(player_data: Dictionary, source_club: Dictionary, kit: Dictionary, goalkeeper_kit: Dictionary) -> void:
	for old_actor: Node3D in actor_nodes.values():
		old_actor.free()
	actor_nodes.clear()
	actor_rigs.clear()
	camera.size = 2.25
	camera.position = Vector3(0.0, 1.45, 4.8)
	camera.look_at(Vector3(0.0, 0.82, 0.0), Vector3.UP)
	camera.current = true
	if player_data.is_empty():
		return
	var preview_club := source_club.duplicate(true)
	var kits: Dictionary = preview_club.get("kits", {}).duplicate(true)
	kits["home"] = kit.duplicate(true)
	kits["gk"] = goalkeeper_kit.duplicate(true)
	preview_club["kits"] = kits
	var team: Dictionary = match_state.teams[0]
	team["club"] = preview_club
	var data := TRSData.new()
	var data_position := str(player_data.get("position", "MC"))
	var player_group := data.group_of(data_position)
	var is_goalkeeper := player_group == "GK"
	var actor := match_state.make_player(player_data, team, 0 if is_goalkeeper else 1)
	actor["id"] = "preview-" + str(player_data.get("id", "player"))
	actor["data"] = player_data
	actor["pos"] = data_position
	actor["group"] = player_group
	actor["gk"] = is_goalkeeper
	var actor_node := _create_actor_visual(actor, true)
	actor_node.rotation.y = 0.35
	_update_actor_animation(actor, 0.0)

func rotate_player_preview(yaw_delta: float) -> void:
	for actor_node: Node3D in actor_nodes.values():
		actor_node.rotation.y += yaw_delta

func _input(event: InputEvent) -> void:
	if preview_only or match_state == null or not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	if match_state.phase == "goal" and (event.is_action_pressed("pause") or (event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER]) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START)):
		match_state.skip_goal = true
		return
	if event.is_action_pressed("pause") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START) or (_pause_panel.visible and event.is_action_pressed("ui_cancel")):
		_set_pause(not _pause_panel.visible)
		get_viewport().set_input_as_handled()
		return
	if _pause_panel.visible:
		return
	# A press and release may both arrive before the next 60 Hz sample.
	for controller: Dictionary in human_controllers:
		var device: String = controller.device
		if event is InputEventKey and device == "keyboard-1":
			for action: String in TRSMatch.STRIKES:
				if event.is_action_pressed(action):
					controller.taps[action] = true
		elif event is InputEventKey and device == "keyboard-2":
			var index := [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_5].find(event.keycode)
			if index != -1:
				controller.taps[TRSMatch.STRIKES[index]] = true
		elif event is InputEventJoypadButton and device == "pad-%d" % event.device:
			var index := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y].find(event.button_index)
			if index != -1:
				controller.taps[TRSMatch.STRIKES[index]] = true

func _physics_process(_delta: float) -> void:
	if match_state == null or match_state.done:
		return
	for controller: Dictionary in human_controllers:
		var command := _read_local_command(controller.device)
		if not controller.taps.is_empty():
			command.merge(controller.taps, true)
			controller.taps.clear()
		if controller.device.begins_with("phone-") and match_state.phase != "goal":
			var pressed: bool = command.get("pause", false)
			if pressed and not _pause_held.get(controller.id, false):
				_set_pause(not _pause_panel.visible)
			_pause_held[controller.id] = pressed
		if not _pause_panel.visible:
			match_state.set_command(controller.id, command)
	if _pause_panel.visible:
		return
	match_state.step()
	audio.tick(match_state, TRSMatch.DT)

func _process(_delta: float) -> void:
	if match_state == null:
		return
	var alpha := Engine.get_physics_interpolation_fraction()
	_sync_actors(alpha)
	_sync_ball(alpha)
	_update_camera(_delta)
	_update_hud()
	_update_landing_marker()

func _read_local_command(device_id: String = "keyboard-1") -> Dictionary:
	if device_id.begins_with("phone-"):
		return get_node("/root/TRSMobile").command(device_id.trim_prefix("phone-"), Vector2(camera.basis.x.x, camera.basis.x.z).normalized())
	var screen_x := 0.0
	var screen_y := 0.0
	var walk_pressed := false
	var right_stick := Vector2.ZERO
	var sprint_pressed := false
	var pass_pressed := false
	var shoot_pressed := false
	var cross_pressed := false
	var through_pressed := false
	var switch_pressed := false
	var tackle_pressed := false
	var skill_pressed := false
	var support_pressed := false
	var shot_modifier := ""
	var pause_pressed := false
	if device_id == "keyboard-1":
		screen_x = Input.get_axis("move_left", "move_right")
		screen_y = Input.get_axis("move_up", "move_down")
		walk_pressed = Input.is_key_pressed(KEY_CTRL)
		sprint_pressed = Input.is_action_pressed("sprint")
		pass_pressed = Input.is_action_pressed("pass")
		shoot_pressed = Input.is_action_pressed("shoot")
		cross_pressed = Input.is_action_pressed("cross")
		through_pressed = Input.is_action_pressed("through")
		switch_pressed = Input.is_action_pressed("switch_player")
		tackle_pressed = Input.is_action_pressed("tackle")
		skill_pressed = Input.is_action_pressed("skill")
		support_pressed = Input.is_action_pressed("support")
		pause_pressed = Input.is_action_pressed("pause")
	elif device_id == "keyboard-2":
		screen_x = float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
		screen_y = float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP))
		walk_pressed = Input.is_key_pressed(KEY_KP_9)
		sprint_pressed = Input.is_key_pressed(KEY_KP_0)
		pass_pressed = Input.is_key_pressed(KEY_KP_1)
		shoot_pressed = Input.is_key_pressed(KEY_KP_2)
		cross_pressed = Input.is_key_pressed(KEY_KP_3)
		through_pressed = Input.is_key_pressed(KEY_KP_5)
		switch_pressed = Input.is_key_pressed(KEY_KP_4)
		tackle_pressed = Input.is_key_pressed(KEY_KP_PERIOD)
		skill_pressed = Input.is_key_pressed(KEY_KP_6)
		support_pressed = Input.is_key_pressed(KEY_KP_8)
		pause_pressed = Input.is_key_pressed(KEY_KP_ENTER)
	elif device_id.begins_with("pad-"):
		var pad_id := int(device_id.trim_prefix("pad-"))
		var stick := Vector2(
			Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y)
		)
		var magnitude := stick.length()
		if magnitude > 0.13:
			stick = stick.normalized() * minf(1.0, (magnitude - 0.13) / 0.87)
		else:
			stick = Vector2.ZERO
		screen_x = stick.x
		screen_y = stick.y
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_LEFT):
			screen_x = -1.0
		elif Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_RIGHT):
			screen_x = 1.0
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_UP):
			screen_y = -1.0
		elif Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_DOWN):
			screen_y = 1.0
		right_stick = Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)).limit_length()
		sprint_pressed = Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT) > 0.5
		pass_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_A)
		shoot_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_B)
		cross_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_X)
		through_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_Y)
		switch_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_LEFT_SHOULDER)
		tackle_pressed = Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT) > 0.5
		skill_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_LEFT_STICK)
		support_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_RIGHT_SHOULDER)
		if shoot_pressed:
			shot_modifier = "power" if switch_pressed and support_pressed else "chip" if switch_pressed else "placed" if support_pressed else "flair" if tackle_pressed else "shot"
			switch_pressed = false
		pause_pressed = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_START)
	else:
		push_error("Unsupported TRS local input device: %s" % device_id)
	var right := Vector2(camera.basis.x.x, camera.basis.x.z).normalized()
	var move := right * screen_x - right.orthogonal() * screen_y
	var flick := right * right_stick.x - right.orthogonal() * right_stick.y
	return {
		"mx": move.x, "mz": move.y, "walk": walk_pressed,
		"sprint": sprint_pressed,
		"pass": pass_pressed, "shoot": shoot_pressed,
		"cross": cross_pressed, "through": through_pressed,
		"tackle": tackle_pressed, "press": pass_pressed or tackle_pressed,
		"switch": switch_pressed,
		"skill": skill_pressed, "support": support_pressed, "shotModifier": shot_modifier,
		"shield": tackle_pressed, "gkRush": through_pressed,
		"pause": pause_pressed, "rs": {"x": flick.x, "z": flick.y} if flick.length_squared() > 0.09 else null
	}

func _club_by_id(clubs: Array, identifier: String) -> Dictionary:
	for club: Dictionary in clubs:
		if club.get("id") == identifier:
			return club
	return {}

func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.62
		material.vertex_color_use_as_albedo = true
		materials[key] = material
	return materials[key]

func _source_kit_shorts_pixel(kit: Dictionary, x: int, y: int) -> Color:
	var shorts_color: Color = kit.shortsColor
	var detail_color: Color = kit.shortsColor2
	var pattern: String = str(kit.get("shortsPattern", "side"))
	var color: Color = shorts_color
	match pattern:
		"side":
			if x < 10 or x >= 118 and x < 138 or x >= 246:
				color = detail_color
		"stripe":
			if x >= 58 and x < 70 or x >= 186 and x < 198:
				color = detail_color
		"hoop":
			if y >= 106 and y < 120:
				color = detail_color
		"split":
			if x >= 64 and x < 128 or x >= 192 and x < 256:
				color = detail_color
	if y < 7:
		color = color.lerp(Color.BLACK, 0.2)
	return color

func _source_kit_socks_pixel(kit: Dictionary, x: int, y: int) -> Color:
	var socks_color: Color = kit.socksColor
	var detail_color: Color = kit.socksColor2
	var pattern: String = str(kit.get("socksPattern", "top"))
	var color: Color = socks_color
	match pattern:
		"top":
			if y < 18:
				color = detail_color
		"hoops":
			if y % 20 < 10:
				color = detail_color
		"band":
			if y >= 28 and y < 45:
				color = detail_color
		"split":
			if x >= 128:
				color = detail_color
	if y % 4 == 0:
		color = color.lerp(Color.WHITE, 0.1)
	return color

func _paint_kit(kit: Dictionary) -> Image:
	# Decode once per atlas, never per texel. Matching panel regions share the painted rows.
	kit = kit.duplicate()
	for key in ["primary", "secondary", "accent"]:
		kit[key] = _color(kit.get(key, ""), Color.WHITE)
	kit.shortsColor = _color(kit.get("shortsColor", ""), kit.secondary)
	kit.shortsColor2 = _color(kit.get("shortsColor2", ""), kit.primary)
	kit.socksColor = _color(kit.get("socksColor", ""), kit.primary)
	kit.socksColor2 = _color(kit.get("socksColor2", ""), kit.secondary)
	var image := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var same_back: bool = kit.get("pattern", "plain") not in ["stripes", "sash", "half", "thirds", "quarters"]
	for panel in 2:
		var rows := 48 if panel == 1 and same_back else 320
		for y in rows:
			for x in 256:
				image.set_pixel(panel * 256 + x, y, _source_kit_pixel(kit, x, y, panel == 1))
		if rows < 320:
			image.blit_rect(image, Rect2i(0, rows, 256, 320 - rows), Vector2i(256, rows))
	for y in 96:
		for x in 128:
			var sleeve_pixel: Color = _source_kit_sleeve_pixel(kit, x, y)
			image.set_pixel(x, 320 + y, sleeve_pixel)
			image.set_pixel(x + 128, 320 + y, sleeve_pixel)
	for y in 128:
		for x in 256:
			image.set_pixel(256 + x, 320 + y, _source_kit_shorts_pixel(kit, x, y))
	for y in 96:
		for x in 256:
			image.set_pixel(x, 416 + y, _source_kit_socks_pixel(kit, x, y))
	return image

func _source_kit_texture(kit: Dictionary, actor: Dictionary = {}) -> ImageTexture:
	# Stamp a CPU copy before upload rather than reading the atlas back from the GPU per player.
	var key := JSON.stringify(kit, "", true)
	if not _kit_images.has(key):
		_kit_images[key] = _paint_kit(kit)
	var image: Image = _kit_images[key]
	if not actor.is_empty() and not actor.get("official", false):
		image = image.duplicate()
		Shirt.print_kit(image, kit, actor, match_state.teams[actor.team].club)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _source_kit_material(kit: Dictionary, actor: Dictionary) -> StandardMaterial3D:
	var official: bool = actor.get("official", false)
	if official and _official_kit != null:
		return _official_kit
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _source_kit_texture(kit, actor)
	material.roughness = 0.88
	if official:
		_official_kit = material
	return material

func _source_kit_pattern_color(pattern: String, primary: Color, secondary: Color, accent: Color, size: float, px: float, py: float, width: float, height: float, mirror: bool) -> Color:
	var color: Color = primary
	match pattern:
		"stripes":
			if fposmod(px + size - (size * 0.5 if mirror else 0.0), size * 2.0) < size:
				color = secondary
		"pinstripes":
			if fposmod(px, size * 1.3) < maxf(1.5, size * 0.14):
				color = secondary
		"hoops":
			if fposmod(py, size * 2.0) >= size * 0.5 and fposmod(py, size * 2.0) < size * 1.5:
				color = secondary
		"diagonal":
			var diagonal_x: float = cos(0.55) * px - sin(0.55) * py
			var diagonal_y: float = sin(0.55) * px + cos(0.55) * py
			if diagonal_y >= -height and diagonal_y <= height * 2.0 and fposmod(diagonal_x + height * 2.0, size * 2.2) < size:
				color = secondary
		"sash":
			var angle: float = 0.62 if mirror else -0.62
			var sash_y: float = -sin(angle) * (px - width * 0.5) + cos(angle) * (py - height * 0.45)
			if absf(sash_y) < size * 1.4:
				color = secondary
		"band":
			if py >= height * 0.36 and py < height * 0.36 + size * 2.6:
				color = secondary
				if absf(py - height * 0.36) <= 3.0 or absf(py - (height * 0.36 + size * 2.6)) <= 3.0:
					color = accent
		"gradient":
			color = primary.lerp(secondary, py / height)
		"half":
			if (px >= width * 0.5) != mirror:
				color = secondary
		"thirds":
			if px >= width / 3.0 and px < width * 2.0 / 3.0:
				color = secondary
			elif (mirror and px < width / 3.0) or (not mirror and px >= width * 2.0 / 3.0):
				color = accent
		"quarters":
			if (mirror and px < width * 0.5 and py < height * 0.5) or (mirror and px >= width * 0.5 and py >= height * 0.5) or (not mirror and px >= width * 0.5 and py < height * 0.5) or (not mirror and px < width * 0.5 and py >= height * 0.5):
				color = secondary
		"checker":
			var cell: float = size * 1.6
			if (int(floor(px / cell)) + int(floor(py / cell))) % 2 == 1:
				color = secondary
		"chevron":
			var top: float = height * 0.15 + (px / width if px < width * 0.5 else (width - px) / width) * height * 0.27
			if py >= top and py < top + size * 1.8:
				color = secondary
		"diamonds":
			var cell: float = size * 2.0
			var row: int = int(floor(py / cell))
			var center_y: float = (float(row) + 0.5) * cell
			var offset_x: float = cell * 0.5 if row % 2 == 1 else 0.0
			var center_x: float = roundf((px - offset_x) / cell) * cell + offset_x
			if absf(px - center_x) / (cell * 0.3) + absf(py - center_y) / (cell * 0.35) <= 1.0:
				color = secondary
		"triangles":
			var cell: float = size * 2.0
			var local_x: float = fposmod(px, cell)
			var local_y: float = fposmod(py, cell)
			var edge_y: float = cell - absf(local_x - cell * 0.5) * 2.0
			if local_y >= edge_y:
				color = secondary
		"waves":
			var wave_row: float = roundf((py + size) / (size * 2.2))
			var wave_y: float = wave_row * size * 2.2 - size + sin(px / width * PI * 3.0) * size * 0.6
			if absf(py - wave_y) <= size * 0.35:
				color = secondary
	return color

func _source_kit_sleeve_pixel(kit: Dictionary, x: int, y: int) -> Color:
	var primary: Color = kit.primary
	var secondary: Color = kit.secondary
	var accent: Color = kit.accent
	var pattern: String = str(kit.get("pattern", "plain"))
	var sleeve_color: String = str(kit.get("sleeveColor", "main"))
	var color: Color = secondary if sleeve_color == "secondary" else accent if sleeve_color == "accent" else primary
	if sleeve_color == "main" and pattern != "plain":
		var size_value: float = float(kit.get("patternSize", 15.0))
		var size: float = clampf(size_value if size_value else 15.0, 4.0, 40.0)
		var pattern_pixel: Color = _source_kit_pattern_color(pattern, primary, secondary, accent, size, float(x) + 0.5, float(y) + 0.5, 128.0, 96.0 * 2.4, false)
		if y % 3 == 0:
			pattern_pixel = pattern_pixel.lerp(Color.WHITE, 0.06)
		color = color.lerp(pattern_pixel, 0.85)
	var py: float = float(y) + 0.5
	var sleeve_detail: String = str(kit.get("sleeveDetail", "none"))
	if sleeve_detail == "stripe" and (py >= 96.0 * 0.62 and py < 96.0 * 0.62 + 6.0 or py >= 96.0 * 0.74 and py < 96.0 * 0.74 + 6.0):
		color = accent
	elif sleeve_detail == "band" and py >= 96.0 * 0.55 and py < 96.0 * 0.73:
		color = accent
	elif sleeve_detail == "tip" and py >= 96.0 * 0.8:
		color = secondary
	if kit.get("cuffs", true) and y >= 87:
		color = accent
	return color

func _source_kit_pixel(kit: Dictionary, x: int, y: int, mirror: bool) -> Color:
	var width := 256.0
	var height := 320.0
	var px := float(x) + 0.5
	var py := float(y) + 0.5
	var primary: Color = kit.primary
	var secondary: Color = kit.secondary
	var accent: Color = kit.accent
	var pattern: String = str(kit.get("pattern", "plain"))
	var size_value: float = float(kit.get("patternSize", 15.0))
	var size: float = clampf(size_value if size_value else 15.0, 4.0, 40.0)
	var color: Color = _source_kit_pattern_color(pattern, primary, secondary, accent, size, px, py, width, height, mirror)
	var sides: String = str(kit.get("sides", "none"))
	if sides == "panel" and (px < 22.0 or px >= width - 22.0):
		color = secondary
	elif sides == "stripe" and ((px >= 10.0 and px < 17.0) or (px >= width - 17.0 and px < width - 10.0)):
		color = accent
	var shoulders: String = str(kit.get("shoulders", "none"))
	if shoulders == "stripes":
		for stripe in 3:
			if py >= 8.0 + stripe * 9.0 and py < 12.0 + stripe * 9.0 and (px < width * 0.28 or px >= width * 0.72):
				color = accent
	elif shoulders == "panel" and py < 34.0:
		color = secondary
	elif shoulders == "yoke":
		var yoke_edge: float = 26.0 + (1.0 - absf(px - width * 0.5) / (width * 0.5)) * 26.0
		if py < yoke_edge:
			color = secondary
	if mirror and py < 8.0 and px >= width * 0.5 - 46.0 and px < width * 0.5 + 46.0:
		color = accent
	elif not mirror and y < 48 and absf(px - 128.0) <= 60.0:
		color = _source_kit_collar_pixel(str(kit.get("collar", "round")), px, py, width * 0.5, color, accent)
	if kit.get("stitch", true) and ((absf(px - 4.0) <= 0.5 or absf(px - (width - 4.0)) <= 0.5 or absf(py - (height - 8.0)) <= 0.5) and int(py) % 6 < 3):
		color = color.lerp(Color.BLACK, 0.18)
	if int(py) % 3 == 0:
		color = color.lerp(Color.WHITE, 0.06)
	if py >= height - 5.0:
		color = accent
	return color

func _source_kit_collar_pixel(collar: String, x: float, y: float, center: float, color: Color, accent: Color) -> Color:
	if collar == "polo" and x >= center - 44.0 and x < center + 44.0 and y < 12.0:
		return accent
	if collar == "polo" and absf(x - center) < 5.0 and y >= 10.0 and y < 48.0:
		return accent
	if collar == "henley" and absf(x - center) < 4.0 and y >= 16.0 and y < 46.0:
		return accent
	if collar == "henley" and absf((x - center) / 42.0) < 1.0 and y < 18.0:
		var ellipse: float = sqrt(pow((x - center) / 42.0, 2.0) + pow(y / 18.0, 2.0))
		if absf(ellipse - 1.0) * 18.0 <= 3.5:
			return accent
	if collar == "wrap":
		if _source_kit_line_distance(Vector2(x, y), Vector2(center - 44.0, 0), Vector2(center + 8.0, 40.0)) <= 3.5 or _source_kit_line_distance(Vector2(x, y), Vector2(center + 44.0, 0), Vector2(center - 8.0, 40.0)) <= 3.5:
			return accent
	if collar == "v":
		if _source_kit_line_distance(Vector2(x, y), Vector2(center - 40.0, 0), Vector2(center, 44.0)) <= 3.5 or _source_kit_line_distance(Vector2(x, y), Vector2(center, 44.0), Vector2(center + 40.0, 0)) <= 3.5:
			return accent
	if collar == "crew" or collar == "henley":
		var rx: float = 52.0 if collar == "crew" else 42.0
		var ry: float = 22.0 if collar == "crew" else 18.0
		var ellipse: float = sqrt(pow((x - center) / rx, 2.0) + pow(y / ry, 2.0))
		if y >= 0.0 and absf(ellipse - 1.0) * ry <= (5.0 if collar == "crew" else 3.5):
			return accent
	if collar == "henley":
		for button in 3:
			if Vector2(x - center, y - (22.0 + button * 9.0)).length() <= 2.0:
				return Color.WHITE
	if collar == "polo":
		for button in 2:
			if Vector2(x - center, y - (20.0 + button * 13.0)).length() <= 2.4:
				return Color("#a6a6a6")
	if collar == "round":
		var round_ellipse: float = sqrt(pow((x - center) / 44.0, 2.0) + pow(y / 20.0, 2.0))
		if y >= 0.0 and absf(round_ellipse - 1.0) * 20.0 <= 3.5:
			return accent
	return color

func _source_kit_line_distance(point: Vector2, start: Vector2, finish: Vector2) -> float:
	var line := finish - start
	var projection: float = clampf((point - start).dot(line) / line.length_squared(), 0.0, 1.0)
	return point.distance_to(start + line * projection)

func _build_actors() -> void:
	for actor: Dictionary in match_state.all_players():
		_create_actor_visual(actor)
	_create_actor_visual(match_state.ref)
	for assistant: Dictionary in match_state.ars:
		_create_actor_visual(assistant)
	var colors := [Color("#ffda36"), Color("#37e7ff"), Color("#ff6459"), Color("#ca92ff")]
	for index in match_state.humans.size():
		var marker := MeshInstance3D.new()
		marker.name = "ControlMarker_%d" % index
		var arrow := CylinderMesh.new()
		arrow.radial_segments = 4
		arrow.top_radius = 0.19
		arrow.bottom_radius = 0.0
		arrow.height = 0.25
		marker.mesh = arrow
		var fill := StandardMaterial3D.new()
		fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fill.albedo_color = colors[index % colors.size()]
		marker.material_override = fill
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.position.y = 2.18
		actor_root.add_child(marker)
		control_markers[match_state.humans[index].id] = marker

func _create_actor_visual(actor: Dictionary, force_home_kit: bool = false) -> Node3D:
	var appearance: Dictionary = actor.get("data", {}).get("appearance", {})
	var kit: Dictionary
	if actor.get("official", false):
		appearance = {"skin": "#c98c62", "hairColor": "#1d1d1d", "bootColor": "#111111"}
		kit = {"primary": "#202832", "secondary": "#202832", "socksColor": "#ece8d7", "accent": "#f2f2f2"}
	else:
		var kits: Dictionary = match_state.teams[actor.team].club.kits
		var selection := "gk" if actor.gk else "away" if actor.team == 1 and not force_home_kit else "home"
		kit = kits.get(selection, kits.home)
	var rig := Athlete.new(appearance, animation_driver.seed_for(actor.id))
	rig.root.name = str(actor.id).replace("-", "_")
	var skin := _color(appearance.get("skin", ""), Color("#dcb08c"))
	var palette := {
		"Kit": _source_kit_material(kit, actor),
		"Skin": _material(skin),
		"Hand": _material(Color("#f9f8dd") if actor.get("gk", false) else skin),
		"Boot": _material(_color(appearance.get("bootColor", ""), Color("#14202b"))),
		"Detail": _material(_color(appearance.get("bootColor2", ""), Color.WHITE)),
	}
	for i in rig.mesh.mesh.get_surface_count():
		var slot: String = rig.mesh.mesh.surface_get_material(i).resource_name
		rig.mesh.set_surface_override_material(i, palette[slot])
	rig.face_parts = portraits.build(rig.head, appearance)
	actor_root.add_child(rig.root)
	actor_nodes[actor.id] = rig.root
	actor_rigs[actor.id] = rig
	return rig.root

func _color(value: Variant, fallback: Color) -> Color:
	return Color.from_string(str(value), fallback)

func _build_ball() -> void:
	ball_node = Node3D.new()
	ball_node.name = "Ball"
	var mesh := SphereMesh.new()
	mesh.radius = TRSMatch.BALL_RADIUS
	mesh.height = TRSMatch.BALL_RADIUS * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	ball_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var instance := MeshInstance3D.new()
	instance.name = "BallMesh"
	instance.mesh = mesh
	var leather := ShaderMaterial.new()
	leather.shader = preload("res://assets/players/ball.gdshader")
	instance.material_override = leather
	ball_node.add_child(instance)
	add_child(ball_node)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "BroadcastCamera"
	camera.fov = 37.0 if match_state.small else 34.0
	camera.position = Vector3(0, 10.0, 24.0) if match_state.small else Vector3(0, 17.5, 44)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera_target = Vector3(0, 0.4, -2)
	camera.look_at(camera_target, Vector3.UP)
	camera.current = true

func _set_pause(active: bool) -> void:
	_pause_panel.visible = active
	if active:
		_resume_button.grab_focus()

func _update_landing_marker() -> void:
	_landing_marker.hide()
	var ball := match_state.ball
	if match_state.phase != "play" or match_state.ai == null or ball.frozen or ball.owner != null or (ball.y < 0.55 and ball.vy < 2.0):
		return
	var airborne := false
	for point in match_state.ai.predict():
		if point.y >= 0.55:
			airborne = true
		elif airborne:
			if absf(point.x) <= match_state.P.L and absf(point.z) <= match_state.P.W:
				_landing_marker.position = Vector3(point.x, 0.035, point.z)
				_landing_marker.show()
			return

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	_landing_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.48
	ring.outer_radius = 0.56
	ring.rings = 24
	ring.ring_segments = 6
	_landing_marker.mesh = ring
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#ffd857")
	_landing_marker.material_override = glow
	_landing_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_landing_marker)
	_landing_marker.hide()
	_pause_panel = ColorRect.new()
	_pause_panel.color = Color(0.02, 0.02, 0.03, 0.89)
	var overlay := CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	overlay.add_child(_pause_panel)
	_pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_pause_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var options := VBoxContainer.new()
	center.add_child(options)
	var title := Label.new()
	title.text = "PARTIDA PAUSADA"
	title.add_theme_font_size_override("font_size", 32)
	options.add_child(title)
	_resume_button = Button.new()
	_resume_button.text = "Continuar partida"
	options.add_child(_resume_button)
	_resume_button.pressed.connect(_set_pause.bind(false))
	var exit := Button.new()
	exit.text = "Voltar ao menu principal"
	options.add_child(exit)
	exit.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://main.tscn"))
	_pause_panel.hide()
	hud = Label.new()
	hud.name = "ScoreClock"
	hud.position = Vector2(32, 24)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("#141416ed")
	backing.set_content_margin_all(8)
	backing.content_margin_left = 16
	backing.content_margin_right = 16
	backing.border_color = Color("#f3c928")
	backing.border_width_bottom = 3
	hud.add_theme_stylebox_override("normal", backing)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(hud)
	power_bar = ProgressBar.new()
	layer.add_child(power_bar)
	power_bar.position = Vector2(32, 80)
	power_bar.size = Vector2(164, 9)
	power_bar.show_percentage = false
	power_bar.max_value = 1.0
	power_bar.step = 0.01
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#f3c928")
	power_bar.add_theme_stylebox_override("fill", fill)

func _sync_actors(alpha: float) -> void:
	for controller: Dictionary in match_state.humans:
		var marker: MeshInstance3D = control_markers[controller.id]
		marker.visible = controller.player != null and match_state.phase != "goal"
		if marker.visible:
			var selected: Node3D = actor_nodes[controller.player.id]
			if marker.get_parent() != selected:
				marker.reparent(selected, false)
	for player: Dictionary in match_state.all_players():
		var node: Node3D = actor_nodes[player["id"]]
		node.position = Vector3(lerpf(player["px"], player["x"], alpha), 0.0, lerpf(player["pz"], player["z"], alpha))
		node.rotation.y = PI * 0.5 - lerp_angle(player["pf"], player["f"], alpha)
		node.visible = not player["off"]
		_update_actor_animation(player, alpha)
	for official: Dictionary in [match_state.ref, match_state.ars[0], match_state.ars[1]]:
		var node: Node3D = actor_nodes[official["id"]]
		node.position = Vector3(lerpf(official["px"], official["x"], alpha), 0.0, lerpf(official["pz"], official["z"], alpha))
		node.rotation.y = PI * 0.5 - lerp_angle(official["pf"], official["f"], alpha)
		_update_actor_animation(official, alpha)

func _update_actor_animation(actor: Dictionary, alpha: float) -> void:
	var rig: Athlete = actor_rigs[actor.id]
	var time := match_state.time - TRSMatch.DT * (1.0 - alpha)
	rig.animate(actor, time, match_state.ball, animation_driver, retargeted_motions)
	portraits.animate(rig.face_parts, rig.face_pose, time + rig.seed)

func _sync_ball(alpha: float) -> void:
	var ball := match_state.ball
	ball_node.rotation = Vector3(ball.roll, PI * 0.5 - ball.heading, 0.0)
	ball_node.position = Vector3(lerpf(match_state.ball["px"], match_state.ball["x"], alpha), lerpf(match_state.ball["py"], match_state.ball["y"], alpha), lerpf(match_state.ball["pz"], match_state.ball["z"], alpha))

func _update_camera(delta: float) -> void:
	var ball: Dictionary = match_state.ball
	var small: bool = match_state.P["small"]
	var celebration: Variant = match_state.ai.cel if match_state.phase == "goal" and match_state.ai != null else null
	var elapsed := match_state.time - match_state.stopT
	var broadcast_fov := 37.0 if small else 34.0
	if celebration != null and celebration.scorer != null and elapsed >= TRSMatch.GOAL_CHOICE_SECONDS:
		var hero: Node3D = actor_nodes[celebration.scorer.id]
		var gesture_time := elapsed - TRSMatch.GOAL_CHOICE_SECONDS
		# Fixed low camera beside the goal; the operator pans and zooms rather than orbiting.
		if not _goal_camera:
			var goal_x := match_state.goal_x(celebration.team)
			var forward := Vector2.from_angle(celebration.facing)
			var scorer := Vector2(hero.position.x, hero.position.z)
			var best := -INF
			for x in [goal_x * 0.99, goal_x - signf(goal_x) * (float(match_state.P.penSpot) + 2.0)]:
				for side in [-1.0, 1.0]:
					var mount := Vector2(x, side * (match_state.P.goalHalfW + 3.0))
					var offset := mount - scorer
					var rank := offset.normalized().dot(forward) - 0.012 * offset.length()
					if rank > best:
						best = rank
						camera.position = Vector3(mount.x, 1.75, mount.y)
		var drop := smoothstep(0.25, 0.6, gesture_time) if celebration.clip == "knee_slide" else 0.0
		camera_target = hero.position + Vector3.UP * (1.02 - 0.24 * drop)
		var distance := camera.position.distance_to(camera_target)
		camera.fov = clampf(rad_to_deg(2.0 * atan2(lerpf(2.0, 1.25, smoothstep(0.0, 1.0, gesture_time)), distance)), 5.0, 55.0)
		_goal_camera = true
	else:
		var eye := Vector3(ball.x * 0.8, 10.0 if small else 17.5, (24.0 if small else 44.0) + ball.z * 0.24)
		var target := Vector3(ball.x * 0.93 + ball.vx * 0.3, 0.4, ball.z * 0.78 - (0.7 if small else 2.0))
		var cut: bool = _goal_camera or (match_state.phase == "kickoff" and match_state.restart.returning and match_state.time - match_state.restart.t < TRSMatch.DT)
		camera.position = eye if cut else camera.position.lerp(eye, 1.0 - exp(-delta * 2.6))
		camera_target = target if cut else camera_target.lerp(target, 1.0 - exp(-delta * 3.4))
		camera.fov = broadcast_fov
		_goal_camera = false
	camera.look_at(camera_target, Vector3.UP)

func _update_hud() -> void:
	var home: String = str(match_state.teams[0]["club"].get("short", "HOME"))
	var away: String = str(match_state.teams[1]["club"].get("short", "AWAY"))
	hud.text = "%s  %d  —  %d  %s     %s" % [home, match_state.score[0], match_state.score[1], away, match_state.clock_text()]
	power_bar.visible = match_state.chargeUI != null
	if power_bar.visible:
		power_bar.value = match_state.chargeUI.v
