extends Control
class_name TRSGerminareView

signal return_requested
signal match_requested(home: Dictionary, away: Dictionary, settings: Dictionary)

const KITS := TRSGerminare.KITS
const PAGE_SIZE := 18
const CARD := Color("#101827")
const PANEL := Color("#0b1220")
const WHITE := Color("#f3f3f3")
const GREEN := Color("#c8ff3d")

class GermMiniPitch extends Control:
	var formation := "1-2-1"
	var shirt := Color.WHITE
	var picks: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#3b6b2b"))
		var line_color := Color(0.82, 0.91, 0.76, 0.68)
		draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), line_color, false, 1.5)
		draw_line(Vector2(size.x * 0.5, 6), Vector2(size.x * 0.5, size.y - 6), line_color, 1.5)
		draw_arc(size * 0.5, 18.0, 0.0, TAU, 32, line_color, 1.5)
		var slots: Array = TRSModes.FORMATIONS_G.get(formation, TRSModes.FORMATIONS_G["1-2-1"])
		for index in range(mini(slots.size(), 5)):
			var slot: Array = slots[index]
			var point := Vector2(size.x * 0.5 + float(slot[1]) / 20.0 * (size.x * 0.5 - 14.0), size.y * 0.5 - float(slot[2]) / 12.5 * (size.y * 0.5 - 14.0))
			var selected: Variant = picks[index] if index < picks.size() else null
			draw_circle(point, 10.0, Color("#ffb21f") if index == 0 else shirt)
			draw_arc(point, 10.0, 0.0, TAU, 20, Color("#0a1220"), 2.0)
			draw_string(get_theme_default_font(), point + Vector2(-6, 4), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, 12, 9, Color("#1d2733") if index == 0 else Color("#ffffff"))
			if selected is Dictionary:
				draw_string(get_theme_default_font(), point + Vector2(-22, 22), str(selected.get("playerId", "")).right(6), HORIZONTAL_ALIGNMENT_CENTER, 44, 8, Color.WHITE)

var _data := TRSData.new()
var _model := TRSGerminare.new()
var _clubs: Array[Dictionary] = []
var _countries: Array[Dictionary] = []
var _leagues: Array[Dictionary] = []
var _players: Array[Dictionary] = []
var _squads: Dictionary = {}
var _settings := {"minutes": 5, "goalsToWin": 2, "penalties": true, "restart": "kick", "pace": "normal", "cinema": true}
var _target := {"team": "A", "slot": 0}
var _filters := {"q": "", "country": "", "league": "", "club": "", "pos": "GK", "sort": "ovr", "page": 0}
var _team_panels: Dictionary = {}
var _browser: PanelContainer
var _teams_slot: VBoxContainer
var _bottom_slot: VBoxContainer
var _bottom_panels: Dictionary = {}
var _team_layout_panels: Array[Control] = []
var _bottom_layout_panels: Array[Control] = []
var _teams_layout_mode := -1
var _bottom_layout_mode := -1
var _browser_target: Label
var _browser_grid: GridContainer
var _browser_pager: HBoxContainer
var _search: LineEdit
var _country_option: OptionButton
var _league_option: OptionButton
var _club_option: OptionButton
var _position_option: OptionButton
var _sort_option: OptionButton
var _saved_list: VBoxContainer
var _settings_controls: Dictionary = {}
var _preview_container: SubViewportContainer
var _preview_viewport: SubViewport
var _preview_view: TRSMatchView
var _delete_dialog: ConfirmationDialog
var _pending_delete_id := ""
var _back_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_catalog()
	_squads = {
		"A": _model.blank("Time Branco", "school"),
		"B": _model.blank("Time Laranja", "bib_orange"),
	}
	_squads["A"]["short"] = "BRA"
	_squads["B"]["short"] = "LAR"
	var saved := _model.load_squads()
	if saved.size() > 0:
		_squads["A"] = saved[0].duplicate(true)
	if saved.size() > 1:
		_squads["B"] = saved[1].duplicate(true)
	_build_screen()
	_render_teams()
	_render_filters()
	_render_browser()
	_render_saved()
	_team_layout_panels[0].custom_minimum_size.y = _team_panels["A"].get_combined_minimum_size().y
	_team_layout_panels[1].custom_minimum_size.y = _browser.get_combined_minimum_size().y
	_team_layout_panels[2].custom_minimum_size.y = _team_panels["B"].get_combined_minimum_size().y
	_create_preview()
	visibility_changed.connect(_on_visibility_changed)
	hide()

func refresh_catalog() -> void:
	_load_catalog()
	if _browser != null:
		_render_teams()
		_render_filters()
		_render_browser()
		_render_saved()
		_team_layout_panels[0].custom_minimum_size.y = _team_panels["A"].get_combined_minimum_size().y
		_team_layout_panels[1].custom_minimum_size.y = _browser.get_combined_minimum_size().y
		_team_layout_panels[2].custom_minimum_size.y = _team_panels["B"].get_combined_minimum_size().y
		_create_preview()

func _load_catalog() -> void:
	var catalog := TRSClubStore.new().apply_to_catalog(_data.load_catalog())
	_clubs = catalog.get("clubs", [])
	_countries = catalog.get("countries", [])
	_leagues = catalog.get("leagues", [])
	_players.clear()
	for club: Dictionary in _clubs:
		var roster: Array = club.get("players", []) + club.get("bench", [])
		for player: Dictionary in roster:
			_players.append({"club": club, "player": player})

func _process(delta: float) -> void:
	if visible and _preview_view != null:
		_preview_view.rotate_player_preview(delta * 0.35)

func _on_visibility_changed() -> void:
	if visible and _back_button != null:
		_back_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		return_requested.emit()
		get_viewport().set_input_as_handled()

