extends Control
class_name TRSMenu

signal home_action_requested(action: StringName)
const MATCH_SCENE := preload("res://game/trs_match.tscn")

const COVER_IMAGE := preload("res://assets/branding/TRS26_FOTO.webp")
const MENU_BACKGROUND := preload("res://assets/branding/menu_fundo.webp")
const GAME_LOGO := preload("res://assets/branding/game_logo.png")
const STUDIO_LOGO := preload("res://assets/branding/studio_logo.png")
static var _intro_shown := false
const GOLD_BALL := preload("res://assets/branding/BOLA_DE_OURO.webp")
const CUP_TROPHY := preload("res://assets/branding/TACA_DA_COPA.webp")
const POSE_TEXTURES: Array[Texture2D] = [
	preload("res://assets/branding/pose_1.webp"),
	preload("res://assets/branding/pose_2.webp"),
	preload("res://assets/branding/pose_3.webp"),
	preload("res://assets/branding/pose_4.webp"),
	preload("res://assets/branding/pose_5.webp"),
]
const MAIN_OPTIONS: Array[Array] = [
	[&"quick", "PARTIDA RÁPIDA", "Escolha os clubes e jogue"],
	[&"multi", "MULTIPLAYER LOCAL", "Dois jogadores na mesma tela"],
	[&"watch", "ASSISTIR PARTIDA", "A IA controla os dois clubes"],
	[&"copa", "MODO COPA", "Torneios eliminatórios"],
	[&"germinare", "GERMINARE", "Partidas escolares 5x5"],
	[&"custom", "PERSONALIZAÇÃO", "Clubes, jogadores e uniformes"],
]
const MORE_OPTIONS: Array[Array] = [
	[&"career", "MODO CARREIRA", true],
	[&"story", "MODO HISTÓRIA", true],
	[&"remote", "CONTROLE VIRTUAL", false],
	[&"controls", "CONTROLES", false],
	[&"settings", "CONFIGURAÇÕES", false],
	[&"credits", "CRÉDITOS", false],
]
var flow_kind: StringName = &"quick"
var mode_id := "pro"
var human_side := "home"
var home_club_id := "br-flamengo"
var away_club_id := "br-palmeiras"
var _copa_view: TRSCopaView
var _clubs_view: TRSClubsView
var _germinare_view: TRSGerminareView
var _selection_view: TRSSelectionView
var _settings: PanelContainer
var _settings_body: VBoxContainer
var _settings_page := 0
@onready var _mobile = get_node("/root/TRSMobile")
const MUSIC_DIR := "user://menu_music"
const PROJECT_MUSIC_DIR := "res://assets/audio/music"
const MUSIC_CONFIG := "user://menu_audio.cfg"
var _music := AudioStreamPlayer.new()
const MENU_FOCUS := preload("res://assets/audio/menu_focus.ogg")
const MENU_CONFIRM := preload("res://assets/audio/menu_confirm.ogg")
var _menu_effect := AudioStreamPlayer.new()
var _last_focus_sound := -1000
var _music_prefs := ConfigFile.new()
var _now_playing := Label.new()
var _last_track := ""
const RED := Color("#e63946")
const RED_DARK := Color("#c1121f")
const GOLD := Color("#f3c928")
const BLACK := Color("#0d0d0d")
const WHITE := Color("#f3f3f3")

var current_screen: StringName = &"cover"
var _cover: Control
var _home: Control
var _cover_play: Button
var _home_buttons: Array[Button] = []
var _pose_nodes: Array[TextureRect] = []
var _pose_index := 0
var _pose_elapsed := 0.0
var _pose_transition := 0.0

