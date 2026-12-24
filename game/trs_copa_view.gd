extends Control
class_name TRSCopaView

signal return_requested

const BG := Color("#060b14")
const PANEL := Color("#0e1727")
const PANEL_2 := Color("#132036")
const LINE := Color("#2c4166")
const TEXT := Color("#eef3fb")
const SUB := Color("#a7b6ca")
const ACCENT := Color("#c8ff3d")
const CYAN := Color("#3ad0ff")
const GOLD := Color("#ffcf4d")
const RED := Color("#ff4d6d")

var current_page := "lobby"
var _data := TRSData.new()
var _germinare := TRSGerminare.new()
var _store := TRSTournament.new()
var _club_store := TRSClubStore.new()
var _base_catalog: Dictionary = {}
var _catalog: Dictionary = {}
var _teams: Array[Dictionary] = []
var _selected: Dictionary = {}
var _current_tournament_id := ""
var _draft: Dictionary = {}
var _root_page: VBoxContainer
var _error_label: Label
var _participant_grid: GridContainer
var _participant_search: LineEdit
var _format: OptionButton
var _mode: OptionButton
var _draw: OptionButton
var _user_team: OptionButton
var _extra_time: CheckBox
var _duration: OptionButton
var _goal_limit: OptionButton
var _germ_tiebreak: OptionButton
var _pace: OptionButton
var _history_panel: VBoxContainer

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	_base_catalog = _data.load_catalog()
	_catalog = _club_store.apply_to_catalog(_base_catalog)
	for club: Dictionary in _catalog.get("clubs", []):
		_teams.append(_team_entry(club))
	_build_shell()
	_show_lobby()
func refresh_catalog() -> void:
	_catalog = _club_store.apply_to_catalog(_data.load_catalog())
	_teams.clear()
	for club: Dictionary in _catalog.get("clubs", []):
		_teams.append(_team_entry(club))
	if current_page == "new" and _participant_grid != null:
		_render_participants(_participant_search.text)

func back() -> void:
	if current_page == "new":
		_show_lobby()
	elif current_page == "view":
		_show_lobby()
	else:
		return_requested.emit()

func _build_shell() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	_root_page = VBoxContainer.new()
	_root_page.add_theme_constant_override("separation", 16)
	margin.add_child(_root_page)

func _clear_page() -> void:
	for child in _root_page.get_children():
		child.queue_free()
	_error_label = null

func _header(title_text: String, action_name: String, action_text: String, callback: Callable) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	_root_page.add_child(header)
	var back_button := _button("CopaBack", "← INÍCIO")
	back_button.pressed.connect(func() -> void: back())
	header.add_child(back_button)
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	title.add_child(_label("CopaKicker", "MODO COPA", 10, ACCENT))
	title.add_child(_label("CopaTitle", title_text, 30, TEXT))
	if not action_text.is_empty():
		var action := _button(action_name, action_text, true)
		action.pressed.connect(callback)
		header.add_child(action)