func _build_screen() -> void:
	var background := ColorRect.new()
	background.name = "GerminareBackground"
	background.color = Color("#070b12")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.name = "GerminareScroll"
	scroll.follow_focus = true
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)
	_build_header(content)
	_teams_slot = VBoxContainer.new()
	_teams_slot.name = "GerminareTeams"
	_teams_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_teams_slot)
	_team_panels["A"] = _make_team_panel("A")
	_browser = _make_browser()
	_team_panels["B"] = _make_team_panel("B")
	_team_layout_panels = [
		_wrap_panel(_team_panels["A"], 292),
		_wrap_panel(_browser, 0),
		_wrap_panel(_team_panels["B"], 292),
	]
	_bottom_slot = VBoxContainer.new()
	_bottom_slot.name = "GerminareBottom"
	_bottom_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_bottom_slot)
	_bottom_panels["preview"] = _build_preview()
	_bottom_panels["rules"] = _build_rules()
	_bottom_panels["saved"] = _build_saved()
	_bottom_layout_panels = [
		_wrap_panel(_bottom_panels["preview"], 292),
		_wrap_panel(_bottom_panels["rules"], 0),
		_wrap_panel(_bottom_panels["saved"], 0),
	]
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.title = "Excluir seleção salva"
	_delete_dialog.dialog_text = "Excluir esta seleção salva?"
	_delete_dialog.confirmed.connect(_confirm_delete_saved)
	add_child(_delete_dialog)
	resized.connect(_layout)
	_layout()