class DiagonalStripes extends Control:
	var highlighted := false
	func _draw() -> void:
		for index: int in range(-1, 5):
			var x := float(index * 16)
			var stripe_color := Color(0, 0, 0, 0.62) if highlighted else Color(1, 1, 1, 0.18)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x, 0), Vector2(x + 9, 0),
				Vector2(x + 25, size.y), Vector2(x + 16, size.y),
			]), stripe_color)

	func set_highlighted(active: bool) -> void:
		highlighted = active
		queue_redraw()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_action_requested.connect(_on_home_action_requested)
	add_child(_menu_effect)
	_menu_effect.volume_db = -14.0
	get_tree().node_added.connect(_wire_menu_button)
	_build_cover()
	_build_home()
	_selection_view = TRSSelectionView.new()
	_selection_view.name = "ModeAndTeamSelection"
	_selection_view.screen_changed.connect(_on_selection_screen_changed)
	_selection_view.state_changed.connect(_sync_selection_state)
	_selection_view.return_to_home.connect(_return_to_home)
	_selection_view.teams_confirmed.connect(_launch_match)
	_selection_view.germinare_teams_confirmed.connect(_launch_germinare_match)
	add_child(_selection_view)
	resized.connect(_layout)
	_layout()
	Input.joy_connection_changed.connect(_refresh_controller_help)
	_music_prefs.load(MUSIC_CONFIG)
	DirAccess.make_dir_recursive_absolute(MUSIC_DIR)
	add_child(_music)
	_music.finished.connect(_play_menu_track)
	_now_playing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_now_playing.add_theme_font_size_override("font_size", 13)
	_now_playing.add_theme_color_override("font_shadow_color", Color.BLACK)
	_now_playing.add_theme_constant_override("shadow_offset_x", 2)
	_now_playing.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_now_playing)
	_now_playing.hide()
	_now_playing.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_now_playing.offset_left = -324
	_now_playing.offset_right = -24
	_now_playing.offset_top = 10
	_now_playing.offset_bottom = 30
	_now_playing.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_now_playing.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _intro_shown:
		_finish_intro()
	else:
		_intro_shown = true
		_play_intro()

func _play_intro() -> void:
	current_screen = &"intro"
	_cover.hide()
	var backdrop := ColorRect.new()
	backdrop.color = Color.BLACK
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var logo := _texture_rect("StudioLogo", STUDIO_LOGO, center)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2.ONE * minf(get_viewport_rect().size.y * 0.62, 440.0)
	logo.modulate.a = 0.0
	var credit := Label.new()
	credit.name = "OpeningCredit"
	credit.text = "Criado por Julio Cafa"
	credit.add_theme_font_size_override("font_size", 34)
	credit.modulate.a = 0.0
	center.add_child(credit)
	var intro := create_tween()
	intro.tween_property(logo, "modulate:a", 1.0, 0.4)
	intro.tween_interval(0.65)
	intro.tween_property(logo, "modulate:a", 0.0, 0.4)
	intro.tween_callback(logo.hide)
	intro.tween_property(credit, "modulate:a", 1.0, 0.4)
	intro.tween_interval(0.65)
	intro.tween_property(credit, "modulate:a", 0.0, 0.4)
	intro.tween_callback(backdrop.queue_free)
	intro.tween_callback(_finish_intro)

func _finish_intro() -> void:
	current_screen = &"cover"
	_cover.show()
	_cover_play.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if current_screen == &"settings":
			_return_to_home()
			get_viewport().set_input_as_handled()
		elif current_screen in [&"sides", &"select", &"versus"]:
			_selection_view.back()
			get_viewport().set_input_as_handled()
		elif current_screen == &"copa" and _copa_view != null:
			_copa_view.back()
			get_viewport().set_input_as_handled()
		elif current_screen == &"clubs" and _clubs_view != null:
			_clubs_view.back()
			get_viewport().set_input_as_handled()

func _on_home_action_requested(action: StringName) -> void:
	if action == &"remote":
		_show_settings(4)
		return
	if action == &"credits":
		_show_settings(3)
		return
	if action in [&"settings", &"controls"]:
		_show_settings(int(action == &"controls"))
		return
	if action == &"germinare":
		if _germinare_view == null:
			_germinare_view = TRSGerminareView.new()
			_germinare_view.name = "GerminareSquadSelection"
			_germinare_view.return_requested.connect(_return_to_home)
			_germinare_view.match_requested.connect(_launch_germinare)
			add_child(_germinare_view)
		_home.hide()
		_germinare_view.show()
		current_screen = &"germinare"
		return
	if action == &"copa":
		if _copa_view == null:
			_copa_view = TRSCopaView.new()
			_copa_view.name = "CopaTournamentScreen"
			_copa_view.return_requested.connect(_return_to_home)
			add_child(_copa_view)
		_home.hide()
		_copa_view.show()
		current_screen = &"copa"
		return
	if action == &"custom":
		if _clubs_view == null:
			_clubs_view = TRSClubsView.new()
			_clubs_view.name = "ClubBrowserScreen"
			_clubs_view.return_requested.connect(_return_to_home)
			_clubs_view.catalog_changed.connect(_on_club_catalog_changed)
			add_child(_clubs_view)
		_home.hide()
		_clubs_view.show()
		current_screen = &"clubs"
		return
	if action not in [&"quick", &"multi", &"watch"]:
		return
	_selection_view.begin_flow(action)
	_sync_selection_state()

