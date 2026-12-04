extends SceneTree

const PAUSE_SETTINGS_PATH: String = "user://ouut_demo_pause_test.cfg"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(30.0).timeout.connect(func() -> void: push_error("Demo route timed out."); quit(1))
	change_scene_to_file("res://scenes/app/demo_entry.tscn")
	await _tick()
	for choices: Array in [[0], [1, 0], [1, 1], [2]]:
		if not await _play_route(choices):
			break
	var music: AudioStreamPlayer = current_scene.get_node_or_null("TitleScreen/TitleMusic") as AudioStreamPlayer
	if music != null:
		music.stop()
		await create_timer(0.15).timeout
	if FileAccess.file_exists(PAUSE_SETTINGS_PATH):
		DirAccess.remove_absolute(PAUSE_SETTINGS_PATH)
	if _failures == 0:
		print("DEMO_ROUTE_TEST_OK")
	quit(0 if _failures == 0 else 1)


func _play_route(choices: Array) -> bool:
	current_scene.get_node("TitleScreen").start_requested.emit("Éloïse")
	await _tick()
	var demo: Node3D = current_scene as Node3D
	var player: ExplorationPlayer = demo.get_node("Player")
	var intro: Node3D = demo.get_node("Forest/MateosHouse/MateoIntro")
	var chatbox: Control = intro.get_node("DialogueLayer/Chatbox")
	var exit_area: Node3D = demo.get_node("TownExit")
	var ending: Control = demo.get_node("HUD/Ending")
	var settings: Control = demo.get_node_or_null("SettingsOverlay/SettingsPanel") as Control
	var check_settings: bool = choices == [0]
	_expect(player.is_movement_enabled() and not chatbox.visible, "Start must put the player on the walkable trail.")
	if check_settings:
		await _key(KEY_ESCAPE)
		_expect(settings != null and settings.visible and paused, "Escape must open sound settings and pause exploration.")
		if settings != null and settings.visible:
			settings.set("settings_path", PAUSE_SETTINGS_PATH)
			var slider: HSlider = settings.get_node("%MasterVolume") as HSlider
			var original_volume: float = slider.value
			_expect(root.gui_get_focus_owner() == slider, "The volume slider must receive focus.")
			_expect(not (demo.get_node("Ambience") as AudioStreamPlayer).stream_paused, "Ambience must preview volume changes while paused.")
			slider.value = 45.0
			_expect(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.45), "Changing the pause slider must adjust the live mix.")
			slider.value = original_volume
			await _key(KEY_ESCAPE)
			_expect(not settings.visible and not paused, "Escape must close settings and resume exploration.")
	var state: Node = root.get_node("GameState")
	_expect(state.get("mateo_first_impression") == &"", "A new playthrough must clear the previous choice.")
	Input.action_press(&"move_up")
	demo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_expect(not Input.is_action_pressed(&"move_up"), "Focus loss must clear held movement input.")
	_move_to(player, exit_area.global_position + Vector3(0, 0.05, 0))
	await _tick()
	_expect(not ending.visible, "Walking to the exit early must not end the demo.")

	var talk_point: Node3D = intro.get_node_or_null("TalkArea") as Node3D
	if talk_point == null:
		_expect(false, "Mateo must have a separate talk area.")
		return false
	_move_to(player, talk_point.global_position + Vector3(-1.0, 0.05, 0.7))
	await _tick()
	_expect(player.is_movement_enabled(), "Entering range must offer conversation without starting it.")
	var camera: ExplorationCameraRig = demo.get_node("CameraRig")
	var heading: float = camera.get_target_heading()
	await _key(KEY_Q)
	_expect(is_equal_approx(camera.get_target_heading(), heading), "Orbit must be locked while framing the clearing.")
	await _key(KEY_E)
	_expect(not chatbox.visible and player.is_movement_enabled(), "E must not interact with Mateo.")
	await _key(KEY_F)
	_expect(chatbox.visible and not player.is_movement_enabled(), "F must open the in-range conversation.")

	var choice_list: Control = chatbox.get_node("Frame/Choices")
	for option: int in choices:
		for index: int in range(12):
			if choice_list.visible:
				break
			await _key(KEY_SPACE)
		if not choice_list.visible or not choice_list.is_ancestor_of(root.gui_get_focus_owner()):
			_expect(false, "Each new list of choices must focus its first button.")
			return false
		if check_settings:
			var previous_focus: Control = root.gui_get_focus_owner()
			await _key(KEY_ESCAPE)
			_expect(settings != null and settings.visible and paused, "Escape must pause while a dialogue choice is open.")
			if settings != null and settings.visible:
				(settings.get_node("%BackButton") as Button).pressed.emit()
				await process_frame
				_expect(not paused and choice_list.visible and root.gui_get_focus_owner() == previous_focus, "Back must resume the same dialogue choice and restore its focus.")
		await _key(KEY_UP)
		_expect(root.gui_get_focus_owner() == choice_list.get_child(-1), "Up must wrap to the last choice.")
		await _key(KEY_DOWN)
		for index: int in range(option):
			await _key(KEY_DOWN)
		await _key(KEY_ENTER)
		_expect(not choice_list.visible, "Enter must select the focused choice.")
	_expect(state.get("mateo_first_impression") != &"", "The playthrough must record the selected branch.")

	for index: int in range(45):
		if not chatbox.visible:
			break
		await _key(KEY_SPACE)
	_expect(player.is_movement_enabled() and not chatbox.visible, "Finishing a branch must restore walking.")
	_expect((exit_area.get_node("Sign") as Label3D).visible, "The town exit must be marked after meeting Mateo.")
	_move_to(player, exit_area.global_position + Vector3(0, 0.05, 0))
	await _tick()
	_expect(ending.visible and not player.is_movement_enabled(), "The marked town exit must end the demo.")
	await _key(KEY_ENTER)
	await _tick()
	var title_loaded: bool = current_scene.has_node("TitleScreen")
	_expect(title_loaded, "Back to title must allow another playthrough.")
	return title_loaded


func _move_to(player: CharacterBody3D, destination: Vector3) -> void:
	player.global_position = destination
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate() as InputEventKey
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame


func _tick() -> void:
	for index: int in range(5):
		await physics_frame
		await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