func _build_header(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	var kicker := _label("MODO GERMINARE · INSTITUTO J&F", 12, Color("#ffb070"))
	copy.add_child(kicker)
	var title := _label("Monte os quintetos", 34, WHITE)
	copy.add_child(title)
	var hint := _label("1 goleiro + 4 jogadores de linha de qualquer clube. Partida de 5 minutos ou até um time fazer 2 gols.", 13, Color("#abb4c4"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(hint)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	row.add_child(actions)
	_back_button = _button("← VOLTAR", false)
	_back_button.pressed.connect(func() -> void: return_requested.emit())
	actions.add_child(_back_button)
	var random := _button("🎲 SORTEAR", false)
	random.pressed.connect(_random_squads)
	actions.add_child(random)
	var start := _button("JOGAR NA ESCOLA ▶", true)
	start.pressed.connect(_start_match)
	actions.add_child(start)

func _make_team_panel(key: String) -> PanelContainer:
	var panel := _panel()
	panel.name = "GerminareTeam" + key
	panel.custom_minimum_size = Vector2(292, 0)
	return panel

func _render_teams() -> void:
	for key: String in ["A", "B"]:
		_render_team(key)

func _render_team(key: String) -> void:
	var panel: PanelContainer = _team_panels[key]
	_clear_children(panel)
	var squad: Dictionary = _squads[key]
	var palette := _kit_palette(str(squad.get("kit", "school")))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	panel.add_child(content)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	content.add_child(heading)
	var badge := Label.new()
	badge.name = "TeamBadge"
	badge.text = str(squad.get("short", "???")).left(3).to_upper()
	badge.custom_minimum_size = Vector2(44, 44)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 16)
	badge.add_theme_color_override("font_color", Color(str(palette[3])))
	badge.add_theme_stylebox_override("normal", _flat_style(Color(str(palette[2])), Color(1, 1, 1, 0.25), 2, 10))
	heading.add_child(badge)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(names)
	var name_input := LineEdit.new()
	name_input.placeholder_text = "Nome do time"
	name_input.max_length = 24
	name_input.text = str(squad.get("name", ""))
	name_input.text_changed.connect(_on_team_name_changed.bind(key, "name"))
	names.add_child(name_input)
	var short_input := LineEdit.new()
	short_input.placeholder_text = "SIG"
	short_input.max_length = 3
	short_input.text = str(squad.get("short", ""))
	short_input.text_changed.connect(_on_team_name_changed.bind(key, "short"))
	names.add_child(short_input)
	var rating := _model.overall(squad, _clubs)
	var ovr := _label("%d\nOVR" % rating, 17, GREEN)
	ovr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_child(ovr)
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 6)
	content.add_child(options)
	var kit_option := _option_button()
	kit_option.clip_text = true
	kit_option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for kit: Array in KITS:
		kit_option.add_item(str(kit[1]))
		kit_option.set_item_metadata(kit_option.item_count - 1, str(kit[0]))
	kit_option.select(_metadata_index(kit_option, str(squad.get("kit", "school"))))
	kit_option.item_selected.connect(_on_team_option.bind(key, "kit", kit_option))
	var kit_slot := Control.new()
	kit_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kit_slot.clip_contents = true
	kit_option.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kit_slot.add_child(kit_option)
	options.add_child(kit_slot)
	var formation_option := _option_button()
	formation_option.custom_minimum_size.x = 68
	for formation: String in TRSModes.FORMATIONS_G:
		formation_option.add_item(formation)
		formation_option.set_item_metadata(formation_option.item_count - 1, formation)
	formation_option.select(_metadata_index(formation_option, str(squad.get("formation", "1-2-1"))))
	formation_option.item_selected.connect(_on_team_option.bind(key, "formation", formation_option))
	options.add_child(formation_option)
	var pitch := _mini_pitch(squad, str(palette[2]))
	content.add_child(pitch)
	var slot_names := _slot_names(str(squad.get("formation", "1-2-1")))
	for index in range(5):
		var pick_row := HBoxContainer.new()
		pick_row.add_theme_constant_override("separation", 5)
		content.add_child(pick_row)
		var slot_button := Button.new()
		slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_button.custom_minimum_size.y = 40
		slot_button.text = "%s   %s" % [slot_names[index], _player_slot_text(squad, index)]
		slot_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot_button.add_theme_font_size_override("font_size", 11)
		slot_button.add_theme_stylebox_override("normal", _flat_style(Color("#121a29"), Color("#39465a"), 1, 0))
		if _target.team == key and _target.slot == index:
			slot_button.add_theme_stylebox_override("hover", _flat_style(Color("#23331b"), GREEN, 1, 0))
		slot_button.pressed.connect(_set_target.bind(key, index))
		pick_row.add_child(slot_button)
		var remove := _button("✕", false)
		remove.custom_minimum_size = Vector2(34, 38)
		remove.disabled = not squad["picks"][index] is Dictionary
		remove.pressed.connect(_remove_pick.bind(key, index))
		pick_row.add_child(remove)
	var errors: Array[String] = _model.validate(squad, _squads["B" if key == "A" else "A"])
	var status := _label(errors[0] if not errors.is_empty() else "✓ Pronto para jogar", 11, Color("#ff7882") if not errors.is_empty() else Color("#4ade80"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	var save := _button("SALVAR SELEÇÃO", false)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.pressed.connect(_save_squad.bind(key))
	actions.add_child(save)
	var clear := _button("LIMPAR", false)
	clear.pressed.connect(_clear_squad.bind(key))
	actions.add_child(clear)

func _make_browser() -> PanelContainer:
	var panel := _panel()
	panel.name = "GerminareBrowser"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(420, 0)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	var filters := GridContainer.new()
	filters.name = "GerminareFilters"
	filters.columns = 2
	filters.add_theme_constant_override("h_separation", 5)
	filters.add_theme_constant_override("v_separation", 5)
	content.add_child(filters)
	_search = LineEdit.new()
	_search.placeholder_text = "Buscar jogador…"
	_search.text_changed.connect(func(value: String) -> void: _filters["q"] = value; _filters["page"] = 0; _render_browser())
	filters.add_child(_search)
	_country_option = _option_button()
	_country_option.item_selected.connect(_on_filter_selected.bind("country"))
	filters.add_child(_country_option)
	_league_option = _option_button()
	_league_option.item_selected.connect(_on_filter_selected.bind("league"))
	filters.add_child(_league_option)
	_club_option = _option_button()
	_club_option.item_selected.connect(_on_filter_selected.bind("club"))
	filters.add_child(_club_option)
	_position_option = _option_button()
	for option: Array in [["", "Todas as posições"], ["GK", "Goleiros"], ["DEF", "Defensores"], ["MID", "Meio-campistas"], ["ATT", "Atacantes"]]:
		_position_option.add_item(str(option[1]))
		_position_option.set_item_metadata(_position_option.item_count - 1, str(option[0]))
	_position_option.item_selected.connect(_on_filter_selected.bind("pos"))
	filters.add_child(_position_option)
	_sort_option = _option_button()
	_sort_option.add_item("Maior overall")
	_sort_option.set_item_metadata(0, "ovr")
	_sort_option.add_item("Nome")
	_sort_option.set_item_metadata(1, "name")
	_sort_option.item_selected.connect(_on_filter_selected.bind("sort"))
	filters.add_child(_sort_option)
	_browser_target = _label("", 12, Color("#c8ff3d"))
	content.add_child(_browser_target)
	var scroll := ScrollContainer.new()
	scroll.name = "GerminarePlayerScroll"
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_browser_grid = GridContainer.new()
	_browser_grid.columns = 3
	_browser_grid.add_theme_constant_override("h_separation", 8)
	_browser_grid.add_theme_constant_override("v_separation", 8)
	_browser_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_browser_grid)
	_browser_pager = HBoxContainer.new()
	_browser_pager.alignment = BoxContainer.ALIGNMENT_CENTER
	_browser_pager.add_theme_constant_override("separation", 10)
	content.add_child(_browser_pager)
	return panel

func _build_preview() -> PanelContainer:
	var panel := _panel()
	panel.custom_minimum_size = Vector2(292, 380)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	content.add_child(_label("VISUALIZAÇÃO 3D", 15, WHITE))
	_preview_container = SubViewportContainer.new()
	_preview_container.name = "GerminarePlayerPreview"
	_preview_container.custom_minimum_size = Vector2(0, 300)
	_preview_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_container.stretch = true
	content.add_child(_preview_container)
	_preview_viewport = SubViewport.new()
	_preview_viewport.size = Vector2i(360, 360)
	_preview_viewport.transparent_bg = true
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_preview_container.add_child(_preview_viewport)
	var name_label := _label("Passe o mouse sobre um jogador", 11, Color("#abb4c4"))
	name_label.name = "PreviewName"
	content.add_child(name_label)
	return panel

func _build_rules() -> PanelContainer:
	var panel := _panel()
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	content.add_child(_label("REGRAS DO GERMINARE", 15, WHITE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	content.add_child(grid)
	for setting: Array in [
		["minutes", "Duração", [[3, "3 min"], [5, "5 min"], [7, "7 min"], [10, "10 min"]]],
		["goalsToWin", "Gols para vencer", [[2, "2 gols"], [3, "3 gols"], [0, "Sem limite"]]],
		["penalties", "Pênaltis", [[true, "Com pênaltis"], [false, "Sem pênaltis (tiro livre)"]]],
		["restart", "Bola na lateral", [["kick", "Tiro lateral (pé)"], ["throw", "Arremesso lateral"]]],
		["pace", "Ritmo", [["slow", "Lento"], ["normal", "Normal"], ["fast", "Rápido"]]],
	]:
		var label := _label(str(setting[1]), 10, Color("#abb4c4"))
		grid.add_child(label)
		var option := _option_button()
		for item: Array in setting[2]:
			option.add_item(str(item[1]))
			option.set_item_metadata(option.item_count - 1, item[0])
		option.select(_metadata_index(option, _settings[str(setting[0])]))
		option.item_selected.connect(_on_setting_selected.bind(str(setting[0]), option))
		grid.add_child(option)
		_settings_controls[str(setting[0])] = option
	var cinema := CheckBox.new()
	cinema.text = "Apresentação pré-jogo (entrada, hino, cumprimentos)"
	cinema.button_pressed = bool(_settings["cinema"])
	cinema.toggled.connect(func(value: bool) -> void: _settings["cinema"] = value)
	content.add_child(cinema)
	_settings_controls["cinema"] = cinema
	return panel

func _build_saved() -> PanelContainer:
	var panel := _panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	content.add_child(_label("SELEÇÕES SALVAS", 15, WHITE))
	_saved_list = VBoxContainer.new()
	_saved_list.add_theme_constant_override("separation", 3)
	content.add_child(_saved_list)
	return panel

func _create_preview() -> void:
	if _clubs.is_empty():
		return
	_preview_view = TRSMatchView.new()
	_preview_view.name = "GerminarePreviewScene"
	_preview_view.preview_only = true
	var first_id := str(_clubs[0].get("id", "br-flamengo"))
	_preview_view.configure_launch(first_id, first_id, "pro", [], 5.0, "pro")
	_preview_viewport.add_child(_preview_view)
	_preview_view.prepare_player_preview({}, {}, {}, {})

func _layout() -> void:
	var width := get_viewport_rect().size.x
	_layout_teams(width)
	_layout_bottom(width)
	if _browser_grid != null:
		_browser_grid.columns = 3 if width < 1250 else 4

func _layout_teams(width: float) -> void:
	var mode := 3 if width > 1250 else 2 if width > 910 else 1
	if mode == _teams_layout_mode:
		return
	var panels: Array[Control] = _team_layout_panels
	for panel: Control in panels:
		if panel.get_parent() != null:
			panel.get_parent().remove_child(panel)
	if _teams_slot.get_child_count() > 0:
		var old_layout := _teams_slot.get_child(0)
		_teams_slot.remove_child(old_layout)
		old_layout.queue_free()
	_set_wrapper_min_width(panels[0], 292)
	_set_wrapper_min_width(panels[1], 420 if mode == 2 else 0)
	_set_wrapper_min_width(panels[2], 292)
	var layout: Container
	if mode == 3:
		var row := HBoxContainer.new()
		row.name = "GerminareTeamsWide"
		row.add_theme_constant_override("separation", 14)
		row.add_child(panels[0])
		panels[1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(panels[1])
		row.add_child(panels[2])
		layout = row
	elif mode == 2:
		var grid := GridContainer.new()
		grid.name = "GerminareTeamsCompact"
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 14)
		side.add_child(panels[0])
		side.add_child(panels[2])
		grid.add_child(side)
		grid.add_child(panels[1])
		layout = grid
	else:
		var column := VBoxContainer.new()
		column.name = "GerminareTeamsNarrow"
		column.add_theme_constant_override("separation", 14)
		for panel: Control in panels:
			panel.custom_minimum_size.x = 0
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.add_child(panel)
		layout = column
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teams_slot.add_child(layout)
	_teams_layout_mode = mode

func _layout_bottom(width: float) -> void:
	var mode := 3 if width > 1250 else 2 if width > 910 else 1
	if mode == _bottom_layout_mode:
		return
	var panels: Array[Control] = _bottom_layout_panels
	for panel: Control in panels:
		if panel.get_parent() != null:
			panel.get_parent().remove_child(panel)
	if _bottom_slot.get_child_count() > 0:
		var old_layout := _bottom_slot.get_child(0)
		_bottom_slot.remove_child(old_layout)
		old_layout.queue_free()
	for panel: Control in panels:
		_set_wrapper_min_width(panel, 420 if mode == 2 else 0)
	_set_wrapper_min_width(panels[0], 292 if mode == 3 else 420 if mode == 2 else 0)
	var layout: Container
	if mode == 3:
		var row := HBoxContainer.new()
		row.name = "GerminareBottomWide"
		row.add_theme_constant_override("separation", 14)
		row.add_child(panels[0])
		panels[1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panels[2].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(panels[1])
		row.add_child(panels[2])
		layout = row
	elif mode == 2:
		var grid := GridContainer.new()
		grid.name = "GerminareBottomCompact"
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		grid.add_child(panels[0])
		grid.add_child(panels[1])
		grid.add_child(panels[2])
		layout = grid
	else:
		var column := VBoxContainer.new()
		column.name = "GerminareBottomNarrow"
		column.add_theme_constant_override("separation", 14)
		for panel: Control in panels:
			panel.custom_minimum_size.x = 0
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.add_child(panel)
		layout = column
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_slot.add_child(layout)
	_bottom_layout_mode = mode

func _wrap_panel(panel: PanelContainer, minimum_width: float) -> Control:
	var wrapper := Control.new()
	wrapper.custom_minimum_size = Vector2(minimum_width, panel.get_combined_minimum_size().y)
	wrapper.clip_contents = true
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrapper.add_child(panel)
	return wrapper

func _set_wrapper_min_width(wrapper: Control, width: float) -> void:
	wrapper.custom_minimum_size.x = width
func _render_filters() -> void:
	_populate_option(_country_option, "Todos os países", _available_countries(), "country")
	_populate_option(_league_option, "Todas as ligas", _available_leagues(), "league")
	_populate_option(_club_option, "Todos os clubes", _available_clubs(), "club")
	_position_option.select(_metadata_index(_position_option, str(_filters["pos"])))
	_sort_option.select(_metadata_index(_sort_option, str(_filters["sort"])))

func _populate_option(option: OptionButton, all_label: String, rows: Array[Dictionary], filter_key: String) -> void:
	option.clear()
	option.add_item(all_label)
	option.set_item_metadata(0, "")
	for row: Dictionary in rows:
		var identifier := str(row.get("id", ""))
		option.add_item(str(row.get("flag", "")) + " " + str(row.get("name", "")))
		option.set_item_metadata(option.item_count - 1, identifier)
	option.select(_metadata_index(option, str(_filters[filter_key])))

func _available_countries() -> Array[Dictionary]:
	var used := {}
	for club: Dictionary in _clubs:
		used[str(club.get("country", ""))] = true
	var rows: Array[Dictionary] = []
	for country: Dictionary in _countries:
		if used.has(str(country.get("id", ""))):
			rows.append(country)
	return rows

func _available_leagues() -> Array[Dictionary]:
	var used := {}
	for club: Dictionary in _clubs:
		if str(_filters["country"]).is_empty() or str(club.get("country", "")) == str(_filters["country"]):
			used[str(club.get("league", ""))] = true
	var rows: Array[Dictionary] = []
	for league: Dictionary in _leagues:
		if used.has(str(league.get("id", ""))) and (str(_filters["country"]).is_empty() or str(league.get("country", "")) == str(_filters["country"])):
			rows.append(league)
	return rows

func _available_clubs() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for club: Dictionary in _clubs:
		if not str(_filters["country"]).is_empty() and str(club.get("country", "")) != str(_filters["country"]):
			continue
		if not str(_filters["league"]).is_empty() and str(club.get("league", "")) != str(_filters["league"]):
			continue
		rows.append(club)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("name", "")).naturalnocasecmp_to(str(b.get("name", ""))) < 0)
	return rows

func _render_browser() -> void:
	if _browser_grid == null:
		return
	_clear_children(_browser_grid)
	_clear_children(_browser_pager)
	var target_team := str(_target["team"])
	var target_squad: Dictionary = _squads[target_team]
	var slot := int(_target["slot"])
	var names := _slot_names(str(target_squad.get("formation", "1-2-1")))
	_browser_target.text = "Escolhendo: %s do %s%s" % [names[slot], str(target_squad.get("name", "Time")), " · somente goleiros" if slot == 0 else " · jogadores de linha"]
	var list := _filtered_players()
	var page_count := maxi(1, ceili(float(list.size()) / PAGE_SIZE))
	_filters["page"] = clampi(int(_filters["page"]), 0, page_count - 1)
	var start := int(_filters["page"]) * PAGE_SIZE
	var end := mini(start + PAGE_SIZE, list.size())
	for index in range(start, end):
		var record: Dictionary = list[index]
		var button := _player_card(record)
		_browser_grid.add_child(button)
	var previous := _button("‹", false)
	previous.disabled = int(_filters["page"]) <= 0
	previous.pressed.connect(_change_page.bind(-1))
	_browser_pager.add_child(previous)
	var page_label := _label("%d / %d · %d jogadores" % [int(_filters["page"]) + 1, page_count, list.size()], 11, Color("#abb4c4"))
	page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_browser_pager.add_child(page_label)
	var next := _button("›", false)
	next.disabled = int(_filters["page"]) >= page_count - 1
	next.pressed.connect(_change_page.bind(1))
	_browser_pager.add_child(next)

func _filtered_players() -> Array[Dictionary]:
	var query := _normalize(str(_filters["q"]))
	var taken := _taken_player_ids()
	var goalkeeper_slot := int(_target["slot"]) == 0
	var list: Array[Dictionary] = []
	for record: Dictionary in _players:
		var club: Dictionary = record["club"]
		var player: Dictionary = record["player"]
		if not str(_filters["country"]).is_empty() and str(club.get("country", "")) != str(_filters["country"]):
			continue
		if not str(_filters["league"]).is_empty() and str(club.get("league", "")) != str(_filters["league"]):
			continue
		if not str(_filters["club"]).is_empty() and str(club.get("id", "")) != str(_filters["club"]):
			continue
		var category := _position_category(_data.group_of(str(player.get("position", ""))))
		if goalkeeper_slot and category != "GK":
			continue
		if not goalkeeper_slot and category == "GK":
			continue
		if not str(_filters["pos"]).is_empty() and str(_filters["pos"]) != "GK" and category != str(_filters["pos"]):
			continue
		if str(_filters["pos"]) == "GK" and not goalkeeper_slot:
			continue
		if not query.is_empty() and not _normalize(str(player.get("name", "")) + " " + str(club.get("name", ""))).contains(query):
			continue
		var result := {"club": club, "player": player, "taken": taken.has(str(player.get("id", "")))}
		list.append(result)
	if str(_filters["sort"]) == "name":
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["player"].get("name", "")).naturalnocasecmp_to(str(b["player"].get("name", ""))) < 0)
	else:
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["player"].get("rating", 0)) > int(b["player"].get("rating", 0)))
	return list

