@tool
class_name RegenerationModule
extends StatModule
## A module that refills one of its stats as time passes, such as stamina.

@export var refilled_stat: StatDefinition
## How much is refilled per second, or per turn.
@export var rate_stat: StatDefinition


func _advance(sheet: StatSheet, amount: float) -> void:
	sheet.change(refilled_stat.id, sheet.get_value(rate_stat.id) * amount)
