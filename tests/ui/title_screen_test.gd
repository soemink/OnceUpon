extends SceneTree

const DEMO_FONT_PATH: String = "res://assets/fonts/dupincel_medium_book.otf"

const TEST_SETTINGS_PATH: String = "user://ouut_1_title_screen_test.cfg"

var _failures: int = 0
var _start_requests: int = 0
var _submitted_name: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/app/main.tscn") as PackedScene
	var main: Control = main_scene.instantiate() as Control
	var title: Control = main.get_node_or_null("TitleScreen") as Control
	if title == null:
		_expect(false, "Application must launch the title screen instead of the placeholder label.")
		main.free()
		quit(1)
		return

	# Use an isolated configuration file; never overwrite the player's preferences.
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	var panel: Control = title.get_node("SettingsPanel") as Control
	panel.set("settings_path", TEST_SETTINGS_PATH)
	var original_volume: float = AudioServer.get_bus_volume_db(0)
	var original_mute: bool = AudioServer.is_bus_mute(0)
	var initial_settings: ConfigFile = ConfigFile.new()
	initial_settings.set_value("audio", "master_volume", 25.0)
	_expect(initial_settings.save(TEST_SETTINGS_PATH) == OK, "Test volume preferences must save.")
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame

	var start: Button = title.get_node("%StartButton") as Button
	var settings: Button = title.get_node("%SettingsButton") as Button
	var quit_button: Button = title.get_node("%QuitButton") as Button
	if "--quit-check" in OS.get_cmdline_user_args():
		print("TITLE_SCREEN_QUIT_REQUESTED")
		quit_button.pressed.emit()
		await create_timer(2.0).timeout
		_expect(false, "Quit must exit the desktop game.")
		quit(1)
		return

	var music: AudioStreamPlayer = title.get_node_or_null("TitleMusic") as AudioStreamPlayer
	_expect(music != null, "Title screen must own its music player.")
	if music != null:
		_expect(music.playing, "Title music must start when the title screen is ready.")
		_expect(music.bus == &"Master", "Title music must obey the existing Master volume.")
		_expect(is_equal_approx(music.volume_db, 0.0), "Title music must preserve the recording's gain.")
		var stream: AudioStreamOggVorbis = music.stream as AudioStreamOggVorbis
		_expect(stream != null, "Title music must use the supplied recording exported as OGG.")
		if stream != null:
			_expect(stream.loop and is_zero_approx(stream.loop_offset), "Title music must repeat the full recording.")
		music.seek(5.0)
	_expect(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.25), "Title startup must restore saved Master volume.")
	_expect(not AudioServer.is_bus_mute(0), "A nonzero saved volume must unmute music.")

	_expect(start.text == "Start Game", "Start Game must have the story's label.")
	_expect(settings.text == "Settings", "Settings must have the story's label.")
	_expect(quit_button.text == "Quit", "Quit must have the story's label.")
	_expect(root.gui_get_focus_owner() == start, "Start Game must receive initial keyboard focus.")
	_expect(start.get_node("LeftOrnament").visible, "Selected button must show the gold ornaments.")
	_expect(not settings.get_node("LeftOrnament").visible, "Unselected buttons must hide ornaments.")

	_send_key(KEY_DOWN)
	await process_frame
	_expect(root.gui_get_focus_owner() == settings, "Down arrow must move from Start Game to Settings.")
	_expect(settings.get_node("LeftOrnament").visible, "Gold ornaments must follow keyboard focus.")
	_expect(not start.get_node("LeftOrnament").visible, "Previous selection must lose its ornaments.")
	start.mouse_entered.emit()
	await process_frame
	_expect(root.gui_get_focus_owner() == start, "Mouse hover must select the hovered button.")

	start.pressed.emit()
	await process_frame
	var notice: AcceptDialog = title.get_node("StartNotice") as AcceptDialog
	_expect(notice.visible, "Start Game must show the approved intro-coming-soon notice.")
	_expect_music_continues(music, "opening the intro notice")
	_expect(start.disabled and settings.disabled, "Intro notice must block the underlying menu.")
	_expect(notice.dialog_close_on_escape, "Intro notice must enable the engine's Escape handling.")
	notice.get_ok_button().pressed.emit()
	await process_frame
	_expect(not notice.visible, "Back must close the intro notice.")
	_expect(root.gui_get_focus_owner() == start, "Closing the notice must restore Start Game focus.")
	_expect(not settings.disabled, "Closing the notice must enable the menu again.")
	_expect_music_continues(music, "closing the intro notice")

	# Starting a playable demo requires a name first.
	title.connect("start_requested", _record_start_request)
	start.pressed.emit()
	await process_frame
	var prompt: Control = title.get_node_or_null("PlayerNamePrompt") as Control
	_expect(prompt != null and prompt.visible, "Start Game must open the player name prompt.")
	if prompt != null:
		var name_input: LineEdit = prompt.get_node("%NameInput") as LineEdit
		var confirm: Button = prompt.get_node("%ConfirmButton") as Button
		_expect(root.gui_get_focus_owner() == name_input, "The name field must receive initial focus.")
		_expect(start.disabled and settings.disabled, "The name prompt must block the title menu.")
		_expect(confirm.disabled and _start_requests == 0, "An empty name must not start the game.")
		_send_key(KEY_SPACE)
		_send_key(KEY_ENTER)
		await process_frame
		_expect(confirm.disabled and _start_requests == 0, "A whitespace-only name must not start the game.")
		_send_key(KEY_ESCAPE)
		await process_frame
		_expect(not prompt.visible and root.gui_get_focus_owner() == start, "Escape must return focus to Start Game.")
		start.pressed.emit()
		_expect(name_input.text.is_empty(), "Reopening the prompt must clear a cancelled name.")
		name_input.text = "  Éloïse  "
		name_input.text_changed.emit(name_input.text)
		_expect(not confirm.disabled, "A valid name must enable confirmation.")
		_send_key(KEY_ENTER)
		await process_frame
		_expect(_start_requests == 1 and _submitted_name == "Éloïse", "Enter must submit the trimmed name exactly once.")
		_expect(not prompt.visible, "Confirmation must close the name prompt.")
	_expect(not notice.visible, "A connected demo must bypass the standalone notice.")
	title.disconnect("start_requested", _record_start_request)

	_send_mouse_click(settings.get_global_rect().get_center())
	await process_frame
	_expect(panel.visible, "Settings must open its panel.")
	_expect_music_continues(music, "opening Settings")
	_expect(start.disabled and settings.disabled and quit_button.disabled, "Settings must disable all menu buttons.")
	_expect(panel.is_ancestor_of(root.gui_get_focus_owner()), "Focus must remain inside the settings panel.")
	_send_key(KEY_TAB)
	await process_frame
	_expect(panel.is_ancestor_of(root.gui_get_focus_owner()), "Tab must not escape into the title buttons.")
	var volume: HSlider = panel.get_node("%MasterVolume") as HSlider
	volume.value = 0.0
	_expect(AudioServer.is_bus_mute(0), "Zero volume must mute the master audio bus.")
	_expect_music_continues(music, "muting Master volume")
	var back: Button = panel.get_node("%BackButton") as Button
	back.pressed.emit()
	await process_frame
	_expect(not panel.visible, "Back must close Settings.")
	_expect_music_continues(music, "closing Settings")
	_expect(root.gui_get_focus_owner() == settings, "Back must restore Settings-button focus.")
	var saved: ConfigFile = ConfigFile.new()
	_expect(saved.load(TEST_SETTINGS_PATH) == OK, "Closing Settings must persist the preferences.")
	_expect(is_equal_approx(float(saved.get_value("audio", "master_volume", -1.0)), 0.0), "Saved volume must match the slider.")

	settings.pressed.emit()
	await process_frame
	_send_key(KEY_ESCAPE)
	await process_frame
	_expect(not panel.visible, "Escape must close Settings.")
	_expect(root.gui_get_focus_owner() == settings, "Escape must restore menu focus.")

	var settings_scene: PackedScene = load("res://scenes/ui/settings/settings_panel.tscn") as PackedScene
	var restored: Control = settings_scene.instantiate() as Control
	restored.set("settings_path", TEST_SETTINGS_PATH)
	root.add_child(restored)
	_expect(root.gui_get_focus_owner() == restored.get_node("%MasterVolume"), "Standalone Settings must receive keyboard focus.")
	_expect(is_equal_approx((restored.get_node("%MasterVolume") as HSlider).value, 0.0), "A new settings instance must restore saved volume.")
	restored.queue_free()
	await process_frame

	for window_size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(800, 600), Vector2i(1600, 720)]:
		root.size = window_size
		await process_frame
		await process_frame
		var artwork: Control = title.get_node("Aspect/Artwork") as Control
		_expect(absf(artwork.size.x / artwork.size.y - 16.0 / 9.0) < 0.01, "Artwork must keep its 16:9 proportions at " + str(window_size))
		_expect(artwork.get_global_rect().encloses(start.get_global_rect()), "Start Game must remain within the artwork after resize.")
		_expect(artwork.get_global_rect().encloses(quit_button.get_global_rect()), "Quit must remain within the artwork after resize.")

	root.size = Vector2i(1920, 1080)
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		start.grab_focus()
		await _capture("title_screen")
		settings.pressed.emit()
		await process_frame
		await _capture("title_settings")
		back.pressed.emit()
		start.grab_focus()
		start.pressed.emit()
		await process_frame
		await _capture("title_start_notice")
		notice.hide()

	if music != null and music.stream != null:
		# Cross the actual recording boundary rather than waiting for a full song.
		music.seek(music.stream.get_length() - 0.05)
		# Seeking creates a fresh playback instance; inspect that instance's loops.
		var previous_loops: int = music.get_stream_playback().get_loop_count()
		await create_timer(0.25).timeout
		_expect(music.playing, "Title music must remain active across the recording boundary.")
		_expect(music.get_stream_playback().get_loop_count() > previous_loops, "Title music must actually loop at the recording boundary.")
	root.remove_child(main)
	if music != null:
		_expect(not music.playing, "Leaving the title scene must stop its music.")
	main.free()
	var restored_main: Control = main_scene.instantiate() as Control
	var restored_title: Control = restored_main.get_node("TitleScreen") as Control
	restored_title.get_node("SettingsPanel").set("settings_path", TEST_SETTINGS_PATH)
	root.add_child(restored_main)
	var restored_music: AudioStreamPlayer = restored_title.get_node_or_null("TitleMusic") as AudioStreamPlayer
	if restored_music != null:
		_expect(restored_music.playing, "A fresh title instance must start its music.")
	_expect(AudioServer.is_bus_mute(0), "A fresh title instance must preserve the saved mute preference.")
	restored_main.free()
	var demo_entry: PackedScene = load("res://scenes/app/demo_entry.tscn") as PackedScene
	change_scene_to_packed(demo_entry)
	await scene_changed
	var demo_title: Control = current_scene.get_node("TitleScreen") as Control
	(demo_title.get_node("%StartButton") as Button).pressed.emit()
	var demo_prompt: Control = demo_title.get_node_or_null("PlayerNamePrompt") as Control
	if demo_prompt != null:
		var demo_name: LineEdit = demo_prompt.get_node("%NameInput") as LineEdit
		_expect(demo_name.get_theme_font("font").resource_path == DEMO_FONT_PATH, "The name field must use the supplied demo font.")
		var demo_settings_back: Button = demo_title.get_node("SettingsPanel/Center/Panel/Margin/Content/BackButton") as Button
		_expect(demo_settings_back.get_theme_font("font").resource_path == DEMO_FONT_PATH, "The settings theme must inherit the supplied demo font.")
		demo_name.text = "Rowan"
		demo_name.text_changed.emit(demo_name.text)
		(demo_prompt.get_node("%ConfirmButton") as Button).pressed.emit()
		await process_frame
		await process_frame
		await process_frame
		_expect(current_scene != null and current_scene.name == &"DemoMap", "Confirming a name must enter the forest demo.")
		var game_state: Node = root.get_node_or_null("GameState")
		_expect(game_state != null, "The game must have session state after leaving the title screen.")
		if game_state != null:
			_expect(game_state.call("format_dialogue", "Hello, {player_name}.") == "Hello, Rowan.", "Dialogue must use the name entered before the scene change.")
		await _check_mateo_intro()
	else:
		_expect(false, "Start Game in the configured demo must open the player name prompt.")
	# Let the audio mixer release stopped playbacks before the runner exits.
	await create_timer(0.5).timeout
	AudioServer.set_bus_volume_db(0, original_volume)
	AudioServer.set_bus_mute(0, original_mute)
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	if _failures == 0:
		print("TITLE_SCREEN_TEST_OK")
	quit(0 if _failures == 0 else 1)


