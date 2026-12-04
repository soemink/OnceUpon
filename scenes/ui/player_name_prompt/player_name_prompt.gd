extends Control

signal confirmed(player_name: String)
signal cancelled

@onready var _name_input: LineEdit = %NameInput
@onready var _confirm_button: Button = %ConfirmButton


func _ready() -> void:
	_name_input.text_changed.connect(_on_name_changed)
	_name_input.text_submitted.connect(_submit_name)
	_confirm_button.pressed.connect(_confirm_current_name)


func open() -> void:
	_name_input.clear()
	_confirm_button.disabled = true
	show()
	_name_input.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
		cancelled.emit()


func _on_name_changed(value: String) -> void:
	_confirm_button.disabled = value.strip_edges().is_empty()


func _confirm_current_name() -> void:
	_submit_name(_name_input.text)


func _submit_name(value: String) -> void:
	var chosen_name: String = value.strip_edges()
	if not visible or chosen_name.is_empty():
		return
	hide()
	confirmed.emit(chosen_name)