func _player_card(record: Dictionary) -> Button:
	var club: Dictionary = record["club"]
	var player: Dictionary = record["player"]
	var taken := bool(record["taken"])
	var primary := Color(str(club.get("primary", "#1a2438")))
	var secondary := Color(str(club.get("secondary", "#ffffff")))
	var button := Button.new()
	button.custom_minimum_size = Vector2(128, 180)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.disabled = taken
	button.modulate = Color(1, 1, 1, 0.45) if taken else Color.WHITE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_stylebox_override("normal", _flat_style(primary.lerp(CARD, 0.65), Color(1, 1, 1, 0.13), 1, 0))
	button.add_theme_stylebox_override("hover", _flat_style(Color("#1c2a34"), GREEN, 1, 4))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	button.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 3)
	margin.add_child(content)
	var heading := HBoxContainer.new()
	content.add_child(heading)
	var rating := _label(str(player.get("rating", 0)), 24, WHITE)
	heading.add_child(rating)
	var position := _label(str(player.get("position", "")), 10, GREEN)
	position.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	heading.add_child(position)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(spacer)
	var crest := Label.new()
	crest.text = _initials(str(club.get("short", club.get("name", "?")))).left(3).to_upper()
	crest.custom_minimum_size = Vector2(26, 26)
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crest.add_theme_font_size_override("font_size", 8)
	crest.add_theme_color_override("font_color", secondary)
	crest.add_theme_stylebox_override("normal", _flat_style(primary, Color(1, 1, 1, 0.3), 1, 5))
	heading.add_child(crest)
	var photo := CenterContainer.new()
	photo.custom_minimum_size.y = 74
	photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(photo)
	var avatar := Label.new()
	avatar.text = _initials(str(player.get("name", "?"))).left(2).to_upper()
	avatar.custom_minimum_size = Vector2(74, 74)
	avatar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar.add_theme_font_size_override("font_size", 20)
	avatar.add_theme_color_override("font_color", WHITE)
	photo.add_child(avatar)
	var name_label := _label(str(player.get("shirtName", player.get("name", ""))).to_upper(), 13, WHITE)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(name_label)
	var country := str(player.get("nationality", club.get("country", "")))
	var club_label := _label("%s · %s" % [str(club.get("short", "")), country], 10, Color("#abb4c4"))
	club_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(club_label)
	var attributes := _label(_attributes_line(player), 8, Color("#d9e0e8"))
	attributes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(attributes)
	_set_control_mouse_filter(margin, Control.MOUSE_FILTER_IGNORE)
	button.pressed.connect(_assign_player.bind(str(club.get("id", "")), str(player.get("id", ""))))
	button.mouse_entered.connect(_show_player_preview.bind(player, club))
	button.focus_entered.connect(_show_player_preview.bind(player, club))
	button.tooltip_text = "%s · %s · OVR %d" % [str(player.get("name", "")), str(club.get("name", "")), int(player.get("rating", 0))]
	return button

