extends Control

@export_file("*.tscn") var battle_scene: String
@export var battle_transition: TransitionData
@export_file("*.tscn") var action_test_scene: String

@onready var _battle_button: Button = %BattleButton
@onready var _action_test_button: Button = %ActionTestButton
@onready var _load_button: Button = %LoadButton
@onready var _save_menu: SaveSlotsMenu = %SaveSlotsMenu
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_battle_button.pressed.connect(_on_battle_button_pressed)
	_action_test_button.pressed.connect(_on_action_test_button_pressed)
	_load_button.pressed.connect(func() -> void: _save_menu.open(SaveSlotsMenu.Mode.LOAD))
	_quit_button.pressed.connect(_on_quit_button_pressed)
	_battle_button.grab_focus()


func _on_battle_button_pressed() -> void:
	SceneManager.change_scene(battle_scene, battle_transition)


func _on_action_test_button_pressed() -> void:
	SaveManager.start_new_game(action_test_scene)


func _on_quit_button_pressed() -> void:
	get_tree().quit()
