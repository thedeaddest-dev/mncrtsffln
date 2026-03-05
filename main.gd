extends Node

signal exit_battle(battle_type: String, foe_current_name: String)
signal fade_exit_from_batle
signal enter_battle


func _ready():
	exit_battle.connect(on_exit_battle)


func on_exit_battle(battle_type: String, foe_current_name: String):
	if battle_type == "Boss" and foe_current_name.ends_with("_elementum"):

		return
	SoundManager.play_current_main()


func children_clear(node):
	for child in node.get_children():
		child.free()


func vibrate_error(node: Control, intensity: float = 5.0, duration: float = 0.5):
	var tween = create_tween()
	var start_position = node.position
	var shake_steps = int(duration * 10)

	for i in shake_steps:
		var direction = 1 if i % 2 == 0 else -1
		tween.tween_property(
			node, "position:x", start_position.x + (intensity * direction), duration / shake_steps
		)

	tween.tween_property(node, "position:x", start_position.x, duration / shake_steps)

	await tween.finished


func fatal_error(_method: String, code: int = 0, _message: String = ""):
	if Loader.loading_full:
		if get_tree().current_scene.name != "login":
			await Loader.scene_loaded
		else:
			Ui.visible = false
			await Loader.kill()
	UiManager.release_all_inputs_block()
	await Server.close_connection_and_logout()
	var error: ErrorPopup = load("res://scenes/popup/error.tscn").instantiate()
	UiManager.add_node_to_ui(error)
	var message = _message if _message else "Fatal error. Failed to retrieve data."
	if code:
		message = "%s (Code: %d)" % [message, code]
	if code == 69:
		error.setup(
			"Update", "A new major update is now available. Please download it to proceed.", 
			"Quit", false, null, get_tree().quit
		)
	elif code == 420:
		error.setup(
			"Update", "The Server configuration has been updated. Please restart game to proceed.", 
			"Quit", false, null, get_tree().quit
		)
	else:
		error.setup("GERROR", message, "GRETRY", false)


func show_popup(
	message: String, 
	title: String = "GERROR", 
	button1: String = "GOKAY", 
	close: bool = true, 
	button2: Variant = null, 
	button1_callable: Variant = null, 
	button2_callable: Variant = null, 
):
	var error: ErrorPopup = load("res://scenes/popup/error.tscn").instantiate()
	UiManager.add_node_to_ui(error)
	error.setup(title, message, button1, close, button2, button1_callable, button2_callable)


func show_blocking_popup(
	message: String, 
	title: String = "GERROR", 
	button1: String = "GOKAY", 
	close: bool = true, 
	button2: Variant = null, 
	button1_callable: Variant = null, 
	button2_callable: Variant = null, 
):
	var error: ErrorPopup = load("res://scenes/popup/error.tscn").instantiate()
	Notifications.show_blocking_popup(error)
	error.setup(title, message, button1, close, button2, button1_callable, button2_callable)


func show_miscrit(new_miscrit: PlayerMiscrit, type: String):
	var popup: NewMiscrit = load("res://scenes/popup/new_miscrit.tscn").instantiate()
	Notifications.show_blocking_popup(popup)
	popup.setup(new_miscrit, type)
