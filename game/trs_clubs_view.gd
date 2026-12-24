extends Control
class_name TRSClubsView

signal return_requested
signal catalog_changed

const BG := Color("#060b14")
const PANEL := Color("#0e1727")
const PANEL_2 := Color("#132036")
const LINE := Color("#2c4166")
const TEXT := Color("#eef3fb")
const SUB := Color("#a7b6ca")
const ACCENT := Color("#c8ff3d")
const CYAN := Color("#3ad0ff")
const RED := Color("#ff4d6d")

var current_page := "browser"
var club_count := 0
var _data := TRSData.new()
var _store := TRSClubStore.new()
var _base_catalog: Dictionary = {}
var _catalog: Dictionary = {}
var _clubs: Array[Dictionary] = []
var _country_filter := ""
var _league_filter := ""
var _query := ""
var _working: Dictionary = {}
var _selected_id := ""
var _editor_tab := "identity"
var _search: LineEdit
var _grid: GridContainer
var _tree: VBoxContainer
var _editor_content: VBoxContainer
var _editor_fields: Dictionary = {}
var _roster_controls: Array[Dictionary] = []
var _formation_select: OptionButton
var _kit_colors: Array[ColorPickerButton] = []
var _message: Label
var _count_label: Label
var _country_option: OptionButton
var _league_option: OptionButton
var _editor_tabs: HBoxContainer

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	_base_catalog = _data.load_catalog()
	_refresh_catalog()
	_build_shell()
	_show_browser()

func back() -> void:
	if current_page == "editor":
		_show_browser()
	else:
		return_requested.emit()

func _refresh_catalog() -> void:
	_catalog = _store.apply_to_catalog(_base_catalog)
	_clubs.clear()
	for club: Dictionary in _catalog.get("clubs", []):
		_clubs.append(club)
	club_count = _clubs.size()

func _build_shell() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	margin.add_child(page)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	page.add_child(header)
	var back_button := _button("ClubBack", "← INÍCIO")
	back_button.pressed.connect(func() -> void: back())
	header.add_child(back_button)
	var title := _label("ClubTitle", "Clubes e jogadores", 30, TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var new_button := _button("ClubNew", "+ NOVO CLUBE", true)
	new_button.pressed.connect(_new_club)
	header.add_child(new_button)
	var browser := HBoxContainer.new()
	browser.name = "ClubBrowserPage"
	browser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browser.add_theme_constant_override("separation", 16)
	page.add_child(browser)
	var sidebar := _panel("ClubCountryPanel")
	sidebar.custom_minimum_size.x = 250
	browser.add_child(sidebar)
	var side_content := VBoxContainer.new()
	side_content.add_theme_constant_override("separation", 8)
	sidebar.add_child(side_content)
	side_content.add_child(_label("CountryTreeTitle", "PAÍSES E LIGAS", 14, ACCENT))
	_tree = VBoxContainer.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_content.add_child(_tree)
	_count_label = _label("ClubCount", "%d clubes · dados originais e personalizações locais" % club_count, 11, SUB)
	side_content.add_child(_count_label)
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 10)
	browser.add_child(main)
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 8)
	main.add_child(search_row)
	_search = LineEdit.new()
	_search.name = "ClubSearch"
	_search.placeholder_text = "Buscar clube…"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(_on_search_changed)
	_style_input(_search)
	search_row.add_child(_search)
	_message = _label("ClubMessage", "", 12, RED)
	main.add_child(_message)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(scroll)
	_grid = GridContainer.new()
	_grid.name = "ClubGrid"
	_grid.columns = 3 if get_viewport_rect().size.x > 1200.0 else 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)
	_build_tree()

func _show_browser() -> void:
	current_page = "browser"
	_working.clear()
	_selected_id = ""
	_editor_fields.clear()
	_roster_controls.clear()
	_build_tree()
	_render_clubs()
	for child in get_children():
		if child is MarginContainer:
			child.visible = true
	var editor := get_node_or_null("ClubEditorOverlay")
	if editor != null:
		editor.queue_free()

