class_name Action
extends RefCounted
## One use of a [Skill], from the decision to the hit. Something that exits the character.
##
## [codeblock]
## var action := Action.create(skill, hero, enemy) # Intent: what, and at whom.
## action.release()                                # Pays the cost, locks the attacker's stats.
## action.impact()                                 # Applies the effects to the target.
## [/codeblock]
##
## The battle manager decides when each step happens, so this works for real-time and
## turn-based games. The source and targets can be any object with a [StatSheet] in a
## variable called [code]stats[/code].

var skill: Skill
## Where it is aimed, when there is no target. A Vector2 or Vector3, or null.
var aim: Variant
var is_released := false
## The attacker's stats, copied at release. They stay the same even if the attacker dies.
var attacker_stats: Dictionary[StringName, float] = {}

## Who used the skill. Null if it no longer exists.
var source: Object:
	get:
		return _source if is_instance_valid(_source) else null

## Who was chosen. Null if nobody was, or if it no longer exists.
var target: Object:
	get:
		return _target if is_instance_valid(_target) else null

var _source: Object
var _target: Object


## The first step. Nothing is paid yet, so the action can still be dropped.
static func create(p_skill: Skill, p_source: Object, p_target: Object = null,
		p_aim: Variant = null) -> Action:
	var action := Action.new()
	action.skill = p_skill
	action._source = p_source
	action._target = p_target
	action.aim = p_aim
	return action


## Pays the cost and locks the attacker's stats. Returns false, without paying anything,
## if the source is gone or can't pay.
func release() -> bool:
	if is_released:
		push_error("This action was already released.")
		return false
	var stats := StatSheet.of(source)
	if stats == null or not skill.can_pay(stats):
		return false
	is_released = true
	for stat in skill.costs:
		stats.change(stat.id, -skill.costs[stat], StatChangeCause.new(false, self))
	attacker_stats = stats.get_snapshot()
	return true


## Applies the effects to [param hit_target], or to the chosen target if it is null.
## Call it once for each target hit. Returns false if there was nothing with stats to hit.
func impact(hit_target: Object = null) -> bool:
	if not is_released:
		push_error("Call release() before impact().")
		return false
	var final_target := hit_target if hit_target else target
	if StatSheet.of(final_target) == null:
		return false
	for effect in skill.effects:
		effect.apply(self, final_target)
	return true
