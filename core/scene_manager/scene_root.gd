class_name SceneRoot
extends Node
## The scene that stays loaded for the whole game.
##
## Game scenes are swapped inside [member scene_container]. It is a plain [Node],
## so 2D, 3D and UI scenes all work. Anything that must survive a scene change
## (music, a debug overlay) can be added next to it.

## The scene to open when the game starts.
@export_file("*.tscn") var first_scene: String
## Used when a scene change doesn't name its own transition.
@export var default_transition: TransitionData

@onready var scene_container: Node = $SceneContainer
@onready var overlay: TransitionOverlay = $TransitionLayer/TransitionOverlay


func _ready() -> void:
	SceneManager.register_root(self)
	overlay.cover_instantly(default_transition)
	SceneManager.change_scene(first_scene)