func _set_control_mouse_filter(control: Control, filter: int) -> void:
	control.mouse_filter = filter
	for child: Node in control.get_children():
		if child is Control:
			_set_control_mouse_filter(child as Control, filter)

func _render_saved() -> void:
	_clear_children(_saved_list)
	var squads := _model.load_squads()
	if squads.is_empty():
		_saved_list.add_child(_label("Salve uma seleção para reutilizá-la sem alterar os clubes de origem.", 11, Color("#abb4c4")))
		return
	for squad: Dictionary in squads:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		_saved_list.add_child(row)
		var info := _label("%s  ·  %d OVR  ·  %d/5" % [str(squad.get("name", "Time")), _model.overall(squad, _clubs), _filled_count(squad)], 10, WHITE)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		for key: String in ["A", "B"]:
			var load_button := _button("USAR NO " + key, false)
			load_button.pressed.connect(_load_saved.bind(key, str(squad.get("id", ""))))
			row.add_child(load_button)
		var delete_button := _button("✕", false)
		delete_button.pressed.connect(_delete_saved.bind(str(squad.get("id", ""))))
		row.add_child(delete_button)

func _on_team_name_changed(value: String, key: String, field: String) -> void:
	var squad: Dictionary = _squads[key]
	if field == "name":
		squad["name"] = value
		if not bool(squad.get("shortTouched", false)):
			squad["short"] = _initials(value).left(3)
			var badge := _team_panels[key].find_child("TeamBadge", true, false) as Label
			if badge != null:
				badge.text = str(squad["short"])
	else:
		squad["short"] = value.to_upper()
		squad["shortTouched"] = true
		var badge := _team_panels[key].find_child("TeamBadge", true, false) as Label
		if badge != null:
			badge.text = str(squad["short"])

