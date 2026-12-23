@tool
class_name StatModule
extends Resource
## A reusable group of stats, such as everything needed to have health.
##
## Drag it into a [CharacterData]. Two modules can list the same stat: the character
## still has only one. To add behavior, extend this script, keep [code]@tool[/code] on
## the first line (the Inspector needs it) and override [method _advance].

@export var stats: Array[StatDefinition]


## Called when time passes for a character. [param amount] is in the game's own unit:
## seconds in real time, or 1 per turn.
func _advance(_sheet: StatSheet, _amount: float) -> void:
	pass