func _wire_menu_button(node: Node) -> void:
	if node is BaseButton and is_ancestor_of(node) and not node.pressed.is_connected(_play_menu_confirm):
		node.focus_entered.connect(_play_menu_focus.bind(node))
		node.mouse_entered.connect(_play_menu_focus.bind(node))
		node.pressed.connect(_play_menu_confirm)

func _play_menu_focus(button: BaseButton) -> void:
	if button.disabled or not button.is_visible_in_tree():
		return
	var now := Time.get_ticks_msec()
	if now - _last_focus_sound < 65 or (_menu_effect.playing and _menu_effect.stream == MENU_CONFIRM):
		return
	_last_focus_sound = now
	_menu_effect.stream = MENU_FOCUS
	_menu_effect.play()

func _play_menu_confirm() -> void:
	if not is_inside_tree():
		return
	_menu_effect.stream = MENU_CONFIRM
	_menu_effect.play()

func _play_menu_track() -> void:
	_now_playing.hide()
	if not _music_prefs.get_value("music", "enabled", true):
		return
	var candidates: Array[String] = []
	for folder in [PROJECT_MUSIC_DIR, MUSIC_DIR]:
		var files := ResourceLoader.list_directory(folder) if folder == PROJECT_MUSIC_DIR and OS.has_feature("exported_project") else DirAccess.get_files_at(folder)
		for file in files:
			if file.get_extension().to_lower() == "mp3":
				candidates.append(folder.path_join(file))
	if candidates.size() > 1:
		candidates.erase(_last_track)
	candidates.shuffle()
	for file in candidates:
		var stream := load(file) as AudioStreamMP3 if file.begins_with("res://") and OS.has_feature("exported_project") else AudioStreamMP3.load_from_file(file)
		if stream == null:
			continue
		_last_track = file
		_music.stream = stream
		_music.volume_db = linear_to_db(float(_music_prefs.get_value("music", "volume", 0.65)))
		_music.play()
		_now_playing.text = "NOW PLAYING  ·  " + file.get_file().get_basename()
		_now_playing.show()
		return

func _set_menu_music(enabled: bool) -> void:
	_music_prefs.set_value("music", "enabled", enabled)
	_music_prefs.save(MUSIC_CONFIG)
	_music.stream_paused = not enabled
	if enabled:
		if _music.playing:
			_now_playing.show()
		else:
			_play_menu_track()
	else:
		_now_playing.hide()

func _set_menu_volume(volume: float) -> void:
	_music_prefs.set_value("music", "volume", volume)
	_music_prefs.save(MUSIC_CONFIG)
	_music.volume_db = linear_to_db(volume)

func _refresh_controller_help(_device: int, _connected: bool) -> void:
	if current_screen == &"settings" and _settings_page == 2:
		_show_settings(2)