func _on_team_option(index: int, key: String, field: String, option: OptionButton) -> void:
	_squads[key][field] = option.get_item_metadata(index)
	_render_team(key)

func _on_filter_selected(index: int, field: String) -> void:
	var option: OptionButton = {
		"country": _country_option,
		"league": _league_option,
		"club": _club_option,
		"pos": _position_option,
		"sort": _sort_option,
	}[field]
	_filters[field] = option.get_item_metadata(index)
	if field == "country":
		_filters["league"] = ""
		_filters["club"] = ""
	elif field == "league":
		_filters["club"] = ""
	_filters["page"] = 0
	_render_filters()
	_render_browser()

func _on_setting_selected(index: int, field: String, option: OptionButton) -> void:
	_settings[field] = option.get_item_metadata(index)

func _set_target(key: String, index: int) -> void:
	_target = {"team": key, "slot": index}
	_filters["pos"] = "GK" if index == 0 else ""
	_filters["page"] = 0
	_render_team(key)
	_render_filters()
	_render_browser()

func _assign_player(club_id: String, player_id: String) -> void:
	if _taken_player_ids().has(player_id):
		return
	var team_key := str(_target["team"])
	var slot := int(_target["slot"])
	var squad: Dictionary = _squads[team_key]
	squad["picks"][slot] = {"clubId": club_id, "playerId": player_id}
	var player_record := _find_player(club_id, player_id)
	if not player_record.is_empty():
		_show_player_preview(player_record["player"], player_record["club"])
	var empty_slot: int = int(squad["picks"].find(null))
	if empty_slot >= 0:
		_target = {"team": team_key, "slot": empty_slot}
	else:
		var other_key := "B" if team_key == "A" else "A"
		var other_empty: int = _squads[other_key]["picks"].find(null)
		if other_empty >= 0:
			_target = {"team": other_key, "slot": other_empty}
	_filters["pos"] = "GK" if int(_target["slot"]) == 0 else ""
	_filters["page"] = 0
	_render_teams()
	_render_filters()
	_render_browser()

