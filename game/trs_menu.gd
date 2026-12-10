extends Control
class_name TRSMenu

signal home_action_requested(action: StringName)

const COVER_IMAGE := preload("res://assets/branding/TRS26_FOTO.webp")
const MENU_BACKGROUND := preload("res://assets/branding/menu_fundo.webp")
const GAME_LOGO := preload("res://assets/branding/logo.webp")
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
	_build_cover()
	_build_home()
	resized.connect(_layout)
	_layout()
	_cover_play.grab_focus()

func _process(delta: float) -> void:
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
	var scale := minf(1.0, viewport_size.x / 720.0)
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
	var nav_top := clampf(viewport_size.y * 0.31, 144.0 * scale, 272.0 * scale)
	var logo := _home.get_node("GameLogo") as TextureRect
	logo.position = Vector2(left, 22.0 * scale)
	logo.size = Vector2(minf(viewport_size.x * 0.34, 360.0 * scale), 220.0 * scale)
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
	var more_widths: Array[float] = [165, 170, 192, 124, 165, 90]
	var more_positions: Array[Vector2] = [Vector2(0, 0), Vector2(171, 0), Vector2(0, 34), Vector2(198, 34), Vector2(0, 68), Vector2(171, 68)]
	for index: int in more.get_child_count():
		var button := more.get_child(index) as Button
		button.position = more_positions[index] * scale
		button.size = Vector2(more_widths[index] * scale, 30.0 * scale)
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
