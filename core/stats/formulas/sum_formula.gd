class_name SumFormula
extends StatFormula
## Adds stats together, each one multiplied by a number.
##
## For example, strength x 1 and weapon damage x 1 make attack damage.

@export var multipliers: Dictionary[StatDefinition, float]
## Added to the result.
@export var flat_amount := 0.0


func get_needed_stats() -> Array[StatDefinition]:
	return multipliers.keys()


func calculate(values: Dictionary[StringName, float]) -> float:
	var total := flat_amount
	for stat in multipliers:
		total += values[stat.id] * multipliers[stat]
	return total