func _show_settings(page: int) -> void:
	_settings_page = page
	if _settings == null:
		_settings = PanelContainer.new()
		_settings.add_theme_stylebox_override("panel", _flat_style(BLACK, 0, BLACK, 0))
		add_child(_settings)
		_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var margin := MarginContainer.new()
		for edge in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + edge, 36)
		_settings.add_child(margin)
		_settings_body = VBoxContainer.new()
		_settings_body.add_theme_constant_override("separation", 14)
		margin.add_child(_settings_body)
	for child in _settings_body.get_children():
		_settings_body.remove_child(child)
		child.queue_free()
	var heading := Label.new()
	heading.text = ["CONFIGURAÇÕES", "CONFIGURAÇÕES  ›  CONTROLES", "CONFIGURAÇÕES  ›  CONTROLES  ›  COMEMORAÇÕES", "CRÉDITOS", "CONTROLE VIRTUAL"][page]
	heading.add_theme_color_override("font_color", GOLD)
	heading.add_theme_font_size_override("font_size", 26)
	_settings_body.add_child(heading)
	if page < 2:
		var next := _make_more_button("CONTROLES" if page == 0 else "COMEMORAÇÕES", false, &"")
		next.pressed.disconnect(_emit_home_action.bind(&""))
		next.custom_minimum_size.y = 40
		_settings_body.add_child(next)
		next.pressed.connect(_show_settings.bind(page + 1))
		if page == 1:
			var shooting := Label.new()
			shooting.text = "FINALIZAÇÃO E FINTAS\n\nXbox  /  PlayStation\nChute: B  /  ○\nColocado: RB + B  /  R1 + ○\nCobertura: LB + B  /  L1 + ○\nPotente: LB + RB + B  /  L1 + R1 + ○\nChute de efeito: LT + B  /  L2 + ○\nRasteiro: pressione chute novamente depois de carregar (exceto cobertura)\nFinta de chute: B → A  /  ○ → ✕ antes do contato\nDribles: toque no analógico direito"
			shooting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_settings_body.add_child(shooting)
		if page == 0:
			var toggle := CheckButton.new()
			toggle.text = "Música nos menus"
			toggle.button_pressed = _music_prefs.get_value("music", "enabled", true)
			toggle.toggled.connect(_set_menu_music)
			_settings_body.add_child(toggle)
			var volume_label := Label.new()
			volume_label.text = "Volume da música"
			_settings_body.add_child(volume_label)
			var volume := HSlider.new()
			volume.max_value = 1.0
			volume.step = 0.05
			volume.value = _music_prefs.get_value("music", "volume", 0.65)
			volume.value_changed.connect(_set_menu_volume)
			_settings_body.add_child(volume)
	elif page == 2:
		var labels := Label.new()
		labels.text = "Escolha nos quatro segundos após o gol.\n\nTeclado 1\nShift + J / K / L / I: Griddy / SIUUU / Braços abertos / Joelhos\nQ + J / K: Silêncio / Soco no ar · Enter: pular\n\nTeclado 2\nNum 0 + Num 1 / 2 / 3 / 5: Griddy / SIUUU / Braços abertos / Joelhos\nNum 8 + Num 1 / 2: Silêncio / Soco no ar · Num Enter: pular"
		for device in Input.get_connected_joypads():
			var device_name := Input.get_joy_name(device)
			var ps := "playstation" in device_name.to_lower() or "dualshock" in device_name.to_lower() or "dualsense" in device_name.to_lower()
			var keys := ["R2", "R1", "✕", "○", "□", "△", "Options"] if ps else ["RT", "RB", "A", "B", "X", "Y", "Menu"]
			labels.text += "\n\n%s\n%s + %s / %s / %s / %s: Griddy / SIUUU / Braços abertos / Joelhos\n%s + %s / %s: Silêncio / Soco no ar · %s: pular" % [device_name, keys[0], keys[2], keys[3], keys[4], keys[5], keys[1], keys[2], keys[3], keys[6]]
		_settings_body.add_child(labels)
	elif page == 4:
		var connect_button := Button.new()
		connect_button.text = "Criar sessão local"
		_settings_body.add_child(connect_button)
		connect_button.pressed.connect(_mobile.connect_local)
		var instructions := Label.new()
		instructions.text = "Inicie o servidor trs-mobile-device-management na porta 8080.\nNo celular, abra o endereço indicado e digite o PIN."
		_settings_body.add_child(instructions)
		var pairing := Label.new()
		pairing.name = "PairingStatus"
		_settings_body.add_child(pairing)
		var requests := VBoxContainer.new()
		requests.name = "PairingRequests"
		_settings_body.add_child(requests)
		_refresh_phone_panel()
	else:
		var credits := Label.new()
		credits.text = "Traficas Revolutionary Soccer 26\n\nCriação, conceito e design: Julio Menezes (Julio Cafa)\nNATA Games Studio\n\nJogo original: projeto MATCHDAY\nVersão nativa: Godot\nEfeitos de interface: Kenney (CC0)"
		_settings_body.add_child(credits)
	var back := _make_more_button("← VOLTAR", false, &"")
	back.pressed.disconnect(_emit_home_action.bind(&""))
	back.custom_minimum_size.y = 40
	_settings_body.add_child(back)
	if page == 1 or page == 2:
		back.pressed.connect(_show_settings.bind(page - 1))
	else:
		back.pressed.connect(_return_to_home)
	_home.hide()
	_settings.show()
	current_screen = &"settings"
	(_settings_body.get_child(1) as Control if page < 2 else back).grab_focus()

func _on_selection_screen_changed(screen: StringName) -> void:
	_cover.hide()
	_home.hide()
	_selection_view.show()
	current_screen = screen
	_sync_selection_state()

