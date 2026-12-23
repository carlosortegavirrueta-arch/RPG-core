class_name Skill
extends Resource
## Something a character can do, such as a sword strike or a fireball.

@export var display_name: String
## What the user pays, as a current stat and an amount.
@export var costs: Dictionary[StatDefinition, float]
## What happens to each target that is hit, in order.
@export var effects: Array[SkillEffect]
## The scene that carries the action to its target, such as a projectile. Its root needs a
## [code]launch(action: Action)[/code] method. Leave it empty for an instant skill.
@export var delivery: PackedScene


func can_pay(stats: StatSheet) -> bool:
	for stat in costs:
		if not stats.has_stat(stat.id) or stats.get_value(stat.id) < costs[stat]:
			return false
	return true
