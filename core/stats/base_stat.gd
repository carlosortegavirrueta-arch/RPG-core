@tool
class_name BaseStat
extends StatDefinition
## A stat with a number typed in the character sheet, such as strength or max health.
##
## To add a formula on top of the typed number, extend this and override [method get_base]
## with [code]return super(stats) + ...[/code].

## Used by characters that don't set their own value.
@export var default_value := 0.0


func get_base(stats: StatSheet) -> float:
	return stats.get_stat(id).stored