func _sync_selection_state() -> void:
	if _selection_view == null:
		return
	flow_kind = _selection_view.flow_kind
	mode_id = _selection_view.mode_id
	human_side = _selection_view.human_side
	home_club_id = _selection_view.home_club_id
	away_club_id = _selection_view.away_club_id

func _on_club_catalog_changed() -> void:
	if _selection_view != null:
		_selection_view.refresh_catalog()
	if _germinare_view != null:
		_germinare_view.refresh_catalog()
	if _copa_view != null:
		_copa_view.refresh_catalog()

func _return_to_home() -> void:
	if _settings != null:
		_settings.hide()
	_selection_view.hide()
	if current_screen == &"sides" and _selection_view.flow_kind == &"germinare" and _germinare_view != null:
		_germinare_view.show()
		current_screen = &"germinare"
		return
	if _germinare_view != null:
		_germinare_view.hide()
	if _copa_view != null:
		_copa_view.hide()
	if _clubs_view != null:
		_clubs_view.hide()
	_home.show()
	current_screen = &"home"
	if not _home_buttons.is_empty():
		_home_buttons[0].grab_focus()


func _launch_match(home_id: String, away_id: String, mode: String, human_assignments: Array[Dictionary], minutes: float, difficulty: String) -> void:
	var match_view := MATCH_SCENE.instantiate() as TRSMatchView
	match_view.configure_launch(home_id, away_id, mode, human_assignments, minutes, difficulty)
	var error := get_tree().change_scene_to_node(match_view)
	if error != OK:
		match_view.free()
		push_error("Unable to open the TRS match scene: %s" % error_string(error))

func _launch_germinare(home: Dictionary, away: Dictionary, settings: Dictionary) -> void:
	_germinare_view.hide()
	_selection_view.begin_germinare_flow(home, away, settings)
	_sync_selection_state()


func _launch_germinare_match(home: Dictionary, away: Dictionary, human_assignments: Array[Dictionary], settings: Dictionary) -> void:
	var match_view := MATCH_SCENE.instantiate() as TRSMatchView
	match_view.configure_germinare_launch(home, away, settings, human_assignments)
	var error := get_tree().change_scene_to_node(match_view)
	if error != OK:
		match_view.free()
		push_error("Unable to open the Germinare match scene: %s" % error_string(error))


func _refresh_phone_panel() -> void:
	var pairing := _settings_body.get_node("PairingStatus") as Label
	var session: Dictionary = _mobile.session
	var urls: Array = session.get("urls", [])
	pairing.text = "%s\n%s" % [_mobile.status, "" if session.is_empty() else "PIN: %s   ·   %s" % [session.pin, urls[0] if not urls.is_empty() else "Abra /controller/ no endereço do servidor"]]
	var requests := _settings_body.get_node("PairingRequests") as VBoxContainer
	var snapshot := str(_mobile.controllers)
	if requests.get_meta("snapshot", "") == snapshot:
		return
	requests.set_meta("snapshot", snapshot)
	for child in requests.get_children():
		requests.remove_child(child)
		child.queue_free()
	for id in _mobile.controllers:
		var phone: Dictionary = _mobile.controllers[id]
		var button := Button.new()
		button.text = "%s — %s" % [phone.name, "Autorizar" if phone.state == "pending" else "Desconectar"]
		requests.add_child(button)
		button.pressed.connect(_mobile.send.bind({"t": "approve" if phone.state == "pending" else "kick", "cid": id}))

func _process(delta: float) -> void:
	if current_screen == &"settings" and _settings_page == 4:
		_refresh_phone_panel()
	if current_screen != &"home":
		return
	_pose_elapsed += delta
	if _pose_transition > 0.0:
		_pose_transition = maxf(0.0, _pose_transition - delta)
		var blend := 1.0 - _pose_transition / 1.3
		_pose_nodes[_pose_index].modulate.a = blend
		var previous := (_pose_index + POSE_TEXTURES.size() - 1) % POSE_TEXTURES.size()
		_pose_nodes[previous].modulate.a = 1.0 - blend
		if _pose_transition == 0.0:
			_pose_nodes[previous].hide()
			_pose_nodes[previous].modulate.a = 0.0
	if _pose_elapsed >= 7.4:
		_pose_elapsed -= 7.4
		_advance_pose()

