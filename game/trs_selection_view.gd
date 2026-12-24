extends Control
class_name TRSSelectionView

signal screen_changed(screen: StringName)
signal state_changed
signal return_to_home
signal teams_confirmed(home_id: String, away_id: String, mode_id: String, human_assignments: Array[Dictionary], minutes: float, difficulty: String)
signal germinare_teams_confirmed(home: Dictionary, away: Dictionary, human_assignments: Array[Dictionary], settings: Dictionary)

const PANEL := Color("#141416")
const PANEL_LIGHT := Color("#232327")
const GOLD := Color("#f3c928")
const RED := Color("#e63946")
const WHITE := Color("#f3f3f3")
const GAME_LOGO := preload("res://assets/branding/game_logo.png")
const HOME_DEFAULT := "br-flamengo"
const AWAY_DEFAULT := "br-palmeiras"

var flow_kind: StringName = &"quick"
var mode_id: String = "pro"
var human_side: String = "home"
var match_minutes := 10.0
var match_difficulty := "pro"
var watch_mode := "play"
var home_club_id: String = HOME_DEFAULT
var away_club_id: String = AWAY_DEFAULT
var selected_side: StringName = &"home"
var current_screen: StringName = &""
var country_filter: String = "BR"
var league_filter: String = "br-a"
var search_query: String = ""
var _germinare_home: Dictionary = {}
var _germinare_away: Dictionary = {}
var _germinare_settings: Dictionary = {}

var _catalog: Dictionary = {}
var _clubs: Array[Dictionary] = []
var _countries: Array[Dictionary] = []
var _leagues: Array[Dictionary] = []
var _devices: Array[Dictionary] = []
var _device_sides: Dictionary = {}
var _sides_page: Control
var _select_page: Control
var _home_cards: VBoxContainer
var _neutral_cards: VBoxContainer
var _away_cards: VBoxContainer
var _device_message: Label
var _country_chips: FlowContainer
var _league_chips: FlowContainer
var _club_tiles: GridContainer
var _team_cards: HBoxContainer
var _side_home_button: Button
var _side_away_button: Button
var _versus_page: Control
var _versus_viewport: SubViewport
var _versus_preview: TRSMatchView
var _versus_home_badge: ClubBadge
var _versus_away_badge: ClubBadge
var _versus_home_lineup: VBoxContainer
var _versus_away_lineup: VBoxContainer
var _minutes_option: OptionButton
var _difficulty_option: OptionButton
var _watch_option: OptionButton
var _versus_options_panel: PanelContainer
var _versus_play: Button
var _search: LineEdit

class ClubBadge extends Control:
	var primary: Color = Color.WHITE
	var secondary: Color = Color.BLACK
	var abbreviation: String = ""

	func _draw() -> void:
		var shield := PackedVector2Array([
			Vector2(size.x * 0.5, 2.0), Vector2(size.x - 4.0, size.y * 0.14),
			Vector2(size.x - 7.0, size.y * 0.65), Vector2(size.x * 0.5, size.y - 3.0),
			Vector2(7.0, size.y * 0.65), Vector2(4.0, size.y * 0.14)
		])
		draw_colored_polygon(shield, primary)
		draw_colored_polygon(PackedVector2Array([
			Vector2(size.x * 0.5, 2.0), Vector2(size.x - 4.0, size.y * 0.14),
			Vector2(size.x - 7.0, size.y * 0.65), Vector2(size.x * 0.5, size.y * 0.82)
		]), secondary)
		var outline := shield.duplicate()
		outline.append(shield[0])
		draw_polyline(outline, Color("#0b1622"), maxf(1.0, size.x * 0.035), true)
		var inset := PackedVector2Array([
			Vector2(size.x * 0.5, size.y * 0.12), Vector2(size.x * 0.84, size.y * 0.21),
			Vector2(size.x * 0.81, size.y * 0.62), Vector2(size.x * 0.5, size.y * 0.84),
			Vector2(size.x * 0.19, size.y * 0.62), Vector2(size.x * 0.16, size.y * 0.21)
		])
		inset.append(inset[0])
		draw_polyline(inset, Color(1, 1, 1, 0.42), maxf(1.0, size.x * 0.025), true)
		var ink := Color("#111111") if primary.get_luminance() > 0.55 else Color("#f3f3f3")
		draw_string(get_theme_default_font(), Vector2(0, size.y * 0.63), abbreviation, HORIZONTAL_ALIGNMENT_CENTER, size.x, maxi(8, roundi(size.x * 0.30)), ink)
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh_catalog()
	_build_sides()
	_build_versus()
	_build_select()
	hide()

func refresh_catalog() -> void:
	_catalog = TRSClubStore.new().apply_to_catalog(TRSData.new().load_catalog())
	_clubs = _catalog.get("clubs", [])
	_countries = _unique_rows(_catalog.get("countries", []), "id")
	_leagues = _unique_rows(_catalog.get("leagues", []), "id")
	if _select_page != null and current_screen == &"select":
		_render_select()

func begin_flow(kind: StringName) -> void:
	flow_kind = kind
	mode_id = "pro"
	human_side = ""
	if kind == &"watch":
		_show_select()
	else:
		_show_sides()

func begin_germinare_flow(home: Dictionary, away: Dictionary, settings: Dictionary) -> void:
	flow_kind = &"germinare"
	mode_id = "germinare"
	_germinare_home = home.duplicate(true)
	_germinare_away = away.duplicate(true)
	_germinare_settings = settings.duplicate(true)
	_show_sides()

var _quick_picker: VBoxContainer
@onready var _mobile = get_node("/root/TRSMobile")
var _browse_clubs := false
var _picker_axes := {}

func _quick_picker_input(event: InputEvent) -> bool:
	if _browse_clubs:
		return false
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var key := Vector2i(event.device, event.axis)
		var direction := int(signf(event.axis_value)) if absf(event.axis_value) >= 0.55 else 0
		var previous: int = _picker_axes.get(key, 0)
		_picker_axes[key] = direction
		if direction != 0 and direction != previous:
			if event.axis == JOY_AXIS_LEFT_X:
				_cycle_quick_club(direction)
			else:
				_quick_side(&"home" if direction < 0 else &"away")
		return true
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		_cycle_quick_club(1 if event.is_action_pressed("ui_right", true) else -1)
		return true
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_quick_side(&"home" if event.is_action_pressed("ui_up") else &"away")
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y:
		_open_club_search()
		return true
	return false

func _quick_side(side: StringName) -> void:
	selected_side = side
	_refresh_quick_picker()

