class_name DefenseRule
extends StatRule
## Subtracts a defense stat from every hit. Costs, poison and other changes that aren't
## hits ignore defense.

@export var defense_stat: StatDefinition
## The least a hit can do, however high the defense is.
@export var minimum := 1.0


func get_loss(amount: float, stats: StatSheet, cause: StatChangeCause) -> float:
	if not cause.is_hit or not stats.has_stat(defense_stat.id):
		return amount
	return maxf(amount - stats.get_value(defense_stat.id), minimum)