func _build_cover() -> void:
	_cover = Control.new()
	_cover.name = "Cover"
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	var background := _texture_rect("CoverBackground", COVER_IMAGE, _cover)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var vignette := ColorRect.new()
	vignette.name = "CoverVignette"
	vignette.color = Color(0, 0, 0, 0.12)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(vignette)
	_cover_play = Button.new()
	_cover_play.name = "CoverPlay"
	_cover_play.text = "JOGAR"
	_cover_play.focus_mode = Control.FOCUS_ALL
	_cover_play.add_theme_font_size_override("font_size", 28)
	_cover_play.add_theme_color_override("font_color", WHITE)
	_cover_play.add_theme_color_override("font_hover_color", WHITE)
	_cover_play.add_theme_color_override("font_focus_color", WHITE)
	_cover_play.add_theme_stylebox_override("normal", _flat_style(RED_DARK, 8, RED, 12))
	_cover_play.add_theme_stylebox_override("hover", _flat_style(RED, 8, RED, 18))
	_cover_play.add_theme_stylebox_override("focus", _flat_style(RED, 8, GOLD, 2))
	_cover_play.add_theme_stylebox_override("pressed", _flat_style(RED_DARK, 8, RED, 8))
	_cover_play.pressed.connect(_open_home)
	_cover.add_child(_cover_play)
	var prompt := Label.new()
	prompt.name = "CoverPrompt"
	prompt.text = "PRESSIONE ENTER OU  A  NO CONTROLE"
	prompt.add_theme_font_size_override("font_size", 12)
	prompt.add_theme_color_override("font_color", Color(1, 1, 1, 0.68))
	_cover.add_child(prompt)
	prompt.set_meta("cover_prompt", true)
	var ball := _texture_rect("CoverGoldenBall", GOLD_BALL, _cover)
	ball.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	var cup := _texture_rect("CoverCupTrophy", CUP_TROPHY, _cover)
	cup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cup.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	var version := Label.new()
	version.name = "CoverVersion"
	version.text = "v0.7 · MATCHDAY ENGINE"
	version.add_theme_font_size_override("font_size", 10)
	version.add_theme_color_override("font_color", Color(1, 1, 1, 0.38))
	_cover.add_child(version)
	_cover.set_meta("prompt", prompt)
	_cover.set_meta("ball", ball)
	_cover.set_meta("cup", cup)
	_cover.set_meta("version", version)

func _build_home() -> void:
	_home = Control.new()
	_home.name = "Home"
	_home.visible = false
	_home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_home)
	var background := _texture_rect("MenuBackground", MENU_BACKGROUND, _home)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.31, 0.64, 1.0])
	gradient.colors = PackedColorArray([
		Color(0, 0, 0, 0.90), Color(0, 0, 0, 0.72),
		Color(0, 0, 0, 0.24), Color(0, 0, 0, 0.56),
	])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_to = Vector2.RIGHT
	var shade := _texture_rect("MenuShade", gradient_texture, _home)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var logo := _texture_rect("GameLogo", GAME_LOGO, _home)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	for index: int in POSE_TEXTURES.size():
		var pose := _texture_rect("FeaturedPose%d" % (index + 1), POSE_TEXTURES[index], _home)
		pose.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pose.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		pose.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pose.modulate.a = 1.0 if index == 0 else 0.0
		pose.visible = index == 0
		_pose_nodes.append(pose)
	var navigation := Control.new()
	navigation.name = "HomeNavigation"
	_home.add_child(navigation)
	for index: int in MAIN_OPTIONS.size():
		var option: Array = MAIN_OPTIONS[index]
		var button := _make_main_button(index, str(option[1]), str(option[2]), StringName(option[0]))
		navigation.add_child(button)
		_home_buttons.append(button)
	var more := Control.new()
	more.name = "HomeMoreNavigation"
	_home.add_child(more)
	for index: int in MORE_OPTIONS.size():
		var option: Array = MORE_OPTIONS[index]
		var button := _make_more_button(str(option[1]), bool(option[2]), StringName(option[0]))
		more.add_child(button)
		_home_buttons.append(button)
	var hint := Label.new()
	hint.name = "HomeHint"
	hint.text = "↑ ↓ NAVEGAR · ENTER CONFIRMAR · ESC VOLTAR"
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.64))
	_home.add_child(hint)
	var devices := Label.new()
	devices.name = "HomeDevices"
	devices.text = "⌨  TECLADO"
	devices.add_theme_font_size_override("font_size", 10)
	devices.add_theme_color_override("font_color", WHITE)
	_home.add_child(devices)
	_layout()