func _cycle_quick_club(direction: int) -> void:
	var current := home_club_id if selected_side == &"home" else away_club_id
	var other := away_club_id if selected_side == &"home" else home_club_id
	var count := _clubs.size()
	for i in count:
		if str(_clubs[i].id) != current:
			continue
		for offset in range(1, count):
			var candidate := str(_clubs[posmod(i + offset * direction, count)].id)
			if candidate != other:
				if selected_side == &"home":
					home_club_id = candidate
				else:
					away_club_id = candidate
				_refresh_quick_picker()
				return

func _quick_confirm() -> void:
	if selected_side == &"home":
		_quick_side(&"away")
	else:
		_confirm_teams()

func _refresh_quick_picker() -> void:
	_render_team_cards()
	var confirm := _select_page.get_node("SelectContinue") as Button
	confirm.text = "FIXAR MANDANTE →" if selected_side == &"home" else "CONFIRMAR CLUBES →"
	(_quick_picker.get_node("PickerHint") as Label).text = "Escolhendo: %s   ·   ← → Trocar clube   ·   ↑ ↓ Trocar lado   ·   A / ✕ Confirmar" % ("mandante" if selected_side == &"home" else "visitante")
	state_changed.emit()

func _input(event: InputEvent) -> void:
	if current_screen == &"select" and flow_kind == &"quick" and _quick_picker_input(event):
		get_viewport().set_input_as_handled()
		return
	if current_screen != &"sides":
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		var pad_id := "pad-%d" % event.device
		if _device_sides.has(pad_id):
			_move_device(pad_id, -1 if event.button_index == JOY_BUTTON_DPAD_LEFT else 1)
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var device_id := ""
	var direction := 0
	if key_event.physical_keycode == KEY_A:
		device_id = "keyboard-1"
		direction = -1
	elif key_event.physical_keycode == KEY_D:
		device_id = "keyboard-1"
		direction = 1
	elif key_event.keycode == KEY_LEFT:
		device_id = "keyboard-2"
		direction = -1
	elif key_event.keycode == KEY_RIGHT:
		device_id = "keyboard-2"
		direction = 1
	if not device_id.is_empty() and _device_sides.has(device_id):
		_move_device(device_id, direction)
		get_viewport().set_input_as_handled()


func back() -> void:
	if current_screen == &"select" and flow_kind != &"watch":
		_set_screen(&"sides")
		(_sides_page.get_node("SidesContinue") as Button).grab_focus()
	elif current_screen == &"sides" or current_screen == &"select":
		return_to_home.emit()
	elif current_screen == &"versus":
		_set_screen(&"select")
		(_select_page.get_node("SelectContinue") as Button).grab_focus()

func _build_sides() -> void:
	_sides_page = Control.new()
	_sides_page.name = "SidesScreen"
	_sides_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sides_page)
	var bg := _background(_sides_page)
	bg.color = Color("#090909")
	var header := _label(_sides_page, "SidesKicker", "", 15, GOLD)
	header.position = Vector2(48, 32)
	header.size = Vector2(520, 30)
	var title := _label(_sides_page, "SidesTitle", "ESCOLHA OS LADOS", 40, WHITE)
	title.position = Vector2(48, 66)
	title.size = Vector2(620, 54)
	var hint := _label(_sides_page, "SidesHint", "Cada dispositivo move o próprio cartão. Lado sem humano = IA.", 16, Color("#b0b0b6"))
	hint.position = Vector2(48, 126)
	hint.size = Vector2(850, 28)
	var columns := GridContainer.new()
	columns.name = "SidesColumns"
	columns.columns = 3
	columns.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	columns.offset_left = 48
	columns.offset_top = 190
	columns.offset_right = -48
	columns.add_theme_constant_override("h_separation", 14)
	columns.add_theme_constant_override("v_separation", 14)
	_sides_page.add_child(columns)
	_home_cards = _side_column(columns, "home", "MANDANTE", Color("#2a0b0e"))
	_neutral_cards = _side_column(columns, "neutral", "NEUTRO", PANEL)
	_away_cards = _side_column(columns, "away", "VISITANTE", Color("#0b1220"))
	_device_message = _label(_sides_page, "SidesMessage", "", 13, Color("#b0b0b6"))
	_device_message.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var back_button := _button(_sides_page, "SidesBack", "← VOLTAR")
	back_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var continue_button := _button(_sides_page, "SidesContinue", "CONTINUAR ➜", true)
	continue_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	back_button.pressed.connect(func() -> void: return_to_home.emit())
	continue_button.pressed.connect(_continue_sides)
	_sides_page.resized.connect(_layout_sides)
	_layout_sides()

func _layout_sides() -> void:
	var viewport := get_viewport_rect().size
	var compact := viewport.x <= 900.0
	var columns := _sides_page.get_node("SidesColumns") as GridContainer
	columns.columns = 1 if compact else 3
	var column_height := 140.0 if compact else 340.0
	for panel: Control in columns.get_children():
		panel.custom_minimum_size.y = column_height
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rows := 3 if compact else 1
	var board_bottom := 190.0 + rows * column_height + (rows - 1) * 14.0
	columns.offset_bottom = board_bottom
	_device_message.offset_left = 48
	_device_message.offset_top = board_bottom + 14.0
	_device_message.offset_right = -380
	_device_message.offset_bottom = board_bottom + 44.0
	var back_button := _sides_page.get_node("SidesBack") as Control
	back_button.offset_left = -364
	back_button.offset_top = board_bottom + 4.0
	back_button.offset_right = -214
	back_button.offset_bottom = board_bottom + 50.0
	var continue_button := _sides_page.get_node("SidesContinue") as Control
	continue_button.offset_left = -190
	continue_button.offset_top = board_bottom + 4.0
	continue_button.offset_right = -24
	continue_button.offset_bottom = board_bottom + 50.0


