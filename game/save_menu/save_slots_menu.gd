class_name SaveSlotsMenu
extends CanvasLayer
## Lists the save slots. Call [method open] from a save point, a pause menu or a button.
## The game is paused while it is open.

enum Mode { SAVE, LOAD }

@export var slot_count := 3

var _mode: Mode
var _picture: Image
var _was_paused := false
# The used slot that was pressed once. Pressing it again replaces the save.
var _slot_to_replace := 0
var _previous_focus: Control

@onready var _title: Label = %Title
@onready var _slots: HBoxContainer = %Slots
@onready var _message: Label = %Message
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	hide()
	_close_button.pressed.connect(close)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open(mode: Mode) -> void:
	if visible or SceneManager.is_changing_scene:
		return
	_mode = mode
	# Taken now, so the picture shows the game and not this menu.
	_picture = SaveManager.take_picture() if mode == Mode.SAVE else null
	_was_paused = get_tree().paused
	get_tree().paused = true
	_previous_focus = get_viewport().gui_get_focus_owner()
	_title.text = "Save game" if mode == Mode.SAVE else "Load game"
	_message.text = ""
	_slot_to_replace = 0
	_show_slots()
	show()
	_close_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = _was_paused
	if is_instance_valid(_previous_focus):
		_previous_focus.grab_focus()


func _show_slots() -> void:
	for child in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for slot in range(1, slot_count + 1):
		var button := Button.new()
		button.custom_minimum_size = Vector2(340, 270)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_font_size_override(&"font_size", 18)
		var info := SaveManager.get_slot_info(slot)
		if info:
			button.text = "Slot %d: %s\n%s" % [slot, info.title, info.date]
			button.icon = info.picture
		elif SaveManager.has_save(slot):
			button.text = "Slot %d\nCan't be read" % slot
		else:
			button.text = "Slot %d\nEmpty" % slot
		button.disabled = _mode == Mode.LOAD and info == null
		button.pressed.connect(_on_slot_pressed.bind(slot))
		_slots.add_child(button)


func _on_slot_pressed(slot: int) -> void:
	if _mode == Mode.LOAD:
		var load_error := SaveManager.load_slot(slot)
		if load_error == OK:
			hide() # The save manager resumes the game once it is loaded.
		else:
			_message.text = "This save couldn't be loaded (%s)." % error_string(load_error)
		return

	if SaveManager.has_save(slot) and _slot_to_replace != slot:
		_slot_to_replace = slot
		_message.text = "Slot %d is in use. Press it again to replace it." % slot
		return
	_slot_to_replace = 0
	var save_error := SaveManager.save_to_slot(slot, _picture)
	_message.text = "Saved in slot %d." % slot if save_error == OK \
			else "The game couldn't be saved (%s)." % error_string(save_error)
	_show_slots()
	(_slots.get_child(slot - 1) as Button).grab_focus()