func _make_main_button(index: int, title: String, subtitle: String, action: StringName) -> Button:
	var button := Button.new()
	button.name = "HomeOption_%02d" % (index + 1)
	button.text = ""
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_stylebox_override("normal", _flat_style(Color(0.05, 0.05, 0.05, 0.88), 0, Color.TRANSPARENT, 0))
	button.add_theme_stylebox_override("hover", _flat_style(GOLD, 0, GOLD, 0))
	button.add_theme_stylebox_override("focus", _flat_style(GOLD, 0, GOLD, 0))
	button.add_theme_stylebox_override("pressed", _flat_style(Color("#ca8d14"), 0, GOLD, 0))
	var stripes := DiagonalStripes.new()
	stripes.name = "SelectionStripes"
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(stripes)
	var number := Label.new()
	number.name = "OptionNumber"
	number.text = "%02d" % (index + 1)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", 15)
	number.add_theme_color_override("font_color", Color(1, 1, 1, 0.66))
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(number)
	var title_label := Label.new()
	title_label.name = "OptionTitle"
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", WHITE)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title_label)
	var subtitle_label := Label.new()
	subtitle_label.name = "OptionSubtitle"
	subtitle_label.text = subtitle.to_upper()
	subtitle_label.add_theme_font_size_override("font_size", 9)
	subtitle_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.68))
	subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(subtitle_label)
	button.set_meta("action", action)
	button.pressed.connect(_emit_home_action.bind(action))
	button.focus_entered.connect(_set_main_highlight.bind(button, true))
	button.focus_exited.connect(_set_main_highlight.bind(button, false))
	button.mouse_entered.connect(_set_main_highlight.bind(button, true))
	button.mouse_exited.connect(_on_main_mouse_exited.bind(button))
	return button

func _make_more_button(title: String, soon: bool, action: StringName) -> Button:
	var button := Button.new()
	button.name = "HomeMore_%s" % String(action)
	button.text = title + ("   EM BREVE" if soon else "")
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62) if soon else Color(0.87, 0.87, 0.87))
	button.add_theme_color_override("font_hover_color", BLACK)
	button.add_theme_color_override("font_focus_color", BLACK)
	button.add_theme_stylebox_override("normal", _flat_style(Color(0.05, 0.05, 0.05, 0.82), 3, Color(1, 1, 1, 0.12), 1))
	button.add_theme_stylebox_override("hover", _flat_style(GOLD, 3, GOLD, 1))
	button.add_theme_stylebox_override("focus", _flat_style(GOLD, 3, GOLD, 1))
	button.pressed.connect(_emit_home_action.bind(action))
	return button

