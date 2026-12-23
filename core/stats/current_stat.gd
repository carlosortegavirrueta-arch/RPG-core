@tool
class_name CurrentStat
extends StatDefinition
## A stat that goes up and down within a limit, such as health or stamina.
##
## Everything that changes it, such as skills, traps and potions, goes through
## [method get_loss] or [method get_gain]. Extend this and override them to add rules,
## such as defense. Use [member StatChangeCause.is_hit] to tell hits from costs and other
## changes. If an action is behind the change, [code]cause.action.attacker_stats[/code]
## has the attacker's stats.

enum WhenMaxRises {
	## 80/100 becomes 80/120.
	KEEP_VALUE,
	## 80/100 becomes 100/120.
	RISE_TOO,
}

## The stat that limits this one, such as max health for health. Without it, the limit is
## the max value below.
@export var max_stat: StatDefinition
## If true, a new character starts at the maximum. If false, it starts at the default value.
@export var starts_full := true
@export var default_value := 0.0
@export var when_max_rises := WhenMaxRises.KEEP_VALUE


## Returns how much is lost when something tries to remove [param amount].
func get_loss(amount: float, _stats: StatSheet, _cause: StatChangeCause) -> float:
	return amount


## Returns how much is gained when something tries to restore [param amount].
func get_gain(amount: float, _stats: StatSheet, _cause: StatChangeCause) -> float:
	return amount


func get_max(stats: StatSheet) -> float:
	return stats.get_value(max_stat.id) if max_stat else max_value


func get_base(stats: StatSheet) -> float:
	return stats.get_stat(id).stored


## Keeps the stored number within the limits, which may have moved.
func get_value(stats: StatSheet) -> float:
	var stat := stats.get_stat(id)
	var maximum := get_max(stats)
	if when_max_rises == WhenMaxRises.RISE_TOO and maximum > stat.last_max:
		stat.stored += maximum - stat.last_max
	stat.last_max = maximum
	stat.stored = clampf(stat.stored, min_value, maximum)
	return stat.stored
