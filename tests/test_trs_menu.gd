extends SceneTree

var checks := 0
var failed := 0

func _assign_keyboards(menu: Control, multiplayer: bool) -> void:
	var selection := menu.find_child("ModeAndTeamSelection", true, false) as TRSSelectionView
	var sides: Dictionary = selection.get("_device_sides")
	for device in sides:
		sides[device] = 0
	sides["keyboard-1"] = -1
	sides["keyboard-2"] = 1 if multiplayer else 0
	selection._render_sides()

func _pad_tap(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 2
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventJoypadButton
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
	_check(packed != null, "native menu scene is loadable")
	if packed == null:
		quit(1)
		return
	var menu: Control = packed.instantiate() as Control
	_check(menu != null, "native application opens on a Control menu scene")
	if menu == null:
		quit(1)
		return
	root.add_child(menu)
	current_scene = menu
	await process_frame
	_check(menu.get("current_screen") == "intro", "startup shows the studio before the cover")
	await create_timer(1.85).timeout
	var startup_credit := menu.find_child("OpeningCredit", true, false) as Label
	_check(startup_credit != null and startup_credit.modulate.a > 0.0 and startup_credit.text == "Criado por Julio Cafa", "the creator credit follows the studio mark")
	while menu.get("current_screen") == "intro":
		await process_frame
	_check(menu.get("current_screen") == "cover", "the cover becomes interactive after the credits")
	var play: Button = menu.find_child("CoverPlay", true, false) as Button
	_check(play != null and play.text == "JOGAR", "cover exposes the original JOGAR action")
	var menu_effect := menu.get("_menu_effect") as AudioStreamPlayer
	_check(menu_effect.stream != null and menu_effect.stream.resource_path.ends_with("menu_focus.ogg"), "initial gamepad focus triggers the focus effect")
	if play != null:
		var confirm := InputEventJoypadButton.new()
		confirm.device = 2
		confirm.button_index = JOY_BUTTON_A
		confirm.pressed = true
		Input.parse_input_event(confirm)
		Input.flush_buffered_events()
		var release := confirm.duplicate() as InputEventJoypadButton
		release.pressed = false
		Input.parse_input_event(release)
		Input.flush_buffered_events()
		await process_frame
		_check(menu.get("current_screen") == "home", "JOGAR transitions from cover to the original home menu")
		_check(menu_effect.stream.resource_path.ends_with("menu_confirm.ogg"), "gamepad confirmation triggers a distinct effect")
	var capture_dir := OS.get_environment("TRS_CAPTURE_DIR")
	await _capture_screen(capture_dir, "main-menu.png")
	menu._on_home_action_requested(&"settings")
	var settings := menu.get("_settings_body") as VBoxContainer
	(settings.get_child(1) as Button).pressed.emit()
	_check((settings.get_child(2) as Label).text.contains("B → A"), "controls document the gamepad fake shot")
	await _capture_screen(capture_dir, "shot-controls.png")
	(settings.get_child(1) as Button).pressed.emit()
	_check((settings.get_child(1) as Label).text.contains("quatro segundos"), "celebration combinations are available under Settings > Controls")
	await _capture_screen(capture_dir, "celebration-controls.png")
	menu._return_to_home()
	var quick := menu.find_child("HomeOption_01", true, false) as Button
	_check(quick != null, "home exposes the original quick-match entry")
	if quick != null:
		menu_effect.stop()
		await create_timer(0.08).timeout
		quick.mouse_entered.emit()
		_check(menu_effect.stream.resource_path.ends_with("menu_focus.ogg"), "mouse hover uses the same effect as navigation focus")
		quick.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "sides", "quick match opens the original side-assignment step")
	await _capture_screen(capture_dir, "side-assignment.png")
	_check(menu.get("flow_kind") == "quick", "quick-match route preserves its flow kind")
	_assign_keyboards(menu, false)
	var move_device_right := InputEventKey.new()
	move_device_right.keycode = KEY_D
	move_device_right.physical_keycode = KEY_D
	move_device_right.pressed = true
	Input.parse_input_event(move_device_right)
	await process_frame
	var device_card := menu.find_child("DeviceCard_keyboard-1", true, false) as HBoxContainer
	_check(device_card != null and device_card.get_parent().name == "SideCards_neutral", "D moves the first keyboard from home to neutral")
	var move_device_left := InputEventKey.new()
	move_device_left.keycode = KEY_A
	move_device_left.physical_keycode = KEY_A
	move_device_left.pressed = true
	Input.parse_input_event(move_device_left)
	await process_frame
	device_card = menu.find_child("DeviceCard_keyboard-1", true, false) as HBoxContainer
	_check(device_card != null and device_card.get_parent().name == "SideCards_home", "A returns the first keyboard from neutral to home")
	var sides_continue := menu.find_child("SidesContinue", true, false) as Button
	_check(sides_continue != null, "side assignment exposes its continue action")
	if sides_continue != null:
		sides_continue.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "select", "side assignment continues into team selection")
	await _capture_screen(capture_dir, "team-selection.png")
	_check(menu.get("home_club_id") == "br-flamengo", "team selection starts with the source home club")
	_check(menu.get("away_club_id") == "br-palmeiras", "team selection starts with the source away club")
	_pad_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(menu.get("home_club_id") != "br-flamengo" and menu.get("away_club_id") == "br-palmeiras", "gamepad changes only the active club")
	_pad_tap(JOY_BUTTON_DPAD_LEFT)
	_check(menu.get("home_club_id") == "br-flamengo", "gamepad can return to the initial club")
	_pad_tap(JOY_BUTTON_A)
	_check((menu.find_child("PickerHint", true, false) as Label).text.contains("visitante"), "first gamepad confirmation moves to the visitor")
	_pad_tap(JOY_BUTTON_A)
	_check(menu.get("current_screen") == "versus", "second gamepad confirmation opens the quick-match preview")
	_pad_tap(JOY_BUTTON_B)
	_check(menu.get("current_screen") == "select", "gamepad back returns to the club selector")
	_pad_tap(JOY_BUTTON_A)
	_check(menu.get("current_screen") == "versus", "club confirmation remains focused after returning from preview")
	_pad_tap(JOY_BUTTON_B)
	_pad_tap(JOY_BUTTON_Y)
	var club_tiles := menu.find_child("ClubTiles", true, false) as GridContainer
	_check(club_tiles != null and club_tiles.get_child_count() == 20, "team picker opens on the source Brazil A league filter")
	var search := menu.find_child("SelectSearch", true, false) as LineEdit
	if search != null:
		search.text_changed.emit("sao paulo")
		await process_frame
	_check(club_tiles != null and menu.find_child("ClubTile_br-saopaulo", true, false) != null, "accent-insensitive team search finds São Paulo")
	if search != null:
		search.text_changed.emit("")
		await process_frame
	var select_away := menu.find_child("SelectSideAway", true, false) as Button
	if select_away != null:
		select_away.pressed.emit()
	var corinthians := menu.find_child("ClubTile_br-corinthians", true, false) as Button
	_check(corinthians != null, "team picker includes source catalog clubs")
	if corinthians != null:
		corinthians.pressed.emit()
		await process_frame
	_check(menu.get("away_club_id") == "br-corinthians", "choosing a club assigns it to the selected away side")
	var swap := menu.find_child("SelectSwap", true, false) as Button
	if swap != null:
		swap.pressed.emit()
		await process_frame
	_check(menu.get("home_club_id") == "br-corinthians" and menu.get("away_club_id") == "br-flamengo", "team swap exchanges home and away clubs")
	var select_back := menu.find_child("SelectBack", true, false) as Button
	_check(select_back != null, "team picker exposes a back action")
	if select_back != null:
		select_back.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "sides", "back from team selection returns to side assignment")
	var sides_back := menu.find_child("SidesBack", true, false) as Button
	if sides_back != null:
		sides_back.pressed.emit()
		await process_frame
	var multi_action := menu.find_child("HomeOption_02", true, false) as Button
	_check(multi_action != null, "home exposes the original local multiplayer entry")
	if multi_action != null:
		multi_action.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "sides" and menu.get("flow_kind") == "multi", "local multiplayer opens side assignment with its distinct mode")
	_assign_keyboards(menu, true)
	var multi_sides_continue := menu.find_child("SidesContinue", true, false) as Button
	if multi_sides_continue != null:
		multi_sides_continue.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "select", "local multiplayer advances from device assignment to club selection")
	var multi_select_continue := menu.find_child("SelectContinue", true, false) as Button
	if multi_select_continue != null:
		multi_select_continue.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "versus", "local multiplayer advances from club selection to versus")
	var multi_home_control := menu.find_child("VersusHomeControl", true, false) as Label
	var multi_away_control := menu.find_child("VersusAwayControl", true, false) as Label
	_check(multi_home_control != null and multi_home_control.text == "TECLADO", "multiplayer pregame identifies the first keyboard on the home side")
	_check(multi_away_control != null and multi_away_control.text == "TECLADO 2 (SETAS)", "multiplayer pregame identifies the arrow-key keyboard on the away side")
	await _capture_screen(capture_dir, "versus-multiplayer.png")
	var multi_start := menu.find_child("VersusPlay", true, false) as Button
	_check(multi_start != null and multi_start.text == "JOGAR", "multiplayer versus exposes the original play action")
	if multi_start != null:
		multi_start.pressed.emit()
		for _frame in 3:
			await process_frame
	var multi_match := current_scene as TRSMatchView
	_check(multi_match != null and multi_match.human_controllers.size() == 2, "the full menu flow launches a match for both local keyboards")
	if multi_match == null:
		print("TRS menu test stopped after local multiplayer launch")
		quit(1)
		return
	_check(multi_match.match_state.humans.size() == 2, "local multiplayer assignments reach both teams in the match model")
	multi_match.queue_free()
	await process_frame
	menu = packed.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var multi_cover_play := menu.find_child("CoverPlay", true, false) as Button
	if multi_cover_play != null:
		multi_cover_play.pressed.emit()
		await process_frame
	var watch := menu.find_child("HomeOption_03", true, false) as Button
	if watch != null:
		watch.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "select", "watch mode skips side assignment like the original")
	_check(menu.get("flow_kind") == "watch", "watch route keeps both teams AI-controlled")
	_check(menu.get("human_side") == "", "watch route assigns no human side")
	var watch_home_button := menu.find_child("SelectSideHome", true, false) as Button
	if watch_home_button != null:
		watch_home_button.pressed.emit()
	var watch_corinthians := menu.find_child("ClubTile_br-corinthians", true, false) as Button
	if watch_corinthians != null:
		watch_corinthians.pressed.emit()
		await process_frame
	var watch_away_button := menu.find_child("SelectSideAway", true, false) as Button
	if watch_away_button != null:
		watch_away_button.pressed.emit()
	var watch_flamengo := menu.find_child("ClubTile_br-flamengo", true, false) as Button
	if watch_flamengo != null:
		watch_flamengo.pressed.emit()
		await process_frame
	var start_match := menu.find_child("SelectContinue", true, false) as Button
	_check(start_match != null, "team selection exposes its original continue action")
	if start_match != null:
		start_match.pressed.emit()
	_check(menu.get("current_screen") == "versus", "confirming clubs opens the original pregame versus screen")
	if menu.get("current_screen") != "versus":
		print("TRS menu test stopped before the pregame screen")
		quit(1)
		return
	var versus_play := menu.find_child("VersusPlay", true, false) as Button
	var home_lineup := menu.find_child("VersusLineup_home", true, false) as VBoxContainer
	var away_lineup := menu.find_child("VersusLineup_away", true, false) as VBoxContainer
	_check(versus_play != null and versus_play.text == "ASSISTIR", "watch flow preserves the original versus action")
	_check(home_lineup != null and home_lineup.get_child_count() == 11, "versus screen shows the selected home starting eleven")
	_check(away_lineup != null and away_lineup.get_child_count() == 11, "versus screen shows the selected away starting eleven")
	var home_name := menu.find_child("VersusHomeClub", true, false) as Label
	var away_name := menu.find_child("VersusAwayClub", true, false) as Label
	_check(home_name != null and home_name.text == "Corinthians", "versus header shows the selected home club")
	_check(away_name != null and away_name.text == "Flamengo", "versus header shows the selected away club")
	var player_preview := menu.find_child("VersusPreview", true, false) as TRSMatchView
	_check(player_preview != null and player_preview.actor_nodes.size() == 2, "versus view renders both selected clubs with the original native player models")
	if player_preview != null:
		_check(player_preview.match_state.teams[0]["club"]["id"] == "br-corinthians" and player_preview.match_state.teams[1]["club"]["id"] == "br-flamengo", "3D pregame players use the selected clubs")
	await _capture_screen(capture_dir, "versus.png")
	var versus_back := menu.find_child("VersusBack", true, false) as Button
	if versus_back != null:
		versus_back.pressed.emit()
		await process_frame
	_check(menu.get("current_screen") == "select", "versus back returns to team selection")
	if start_match != null:
		start_match.pressed.emit()
		await process_frame
	versus_play = menu.find_child("VersusPlay", true, false) as Button
	_check(versus_play != null, "versus screen exposes the match start action")
	var duration_option := menu.find_child("VersusMinutes", true, false) as OptionButton
	var difficulty_option := menu.find_child("VersusDifficulty", true, false) as OptionButton
	if duration_option != null:
		duration_option.select(0)
	if difficulty_option != null:
		difficulty_option.select(4)
	if versus_play != null:
		versus_play.pressed.emit()
		for _frame in 3:
			await process_frame
	var match_view := current_scene as TRSMatchView
	_check(match_view != null, "starting the versus screen opens the native match scene")
	if match_view != null:
		var match_state: TRSMatch = match_view.get("match_state")
		_check(match_state.teams[0]["club"]["id"] == "br-corinthians" and match_state.teams[1]["club"]["id"] == "br-flamengo", "watch match starts with the selected clubs")
		_check(match_view.get("human_controllers").is_empty(), "watch match starts with AI controlling both clubs")
		_check(match_state.opts["minutes"] == 4 and match_state.opts["difficulty"] == "legend", "versus duration and AI difficulty reach the match model")
	var watch_scene := current_scene as Node
	if watch_scene != null:
		watch_scene.queue_free()
	if menu != null:
		menu.queue_free()
	await process_frame
	var germ_menu := packed.instantiate() as Control
	root.add_child(germ_menu)
	current_scene = germ_menu
	await process_frame
	var germ_cover_play := germ_menu.find_child("CoverPlay", true, false) as Button
	if germ_cover_play != null:
		germ_cover_play.pressed.emit()
		await process_frame
	var germ_button := germ_menu.find_child("HomeOption_05", true, false) as Button
	_check(germ_button != null, "home exposes the original Germinare mode entry")
	if germ_button != null:
		germ_button.pressed.emit()
		await process_frame
	_check(germ_menu.get("current_screen") == "germinare", "Germinare opens its original quintet-building screen")
	var germ_view := germ_menu.find_child("GerminareSquadSelection", true, false) as TRSGerminareView
	_check(germ_view != null and germ_view.find_child("GerminareBrowser", true, false) != null, "Germinare screen includes both squad panels and the player browser")
	if germ_view != null:
		var initial_focus := root.gui_get_focus_owner()
		_check(initial_focus == germ_view.get("_back_button"), "opening Germinare gives the controller a visible focus")
		var right := InputEventJoypadButton.new()
		right.button_index = JOY_BUTTON_DPAD_RIGHT
		right.pressed = true
		Input.parse_input_event(right)
		await process_frame
		right = InputEventJoypadButton.new()
		right.button_index = JOY_BUTTON_DPAD_RIGHT
		right.pressed = false
		Input.parse_input_event(right)
		_check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner() != initial_focus, "controller direction moves focus in Germinare")
		var cancel := InputEventJoypadButton.new()
		cancel.button_index = JOY_BUTTON_B
		cancel.pressed = true
		Input.parse_input_event(cancel)
		await process_frame
		_check(germ_menu.current_screen == &"home", "controller cancel returns from Germinare")
		cancel = InputEventJoypadButton.new()
		cancel.button_index = JOY_BUTTON_B
		cancel.pressed = false
		Input.parse_input_event(cancel)
		germ_button.pressed.emit()
		await process_frame
		_check(root.gui_get_focus_owner() == germ_view.get("_back_button"), "reopening Germinare restores controller focus")
		germ_view.call("_random_squads")
		var germ_squads: Dictionary = germ_view.get("_squads")
		var germ_model := TRSGerminare.new()
		_check(germ_model.validate(germ_squads["A"], germ_squads["B"]).is_empty(), "random Germinare quintets satisfy the source roster rules")
		_check(germ_model.validate(germ_squads["B"], germ_squads["A"]).is_empty(), "random Germinare quintets have no player duplicated across teams")
		var germ_players: Array = germ_view.get("_players")
		if not germ_players.is_empty():
			var preview_record: Dictionary = germ_players[0]
			germ_view.call("_show_player_preview", preview_record["player"], preview_record["club"])
			var preview_view := germ_view.get("_preview_view") as TRSMatchView
			var preview_actor: Node3D = preview_view.actor_nodes.values()[0]
			var preview_yaw := preview_actor.rotation.y
			await process_frame
			_check(not is_equal_approx(preview_yaw, preview_actor.rotation.y), "Germinare player preview rotates continuously like the original studio")
		await _capture_screen(capture_dir, "germinare-selection.png")
		var germ_scroll := germ_view.find_child("GerminareScroll", true, false) as ScrollContainer
		if germ_scroll != null:
			germ_scroll.scroll_vertical = int(germ_scroll.get_v_scroll_bar().max_value)
			await process_frame
			await _capture_screen(capture_dir, "germinare-lower-panel.png")
			germ_scroll.scroll_vertical = 0
			await process_frame
		germ_view.call("_start_match")
		await process_frame
		_check(germ_menu.get("current_screen") == "sides", "Germinare routes through the original device-side assignment screen")
		var selection_view := germ_menu.find_child("ModeAndTeamSelection", true, false) as TRSSelectionView
		if selection_view != null:
			selection_view.back()
			await process_frame
			_check(germ_menu.get("current_screen") == "germinare" and germ_view.visible, "back from Germinare side assignment returns to the roster editor")
			germ_view.call("_start_match")
			await process_frame
			_check(germ_menu.get("current_screen") == "sides", "Germinare can reopen side assignment without losing custom squads")
			_assign_keyboards(germ_menu, true)
			await _capture_screen(capture_dir, "germinare-sides.png")
			var continue_button := selection_view.find_child("SidesContinue", true, false) as Button
			if continue_button != null:
				continue_button.pressed.emit()
		for _frame in 3:
			await process_frame
	var germ_match := current_scene as TRSMatchView
	_check(germ_match != null, "starting Germinare opens the native match scene")
	if germ_match != null:
		_check(germ_match.match_state.mode.get("id") == "germinare", "Germinare launch selects the source five-a-side rules")
		_check(germ_match.match_state.teams[0]["players"].size() == 5 and germ_match.match_state.teams[1]["players"].size() == 5, "custom Germinare squads reach the match as five-player teams")
		_check(germ_match.human_controllers.size() == 2 and germ_match.match_state.humans.size() == 2, "Germinare sends both assigned local devices into the custom match")
		_check(germ_match.match_state.human("local-keyboard-1")["ti"] == 0 and germ_match.match_state.human("local-keyboard-2")["ti"] == 1, "side assignment maps keyboard one home and keyboard two away")
		_check(germ_match.match_state.mode.get("periodLen") == 300 and germ_match.match_state.mode.get("endGoals") == 2, "Germinare duration and goals-to-win settings reach the match rules")
		await _capture_screen(capture_dir, "germinare-match.png")
		var bed := germ_match.audio.get_child(0) as AudioStreamPlayer
		var playback: WeakRef = weakref(bed.get_stream_playback()) if bed.playing else null
		germ_match.queue_free()
		await process_frame
		var deadline := Time.get_ticks_msec() + 1000
		while playback != null and playback.get_ref() != null and Time.get_ticks_msec() < deadline:
			await process_frame
	print("TRS menu tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _capture_screen(directory: String, filename: String) -> void:
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image: Image = root.get_viewport().get_texture().get_image()
	_check(image.save_png(directory.path_join(filename)) == OK, "live %s frame is captured for parity inspection" % filename)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