func _show_lobby() -> void:
	current_page = "lobby"
	_current_tournament_id = ""
	_clear_page()
	_header("Torneios", "CopaNew", "+ NOVO TORNEIO", _show_new)
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	_root_page.add_child(content)
	var tournament_panel := _panel("CopaSavedPanel")
	tournament_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(tournament_panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	tournament_panel.add_child(list)
	list.add_child(_label("CopaSavedTitle", "SEUS TORNEIOS", 15, ACCENT))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(scroll)
	var tournament_list := VBoxContainer.new()
	tournament_list.add_theme_constant_override("separation", 10)
	scroll.add_child(tournament_list)
	var rows := _store.list_tournaments()
	if rows.is_empty():
		tournament_list.add_child(_label("CopaEmpty", "Nenhum torneio ainda. Crie o primeiro!", 14, SUB))
	for tournament: Dictionary in rows:
		tournament_list.add_child(_tournament_card(tournament))
	_history_panel = VBoxContainer.new()
	_history_panel.add_theme_constant_override("separation", 8)
	_history_panel.custom_minimum_size.x = 280
	content.add_child(_panel_with_content("CopaHistoryPanel", "HISTÓRICO", _history_panel, 280))
	var history := _store.history()
	if history.is_empty():
		_history_panel.add_child(_label("CopaHistoryEmpty", "Os campeões aparecerão aqui após a final.", 12, SUB))
	else:
		for entry: Dictionary in history.slice(0, 12):
			_history_panel.add_child(_label("CopaHistoryEntry", "%s  ·  %s" % [str(entry.get("champion", {}).get("name", "Campeão")), str(entry.get("name", "Copa"))], 12, TEXT))

func _tournament_card(tournament: Dictionary) -> Control:
	var card := _panel("Tournament_" + str(tournament.get("id", "")))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	card.add_child(layout)
	var top := HBoxContainer.new()
	layout.add_child(top)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	info.add_child(_label("TournamentName", str(tournament.get("name", "Copa")), 17, TEXT))
	info.add_child(_label("TournamentMode", "%s · %s · %d equipes" % ["Germinare 5x5" if tournament.get("mode") == "germinare" else "Profissional", "Grupos + mata-mata" if tournament.get("format") == "groups" else "Mata-mata", tournament.get("teams", []).size()], 11, SUB))
	var open := _button("CopaOpen_" + str(tournament.get("id", "")), "ABRIR", true)
	open.pressed.connect(_open_tournament.bind(str(tournament.get("id", ""))))
	top.add_child(open)
	var matches: Dictionary = tournament.get("matches", {})
	var done := 0
	for match_data: Dictionary in matches.values():
		if match_data.get("status") == "done":
			done += 1
	var progress := ProgressBar.new()
	progress.custom_minimum_size.y = 6
	progress.show_percentage = false
	progress.max_value = maxf(1.0, float(matches.size()))
	progress.value = done
	progress.add_theme_stylebox_override("background", _flat(Color("#20304a")))
	progress.add_theme_stylebox_override("fill", _flat(ACCENT))
	layout.add_child(progress)
	layout.add_child(_label("TournamentProgress", "%d/%d jogos" % [done, matches.size()], 10, SUB))
	if tournament.get("champion") != null:
		var champion := _store.team(tournament, str(tournament.get("champion", "")))
		layout.add_child(_label("TournamentChampion", "Campeão: %s" % str(champion.get("name", "")), 12, ACCENT))
	else:
		var next_match := _store.next_match(tournament)
		if not next_match.is_empty():
			layout.add_child(_label("TournamentNext", "Próximo: %s × %s · %s" % [_team_name(tournament, str(next_match.get("home", ""))), _team_name(tournament, str(next_match.get("away", ""))), _round_name(tournament, next_match)], 11, SUB))
	return card

func _show_new() -> void:
	current_page = "new"
	_selected.clear()
	_draft = {
		"name": "Copa MATCHDAY 2026", "mode": "pro", "format": "knockout", "draw": "random",
		"extraTime": true, "shootout": true, "germTiebreak": "penalties",
		"minutes": 5, "goalsToWin": 2, "goalLimit": 2, "pace": "normal", "finalStadium": ""
	}
	_clear_page()
	_header("Novo torneio", "CopaCreate", "SORTEAR E CRIAR ▶", _create_tournament)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 16)
	_root_page.add_child(main)
	var rules := _panel("CopaRulesPanel")
	rules.custom_minimum_size.x = 340
	main.add_child(rules)
	var rules_scroll := ScrollContainer.new()
	rules_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rules.add_child(rules_scroll)
	var rule_list := VBoxContainer.new()
	rule_list.add_theme_constant_override("separation", 8)
	rules_scroll.add_child(rule_list)
	rule_list.add_child(_label("CopaRulesTitle", "REGRAS DO TORNEIO", 15, ACCENT))
	_add_line_edit(rule_list, "CupName", "Nome", "Copa MATCHDAY 2026")
	_mode = _add_option(rule_list, "CupMode", "Modo", ["Profissional", "Germinare 5x5"])
	_format = _add_option(rule_list, "CupFormat", "Formato", ["Mata-mata", "Grupos + mata-mata"])
	_draw = _add_option(rule_list, "CupDraw", "Sorteio", ["Aleatório", "Cabeças de chave"])
	_extra_time = CheckBox.new()
	_extra_time.name = "CupExtraTime"
	_extra_time.text = "Prorrogação"
	_extra_time.tooltip_text = "Prorrogação nas partidas eliminatórias profissionais"
	_extra_time.button_pressed = true
	_extra_time.add_theme_color_override("font_color", TEXT)
	rule_list.add_child(_extra_time)
	_duration = _add_option(rule_list, "CupDuration", "Duração Germinare", ["3 min", "5 min", "7 min", "10 min"])
	_duration.select(1)
	_goal_limit = _add_option(rule_list, "CupGoalLimit", "Gols para vencer", ["2 gols", "3 gols", "Sem limite"])
	_germ_tiebreak = _add_option(rule_list, "CupTiebreak", "Desempate Germinare", ["Pênaltis", "Gol de ouro"])
	_pace = _add_option(rule_list, "CupPace", "Ritmo", ["Lento", "Normal", "Rápido"])
	_add_line_edit(rule_list, "CupFinalStadium", "Estádio da final", "")
	_user_team = _add_option(rule_list, "CupUserTeam", "Meu clube", ["Não definido"])
	_error_label = _label("CopaError", "", 12, RED)
	rule_list.add_child(_error_label)
	var participants := _panel("CopaParticipantsPanel")
	participants.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(participants)
	var participant_list := VBoxContainer.new()
	participant_list.add_theme_constant_override("separation", 8)
	participants.add_child(participant_list)
	var participant_header := HBoxContainer.new()
	participant_list.add_child(participant_header)
	participant_header.add_child(_label("CopaParticipantsTitle", "EQUIPES PARTICIPANTES", 15, ACCENT))
	var selected_count := _label("CopaSelectedCount", "0 selecionadas", 11, SUB)
	selected_count.name = "CopaSelectedCount"
	selected_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selected_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	participant_header.add_child(selected_count)
	_participant_search = LineEdit.new()
	_participant_search.name = "CopaTeamSearch"
	_participant_search.placeholder_text = "Buscar equipe…"
	_participant_search.clear_button_enabled = true
	_participant_search.text_changed.connect(func(value: String) -> void: _render_participants(value))
	_style_input(_participant_search)
	participant_list.add_child(_participant_search)
	var participant_scroll := ScrollContainer.new()
	participant_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	participant_list.add_child(participant_scroll)
	_participant_grid = GridContainer.new()
	_participant_grid.columns = 3 if get_viewport_rect().size.x > 1100 else 2
	_participant_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_participant_grid.add_theme_constant_override("h_separation", 8)
	_participant_grid.add_theme_constant_override("v_separation", 8)
	participant_scroll.add_child(_participant_grid)
	_mode.item_selected.connect(_on_mode_changed)
	_render_participants("")
	_update_mode_controls()

