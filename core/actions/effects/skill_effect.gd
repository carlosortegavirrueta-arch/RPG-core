@abstract
class_name SkillEffect
extends Resource
## One thing a [Skill] does to a target. Extend it to create new kinds of effect.

## Read the attacker from [member Action.attacker_stats], which was locked at release, and
## the target from its [StatSheet], which is up to date.
@abstract func apply(action: Action, target: Object) -> void
