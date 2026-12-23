class_name AddModifierEffect
extends SkillEffect
## Adds a modifier to one of the target's stats, as a buff or a penalty.
##
## It lasts until [method StatSheet.remove_modifiers] is called with the same source.
## Targets without the stat are not affected.

@export var stat: StatDefinition
@export var operation := StatModifier.Operation.ADD
@export var value := 0.0
## A name for this buff, such as [code]war_cry[/code], used to remove it.
@export var source: StringName
## If false, using the skill again replaces the modifier instead of adding another one.
@export var can_stack := false


func apply(_action: Action, target: Object) -> void:
	var target_stats := StatSheet.of(target)
	if target_stats.has_stat(stat.id):
		target_stats.add_modifier(stat.id, operation, value, source, not can_stack)