func _on_mode_changed(_index: int) -> void:
	_update_mode_controls()
	_render_participants(_participant_search.text)

func _update_mode_controls() -> void:
	var germ := _mode.selected == 1
	_extra_time.visible = not germ
	_duration.visible = germ
	_goal_limit.visible = germ
	_germ_tiebreak.visible = germ
	_user_team.clear()
	_user_team.add_item("Não definido")
	for team_data: Dictionary in _candidate_teams():
		var team_id := str(team_data.get("id", ""))
		if not _selected.has(team_id):
			continue
		_user_team.add_item(str(team_data.get("name", "")))
		_user_team.set_item_metadata(_user_team.item_count - 1, team_id)

func _candidate_teams() -> Array[Dictionary]:
	if _mode != null and _mode.selected == 1:
		var saved: Array[Dictionary] = _germinare.load_squads()
		var output: Array[Dictionary] = []
		for squad: Dictionary in saved:
			output.append({"id": str(squad.get("id", "")), "name": str(squad.get("name", "Time")), "short": str(squad.get("short", "")), "ovr": _germinare.overall(squad, _clubs())})
		return output
	return _teams

func _clubs() -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	for club: Dictionary in _catalog.get("clubs", []):
		output.append(club)
	return output

func _render_participants(query: String) -> void:
	if _participant_grid == null:
		return
	for child in _participant_grid.get_children():
		child.queue_free()
	var candidates := _candidate_teams()
	for team_data: Dictionary in candidates:
		if not query.strip_edges().is_empty() and not (str(team_data.get("name", "")) + " " + str(team_data.get("short", ""))).to_lower().contains(query.strip_edges().to_lower()):
			continue
		var id := str(team_data.get("id", ""))
		var button := _button("CupTeam_" + id, "%s  %s  ·  %d" % ["✓" if _selected.has(id) else "＋", str(team_data.get("short", "")), int(team_data.get("ovr", 0))], _selected.has(id))
		button.tooltip_text = str(team_data.get("name", ""))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_toggle_team.bind(team_data))
		_participant_grid.add_child(button)
	_update_selected_count()

func _toggle_team(team_data: Dictionary) -> void:
	var id := str(team_data.get("id", ""))
	if _selected.has(id):
		_selected.erase(id)
	else:
		_selected[id] = team_data.duplicate(true)
	_render_participants(_participant_search.text)
	if _user_team != null:
		_update_mode_controls()

func _update_selected_count() -> void:
	var count_label := get_node_or_null("CopaSelectedCount")
	if count_label == null:
		count_label = find_child("CopaSelectedCount", true, false)
	if count_label is Label:
		count_label.text = "%d selecionadas" % _selected.size()