func _side_column(parent: GridContainer, key: String, title: String, color: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = "SidesColumn_" + key
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(1, 1, 1, 0.10)
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)
	var label := _label(body, "SidesColumnTitle_" + key, title, 22, WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = 34
	var cards := VBoxContainer.new()
	cards.name = "SideCards_" + key
	cards.add_theme_constant_override("separation", 8)
	body.add_child(cards)
	return cards

func _show_sides() -> void:
	_devices.clear()
	_device_sides.clear()
	var pads: Array[int] = Input.get_connected_joypads()
	for pad_id: int in pads:
		_devices.append({"id": "pad-%d" % pad_id, "label": "CONTROLE %d" % (pad_id + 1), "icon": "🎮"})
	for id in _mobile.controllers:
		var phone: Dictionary = _mobile.controllers[id]
		if phone.state == "connected":
			_devices.append({"id": "phone-" + id, "label": phone.name, "icon": "📱"})
	_devices.append({"id": "keyboard-1", "label": "TECLADO", "icon": "⌨"})
	_devices.append({"id": "keyboard-2", "label": "TECLADO 2 (SETAS)", "icon": "⌨"})
	for device: Dictionary in _devices:
		_device_sides[str(device["id"])] = 0
	var ranked := _devices.duplicate()
	if flow_kind == &"multi":
		ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return not str(a["id"]).begins_with("keyboard-") and str(b["id"]).begins_with("keyboard-")
		)
		if ranked.size() > 0:
			_device_sides[str(ranked[0]["id"])] = -1
		if ranked.size() > 1:
			_device_sides[str(ranked[1]["id"])] = 1
	else:
		var first_id := str(ranked[0]["id"]) if not ranked.is_empty() else "keyboard-1"
		_device_sides[first_id] = -1
	_set_screen(&"sides")
	_render_sides()
	(_sides_page.get_node("SidesKicker") as Label).text = "MODO GERMINARE" if flow_kind == &"germinare" else "MULTIPLAYER LOCAL" if flow_kind == &"multi" else "PARTIDA RÁPIDA"
	(_sides_page.get_node("SidesContinue") as Button).grab_focus()

