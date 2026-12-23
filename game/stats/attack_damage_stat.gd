@tool
class_name AttackDamageStat
extends CalculatedStat
## The strength of a character's attacks, before the target's defense.


func get_base(stats: StatSheet) -> float:
	return stats.get_value(Stats.STRENGTH) + stats.get_value(Stats.WEAPON_DAMAGE)
