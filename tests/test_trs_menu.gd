extends SceneTree

var checks := 0
var failed := 0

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
	await process_frame
	_check(menu.get("current_screen") == "cover", "native startup matches the original cover screen")
	var play: Button = menu.find_child("CoverPlay", true, false) as Button
	_check(play != null and play.text == "JOGAR", "cover exposes the original JOGAR action")
	if play != null:
		play.pressed.emit()
		await process_frame
		_check(menu.get("current_screen") == "home", "JOGAR transitions from cover to the original home menu")
	var capture_dir := OS.get_environment("TRS_CAPTURE_DIR")
	if not capture_dir.is_empty():
		await RenderingServer.frame_post_draw
		var image: Image = root.get_viewport().get_texture().get_image()
		_check(image.save_png(capture_dir.path_join("main-menu.png")) == OK, "live main-menu frame is captured for parity inspection")
	print("TRS menu tests: %d passed, %d failed" % [checks - failed, failed])
	quit(1 if failed > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("FAIL: " + label)
