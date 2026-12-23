class_name StatChangeCause
extends RefCounted
## Explains why a stat changed, so a character can react differently to each reason.

## True when something struck the character. False for costs, regeneration and so on.
var is_hit: bool
## The action behind the change, or null.
var action: Action


func _init(p_is_hit := false, p_action: Action = null) -> void:
	is_hit = p_is_hit
	action = p_action
