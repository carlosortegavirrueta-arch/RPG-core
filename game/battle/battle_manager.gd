extends Node
## Placeholder battle scene.
##
## Each project adds its own turn-based or real-time rules here. The root is a plain
## [Node], so either a 2D or a 3D battlefield can be added as a child.

@export_file("*.tscn") var exit_scene: String

@onready var _exit_button: Button = %ExitButton


func _ready() -> void:
	_exit_button.pressed.connect(_on_exit_button_pressed)
	_exit_button.grab_focus()


func _on_exit_button_pressed() -> void:
	SceneManager.change_scene(exit_scene)
