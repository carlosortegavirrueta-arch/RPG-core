@abstract
class_name StatFormula
extends Resource
## How a calculated stat gets its value. Attached to the [StatDefinition], so every
## character with that stat uses it.
##
## To write your own, extend this in [code]game/[/code] and choose it in the stat's
## Inspector. No change to [code]core/[/code] is needed.


## The stats [method calculate] reads. They are calculated before this one.
@abstract func get_needed_stats() -> Array[StatDefinition]


## Returns the value before modifiers. [param values] holds the current value of each
## needed stat by ID, such as [code]values[strength.id][/code]. A stat the character
## doesn't have is 0.
@abstract func calculate(values: Dictionary[StringName, float]) -> float