func _render_sides() -> void:
	for column: VBoxContainer in [_home_cards, _neutral_cards, _away_cards]:
		for child: Node in column.get_children():
			column.remove_child(child)
			child.queue_free()
	for device: Dictionary in _devices:
		var device_id := str(device["id"])
		var side := int(_device_sides.get(device_id, 0))
		var destination := _home_cards if side < 0 else _away_cards if side > 0 else _neutral_cards
		var card := HBoxContainer.new()
		card.name = "DeviceCard_" + device_id
		card.custom_minimum_size.y = 64
		card.add_theme_constant_override("separation", 6)
		destination.add_child(card)
		var left := _button(card, "SideMove_%s_Left" % device_id, "◀")
		left.custom_minimum_size = Vector2(42, 54)
		left.pressed.connect(_move_device.bind(device_id, -1))
		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(body)
		var label := _label(body, "DeviceLabel", "%s  %s" % [str(device["icon"]), str(device["label"])], 14, WHITE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var status := _label(body, "DeviceSide", "MANDANTE" if side < 0 else "VISITANTE" if side > 0 else "NEUTRO", 11, GOLD if side != 0 else Color("#b0b0b6"))
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var right := _button(card, "SideMove_%s_Right" % device_id, "▶")
		right.custom_minimum_size = Vector2(42, 54)
		right.pressed.connect(_move_device.bind(device_id, 1))
	var humans_home := 0
	var humans_away := 0
	for value: Variant in _device_sides.values():
		if int(value) < 0:
			humans_home += 1
		elif int(value) > 0:
			humans_away += 1
	var message := "Mandante: %s · Visitante: %s" % ["IA" if humans_home == 0 else str(humans_home) + " humano(s)", "IA" if humans_away == 0 else str(humans_away) + " humano(s)"]
	if flow_kind == &"multi" and humans_home + humans_away < 2:
		message += " · Multiplayer precisa de 2 dispositivos."
	_device_message.text = message

func _move_device(device_id: String, direction: int) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var focus_name := String(focused.name) if focused != null else ""
	_device_sides[device_id] = clampi(int(_device_sides.get(device_id, 0)) + direction, -1, 1)
	_render_sides()
	if focus_name.begins_with("SideMove_"):
		var replacement := _sides_page.find_child(focus_name, true, false) as Button
		if replacement != null:
			replacement.grab_focus()
	state_changed.emit()

func _continue_sides() -> void:
	var homes := 0
	var aways := 0
	for value: Variant in _device_sides.values():
		if int(value) < 0:
			homes += 1
		elif int(value) > 0:
			aways += 1
	if flow_kind == &"multi" and homes + aways < 2:
		_device_message.text += " Conecte outro controle ou use TECLADO 2."
		return
	human_side = "home" if homes > 0 else "away" if aways > 0 else ""
	if flow_kind == &"germinare":
		var human_assignments: Array[Dictionary] = []
		for device: Dictionary in _devices:
			var device_id := str(device.get("id", ""))
			var assigned_side := int(_device_sides.get(device_id, 0))
			if assigned_side == 0:
				continue
			human_assignments.append({
				"id": device_id,
				"device": device_id,
				"side": "home" if assigned_side < 0 else "away",
			})
		germinare_teams_confirmed.emit(_germinare_home, _germinare_away, human_assignments, _germinare_settings)
		state_changed.emit()
		return
	_show_select()
	state_changed.emit()

func _build_select() -> void:
	_select_page = Control.new()
	_select_page.name = "SelectScreen"
	_select_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select_page.visible = false
	add_child(_select_page)
	var bg := _background(_select_page)
	bg.color = Color("#090909")
	var kicker := _label(_select_page, "SelectKicker", "PARTIDA RÁPIDA · PASSO 1 DE 2", 13, GOLD)
	kicker.position = Vector2(32, 18)
	kicker.size = Vector2(480, 22)
	var title := _label(_select_page, "SelectTitle", "ESCOLHA OS CLUBES", 32, WHITE)
	title.position = Vector2(32, 42)
	title.size = Vector2(470, 48)
	var back_button := _button(_select_page, "SelectBack", "← VOLTAR")
	back_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	back_button.offset_left = -518
	back_button.offset_top = 24
	back_button.offset_right = -373
	back_button.offset_bottom = 68
	back_button.pressed.connect(back)
	var swap_button := _button(_select_page, "SelectSwap", "⇆ INVERTER")
	swap_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	swap_button.offset_left = -363
	swap_button.offset_top = 24
	swap_button.offset_right = -218
	swap_button.offset_bottom = 68
	swap_button.pressed.connect(_swap_teams)
	var continue_button := _button(_select_page, "SelectContinue", "CONTINUAR ➜", true)
	continue_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	continue_button.offset_left = -208
	continue_button.offset_top = 24
	continue_button.offset_right = -24
	continue_button.offset_bottom = 68
	continue_button.pressed.connect(func() -> void:
		if flow_kind == &"quick" and not _browse_clubs:
			_quick_confirm()
		else:
			_confirm_teams()
	)
	_team_cards = HBoxContainer.new()
	_team_cards.name = "SelectedTeams"
	_team_cards.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_team_cards.offset_left = 32
	_team_cards.offset_top = 100
	_team_cards.offset_right = -32
	_team_cards.offset_bottom = 330
	_team_cards.add_theme_constant_override("separation", 12)
	_select_page.add_child(_team_cards)
	var side_toggle := HBoxContainer.new()
	side_toggle.name = "SelectSideToggle"
	side_toggle.position = Vector2(32, 314)
	side_toggle.size = Vector2(430, 40)
	_select_page.add_child(side_toggle)
	_side_home_button = _button(side_toggle, "SelectSideHome", "ESCOLHENDO MANDANTE")
	_side_home_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_home_button.toggle_mode = true
	_side_home_button.pressed.connect(func() -> void: selected_side = &"home"; _render_select())
	_side_away_button = _button(side_toggle, "SelectSideAway", "ESCOLHENDO VISITANTE")
	_side_away_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_away_button.toggle_mode = true
	_side_away_button.pressed.connect(func() -> void: selected_side = &"away"; _render_select())
	var filters := VBoxContainer.new()
	filters.name = "SelectFilters"
	filters.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	filters.offset_left = 32
	filters.offset_top = 362
	filters.offset_right = -32
	filters.offset_bottom = 490
	filters.add_theme_constant_override("separation", 5)
	_select_page.add_child(filters)
	_country_chips = FlowContainer.new()
	_country_chips.name = "SelectCountries"
	_country_chips.custom_minimum_size.y = 34
	filters.add_child(_country_chips)
	_league_chips = FlowContainer.new()
	_league_chips.name = "SelectLeagues"
	_league_chips.custom_minimum_size.y = 34
	filters.add_child(_league_chips)
	_search = LineEdit.new()
	_search.name = "SelectSearch"
	_search.placeholder_text = "Buscar clube…"
	_search.custom_minimum_size = Vector2(240, 34)
	filters.add_child(_search)
	_search.text_changed.connect(func(value: String) -> void: search_query = value; _render_club_tiles())
	var club_scroll := ScrollContainer.new()
	club_scroll.name = "ClubScroll"
	club_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	club_scroll.offset_left = 32
	club_scroll.offset_top = 500
	club_scroll.offset_right = -32
	club_scroll.offset_bottom = -16
	_select_page.add_child(club_scroll)
	_club_tiles = GridContainer.new()
	_club_tiles.name = "ClubTiles"
	_club_tiles.columns = 6
	_club_tiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_club_tiles.add_theme_constant_override("h_separation", 10)
	_club_tiles.add_theme_constant_override("v_separation", 10)
	club_scroll.add_child(_club_tiles)
	_quick_picker = VBoxContainer.new()
	_quick_picker.position.x = 32
	_quick_picker.add_theme_constant_override("separation", 10)
	_select_page.add_child(_quick_picker)
	_label(_quick_picker, "PickerHint", "", 16, GOLD)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	_quick_picker.add_child(actions)
	_button(actions, "PreviousClub", "← Clube anterior").pressed.connect(_cycle_quick_club.bind(-1))
	_button(actions, "NextClub", "Próximo clube →").pressed.connect(_cycle_quick_club.bind(1))
	_button(actions, "OpenClubSearch", "Buscar clubes · Y / △").pressed.connect(_open_club_search)
	_select_page.resized.connect(_layout_select)
	_layout_select()

func _open_club_search() -> void:
	_browse_clubs = true
	_render_select()
	(_select_page.get_node("SelectContinue") as Button).grab_focus()

func _layout_select() -> void:
	var viewport := get_viewport_rect().size
	var team_height := clampf(viewport.y * 0.42, 260.0, 430.0)
	var team_bottom := 100.0 + team_height
	_team_cards.offset_bottom = team_bottom
	var side_y := team_bottom + 8.0
	if _quick_picker != null:
		_quick_picker.position.y = side_y + 14.0
	var side_toggle := _select_page.get_node("SelectSideToggle") as Control
	side_toggle.position = Vector2(32, side_y)
	side_toggle.size.x = minf(430.0, maxf(0.0, viewport.x - 64.0))
	var filters := _select_page.get_node("SelectFilters") as Control
	filters.offset_top = side_y + 48.0
	filters.offset_bottom = filters.offset_top + 128.0
	var scroll := _select_page.get_node("ClubScroll") as Control
	scroll.offset_top = filters.offset_bottom + 10.0
	_club_tiles.columns = clampi(floori((viewport.x - 54.0) / 160.0), 1, 6)

func _build_versus() -> void:
	_versus_page = Control.new()
	_versus_page.name = "VersusScreen"
	_versus_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_versus_page.visible = false
	add_child(_versus_page)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.32, 0.5, 0.68, 1.0])
	gradient.colors = PackedColorArray([
		Color("#2a0508"), Color("#120304"), Color("#0a0a0c"),
		Color("#06101f"), Color("#04122a")
	])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.width = 512
	gradient_texture.height = 2
	gradient_texture.fill_from = Vector2.ZERO
	gradient_texture.fill_to = Vector2.RIGHT
	var bg := TextureRect.new()
	bg.name = "ScreenBackground"
	bg.texture = gradient_texture
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_versus_page.add_child(bg)
	var player_stage := SubViewportContainer.new()
	player_stage.name = "VersusPlayerStage"
	player_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_stage.stretch = true
	player_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_versus_page.add_child(player_stage)
	_versus_viewport = SubViewport.new()
	_versus_viewport.name = "VersusPlayerViewport"
	_versus_viewport.transparent_bg = true
	_versus_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	player_stage.add_child(_versus_viewport)
	var header := HBoxContainer.new()
	header.name = "VersusHeader"
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 36
	header.offset_top = 18
	header.offset_right = -36
	header.offset_bottom = 176
	header.add_theme_constant_override("separation", 20)
	_versus_page.add_child(header)
	var home_header := VBoxContainer.new()
	home_header.name = "VersusHomeHeader"
	home_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_header.alignment = BoxContainer.ALIGNMENT_CENTER
	home_header.add_theme_constant_override("separation", 4)
	header.add_child(home_header)
	_versus_home_badge = ClubBadge.new()
	_versus_home_badge.name = "VersusHomeBadge"
	_versus_home_badge.custom_minimum_size = Vector2(62, 76)
	_versus_home_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	home_header.add_child(_versus_home_badge)
	var home_name := _label(home_header, "VersusHomeClub", "", 25, WHITE)
	home_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var home_control := _label(home_header, "VersusHomeControl", "", 12, Color("#b8d7ff"))
	home_control.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center_header := VBoxContainer.new()
	center_header.name = "VersusCenterHeader"
	center_header.custom_minimum_size.x = 160
	center_header.alignment = BoxContainer.ALIGNMENT_CENTER
	center_header.add_theme_constant_override("separation", 4)
	header.add_child(center_header)
	var logo := TextureRect.new()
	logo.name = "VersusLogo"
	logo.texture = GAME_LOGO
	logo.custom_minimum_size = Vector2(128, 44)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_header.add_child(logo)
	var title := _label(center_header, "VersusCompetition", "PARTIDA AMISTOSA", 12, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var away_header := VBoxContainer.new()
	away_header.name = "VersusAwayHeader"
	away_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_header.alignment = BoxContainer.ALIGNMENT_CENTER
	away_header.add_theme_constant_override("separation", 4)
	header.add_child(away_header)
	_versus_away_badge = ClubBadge.new()
	_versus_away_badge.name = "VersusAwayBadge"
	_versus_away_badge.custom_minimum_size = Vector2(62, 76)
	_versus_away_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	away_header.add_child(_versus_away_badge)
	var away_name := _label(away_header, "VersusAwayClub", "", 25, WHITE)
	away_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var away_control := _label(away_header, "VersusAwayControl", "", 12, Color("#ffb7bc"))
	away_control.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lineups := HBoxContainer.new()
	lineups.name = "VersusLineups"
	lineups.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	lineups.add_theme_constant_override("separation", 12)
	_versus_page.add_child(lineups)
	_versus_home_lineup = _create_lineup_panel(lineups, "home")
	_versus_away_lineup = _create_lineup_panel(lineups, "away")
	_versus_options_panel = PanelContainer.new()
	_versus_options_panel.name = "VersusOptionsPanel"
	_versus_options_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_versus_options_panel.offset_left = 160
	_versus_options_panel.offset_top = -156
	_versus_options_panel.offset_right = -160
	_versus_options_panel.offset_bottom = -94
	_versus_options_panel.visible = false
	var options_style := StyleBoxFlat.new()
	options_style.bg_color = Color("#111318")
	options_style.border_color = Color("#44464d")
	options_style.set_border_width_all(1)
	_versus_options_panel.add_theme_stylebox_override("panel", options_style)
	_versus_page.add_child(_versus_options_panel)
	var options_row := HBoxContainer.new()
	options_row.add_theme_constant_override("separation", 12)
	_versus_options_panel.add_child(options_row)
	_minutes_option = OptionButton.new()
	_minutes_option.name = "VersusMinutes"
	options_row.add_child(_minutes_option)
	_difficulty_option = OptionButton.new()
	_difficulty_option.name = "VersusDifficulty"
	options_row.add_child(_difficulty_option)
	_watch_option = OptionButton.new()
	_watch_option.name = "VersusWatchMode"
	options_row.add_child(_watch_option)
	var actions := HBoxContainer.new()
	actions.name = "VersusActions"
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	actions.offset_left = 26
	actions.offset_top = -82
	actions.offset_right = -26
	actions.offset_bottom = -20
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	_versus_page.add_child(actions)
	var back_button := _button(actions, "VersusBack", "← VOLTAR")
	back_button.custom_minimum_size = Vector2(170, 50)
	back_button.pressed.connect(back)
	var options_button := _button(actions, "VersusOptionsButton", "OPÇÕES")
	options_button.custom_minimum_size = Vector2(170, 50)
	options_button.pressed.connect(func() -> void: _versus_options_panel.visible = not _versus_options_panel.visible)
	_versus_play = _button(actions, "VersusPlay", "JOGAR", true)
	_versus_play.custom_minimum_size = Vector2(280, 50)
	_versus_play.pressed.connect(_start_versus)
	_watch_option.item_selected.connect(_on_watch_mode_selected)
	_versus_page.resized.connect(_layout_versus)
	_layout_versus()

func _layout_versus() -> void:
	var viewport := get_viewport_rect().size
	var top := viewport.y * 0.025
	var lineup_top := top + clampf(viewport.x * 0.15, 120.0, 190.0)
	var header_width := minf(760.0, viewport.x * 0.64)
	var header := _versus_page.get_node("VersusHeader") as Control
	header.anchor_left = 0.5
	header.anchor_right = 0.5
	header.offset_left = -header_width * 0.5
	header.offset_top = top
	header.offset_right = header_width * 0.5
	header.offset_bottom = lineup_top - 12.0
	var lineups := _versus_page.get_node("VersusLineups") as Control
	var lineup_width := minf(760.0, viewport.x * (0.92 if viewport.x <= 900.0 else 0.62))
	lineups.position = Vector2((viewport.x - lineup_width) * 0.5, lineup_top)
	lineups.size = Vector2(lineup_width, clampf(viewport.y * 0.38, 250.0, 320.0))
	var preview_size := Vector2i(maxi(1, roundi(viewport.x)), maxi(1, roundi(viewport.y)))
	if _versus_viewport.size != preview_size:
		_versus_viewport.size = preview_size
		_versus_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _create_lineup_panel(parent: HBoxContainer, side: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = "VersusPanel_" + side
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0b0b0dd9")
	style.border_color = Color(1, 1, 1, 0.12)
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	panel.add_child(body)
	var heading := HBoxContainer.new()
	heading.name = "VersusLineupHeader_" + side
	heading.add_theme_constant_override("separation", 8)
	body.add_child(heading)
	var badge := ClubBadge.new()
	badge.name = "VersusLineupBadge_" + side
	badge.custom_minimum_size = Vector2(22, 26)
	heading.add_child(badge)
	var title := _label(heading, "VersusLineupTitle_" + side, "", 14, GOLD if side == "home" else Color("#ff8a8f"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lineup := VBoxContainer.new()
	lineup.name = "VersusLineup_" + side
	lineup.add_theme_constant_override("separation", 2)
	body.add_child(lineup)
	return lineup

func _render_versus() -> void:
	var home := _club_by_id(home_club_id)
	var away := _club_by_id(away_club_id)
	_versus_home_badge.primary = Color(str(home.get("primary", "#ffffff")))
	_versus_home_badge.secondary = Color(str(home.get("secondary", "#111111")))
	_versus_home_badge.abbreviation = str(home.get("short", ""))
	_versus_home_badge.queue_redraw()
	_versus_away_badge.primary = Color(str(away.get("primary", "#ffffff")))
	_versus_away_badge.secondary = Color(str(away.get("secondary", "#111111")))
	_versus_away_badge.abbreviation = str(away.get("short", ""))
	_versus_away_badge.queue_redraw()
	var home_lineup_badge := _versus_page.find_child("VersusLineupBadge_home", true, false) as ClubBadge
	home_lineup_badge.primary = _versus_home_badge.primary
	home_lineup_badge.secondary = _versus_home_badge.secondary
	home_lineup_badge.abbreviation = _versus_home_badge.abbreviation
	home_lineup_badge.queue_redraw()
	var away_lineup_badge := _versus_page.find_child("VersusLineupBadge_away", true, false) as ClubBadge
	away_lineup_badge.primary = _versus_away_badge.primary
	away_lineup_badge.secondary = _versus_away_badge.secondary
	away_lineup_badge.abbreviation = _versus_away_badge.abbreviation
	away_lineup_badge.queue_redraw()
	(_versus_page.find_child("VersusHomeClub", true, false) as Label).text = str(home.get("name", ""))
	(_versus_page.find_child("VersusHomeControl", true, false) as Label).text = _control_label("home")
	(_versus_page.find_child("VersusAwayClub", true, false) as Label).text = str(away.get("name", ""))
	(_versus_page.find_child("VersusAwayControl", true, false) as Label).text = _control_label("away")
	_fill_lineup(_versus_home_lineup, home, "home")
	_fill_lineup(_versus_away_lineup, away, "away")
	_minutes_option.clear()
	var duration_index := 0
	for duration: int in TRSMatch.DURATIONS:
		_minutes_option.add_item("%d min" % duration, duration)
		if duration == match_minutes:
			_minutes_option.select(duration_index)
		duration_index += 1
	_difficulty_option.clear()
	var difficulty_options: Array[Array] = [
		["beginner", "Iniciante"], ["amateur", "Amador"], ["pro", "Profissional"],
		["star", "Craque"], ["legend", "Lendário"]
	]
	var difficulty_index := 0
	for option: Array in difficulty_options:
		_difficulty_option.add_item(str(option[1]))
		_difficulty_option.set_item_metadata(difficulty_index, str(option[0]))
		if str(option[0]) == match_difficulty:
			_difficulty_option.select(difficulty_index)
		difficulty_index += 1
	_watch_option.clear()
	var watch_index := 0
	if not human_side.is_empty():
		_watch_option.add_item("JOGAR (CONTROLAR)")
		_watch_option.set_item_metadata(watch_index, "play")
		watch_index += 1
		_watch_option.add_item("ASSISTIR PARTIDA COMPLETA")
		_watch_option.set_item_metadata(watch_index, "watch")
	watch_mode = "watch" if flow_kind == &"watch" or human_side.is_empty() else "play"
	var selected_watch_index := watch_index if watch_mode == "watch" else 0
	if _watch_option.get_item_count() > selected_watch_index:
		_watch_option.select(selected_watch_index)
	_update_versus_action()
	_refresh_versus_preview()
	_versus_play.grab_focus()

func _refresh_versus_preview() -> void:
	if _versus_viewport == null:
		return
	if _versus_preview != null:
		_versus_viewport.remove_child(_versus_preview)
		_versus_preview.free()
	var no_humans: Array[Dictionary] = []
	_versus_preview = TRSMatchView.new()
	_versus_preview.name = "VersusPreview"
	_versus_preview.preview_only = true
	_versus_preview.configure_launch(home_club_id, away_club_id, mode_id, no_humans, match_minutes, match_difficulty)
	_versus_viewport.add_child(_versus_preview)
	_versus_preview.prepare_versus_preview()
	_versus_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _fill_lineup(lineup: VBoxContainer, club: Dictionary, side: String) -> void:
	for child: Node in lineup.get_children():
		lineup.remove_child(child)
		child.queue_free()
	var heading := _versus_page.find_child("VersusLineupTitle_" + side, true, false) as Label
	heading.text = "%s   %s   OVR %d" % [str(club.get("short", "")), str(club.get("formation", "4-3-3")), _club_overall(club)]
	var players: Array = club.get("players", [])
	for index in mini(players.size(), 11):
		var player: Dictionary = players[index]
		var row := _label(lineup, "VersusPlayer_%s_%02d" % [side, index + 1], "%02d   %s   %s   %d" % [
			int(player.get("number", index + 1)), str(player.get("name", "")),
			str(player.get("position", "")), int(player.get("rating", 50))
		], 13, WHITE)
		row.custom_minimum_size.y = 20

func _control_label(side: String) -> String:
	if flow_kind == &"watch":
		return "IA"
	var labels: Array[String] = []
	for device: Dictionary in _devices:
		var assigned := int(_device_sides.get(str(device.get("id", "")), 0))
		if (side == "home" and assigned < 0) or (side == "away" and assigned > 0):
			labels.append(str(device.get("label", "JOGADOR")))
	return " + ".join(labels) if not labels.is_empty() else "IA"

func _on_watch_mode_selected(_index: int) -> void:
	_update_versus_action()

func _update_versus_action() -> void:
	watch_mode = str(_watch_option.get_selected_metadata())
	var watching := watch_mode != "play"
	_versus_play.text = "JOGAR" if not watching else "ASSISTIR"
	(_versus_page.find_child("VersusHomeControl", true, false) as Label).text = "IA" if watching else _control_label("home")
	(_versus_page.find_child("VersusAwayControl", true, false) as Label).text = "IA" if watching else _control_label("away")

func _start_versus() -> void:
	_update_versus_action()
	match_minutes = float(_minutes_option.get_selected_id())
	match_difficulty = str(_difficulty_option.get_selected_metadata())
	var human_assignments: Array[Dictionary] = []
	if watch_mode == "play":
		for device: Dictionary in _devices:
			var device_id := str(device.get("id", ""))
			var assigned_side := int(_device_sides.get(device_id, 0))
			if assigned_side == 0:
				continue
			human_assignments.append({
				"id": device_id,
				"device": device_id,
				"side": "home" if assigned_side < 0 else "away"
			})
	teams_confirmed.emit(home_club_id, away_club_id, mode_id, human_assignments, match_minutes, match_difficulty)

func _show_select() -> void:
	if not _clubs.any(func(club: Dictionary) -> bool: return str(club.get("id", "")) == home_club_id):
		home_club_id = HOME_DEFAULT
	if not _clubs.any(func(club: Dictionary) -> bool: return str(club.get("id", "")) == away_club_id):
		away_club_id = AWAY_DEFAULT
	selected_side = &"home"
	_browse_clubs = flow_kind != &"quick"
	_picker_axes.clear()
	country_filter = "BR"
	league_filter = "br-a"
	search_query = ""
	_set_screen(&"select")
	_render_select()
	(_select_page.get_node("SelectContinue") as Button).grab_focus()

func _render_select() -> void:
	_quick_picker.visible = not _browse_clubs
	for node_name in ["SelectSideToggle", "SelectFilters", "ClubScroll"]:
		_select_page.get_node(node_name).visible = _browse_clubs
	if not _browse_clubs:
		_refresh_quick_picker()
		return
	(_select_page.get_node("SelectContinue") as Button).text = "CONTINUAR ➜"
	_render_team_cards()
	_side_home_button.button_pressed = selected_side == &"home"
	_side_away_button.button_pressed = selected_side == &"away"
	_render_chips(_country_chips, _country_options(), country_filter, _set_country)
	_render_chips(_league_chips, _league_options(), league_filter, _set_league)
	_render_club_tiles()
	state_changed.emit()

func _render_team_cards() -> void:
	for child: Node in _team_cards.get_children():
		_team_cards.remove_child(child)
		child.queue_free()
	_add_team_card("home", _club_by_id(home_club_id))
	var middle := VBoxContainer.new()
	middle.name = "SelectCompare"
	middle.custom_minimum_size.x = 230
	middle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	_team_cards.add_child(middle)
	var versus := _label(middle, "SelectVersus", "VS", 42, GOLD)
	versus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var compare := _label(middle, "SelectCompareStats", _comparison_text(), 12, Color("#b0b0b6"))
	compare.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compare.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_team_card("away", _club_by_id(away_club_id))

func _add_team_card(side: String, club: Dictionary) -> void:
	var card := PanelContainer.new()
	card.name = "SelectedClub_" + side
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = GOLD if side == "home" else RED
	style.set_border_width_all(2 if selected_side == StringName(side) else 1)
	card.add_theme_stylebox_override("panel", style)
	_team_cards.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	var side_button := _button(content, "ChooseSide_" + side, "MANDANTE" if side == "home" else "VISITANTE")
	side_button.pressed.connect(func() -> void: selected_side = StringName(side); _render_select())
	if not _browse_clubs:
		side_button.focus_mode = Control.FOCUS_NONE
	var badge := ClubBadge.new()
	badge.custom_minimum_size = Vector2(64, 76)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.primary = Color(str(club.get("primary", "#ffffff")))
	badge.secondary = Color(str(club.get("secondary", "#111111")))
	badge.abbreviation = str(club.get("short", ""))
	content.add_child(badge)
	var abbreviation := _label(content, "ClubAbbreviation", str(club.get("short", "")), 14, WHITE)
	abbreviation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var name := _label(content, "ClubName", str(club.get("name", "")), 20, WHITE)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var details := _label(content, "ClubDetails", "%s · %s · OVR %d" % [str(club.get("city", "")), _league_name(str(club.get("league", ""))), _club_overall(club)], 12, Color("#b0b0b6"))
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var data := TRSData.new()
	var sector_summary := _label(content, "ClubSectorSummary", "OVERALL %d   GOL %d   DEF %d   MEI %d   ATA %d" % [
		_club_overall(club),
		_sector_rating(club, "GK", data), _sector_rating(club, "DEF", data),
		_sector_rating(club, "MID", data), _sector_rating(club, "ATT", data)
	], 11, GOLD)
	sector_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var roster: Array[Dictionary] = []
	for player: Dictionary in club.get("players", []):
		roster.append(player)
	for player: Dictionary in club.get("bench", []):
		roster.append(player)
	roster.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("rating", 0)) > int(b.get("rating", 0)))
	for index in mini(3, roster.size()):
		var player := roster[index]
		var star := _label(content, "StarPlayer_%s_%d" % [side, index + 1], "%02d  %s · %s · %d" % [
			int(player.get("number", 0)), str(player.get("name", "")),
			str(player.get("position", "")), int(player.get("rating", 0))
		], 11, WHITE)
		star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _render_chips(container: FlowContainer, options: Array[Dictionary], selected: String, callback: Callable) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()
	for option: Dictionary in options:
		var id := str(option.get("id", ""))
		var label := str(option.get("name", "Todas"))
		var chip := _button(container, ("SelectCountry_" if container == _country_chips else "SelectLeague_") + (id if not id.is_empty() else "All"), label)
		chip.custom_minimum_size = Vector2(80, 30)
		chip.toggle_mode = true
		chip.button_pressed = id == selected
		chip.pressed.connect(callback.bind(id))

func _country_options() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"id": "", "name": "Todos"}]
	for country: Dictionary in _countries:
		var id := str(country.get("id", ""))
		if id.is_empty() or not _clubs.any(func(club: Dictionary) -> bool: return str(club.get("country", "")) == id):
			continue
		result.append({"id": id, "name": str(country.get("flag", "")) + " " + str(country.get("name", id))})
	return result