func _remove_pick(key: String, index: int) -> void:
	_squads[key]["picks"][index] = null
	_target = {"team": key, "slot": index}
	_filters["pos"] = "GK" if index == 0 else ""
	_render_teams()
	_render_filters()
	_render_browser()

func _clear_squad(key: String) -> void:
	_squads[key]["picks"] = [null, null, null, null, null]
	_target = {"team": key, "slot": 0}
	_filters["pos"] = "GK"
	_render_teams()
	_render_filters()
	_render_browser()

func _save_squad(key: String) -> void:
	var squad: Dictionary = _squads[key].duplicate(true)
	var saved := _model.load_squads()
	var index := -1
	for saved_index in range(saved.size()):
		if str(saved[saved_index].get("id", "")) == str(squad.get("id", "")):
			index = saved_index
			break
	if index >= 0:
		saved[index] = squad
	else:
		saved.append(squad)
	var save_error := _model.save_squads(saved)
	_browser_target.text = "Seleção salva." if save_error == OK else "Não foi possível salvar a seleção."
	_render_saved()

func _load_saved(key: String, squad_id: String) -> void:
	var saved := _model.load_squads()
	for squad: Dictionary in saved:
		if str(squad.get("id", "")) != squad_id:
			continue
		var loaded: Dictionary = squad.duplicate(true)
		var other_key := "B" if key == "A" else "A"
		var other_ids := {}
		for pick: Variant in _squads[other_key].get("picks", []):
			if pick is Dictionary:
				other_ids[str(pick.get("playerId", ""))] = true
		for index in range(loaded["picks"].size()):
			var pick: Variant = loaded["picks"][index]
			if pick is Dictionary and other_ids.has(str(pick.get("playerId", ""))):
				loaded["picks"][index] = null
		_squads[key] = loaded
		_target = {"team": key, "slot": loaded["picks"].find(null)}
		if int(_target["slot"]) < 0:
			_target["slot"] = 0
		_filters["pos"] = "GK" if int(_target["slot"]) == 0 else ""
		_render_teams()
		_render_filters()
		_render_browser()
		return

func _delete_saved(squad_id: String) -> void:
	_pending_delete_id = squad_id
	_delete_dialog.popup_centered()

func _confirm_delete_saved() -> void:
	var saved := _model.load_squads()
	saved = saved.filter(func(squad: Dictionary) -> bool: return str(squad.get("id", "")) != _pending_delete_id)
	var save_error := _model.save_squads(saved)
	if save_error != OK:
		_browser_target.text = "Não foi possível excluir a seleção."
	_render_saved()
	_pending_delete_id = ""

func _random_squads() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var used := {}
	for key: String in ["A", "B"]:
		var goalkeeper := _random_player(used, true, rng)
		var picks: Array[Variant] = []
		if not goalkeeper.is_empty():
			picks.append(goalkeeper)
		for _index in 4:
			var field_player := _random_player(used, false, rng)
			if not field_player.is_empty():
				picks.append(field_player)
		var squad: Dictionary = _squads[key]
		squad["picks"] = [null, null, null, null, null]
		for index in range(mini(picks.size(), 5)):
			squad["picks"][index] = picks[index]
	_target = {"team": "A", "slot": 0}
	_filters["pos"] = "GK"
	_render_teams()
	_render_filters()
	_render_browser()

func _random_player(used: Dictionary, goalkeeper: bool, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array[Dictionary] = []
	for record: Dictionary in _players:
		var player: Dictionary = record["player"]
		var category := _position_category(_data.group_of(str(player.get("position", ""))))
		if (category == "GK") != goalkeeper or used.has(str(player.get("id", ""))):
			continue
		pool.append(record)
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["player"].get("rating", 0)) > int(b["player"].get("rating", 0)))
	pool = pool.slice(0, mini(60, pool.size()))
	if pool.is_empty():
		return {}
	var record: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	var player: Dictionary = record["player"]
	var player_id := str(player.get("id", ""))
	used[player_id] = true
	return {"clubId": str(record["club"].get("id", "")), "playerId": player_id}

func _change_page(delta: int) -> void:
	_filters["page"] = int(_filters["page"]) + delta
	_render_browser()

func _start_match() -> void:
	var errors: Array[String] = _model.validate(_squads["A"], _squads["B"])
	if not errors.is_empty():
		_browser_target.text = "Time Branco: " + errors[0]
		return
	errors = _model.validate(_squads["B"], _squads["A"])
	if not errors.is_empty():
		_browser_target.text = "Time Laranja: " + errors[0]
		return
	if str(_squads["A"].get("kit", "")) == str(_squads["B"].get("kit", "")):
		for kit: Array in KITS:
			if str(kit[0]) != str(_squads["A"]["kit"]):
				_squads["B"]["kit"] = str(kit[0])
				break
		_render_team("B")
	match_requested.emit(
		_model.to_club(_squads["A"], _clubs, "a"),
		_model.to_club(_squads["B"], _clubs, "b"),
		_settings.duplicate(true)
	)

func _show_player_preview(player: Dictionary, club: Dictionary) -> void:
	if _preview_view == null or _preview_view.match_state == null:
		return
	var key := str(_target["team"])
	_preview_view.prepare_player_preview(player, club, _model.kit_for(str(_squads[key].get("kit", "school"))), _model.make_goalkeeper_kit())
	var name_label := find_child("PreviewName", true, false) as Label
	if name_label != null:
		name_label.text = "%s · %s · OVR %d" % [str(player.get("name", "")), str(club.get("name", "")), int(player.get("rating", 0))]