func _check_mateo_intro() -> void:
	var encounter_path: String = "Forest/MateosHouse/MateoIntro"
	var first_encounter: Node3D = current_scene.get_node_or_null(encounter_path) as Node3D
	_expect(first_encounter != null, "Confirming the name must start Mateo's encounter at his house.")
	if first_encounter == null:
		return
	await _check_clearing_art(first_encounter)
	for route: String in ["Approach him", "Come out from behind the tree", "Continue hiding", "Keep watching"]:
		var encounter: Node3D = current_scene.get_node(encounter_path) as Node3D
		await _check_forest_route(encounter, route)
		if route != "Keep watching":
			reload_current_scene()
			await scene_changed


func _check_clearing_art(encounter: Node3D) -> void:
	var clearing: Node3D = encounter.get_parent().get_node("ClearingArt") as Node3D
	var mateo: Sprite3D = encounter.get_node("Mateo") as Sprite3D
	var cabin: MeshInstance3D = clearing.get_node("Cabin") as MeshInstance3D
	var crate: StaticBody3D = clearing.get_node("Crate") as StaticBody3D
	var stump: StaticBody3D = clearing.get_node("Stump") as StaticBody3D
	var cut_log: Sprite3D = clearing.get_node("CutLog") as Sprite3D
	var forest: Node3D = current_scene.get_node("Forest") as Node3D
	_expect(cabin.visible and not forest.get_node("MateosHouse/Building/Mesh").visible, "Cabin artwork must replace the blockout mesh.")
	await physics_frame
	var space: PhysicsDirectSpaceState3D = clearing.get_world_3d().direct_space_state
	var anchor: Vector3 = clearing.global_position
	var frontage := PhysicsRayQueryParameters3D.create(
		anchor + Vector3(0.0, 0.3, 4.0), anchor + Vector3(0.0, 0.3, 0.0), 1
	)
	var wall_hit: Dictionary = space.intersect_ray(frontage)
	_expect(not wall_hit.is_empty(), "The cabin front wall must block movement.")
	if not wall_hit.is_empty():
		var contact: Vector3 = wall_hit["position"]
		_expect(absf(contact.z - cabin.global_position.z) < 0.25, "The cabin front should block at the sprite base instead of at the legacy step.")
	var corner := PhysicsRayQueryParameters3D.create(
		anchor + Vector3(3.0, 0.3, 1.7), anchor + Vector3(3.0, 0.3, 2.4), 1
	)
	_expect(space.intersect_ray(corner).is_empty(), "Ground outside the cabin's front corner must remain walkable.")
	_expect(cut_log.visible and not forest.get_node("FallenLog/Bark").visible, "Cut-log artwork must replace the blockout log.")
	_expect(crate.global_position.distance_to(mateo.global_position) < 3.0, "The crate must sit near Mateo.")
	_expect(stump.global_position.distance_to(mateo.global_position) < 3.0, "The aspen stump must sit near Mateo.")
	var aspen_count: int = 0
	var pine_count: int = 0
	for site: Node in forest.get_node("Layout/GeneratedForest").get_children():
		if site.scene_file_path.ends_with("/aspen_tree.tscn"):
			aspen_count += 1
		elif site.scene_file_path.ends_with("/woodland_tree.tscn"):
			pine_count += 1
	_expect(aspen_count > 1 and pine_count > aspen_count, "The surrounding forest must mix aspen stands into the existing pines.")