func _league_options() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"id": "", "name": "Todas"}]
	for league: Dictionary in _leagues:
		var id := str(league.get("id", ""))
		var country := str(league.get("country", ""))
		if id.is_empty() or (not country_filter.is_empty() and country != country_filter):
			continue
		if _clubs.any(func(club: Dictionary) -> bool: return str(club.get("league", "")) == id):
			result.append({"id": id, "name": str(league.get("name", id))})
	return result

func _set_country(id: String) -> void:
	country_filter = id
	league_filter = ""
	if not id.is_empty():
		for league: Dictionary in _leagues:
			var league_id := str(league.get("id", ""))
			if str(league.get("country", "")) == id and _clubs.any(func(club: Dictionary) -> bool: return str(club.get("league", "")) == league_id):
				league_filter = league_id
				break
	_render_select()

func _league_name(id: String) -> String:
	for league: Dictionary in _leagues:
		if str(league.get("id", "")) == id:
			return str(league.get("name", id))
	return id

func _set_league(id: String) -> void:
	league_filter = id
	_render_select()

func _render_club_tiles() -> void:
	for child: Node in _club_tiles.get_children():
		_club_tiles.remove_child(child)
		child.queue_free()
	var query := _normalize(search_query)
	var filtered: Array[Dictionary] = []
	for club: Dictionary in _clubs:
		if not country_filter.is_empty() and str(club.get("country", "")) != country_filter:
			continue
		if not league_filter.is_empty() and str(club.get("league", "")) != league_filter:
			continue
		var searchable := _normalize("%s %s %s" % [str(club.get("name", "")), str(club.get("short", "")), str(club.get("city", ""))])
		if not query.is_empty() and not searchable.contains(query):
			continue
		filtered.append(club)
	filtered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _club_overall(a) > _club_overall(b))
	for club: Dictionary in filtered:
		var id := str(club.get("id", ""))
		var tile := Button.new()
		tile.name = "ClubTile_" + id
		tile.focus_mode = Control.FOCUS_ALL
		tile.custom_minimum_size = Vector2(150, 116)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("normal", _tile_style(club, id == home_club_id, id == away_club_id))
		tile.add_theme_stylebox_override("hover", _tile_style(club, true, false))
		tile.add_theme_stylebox_override("focus", _tile_style(club, true, false))
		var body := VBoxContainer.new()
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.alignment = BoxContainer.ALIGNMENT_CENTER
		var badge := ClubBadge.new()
		badge.custom_minimum_size = Vector2(34, 40)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		badge.primary = Color(str(club.get("primary", "#ffffff")))
		badge.secondary = Color(str(club.get("secondary", "#111111")))
		badge.abbreviation = str(club.get("short", ""))
		body.add_child(badge)
		var name := _label(body, "ClubTileName", str(club.get("name", "")), 12, WHITE)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var short := _label(body, "ClubTileShort", "%s · OVR %d" % [str(club.get("short", "")), _club_overall(club)], 10, Color("#b0b0b6"))
		short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(body)
		tile.pressed.connect(_pick_club.bind(id))
		_club_tiles.add_child(tile)