func _build_tree() -> void:
	if _tree == null:
		return
	for child in _tree.get_children():
		child.queue_free()
	var all := _button("ClubFilterAll", "TODOS OS CLUBES" if _country_filter.is_empty() else "← TODOS OS CLUBES", _country_filter.is_empty())
	all.alignment = HORIZONTAL_ALIGNMENT_LEFT
	all.pressed.connect(func() -> void:
		_country_filter = ""
		_league_filter = ""
		_build_tree()
		_render_clubs()
	)
	_tree.add_child(all)
	for country: Dictionary in _catalog.get("countries", []):
		var country_id := str(country.get("id", ""))
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 2)
		_tree.add_child(group)
		var country_button := _button("Country_" + country_id, str(country.get("flag", "")) + "  " + str(country.get("name", country_id)), _country_filter == country_id and _league_filter.is_empty())
		country_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		country_button.pressed.connect(_select_country.bind(country_id))
		group.add_child(country_button)
		if _country_filter == country_id:
			for league: Dictionary in _catalog.get("leagues", []):
				if str(league.get("country", "")) != country_id:
					continue
				var league_id := str(league.get("id", ""))
				var league_button := _button("League_" + league_id, "    " + str(league.get("name", league_id)), _league_filter == league_id)
				league_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
				league_button.pressed.connect(_select_league.bind(country_id, league_id))
				group.add_child(league_button)

func _select_country(id: String) -> void:
	_country_filter = "" if _country_filter == id else id
	_league_filter = ""
	_build_tree()
	_render_clubs()

func _select_league(country_id: String, league_id: String) -> void:
	_country_filter = country_id
	_league_filter = "" if _league_filter == league_id else league_id
	_build_tree()
	_render_clubs()

func _on_search_changed(value: String) -> void:
	_query = value.strip_edges().to_lower()
	_render_clubs()

func _render_clubs() -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.queue_free()
	var visible_count := 0
	for club: Dictionary in _clubs:
		if not _country_filter.is_empty() and str(club.get("country", "")) != _country_filter:
			continue
		if not _league_filter.is_empty() and str(club.get("league", "")) != _league_filter:
			continue
		var searchable := (str(club.get("name", "")) + " " + str(club.get("city", "")) + " " + str(club.get("short", ""))).to_lower()
		if not _query.is_empty() and not searchable.contains(_query):
			continue
		visible_count += 1
		_grid.add_child(_club_card(club))
	if visible_count == 0:
		_grid.add_child(_label("ClubEmpty", "Nenhum clube corresponde aos filtros.", 14, SUB))
	if _count_label != null:
		_count_label.text = "%d de %d clubes" % [visible_count, club_count]

func _club_card(club: Dictionary) -> Control:
	var card := _panel("ClubCard_" + str(club.get("id", "")))
	card.custom_minimum_size = Vector2(275, 218)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	card.add_child(content)
	var top := HBoxContainer.new()
	content.add_child(top)
	var crest := TRSSelectionView.ClubBadge.new()
	crest.custom_minimum_size = Vector2(48, 58)
	crest.primary = Color(str(club.get("primary", "#c8ff3d")))
	crest.secondary = Color(str(club.get("secondary", "#14202b")))
	crest.abbreviation = str(club.get("short", ""))
	top.add_child(crest)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_label("ClubOvr", str(_overall(club)), 30, ACCENT))
	info.add_child(_label("ClubOvrCaption", "OVR  ·  %s" % str(club.get("short", "")), 9, SUB))
	top.add_child(info)
	content.add_child(_label("ClubName", str(club.get("name", "")), 17, TEXT))
	content.add_child(_label("ClubLocation", "%s · %s" % [str(club.get("city", "")), _league_name(str(club.get("league", "")))], 11, SUB))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	content.add_child(actions)
	var edit := _button("Edit_" + str(club.get("id", "")), "EDITAR", true)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.pressed.connect(_edit_club.bind(club))
	actions.add_child(edit)
	var duplicate := _button("Duplicate_" + str(club.get("id", "")), "DUPLICAR")
	duplicate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duplicate.pressed.connect(_duplicate_club.bind(club))
	actions.add_child(duplicate)
	if club.get("builtin", true) and club.get("edited", false):
		var restore := _button("Restore_" + str(club.get("id", "")), "RESTAURAR")
		restore.pressed.connect(_restore_club.bind(str(club.get("id", ""))))
		actions.add_child(restore)
	elif not club.get("builtin", true):
		var remove := _button("Delete_" + str(club.get("id", "")), "EXCLUIR")
		remove.pressed.connect(_delete_club.bind(str(club.get("id", ""))))
		actions.add_child(remove)
	return card