func _create_tournament() -> void:
	var candidates := _candidate_teams()
	var selected_ids: Dictionary = {}
	for id: Variant in _selected:
		selected_ids[str(id)] = true
	var teams: Array[Dictionary] = []
	for team_data: Dictionary in candidates:
		if selected_ids.has(str(team_data.get("id", ""))):
			teams.append(team_data.duplicate(true))
	var mode := "germinare" if _mode.selected == 1 else "pro"
	var format := "groups" if _format.selected == 1 else "knockout"
	var draw := "seeded" if _draw.selected == 1 else "random"
	var duration_values := [3, 5, 7, 10]
	var goal_values := [2, 3, 0]
	var pace_values := ["slow", "normal", "fast"]
	var options := {
		"name": _get_text("CupName", "Copa MATCHDAY 2026"), "mode": mode, "format": format,
		"draw": draw, "teams": teams, "extraTime": _extra_time.button_pressed,
		"shootout": true, "germTiebreak": "golden_goal" if _germ_tiebreak.selected == 1 else "penalties",
		"germ": {"minutes": duration_values[_duration.selected], "goalsToWin": goal_values[_goal_limit.selected]},
		"goalLimit": goal_values[_goal_limit.selected], "pace": pace_values[_pace.selected],
		"finalStadium": _get_text("CupFinalStadium", ""),
		"userTeam": "" if _user_team.selected <= 0 else str(_user_team.get_item_metadata(_user_team.selected))
	}
	var result := _store.create(options)
	if result.has("error"):
		_error_label.text = str(result["error"])
		return
	_open_tournament(str(result.get("id", "")))

func _open_tournament(id: String) -> void:
	var tournament := _store.get_tournament(id)
	if tournament.is_empty():
		return
	_current_tournament_id = id
	current_page = "view"
	_clear_page()
	_header(str(tournament.get("name", "Torneio")), "", "", Callable())
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	_root_page.add_child(tabs)
	for tab: Array in [["bracket", "CHAVE"], ["matches", "JOGOS"], ["groups", "GRUPOS"]]:
		var button := _button("CopaTab_" + str(tab[0]), str(tab[1]), true)
		button.pressed.connect(_show_tournament_tab.bind(str(tab[0])))
		tabs.add_child(button)
	var body := ScrollContainer.new()
	body.name = "CopaTournamentBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_page.add_child(body)
	var content := VBoxContainer.new()
	content.name = "CopaTournamentContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	body.add_child(content)
	_show_tournament_tab("bracket")

func _show_tournament_tab(tab: String) -> void:
	var tournament := _store.get_tournament(_current_tournament_id)
	var content := find_child("CopaTournamentContent", true, false) as VBoxContainer
	if tournament.is_empty() or content == null:
		return
	for child in content.get_children():
		child.queue_free()
	if tab == "groups" and tournament.get("format") == "groups":
		for group: Dictionary in tournament.get("groups", []):
			content.add_child(_group_table(tournament, group))
	elif tab == "matches":
		for round_data: Dictionary in tournament.get("rounds", []):
			content.add_child(_round_matches(tournament, round_data))
		for group: Dictionary in tournament.get("groups", []):
			content.add_child(_group_matches(tournament, group))
	else:
		for round_data: Dictionary in tournament.get("rounds", []):
			content.add_child(_round_matches(tournament, round_data))
		if tournament.get("format") == "groups":
			for group: Dictionary in tournament.get("groups", []):
				content.add_child(_group_table(tournament, group))
		if tournament.get("stage") == "done":
			var champion := _store.team(tournament, str(tournament.get("champion", "")))
			content.add_child(_label("CopaChampion", "CAMPEÃO: %s" % str(champion.get("name", "")), 22, GOLD))
		else:
			content.add_child(_label("CopaPendingNote", "As partidas continuam pendentes. A simulação rápida, os melhores momentos e a gravação de resultados de partidas assistidas ainda não estão conectados ao motor nativo.", 12, SUB))

func _round_matches(tournament: Dictionary, round_data: Dictionary) -> Control:
	var panel := _panel("Round_" + str(round_data.get("id", "")))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	panel.add_child(list)
	list.add_child(_label("RoundTitle", str(round_data.get("name", "Rodada")), 15, ACCENT))
	for match_id: String in round_data.get("matches", []):
		var match_data: Dictionary = tournament.get("matches", {}).get(match_id, {})
		list.add_child(_match_row(tournament, match_data))
	return panel