func _taken_player_ids() -> Dictionary:
	var taken := {}
	for key: String in ["A", "B"]:
		for pick: Variant in _squads[key].get("picks", []):
			if pick is Dictionary:
				taken[str(pick.get("playerId", ""))] = true
	return taken

func _player_slot_text(squad: Dictionary, index: int) -> String:
	var pick: Variant = squad.get("picks", [])[index]
	if not pick is Dictionary:
		return "clique para escolher"
	var source := _find_player(str(pick.get("clubId", "")), str(pick.get("playerId", "")))
	if source.is_empty():
		return "jogador indisponível"
	return "%s · %s · %s" % [str(source["player"].get("name", "")), str(source["club"].get("short", "")), str(source["player"].get("position", ""))]

func _slot_names(formation: String) -> Array[String]:
	var names: Array[String] = []
	var slots: Array[Dictionary] = _data.formation_slots(formation, TRSModes.FORMATIONS_G)
	for slot: Dictionary in slots:
		var position := str(slot.get("pos", ""))
		names.append(str(TRSModes.POS_LABEL.get(position, "GOLEIRO" if position == "GOL" else position)))
	return names

func _position_category(group: String) -> String:
	if group == "GK":
		return "GK"
	if group in ["CB", "FB"]:
		return "DEF"
	if group in ["DM", "CM", "AM"]:
		return "MID"
	return "ATT"

func _normalize(value: String) -> String:
	var normalized := value.to_lower()
	for pair: Array in [["á", "a"], ["à", "a"], ["ã", "a"], ["â", "a"], ["é", "e"], ["ê", "e"], ["í", "i"], ["ó", "o"], ["ô", "o"], ["õ", "o"], ["ú", "u"], ["ü", "u"], ["ç", "c"]]:
		normalized = normalized.replace(str(pair[0]), str(pair[1]))
	return normalized

func _attributes_line(player: Dictionary) -> String:
	var attrs: Dictionary = player.get("attrs", {})
	var goalkeeper := _data.group_of(str(player.get("position", ""))) == "GK"
	var values: Array[Array] = []
	if goalkeeper:
		values = [["REF", attrs.get("gkReflexes", 0)], ["POS", attrs.get("gkPositioning", 0)], ["PEN", attrs.get("gkPenalties", 0)], ["PÉS", attrs.get("gkKicking", 0)]]
	else:
		values = [
			["VEL", roundi((float(attrs.get("pace", 0)) + float(attrs.get("accel", 0))) * 0.5)],
			["FIN", attrs.get("finishing", 0)], ["PAS", attrs.get("passing", 0)],
			["DRI", attrs.get("dribbling", 0)],
			["DEF", roundi((float(attrs.get("marking", 0)) + float(attrs.get("tackling", 0))) * 0.5)],
			["FIS", roundi((float(attrs.get("strength", 0)) + float(attrs.get("stamina", 0))) * 0.5)],
		]
	var output := PackedStringArray()
	for value: Array in values:
		output.append("%s %d" % [str(value[0]), int(value[1])])
	return "  ".join(output)

func _kit_palette(kit_id: String) -> Array:
	for kit: Array in KITS:
		if str(kit[0]) == kit_id:
			return kit
	return KITS[0]

func _metadata_index(option: OptionButton, value: Variant) -> int:
	for index in range(option.get_item_count()):
		if option.get_item_metadata(index) == value:
			return index
	return 0

func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _flat_style(PANEL, Color("#273247"), 1, 0))
	return panel

func _flat_style(color: Color, border: Color, border_width: int, shadow: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	style.shadow_color = Color(0, 0, 0, 0.48)
	style.shadow_size = shadow
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

func _option_button() -> OptionButton:
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.clip_text = true
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	option.add_theme_font_size_override("font_size", 11)
	option.add_theme_stylebox_override("normal", _flat_style(Color("#0a1322"), Color("#35435a"), 1, 0))
	option.add_theme_stylebox_override("hover", _flat_style(Color("#101c2d"), GREEN, 1, 0))
	return option

func _button(text: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 11)
	var base := Color("#e63946") if primary else Color("#141b27")
	button.add_theme_stylebox_override("normal", _flat_style(base, Color("#e63946") if primary else Color("#344157"), 1, 0))
	button.add_theme_stylebox_override("hover", _flat_style(Color("#c1121f") if primary else Color("#202d40"), GREEN, 1, 2))
	button.add_theme_stylebox_override("pressed", _flat_style(Color("#a40c17") if primary else Color("#0a1322"), GREEN, 1, 0))
	return button

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _mini_pitch(squad: Dictionary, color: String) -> Control:
	var pitch := GermMiniPitch.new()
	pitch.formation = str(squad.get("formation", "1-2-1"))
	pitch.picks = squad.get("picks", [])
	pitch.shirt = Color(color)
	pitch.custom_minimum_size = Vector2(0, 118)
	return pitch

func _find_player(club_id: String, player_id: String) -> Dictionary:
	for record: Dictionary in _players:
		if str(record["club"].get("id", "")) == club_id and str(record["player"].get("id", "")) == player_id:
			return {"club": record["club"], "player": record["player"]}
	return {}

func _filled_count(squad: Dictionary) -> int:
	var count := 0
	for pick: Variant in squad.get("picks", []):
		if pick is Dictionary:
			count += 1
	return count

func _initials(name: String) -> String:
	var result := ""
	for part: String in name.split(" ", false):
		result += part.left(1)
	return result if not result.is_empty() else "TM"

func _clear_children(node: Node) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if visible and focused != null and node.is_ancestor_of(focused):
		_focus_browser.call_deferred()
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _focus_browser() -> void:
	if not visible:
		return
	for child: Node in _browser_grid.get_children():
		if child is Button and not child.disabled:
			child.grab_focus()
			return
	_search.grab_focus()