func _new_club() -> void:
	var id := "custom-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var club := _data._expand_club({
		"id": id, "name": "Novo Clube", "short": "NOV", "city": "Minha cidade",
		"country": "MD", "league": "meus-clubes", "stadiumName": "Estádio Municipal",
		"colors": ["#c8ff3d", "#14202b", "#f4f4f4"], "fictional": true, "strength": 70
	})
	club["country"] = "MD"
	club["league"] = "meus-clubes"
	club["stadiumName"] = "Estádio Municipal"
	club["tactics"] = TRSData.TACTIC_DEFAULT.duplicate(true)
	_edit_club(club)

func _duplicate_club(source: Dictionary) -> void:
	var copy := source.duplicate(true)
	var id := "custom-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	copy["id"] = id
	copy["name"] = str(copy.get("name", "Clube")) + " (cópia)"
	copy["short"] = str(copy.get("short", "CLB")).left(3)
	copy["builtin"] = false
	copy["edited"] = false
	for player: Dictionary in copy.get("players", []) + copy.get("bench", []):
		player["id"] = id + "-" + str(player.get("id", "player"))
		player["clubId"] = id
	_edit_club(copy)

func _edit_club(club: Dictionary) -> void:
	_working = club.duplicate(true)
	_selected_id = str(club.get("id", ""))
	_editor_tab = "identity"
	current_page = "editor"
	_editor_fields.clear()
	_roster_controls.clear()
	var overlay := Control.new()
	overlay.name = "ClubEditorOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	overlay.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var back_button := _button("ClubEditorBack", "← CANCELAR")
	back_button.pressed.connect(_show_browser)
	header.add_child(back_button)
	var title := _label("ClubEditorTitle", str(_working.get("name", "Clube")), 27, TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var save := _button("ClubSave", "SALVAR CLUBE", true)
	save.pressed.connect(_save_club)
	header.add_child(save)
	_editor_tabs = HBoxContainer.new()
	_editor_tabs.add_theme_constant_override("separation", 6)
	layout.add_child(_editor_tabs)
	for tab: Array in [["identity", "IDENTIDADE"], ["squad", "ELENCO"], ["tactics", "TÁTICAS"], ["kits", "UNIFORMES"]]:
		var button := _button("ClubTab_" + str(tab[0]), str(tab[1]), _editor_tab == tab[0])
		button.pressed.connect(_select_editor_tab.bind(str(tab[0])))
		_editor_tabs.add_child(button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_editor_content = VBoxContainer.new()
	_editor_content.name = "ClubEditorContent"
	_editor_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_content.add_theme_constant_override("separation", 12)
	scroll.add_child(_editor_content)
	_message = _label("ClubMessage", "", 12, RED)
	layout.add_child(_message)
	_build_editor_tab()

func _select_editor_tab(tab: String) -> void:
	_collect_editor_state()
	_editor_tab = tab
	_message.text = ""
	for button: Button in _editor_tabs.get_children():
		var active := button.name == "ClubTab_" + tab
		button.add_theme_stylebox_override("normal", _button_style(ACCENT, ACCENT) if active else _button_style(PANEL_2, LINE))
		button.add_theme_color_override("font_color", BG if active else TEXT)
	_build_editor_tab()

func _add_bench_player() -> void:
	_collect_editor_state()
	if _working.get("bench", []).size() >= 45:
		_message.text = "O elenco já atingiu o limite de 45 reservas."
		return
	var index: int = _working.get("bench", []).size()
	var player := _data._make_player(_selected_id, index, "MC", 12 + index, 60, "RESERVA %d" % (index + 1))
	player["id"] = "%s-b%d" % [_selected_id, index]
	_working["bench"].append(player)
	_build_editor_tab()

func _collect_editor_state() -> void:
	for key: String in _editor_fields:
		var field: Control = _editor_fields[key]
		if field is LineEdit:
			_working[key] = (field as LineEdit).text.strip_edges()
		elif field is ColorPickerButton:
			var color_hex := (field as ColorPickerButton).color.to_html(false)
			_working[key] = color_hex if color_hex.begins_with("#") else "#" + color_hex
		elif field is OptionButton:
			var option := field as OptionButton
			if option.selected >= 0:
				_working[key] = str(option.get_item_metadata(option.selected))
	if _editor_tab == "squad":
		for entry: Dictionary in _roster_controls:
			var player: Dictionary = entry["player"]
			player["name"] = (entry["name"] as LineEdit).text.strip_edges()
			player["shirtName"] = player["name"]
			player["number"] = int((entry["number"] as SpinBox).value)
			var rating := int((entry["rating"] as SpinBox).value)
			player["rating"] = rating
			_data._fit_attributes(player["attrs"], str(player.get("position", "MC")), rating)
	if _editor_tab == "tactics" and _formation_select != null:
		var tactics: Dictionary = _working.get("tactics", TRSData.TACTIC_DEFAULT).duplicate(true)
		tactics["formation"] = _formation_select.get_item_text(_formation_select.selected)
		_working["tactics"] = tactics

func _sync_kit_colors() -> void:
	var kits: Dictionary = _working.get("kits", {}).duplicate(true)
	for kit_name: String in ["home", "third"]:
		if kits.get(kit_name) is Dictionary:
			kits[kit_name]["primary"] = str(_working.get("primary", "#c8ff3d"))
			kits[kit_name]["secondary"] = str(_working.get("secondary", "#14202b"))
	if kits.get("away") is Dictionary:
		kits["away"]["primary"] = str(_working.get("secondary", "#14202b"))
		kits["away"]["secondary"] = str(_working.get("primary", "#c8ff3d"))
	if kits.get("gk") is Dictionary:
		kits["gk"]["primary"] = str(_working.get("keeper", "#f4f4f4"))
	_working["kits"] = kits

func _save_club() -> void:
	_collect_editor_state()
	_sync_kit_colors()
	if str(_working.get("name", "")).length() < 2:
		_message.text = "O nome do clube precisa ter pelo menos 2 caracteres."
		return
	if str(_working.get("short", "")).length() > 3 or str(_working.get("short", "")).is_empty():
		_message.text = "A sigla precisa ter de 1 a 3 caracteres."
		return
	var numbers: Dictionary = {}
	for player: Dictionary in _working.get("players", []) + _working.get("bench", []):
		var number := int(player.get("number", 0))
		if numbers.has(number):
			_message.text = "Número de camisa duplicado: %d." % number
			return
		numbers[number] = true
	if not _store.save_club(_working, _base_catalog):
		_message.text = "Não foi possível salvar o clube. Verifique o armazenamento local."
		return
	_refresh_catalog()
	catalog_changed.emit()
	_show_browser()
func _build_editor_tab() -> void:
	if _editor_content == null:
		return
	for child in _editor_content.get_children():
		child.queue_free()
	_editor_fields.clear()
	_roster_controls.clear()
	if _editor_tab == "identity":
		var fields := GridContainer.new()
		fields.name = "IdentityForm"
		fields.columns = 2
		fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fields.add_theme_constant_override("h_separation", 14)
		fields.add_theme_constant_override("v_separation", 10)
		_editor_content.add_child(fields)
		_add_text_field(fields, "name", "Nome do clube", str(_working.get("name", "")))
		_add_text_field(fields, "short", "Sigla (3 letras)", str(_working.get("short", "")))
		_add_text_field(fields, "city", "Cidade / origem", str(_working.get("city", "")))
		_add_text_field(fields, "stadiumName", "Estádio", str(_working.get("stadiumName", "")))
		var countries: Array[Dictionary] = _catalog.get("countries", [])
		_country_option = _add_option_field(fields, "country", "País", countries, str(_working.get("country", "MD")))
		_country_option.item_selected.connect(_on_country_selected)
		var leagues := _leagues_for_country(str(_working.get("country", "MD")))
		_league_option = _add_option_field(fields, "league", "Liga", leagues, str(_working.get("league", "meus-clubes")))
		_add_color_field(fields, "primary", "Cor principal", str(_working.get("primary", "#c8ff3d")))
		_add_color_field(fields, "secondary", "Cor secundária", str(_working.get("secondary", "#14202b")))
		_add_color_field(fields, "keeper", "Cor do goleiro", str(_working.get("keeper", "#f4f4f4")))
		var overall_panel := _panel("ClubOverall")
		var overall_content := VBoxContainer.new()
		overall_content.add_child(_label("ClubOverallTitle", "OVR DO TIME", 10, SUB))
		overall_content.add_child(_label("ClubOverallValue", str(_overall(_working)), 30, ACCENT))
		overall_content.add_child(_label("ClubOverallNote", "Média dos 11 titulares", 10, SUB))
		overall_panel.add_child(overall_content)
		fields.add_child(overall_panel)
	elif _editor_tab == "squad":
		_editor_content.add_child(_label("RosterTitle", "ELENCO PRINCIPAL", 15, ACCENT))
		for player: Dictionary in _working.get("players", []):
			_add_player_row(player, false)
		_editor_content.add_child(_label("BenchTitle", "RESERVAS", 15, ACCENT))
		for player: Dictionary in _working.get("bench", []):
			_add_player_row(player, true)
		var add_player := _button("AddBenchPlayer", "+ ADICIONAR RESERVA")
		add_player.pressed.connect(_add_bench_player)
		_editor_content.add_child(add_player)
	elif _editor_tab == "tactics":
		var tactics: Dictionary = _working.get("tactics", TRSData.TACTIC_DEFAULT).duplicate(true)
		_editor_content.add_child(_label("FormationLabel", "FORMAÇÃO", 12, SUB))
		_formation_select = OptionButton.new()
		_formation_select.name = "ClubFormation"
		for formation: String in TRSData.FORMATIONS:
			_formation_select.add_item(formation)
			if formation == str(tactics.get("formation", "4-3-3")):
				_formation_select.select(_formation_select.item_count - 1)
		_style_option(_formation_select)
		_editor_content.add_child(_formation_select)
		_editor_content.add_child(_label("TacticsNote", "A formação é usada pela escalação nativa. Instruções individuais ainda não foram portadas.", 12, SUB))
	elif _editor_tab == "kits":
		_editor_content.add_child(_label("KitsTitle", "PALETA DOS UNIFORMES", 15, ACCENT))
		var fields := GridContainer.new()
		fields.columns = 2
		fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_editor_content.add_child(fields)
		_add_color_field(fields, "primary", "Cor principal", str(_working.get("primary", "#c8ff3d")))
		_add_color_field(fields, "secondary", "Cor secundária", str(_working.get("secondary", "#14202b")))
		_add_color_field(fields, "keeper", "Cor do goleiro", str(_working.get("keeper", "#f4f4f4")))
		_editor_content.add_child(_label("KitsNote", "Padrões, gola, patrocinadores, pintura e moldes do estúdio original ainda não foram portados.", 12, SUB))

func _add_text_field(parent: Control, key: String, caption: String, value: String) -> void:
	var field := VBoxContainer.new()
	field.add_theme_constant_override("separation", 5)
	field.add_child(_label("FieldLabel", caption, 11, SUB))
	var input := LineEdit.new()
	input.name = "Field_" + key
	input.text = value
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.max_length = {"name": 30, "short": 3, "city": 45, "stadiumName": 40}.get(key, 0)
	_style_input(input)
	field.add_child(input)
	parent.add_child(field)
	_editor_fields[key] = input

func _add_color_field(parent: Control, key: String, caption: String, value: String) -> void:
	var field := VBoxContainer.new()
	field.add_theme_constant_override("separation", 5)
	field.add_child(_label("FieldLabel", caption, 11, SUB))
	var picker := ColorPickerButton.new()
	picker.name = "Color_" + key
	picker.color = Color(value)
	picker.custom_minimum_size = Vector2(90, 34)
	field.add_child(picker)
	parent.add_child(field)
	_editor_fields[key] = picker

func _add_option_field(parent: Control, key: String, caption: String, options: Array[Dictionary], selected_id: String) -> OptionButton:
	var field := VBoxContainer.new()
	field.add_theme_constant_override("separation", 5)
	field.add_child(_label("FieldLabel", caption, 11, SUB))
	var option := OptionButton.new()
	option.name = "Field_" + key
	for item: Dictionary in options:
		option.add_item(str(item.get("name", item.get("id", ""))))
		option.set_item_metadata(option.item_count - 1, str(item.get("id", "")))
		if str(item.get("id", "")) == selected_id:
			option.select(option.item_count - 1)
	_style_option(option)
	field.add_child(option)
	parent.add_child(field)
	_editor_fields[key] = option
	return option

func _leagues_for_country(country_id: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for league: Dictionary in _catalog.get("leagues", []):
		if str(league.get("country", "")) == country_id:
			rows.append(league)
	return rows

func _on_country_selected(index: int) -> void:
	var country_id := str(_country_option.get_item_metadata(index))
	_working["country"] = country_id
	var leagues := _leagues_for_country(country_id)
	_league_option.clear()
	for league: Dictionary in leagues:
		_league_option.add_item(str(league.get("name", "")))
		_league_option.set_item_metadata(_league_option.item_count - 1, str(league.get("id", "")))
	if not leagues.is_empty():
		_league_option.select(0)
		_working["league"] = str(leagues[0].get("id", ""))

func _add_player_row(player: Dictionary, bench: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_label("PlayerPosition", str(player.get("position", "MC")), 12, ACCENT))
	var name_field := LineEdit.new()
	name_field.text = str(player.get("name", ""))
	name_field.placeholder_text = "Nome do jogador"
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_input(name_field)
	row.add_child(name_field)
	var number := SpinBox.new()
	number.min_value = 1
	number.max_value = 99
	number.value = int(player.get("number", 1))
	number.custom_minimum_size.x = 74
	_style_spin(number)
	row.add_child(number)
	var rating := SpinBox.new()
	rating.min_value = 1
	rating.max_value = 99
	rating.value = int(player.get("rating", 60))
	rating.custom_minimum_size.x = 80
	_style_spin(rating)
	row.add_child(rating)
	_editor_content.add_child(row)
	_roster_controls.append({"player": player, "name": name_field, "number": number, "rating": rating, "bench": bench})


func _restore_club(id: String) -> void:
	if _store.restore_default(id, _base_catalog):
		_refresh_catalog()
		_render_clubs()

func _delete_club(id: String) -> void:
	if _store.delete_club(id, _base_catalog):
		_refresh_catalog()
		_build_tree()
		_render_clubs()

func _overall(club: Dictionary) -> int:
	var total := 0
	var players: Array = club.get("players", [])
	for player: Dictionary in players:
		total += int(player.get("rating", 0))
	return roundi(float(total) / float(players.size())) if not players.is_empty() else 0

func _league_name(id: String) -> String:
	for league: Dictionary in _catalog.get("leagues", []):
		if str(league.get("id", "")) == id:
			return str(league.get("name", id))
	return id

func _panel(node_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _label(node_name: String, value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

func _button(node_name: String, value: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = value
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", BG)
	button.add_theme_stylebox_override("normal", _button_style(PANEL_2, LINE))
	button.add_theme_stylebox_override("hover", _button_style(ACCENT, ACCENT))
	button.add_theme_stylebox_override("focus", _button_style(ACCENT, ACCENT))
	if primary:
		button.add_theme_stylebox_override("normal", _button_style(ACCENT, ACCENT))
		button.add_theme_color_override("font_color", BG)
	return button

func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style

func _style_input(input: LineEdit) -> void:
	input.add_theme_color_override("font_color", TEXT)
	input.add_theme_color_override("font_placeholder_color", SUB)
	input.add_theme_stylebox_override("normal", _input_style())
	input.add_theme_stylebox_override("focus", _input_style(true))

func _style_option(option: OptionButton) -> void:
	option.add_theme_color_override("font_color", TEXT)
	option.add_theme_stylebox_override("normal", _input_style())
	option.add_theme_stylebox_override("hover", _input_style(true))

func _style_spin(spin: SpinBox) -> void:
	_style_input(spin.get_line_edit())

func _input_style(focused: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_2
	style.border_color = ACCENT if focused else LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
