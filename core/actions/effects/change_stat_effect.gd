class_name ChangeStatEffect
extends SkillEffect
## Reduces or restores a current stat. Covers damage, healing, draining stamina and so on.
##
## This only holds the skill's own numbers. How the target resists, such as defense, is
## decided by the stat's [member StatDefinition.change_rule], which every skill shares.
## Targets without the stat are not affected.

enum Direction { REDUCE, RESTORE }

@export var stat: StatDefinition
@export var direction := Direction.REDUCE
## The attacker's stat that makes it stronger, such as attack damage. It can be empty.
@export var scaling_stat: StatDefinition
## Multiplies the scaling stat. For example, 1.5 deals 150% of attack damage.
@export var power := 1.0
## Added to the result, whoever uses the skill.
@export var flat_amount := 0.0
## If true, the target reacts as if it was struck, and defense applies.
## Turn it off for healing or poison.
@export var is_hit := true


func apply(action: Action, target: Object) -> void:
	var target_stats := StatSheet.of(target)
	if not target_stats.has_stat(stat.id):
		return
	var amount := flat_amount
	if scaling_stat:
		if action.attacker_stats.has(scaling_stat.id):
			amount += action.attacker_stats[scaling_stat.id] * power
		else:
			push_error("The user of '%s' has no stat called '%s'." % [
					action.skill.display_name, scaling_stat.id])
	if direction == Direction.REDUCE:
		amount = -amount
	target_stats.change(stat.id, amount, StatChangeCause.new(is_hit, action))
