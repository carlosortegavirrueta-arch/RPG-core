class_name Stat
extends RefCounted
## One stat of one character. Get it with [method StatSheet.get_stat] to use its signals.
##
## Change it through [StatSheet], which keeps the limits and related stats correct.

signal changed(value: float)
signal reduced(amount: float, cause: StatChangeCause)
signal increased(amount: float, cause: StatChangeCause)
## Emitted when the stat falls to its minimum, such as health reaching 0.
signal depleted(cause: StatChangeCause)

var definition: StatDefinition
## The value with every modifier and limit applied.
var value := 0.0
var modifiers: Array[StatModifier] = []

## The only number that is saved: the typed value of a [BaseStat], or the current value of
## a [CurrentStat]. Used by stat classes. Elsewhere, use the functions of [StatSheet].
var stored := 0.0
## The maximum when a [CurrentStat] was last updated.
var last_max := INF


func _init(p_definition: StatDefinition) -> void:
	definition = p_definition


func _announce_change(previous: float, new_value: float, cause: StatChangeCause) -> void:
	changed.emit(new_value)
	if cause == null:
		return
	if new_value > previous:
		increased.emit(new_value - previous, cause)
		return
	reduced.emit(previous - new_value, cause)
	if new_value <= definition.min_value:
		depleted.emit(cause)
