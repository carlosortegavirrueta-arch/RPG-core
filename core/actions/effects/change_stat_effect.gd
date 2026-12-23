class_name ChangeStatEffect
extends SkillEffect
## Reduces or restores a current stat. Covers damage, healing, draining stamina and so on.
##
## Targets without the stat are not affected.

enum Direction { REDUCE, RESTORE }

@export var stat: StatDefinition
@export var direction := Direction.REDUCE
## For example [code]attacker.attack_damage * 2 - target.defense[/code]. See [Formula].
## A stat the target doesn't have counts as 0.
@export var amount: String
## The least it can do, however high the target's defense is.
@export var minimum := 0.0
## If true, the target reacts as if it was struck. Turn it off for healing or poison.
@export var is_hit := true


func apply(action: Action, target: Object) -> void:
	var target_stats := StatSheet.of(target)
	if not target_stats.has_stat(stat.id):
		return
	var result := Formula.from_text(amount).evaluate(
			func(name: StringName) -> float: return _get_number(name, action, target_stats))
	result = maxf(result, minimum)
	if direction == Direction.REDUCE:
		result = -result
	target_stats.change(stat.id, result, StatChangeCause.new(is_hit, action))


func _get_number(name: StringName, action: Action, target_stats: StatSheet) -> float:
	var owner := name.get_slice(".", 0)
	var id := StringName(name.get_slice(".", 1))
	if owner == "target":
		return target_stats.get_value(id) if target_stats.has_stat(id) else 0.0
	if owner == "attacker" and action.attacker_stats.has(id):
		return action.attacker_stats[id]
	push_error("'%s' in the formula '%s' isn't a stat of the attacker or target." % [name, amount])
	return 0.0
