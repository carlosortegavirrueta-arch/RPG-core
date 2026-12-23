@tool
class_name CharacterData
extends Resource
## The character sheet: which modules something has and its own starting numbers.
##
## Used by anything with stats, including enemies and breakable objects. The Inspector
## shows one field for each base stat of its modules.

const _FIELD_PREFIX := "starting_stats/"

@export var display_name: String
@export var modules: Array[StatModule]:
	set(value):
		modules = value
		notify_property_list_changed()

# Only the values that differ from the stat's default.
@export_storage var _starting_values: Dictionary[StringName, float] = {}


## Creates the runtime stats of one living character. Call it once for each of them.
func create_stat_sheet() -> StatSheet:
	return StatSheet.new(modules, _starting_values)


func _get_property_list() -> Array[Dictionary]:
	var properties: Array[Dictionary] = []
	for id in _get_base_stats():
		properties.append({
			"name": _FIELD_PREFIX + id,
			"type": TYPE_FLOAT,
			"usage": PROPERTY_USAGE_EDITOR,
		})
	return properties


func _get(property: StringName) -> Variant:
	var stat := _find_field_stat(property)
	return _starting_values.get(stat.id, stat.default_value) if stat else null


func _set(property: StringName, value: Variant) -> bool:
	var stat := _find_field_stat(property)
	if stat == null:
		return false
	if value == stat.default_value:
		_starting_values.erase(stat.id)
	else:
		_starting_values[stat.id] = value
	return true


func _property_can_revert(property: StringName) -> bool:
	return _find_field_stat(property) != null


func _property_get_revert(property: StringName) -> Variant:
	var stat := _find_field_stat(property)
	return stat.default_value if stat else null


func _find_field_stat(property: StringName) -> StatDefinition:
	if not property.begins_with(_FIELD_PREFIX):
		return null
	return _get_base_stats().get(StringName(property.trim_prefix(_FIELD_PREFIX)))


func _get_base_stats() -> Dictionary[StringName, StatDefinition]:
	var stats: Dictionary[StringName, StatDefinition] = {}
	for module in modules:
		if module == null:
			continue
		for stat in module.stats:
			if stat and stat.kind == StatDefinition.Kind.BASE and not stats.has(stat.id):
				stats[stat.id] = stat
	return stats
