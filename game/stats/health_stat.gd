@tool
class_name HealthStat
extends CurrentStat
## Health, with this game's damage rule: defense is subtracted from every hit.
##
## Costs, poison and other changes that aren't hits ignore defense.

## The least a hit can do, however high the defense is.
@export var minimum_hit := 1.0


func get_loss(amount: float, stats: StatSheet, cause: StatChangeCause) -> float:
	if not cause.is_hit or not stats.has_stat(Stats.DEFENSE):
		return amount
	return maxf(amount - stats.get_value(Stats.DEFENSE), minimum_hit)