func _check_forest_route(encounter: Node3D, route: String) -> void:
	var player: CharacterBody3D = current_scene.get_node("Player") as CharacterBody3D
	var camera: Node3D = current_scene.get_node("CameraRig") as Node3D
	var mateo: Sprite3D = encounter.get_node("Mateo") as Sprite3D
	var chatbox: Control = encounter.get_node("DialogueLayer/Chatbox") as Control
	var background: TextureRect = chatbox.get_node("Background") as TextureRect
	var speaker: Label = chatbox.get_node("Frame/Speaker") as Label
	var line: Label = chatbox.get_node("Frame/Line") as Label
	var portrait: TextureRect = chatbox.get_node("Portrait") as TextureRect
	var advance: Control = chatbox.get_node("Frame/Advance") as Control
	var hint: Label = advance.get_node("SpaceHint") as Label
	var choices: VBoxContainer = chatbox.get_node("Frame/Choices") as VBoxContainer
	_expect(player.global_position.distance_to(mateo.global_position) < 2.0, "The player must spawn directly in front of Mateo.")
	_expect(chatbox.visible and line.text.begins_with("You wake up"), "The scripted forest opening must begin immediately.")
	_expect(background.is_visible_in_tree() and background.texture.resource_path.ends_with("bg_forest_talk_bw.jpg"), "The scripted conversation must show the black-and-white forest artwork.")
	_expect(line.get_theme_font("font").resource_path == DEMO_FONT_PATH, "Dialogue must use the supplied demo font.")
	var frame: Control = advance.get_parent() as Control
	_expect(not frame.get_global_rect().intersects(hint.get_global_rect()), "The Space hint must stay outside the textbox artwork.")
	var location: Label = current_scene.get_node("HUD/Location") as Label
	_expect(location.get_theme_font("font").resource_path == DEMO_FONT_PATH, "The location HUD must use the supplied demo font.")
	_expect(not player.call("is_movement_enabled") and not camera.call("is_controls_enabled"), "Exploration controls must pause for the intro.")
	_send_key(KEY_ENTER)
	await process_frame
	_expect(line.text.begins_with("You wake up"), "Enter must keep the current dialogue line.")
	_send_mouse_click(advance.get_global_rect().get_center())
	await process_frame
	_expect(line.text.begins_with("You wake up"), "Left-clicking the diamond must keep the current dialogue line.")
	_send_key(KEY_SPACE)
	await process_frame
	_expect(speaker.text == "Rowan" and line.text == "What is that?", "Space must advance to the player's first line with their chosen name.")
	_send_key(KEY_SPACE, true)
	await process_frame
	_expect(line.text == "What is that?", "Holding Space must keep the current dialogue line until a new press.")
	_send_key(KEY_SPACE)
	await process_frame
	_expect(line.text.begins_with("You follow the sound"), "A second Space press must advance one more line.")
	var saw_name: bool = false
	var saw_stranger: bool = false
	var saw_william: bool = false
	var saw_warning: bool = false
	var ending: String = ""
	for beat: int in 64:
		if not chatbox.visible:
			break
		if choices.visible:
			_expect(not advance.visible, "The advance button must pause at a scripted choice.")
			_send_key(KEY_SPACE)
			_send_key(KEY_ENTER)
			await process_frame
			_expect(choices.visible, "Space and Enter must leave the choices open.")
			if not choices.visible:
				return
			var pick: String = route
			if choices.get_child_count() == 3 and (route == "Come out from behind the tree" or route == "Continue hiding"):
				pick = "Leave"
			var selected: Button
			for option: Button in choices.get_children():
				if option.text == pick:
					selected = option
					break
			_expect(selected != null, "The script must offer the choice " + pick + ".")
			if selected == null:
				return
			_expect(selected.get_theme_font("font").resource_path == DEMO_FONT_PATH, "Choice buttons must use the supplied demo font.")
			_send_mouse_click(selected.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
			await process_frame
			_expect(choices.visible, "Right-clicking an option must leave the choices open.")
			_send_mouse_click(selected.get_global_rect().get_center())
			await process_frame
			_expect(not choices.visible, "Left-clicking an option must open its branch.")
		else:
			saw_name = saw_name or line.text.begins_with("Rowan...")
			saw_stranger = saw_stranger or (speaker.text == "Stranger" and portrait.visible and portrait.texture.resource_path.ends_with("william_intro.png"))
			saw_william = saw_william or (speaker.text == "William" and portrait.visible and portrait.texture.resource_path.ends_with("william_intro.png"))
			saw_warning = saw_warning or line.text.begins_with("Come out. I know you’re there.")
			ending = line.text
			_send_key(KEY_SPACE)
			await process_frame
	_expect(saw_name == (route == "Approach him"), "The approach branch must use the entered name in the spoken introduction.")
	_expect(saw_stranger == (route == "Keep watching") and saw_william == (route == "Keep watching"), "William must enter as Stranger and be named on the keep-watching path.")
	_expect(saw_warning == (route == "Continue hiding"), "Mateo must warn the player only when they continue hiding.")
	var endings: Dictionary = {
		"Approach him": "... All right, then.",
		"Come out from behind the tree": "You slowly step out",
		"Continue hiding": "You take a breath",
		"Keep watching": "“Aww, how thoughtful.”",
	}
	_expect(ending.begins_with(endings[route]), "The script must reach the ending for " + route + ".")
	_expect(not chatbox.visible and player.call("is_movement_enabled") and camera.call("is_controls_enabled"), "Finishing dialogue must restore exploration.")
	_expect(not background.is_visible_in_tree(), "The illustrated background must close with the conversation.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _expect_music_continues(music: AudioStreamPlayer, action: String) -> void:
	if music != null:
		_expect(music.playing, "Music must keep playing when " + action + ".")
		_expect(music.get_playback_position() >= 4.5, "Music must not restart when " + action + ".")


func _send_key(key: Key, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	Input.parse_input_event(event)
	event = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = false
	Input.parse_input_event(event)


func _send_mouse_click(position: Vector2, button_index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		# Input.parse_input_event expects window pixels, including stretch/letterbox.
		event.position = root.get_final_transform() * position
		event.button_index = button_index
		event.pressed = pressed
		Input.parse_input_event(event)


func _record_start_request(player_name: String) -> void:
	_start_requests += 1
	_submitted_name = player_name


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var capture: Image = root.get_texture().get_image()
	_expect(capture.save_png("res://docs/superpowers/assets/" + filename + ".png") == OK, "Rendered screenshot must save successfully.")