func _pick_club(id: String) -> void:
	if selected_side == &"home":
		if id == away_club_id:
			away_club_id = home_club_id
		home_club_id = id
		selected_side = &"away"
	else:
		if id == home_club_id:
			home_club_id = away_club_id
		away_club_id = id
	_render_select()
	_focus_club_tile(id)

func _focus_club_tile(id: String) -> void:
	var button := _club_tiles.get_node_or_null("ClubTile_" + id) as Button
	if button != null:
		button.grab_focus()

func _swap_teams() -> void:
	var previous := home_club_id
	home_club_id = away_club_id
	away_club_id = previous
	_render_select()

func _confirm_teams() -> void:
	match_minutes = 10.0
	match_difficulty = "pro"
	watch_mode = "watch" if flow_kind == &"watch" else "play"
	_set_screen(&"versus")
	_render_versus()

func _comparison_text() -> String:
	var home := _club_by_id(home_club_id)
	var away := _club_by_id(away_club_id)
	var data := TRSData.new()
	return "OVERALL  %d — %d\nATAQUE  %d — %d\nMEIO  %d — %d\nDEFESA  %d — %d\nGOLEIRO  %d — %d" % [
		_club_overall(home), _club_overall(away),
		_sector_rating(home, "ATT", data), _sector_rating(away, "ATT", data),
		_sector_rating(home, "MID", data), _sector_rating(away, "MID", data),
		_sector_rating(home, "DEF", data), _sector_rating(away, "DEF", data),
		_sector_rating(home, "GK", data), _sector_rating(away, "GK", data)
	]