func _group_matches(tournament: Dictionary, group: Dictionary) -> Control:
	var panel := _panel("GroupMatches_" + str(group.get("name", "")))
	var list := VBoxContainer.new()
	panel.add_child(list)
	list.add_child(_label("GroupMatchesTitle", "GRUPO %s · JOGOS" % str(group.get("name", "")), 14, CYAN))
	for match_id: String in group.get("matches", []):
		list.add_child(_match_row(tournament, tournament.get("matches", {}).get(match_id, {})))
	return panel

func _match_row(tournament: Dictionary, match_data: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_label("MatchRound", _round_name(tournament, match_data), 11, SUB))
	var teams := _label("MatchTeams", "%s  %s  %s" % [_team_name(tournament, str(match_data.get("home", ""))), _score_text(match_data), _team_name(tournament, str(match_data.get("away", "")))], 14, TEXT)
	teams.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teams.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(teams)
	row.add_child(_label("MatchStatus", "FINALIZADA" if match_data.get("status") == "done" else "PENDENTE", 10, ACCENT if match_data.get("status") == "done" else SUB))
	return row

func _group_table(tournament: Dictionary, group: Dictionary) -> Control:
	var panel := _panel("GroupTable_" + str(group.get("name", "")))
	var list := VBoxContainer.new()
	panel.add_child(list)
	list.add_child(_label("GroupTitle", "GRUPO %s" % str(group.get("name", "")), 15, CYAN))
	var heading := _label("GroupColumns", "POS  EQUIPE                                      J  V  E  D  GP  GC  SG  PTS", 10, SUB)
	list.add_child(heading)
	for standing: Dictionary in _store.standings(tournament, group):
		var team_data := _store.team(tournament, str(standing.get("id", "")))
		list.add_child(_label("Standing_" + str(standing.get("id", "")), "%2d   %-30s %2d %2d %2d %2d %3d %3d %3d %3d" % [int(standing.get("pos", 0)), str(team_data.get("name", "")), int(standing.get("p", 0)), int(standing.get("w", 0)), int(standing.get("d", 0)), int(standing.get("l", 0)), int(standing.get("gf", 0)), int(standing.get("ga", 0)), int(standing.get("gd", 0)), int(standing.get("pts", 0))], 11, TEXT))
	return panel

func _team_entry(club: Dictionary) -> Dictionary:
	var total := 0
	for player: Dictionary in club.get("players", []):
		total += int(player.get("rating", 0))
	var players: Array = club.get("players", [])
	return {"id": str(club.get("id", "")), "name": str(club.get("name", "")), "short": str(club.get("short", "")), "ovr": roundi(float(total) / float(players.size())) if not players.is_empty() else 0, "primary": str(club.get("primary", "#ffffff")), "secondary": str(club.get("secondary", "#111111")), "city": str(club.get("city", "")), "sourceClub": str(club.get("id", ""))}

func _team_name(tournament: Dictionary, id: String) -> String:
	if id.is_empty():
		return "A definir"
	return str(_store.team(tournament, id).get("short", id))

func _round_name(tournament: Dictionary, match_data: Dictionary) -> String:
	for round_data: Dictionary in tournament.get("rounds", []):
		if str(round_data.get("id", "")) == str(match_data.get("round", "")):
			return str(round_data.get("name", ""))
	return str(match_data.get("label", "Fase de grupos"))

func _score_text(match_data: Dictionary) -> String:
	if match_data.get("status") != "done":
		return "×"
	var result: Dictionary = match_data.get("result", {})
	return "%d  –  %d" % [int(result.get("hs", 0)), int(result.get("as", 0))]

func _get_text(node_name: String, fallback: String) -> String:
	var field := find_child(node_name, true, false) as LineEdit
	return field.text.strip_edges() if field != null else fallback

func _add_line_edit(parent: VBoxContainer, node_name: String, caption: String, value: String) -> void:
	parent.add_child(_label(node_name + "Label", caption, 11, SUB))
	var input := LineEdit.new()
	input.name = node_name
	input.text = value
	_style_input(input)
	parent.add_child(input)

func _add_option(parent: VBoxContainer, node_name: String, caption: String, values: Array[String]) -> OptionButton:
	parent.add_child(_label(node_name + "Label", caption, 11, SUB))
	var option := OptionButton.new()
	option.name = node_name
	for value: String in values:
		option.add_item(value)
	_style_option(option)
	parent.add_child(option)
	return option

func _panel_with_content(node_name: String, title: String, child: Control, width: float) -> PanelContainer:
	var panel := _panel(node_name)
	panel.custom_minimum_size.x = width
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	panel.add_child(list)
	list.add_child(_label(node_name + "Title", title, 15, ACCENT))
	list.add_child(child)
	return panel

func _panel(node_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 14
	style.content_margin_bottom = 14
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

func _flat(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	return style
