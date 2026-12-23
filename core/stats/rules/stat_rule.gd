class_name StatRule
extends Resource
## Decides how much a current stat really changes. Attached to the [StatDefinition], so
## every skill, trap or potion that changes that stat goes through the same rule.
##
## To write your own, extend this in [code]game/[/code], override one or both methods and
## choose it in the stat's Inspector. No change to [code]core/[/code] is needed.
## [br][br]
## [param stats] belongs to the character being changed and is up to date. Use
## [member StatChangeCause.is_hit] to tell hits from costs and other changes. If an action
## is behind the change, [code]cause.action.attacker_stats[/code] has the attacker's stats.


## Returns how much is lost when something tries to remove [param amount].
func get_loss(amount: float, _stats: StatSheet, _cause: StatChangeCause) -> float:
	return amount


## Returns how much is gained when something tries to restore [param amount].
func get_gain(amount: float, _stats: StatSheet, _cause: StatChangeCause) -> float:
	return amount