func _club_overall(club: Dictionary) -> int:
	var players: Array = club.get("players", [])
	var count := mini(players.size(), 11)
	if count == 0:
		return 0
	var total := 0.0
	for index in count:
		total += float(players[index].get("rating", 50) if players[index].get("rating", 50) else 50)
	return roundi(total / float(count))

func _sector_rating(club: Dictionary, sector: String, data: TRSData) -> int:
	var values: Array[int] = []
	var players: Array = club.get("players", [])
	for index in mini(players.size(), 11):
		var player: Dictionary = players[index]
		var group := data.group_of(str(player.get("position", "")))
		var match_sector := "GK" if group == "GK" else "DEF" if group in ["CB", "FB"] else "MID" if group in ["DM", "CM", "AM"] else "ATT"
		if match_sector == sector:
			values.append(int(player.get("rating", 50)))
	if values.is_empty():
		return 0
	var total := 0
	for rating: int in values:
		total += rating
	return roundi(float(total) / float(values.size()))

func _club_by_id(id: String) -> Dictionary:
	for club: Dictionary in _clubs:
		if str(club.get("id", "")) == id:
			return club
	return {}

func _unique_rows(rows: Array, key: String) -> Array[Dictionary]:
	var unique: Array[Dictionary] = []
	var seen: Dictionary = {}
	for row: Dictionary in rows:
		var id := str(row.get(key, ""))
		if id.is_empty() or seen.has(id):
			continue
		seen[id] = true
		unique.append(row)
	return unique