func _layout() -> void:
	if _cover == null or _home == null:
		return
	var viewport_size := get_viewport_rect().size
	var scale := minf(1.0, minf(viewport_size.x / 720.0, viewport_size.y / 640.0))
	_cover_play.position = Vector2(viewport_size.x * (0.20 if viewport_size.x > 720.0 else 0.08), viewport_size.y * 0.58)
	_cover_play.size = Vector2(300.0 * scale, 76.0 * scale)
	var prompt := _cover.get_meta("prompt") as Label
	prompt.position = _cover_play.position + Vector2(0, _cover_play.size.y + 12.0 * scale)
	prompt.size = Vector2(420.0 * scale, 24.0 * scale)
	var ball := _cover.get_meta("ball") as TextureRect
	ball.position = Vector2(viewport_size.x * 0.22, viewport_size.y - 116.0 * scale)
	ball.size = Vector2(90.0 * scale, 100.0 * scale)
	var cup := _cover.get_meta("cup") as TextureRect
	cup.position = Vector2(ball.position.x + 102.0 * scale, viewport_size.y - 126.0 * scale)
	cup.size = Vector2(100.0 * scale, 110.0 * scale)
	var version := _cover.get_meta("version") as Label
	version.position = Vector2(viewport_size.x - 230.0 * scale, viewport_size.y - 30.0 * scale)
	version.size = Vector2(220.0 * scale, 18.0 * scale)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var menu_width := minf(viewport_size.x * 0.36, 420.0 * scale)
	var left := maxf(16.0 * scale, minf(viewport_size.x * 0.04, 72.0 * scale))
	var nav_top := maxf(100.0 * scale, minf(viewport_size.y * 0.24, viewport_size.y - 530.0 * scale))
	var logo := _home.get_node("GameLogo") as TextureRect
	logo.position = Vector2(left, 22.0 * scale)
	logo.size = Vector2(minf(viewport_size.x * 0.36, 420.0 * scale), nav_top - 30.0 * scale)
	var background_pose_width := minf(viewport_size.x * 0.57, 860.0 * scale)
	for pose: TextureRect in _pose_nodes:
		pose.position = Vector2(viewport_size.x - background_pose_width - viewport_size.x * 0.03, viewport_size.y * 0.03)
		pose.size = Vector2(background_pose_width, viewport_size.y * 0.97)
	# The full-rect source gradient supplies the original horizontal menu vignette.
	var navigation := _home.get_node("HomeNavigation") as Control
	navigation.position = Vector2(left, nav_top)
	navigation.size = Vector2(menu_width, 6.0 * 57.0 + 5.0 * 7.0)
	for index: int in MAIN_OPTIONS.size():
		var button := navigation.get_child(index) as Button
		button.position = Vector2.ZERO if index == 0 else Vector2(0, index * 64.0 * scale)
		button.size = Vector2(menu_width, 57.0 * scale)
		button.get_node("SelectionStripes").position = Vector2.ZERO
		button.get_node("SelectionStripes").size = Vector2(52.0 * scale, 57.0 * scale)
		var number := button.get_node("OptionNumber") as Label
		number.position = Vector2(53.0 * scale, 0)
		number.size = Vector2(40.0 * scale, 57.0 * scale)
		var title := button.get_node("OptionTitle") as Label
		title.position = Vector2(101.0 * scale, 8.0 * scale)
		title.size = Vector2(menu_width - 112.0 * scale, 27.0 * scale)
		var subtitle := button.get_node("OptionSubtitle") as Label
		subtitle.position = Vector2(101.0 * scale, 34.0 * scale)
		subtitle.size = Vector2(menu_width - 112.0 * scale, 16.0 * scale)
	var more := _home.get_node("HomeMoreNavigation") as Control
	more.position = Vector2(left, nav_top + 6.0 * 64.0 * scale + 5.0 * scale)
	more.size = Vector2(menu_width, 102.0 * scale)
	var column_width := (menu_width - 8.0 * scale) * 0.5
	for index: int in more.get_child_count():
		var button := more.get_child(index) as Button
		button.position = Vector2((index % 2) * (column_width + 8.0 * scale), floorf(index / 2.0) * 34.0 * scale)
		button.size = Vector2(column_width, 30.0 * scale)
	var hint := _home.get_node("HomeHint") as Label
	hint.position = Vector2(left, viewport_size.y - 28.0 * scale)
	hint.size = Vector2(menu_width + 100.0 * scale, 18.0 * scale)
	var devices := _home.get_node("HomeDevices") as Label
	devices.position = Vector2(viewport_size.x - 130.0 * scale, viewport_size.y - 30.0 * scale)
	devices.size = Vector2(112.0 * scale, 20.0 * scale)
	devices.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _texture_rect(node_name: String, texture: Texture2D, parent: Control) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

func _flat_style(color: Color, radius: int, border: Color, shadow: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0.0 else 0)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = shadow
	style.shadow_offset = Vector2(0, 4)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _open_home() -> void:
	_cover.hide()
	_home.show()
	current_screen = &"home"
	_play_menu_track()
	_home_buttons[0].grab_focus()

func _advance_pose() -> void:
	var previous := _pose_index
	_pose_index = (_pose_index + 1) % _pose_nodes.size()
	_pose_nodes[_pose_index].show()
	_pose_nodes[_pose_index].modulate.a = 0.0
	_pose_transition = 1.3
	_pose_nodes[previous].modulate.a = 1.0

func _set_main_highlight(button: Button, active: bool) -> void:
	var number := button.get_node("OptionNumber") as Label
	var title := button.get_node("OptionTitle") as Label
	var subtitle := button.get_node("OptionSubtitle") as Label
	number.add_theme_color_override("font_color", Color("#15110a") if active else Color(1, 1, 1, 0.66))
	title.add_theme_color_override("font_color", Color("#15110a") if active else WHITE)
	subtitle.add_theme_color_override("font_color", Color(0.1, 0.08, 0.02, 0.72) if active else Color(1, 1, 1, 0.68))
	(button.get_node("SelectionStripes") as DiagonalStripes).set_highlighted(active)

func _on_main_mouse_exited(button: Button) -> void:
	_set_main_highlight(button, button.has_focus())

func _emit_home_action(action: StringName) -> void:
	home_action_requested.emit(action)
