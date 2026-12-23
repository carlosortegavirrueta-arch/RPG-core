@tool
@abstract
class_name StatDefinition
extends Resource
## The parent of every kind of stat. One resource describes one stat, such as strength,
## and is shared by every character that has it.
##
## The [StatSheet] calls these functions for all stats. A stat that needs its own formula
## is a class that overrides one of them. Extend the kind that fits best:
## [br]- [BaseStat]: a number typed in the character sheet.
## [br]- [CalculatedStat]: only a formula, with no number of its own.
## [br]- [CurrentStat]: goes up and down, such as health.
## [br][br]
## The resource never holds a character's own numbers: those are in the [StatSheet] that
## each function receives. Read other stats with [code]stats.get_value()[/code].

## The name used in code and save files. Don't change it once a game has saves.
@export var id: StringName
@export var display_name: String

@export_group("Limits")
@export var min_value := 0.0
@export var max_value := INF


## Returns the value before modifiers.
@abstract func get_base(stats: StatSheet) -> float


## Returns the final value: (base + everything added) x every multiplier, within the limits.
func get_value(stats: StatSheet) -> float:
	var added := 0.0
	var multiplier := 1.0
	for modifier in stats.get_stat(id).modifiers:
		if modifier.operation == StatModifier.Operation.ADD:
			added += modifier.value
		else:
			multiplier *= modifier.value
	return clampf((get_base(stats) + added) * multiplier, min_value, max_value)