func _normalize(value: String) -> String:
	var result := value.to_lower()
	for pair: Array in [["á", "a"], ["à", "a"], ["ã", "a"], ["â", "a"], ["é", "e"], ["ê", "e"], ["í", "i"], ["ó", "o"], ["ô", "o"], ["õ", "o"], ["ú", "u"], ["ü", "u"], ["ç", "c"]]:
		result = result.replace(pair[0], pair[1])
	return result.strip_edges()

func _tile_style(club: Dictionary, selected_home: bool, selected_away: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var primary := Color(str(club.get("primary", "#ffffff")))
	style.bg_color = primary.lerp(PANEL_LIGHT, 0.78)
	style.border_color = GOLD if selected_home else RED if selected_away else Color("#2a2a2f")
	style.set_border_width_all(2 if selected_home or selected_away else 1)
	style.set_corner_radius_all(4)
	return style

func _set_screen(screen: StringName) -> void:
	current_screen = screen
	_sides_page.visible = screen == &"sides"
	_select_page.visible = screen == &"select"
	_versus_page.visible = screen == &"versus"
	visible = true
	if _versus_viewport != null:
		_versus_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if screen == &"versus" else SubViewport.UPDATE_DISABLED
	screen_changed.emit(screen)

func _background(parent: Control) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "ScreenBackground"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

func _label(parent: Node, node_name: String, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(parent: Node, node_name: String, text: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_hover_color", Color("#15110a"))
	button.add_theme_color_override("font_pressed_color", Color("#15110a"))
	button.add_theme_stylebox_override("normal", _button_style(Color("#1b1b1e"), Color("#3a3a40")))
	button.add_theme_stylebox_override("hover", _button_style(GOLD, GOLD))
	button.add_theme_stylebox_override("focus", _button_style(GOLD, GOLD))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#ca8d14"), GOLD))
	if primary:
		button.add_theme_stylebox_override("normal", _button_style(RED, Color("#ff8a8f")))
	parent.add_child(button)
	return button

func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
