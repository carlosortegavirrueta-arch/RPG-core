class_name StatSheet
extends RefCounted
## Holds and calculates every stat of one living character.
##
## It isn't a node, so it can be kept while scenes change. Create it with
## [method CharacterData.create_stat_sheet] and store it in a variable called
## [code]stats[/code], which is where an [Action] looks for it.

## Emitted after any stat changes, including calculated ones.
signal stat_changed(id: StringName, value: float)

var _modules: Array[StatModule] = []
var _stats: Dictionary[StringName, Stat] = {}
# Used while recalculating: the stats left to do, and the ones being worked on.
var _outdated: Dictionary[StringName, Stat] = {}
var _updating: Array[StringName] = []
var _reported: Dictionary[String, bool] = {}


## Returns the sheet of a character, or null if it has no stats.
static func of(character: Object) -> StatSheet:
	return character.get(&"stats") as StatSheet if is_instance_valid(character) else null


func _init(modules: Array[StatModule], starting_values: Dictionary[StringName, float] = {}) -> void:
	for module in modules:
		if module == null:
			continue
		_modules.append(module)
		for definition in module.stats:
			if definition:
				_add_stat(definition, starting_values)

	_refresh(StatChangeCause.new())


func has_stat(id: StringName) -> bool:
	return _stats.has(id)


func get_stat_ids() -> Array[StringName]:
	return _stats.keys()


## Returns the stat itself, to connect to its signals.
func get_stat(id: StringName) -> Stat:
	if not _stats.has(id):
		_report_once("This character has no stat called '%s'%s." % [
				id, ", needed by '%s'" % _updating.back() if _updating else ""])
		return null
	return _stats[id]


## Returns the value with modifiers, such as 120 max health while a +20 buff is active.
func get_value(id: StringName) -> float:
	var stat := get_stat(id)
	if stat == null:
		return 0.0
	_update(id)
	return stat.value


## Returns the value without modifiers, such as the 100 max health in the character sheet.
func get_base(id: StringName) -> float:
	var stat := get_stat(id)
	return stat.definition.get_base(self) if stat else 0.0


## Permanently changes a base stat, for example when leveling up.
func set_base(id: StringName, value: float) -> void:
	var stat := get_stat(id)
	if stat == null:
		return
	if stat.definition is not BaseStat:
		push_error("'%s' is not a base stat, so its base can't be set." % id)
		return
	stat.stored = value
	_refresh(StatChangeCause.new())


## Adds to a current stat, or subtracts if [param amount] is negative. The stat's
## [method CurrentStat.get_loss] or [method CurrentStat.get_gain] decides how much of it
## gets through.
## Returns the change that was applied, within the limits.
func change(id: StringName, amount: float, cause: StatChangeCause = null) -> float:
	var stat := get_stat(id)
	if stat == null:
		return 0.0
	var definition := stat.definition as CurrentStat
	if definition == null:
		push_error("'%s' is not a current stat. Use set_base() or add_modifier()." % id)
		return 0.0
	if cause == null:
		cause = StatChangeCause.new()
	if amount < 0.0:
		amount = -maxf(definition.get_loss(-amount, self, cause), 0.0)
	elif amount > 0.0:
		amount = maxf(definition.get_gain(amount, self, cause), 0.0)
	var previous := stat.value
	stat.stored = clampf(previous + amount, definition.min_value, definition.get_max(self))
	var applied := stat.stored - previous
	_refresh(cause)
	return applied


## Adds a bonus or penalty that stays until [method remove_modifiers] is called.
## If [param replace] is true, it takes the place of what [param source] had added to this stat.
func add_modifier(id: StringName, operation: StatModifier.Operation, value: float,
		source: StringName, replace := false) -> void:
	var stat := get_stat(id)
	if stat == null:
		return
	if stat.definition is CurrentStat:
		push_error("'%s' is a current stat, so it can't have modifiers. Use change()." % id)
		return
	if replace:
		_drop_modifiers(stat, source)
	stat.modifiers.append(StatModifier.new(operation, value, source))
	_refresh(StatChangeCause.new())


## Removes everything [param source] added, or only what it added to the stat [param id].
func remove_modifiers(source: StringName, id: StringName = &"") -> void:
	for stat: Stat in _stats.values():
		if id.is_empty() or stat.definition.id == id:
			_drop_modifiers(stat, source)
	_refresh(StatChangeCause.new())


## Lets time pass, for modules such as [RegenerationModule]. The battle manager decides
## when: every frame with the seconds passed, or once per turn with 1.
func advance(amount: float) -> void:
	for module in _modules:
		module._advance(self, amount)


## Returns a copy of every value, which doesn't change afterwards.
func get_snapshot() -> Dictionary[StringName, float]:
	var snapshot: Dictionary[StringName, float] = {}
	for id in _stats:
		snapshot[id] = _stats[id].value
	return snapshot


## Returns what a save file needs. Calculated stats are left out.
func to_save_data() -> Dictionary:
	var values := {}
	var modifiers := []
	for id in _stats:
		var stat := _stats[id]
		if stat.definition is not CalculatedStat:
			values[String(id)] = stat.stored
		for modifier in stat.modifiers:
			modifiers.append({
				"stat": String(id),
				"operation": modifier.operation,
				"value": modifier.value,
				"source": String(modifier.source),
			})
	return {"values": values, "modifiers": modifiers}


## Restores [method to_save_data]. Stats that no longer exist are skipped, and stats
## added to the game after the save keep their starting value.
##
## Only [signal stat_changed] and [signal Stat.changed] are emitted, so loading a dead
## enemy doesn't kill it again.
func load_save_data(data: Dictionary) -> void:
	for stat: Stat in _stats.values():
		stat.modifiers = []
		stat.last_max = INF # The saved value already includes any rise of the maximum.
	for id: String in data.values:
		if has_stat(id):
			_stats[StringName(id)].stored = data.values[id]
	for saved: Dictionary in data.modifiers:
		if has_stat(saved.stat):
			_stats[StringName(saved.stat)].modifiers.append(StatModifier.new(
					int(saved.operation) as StatModifier.Operation, saved.value, saved.source))
	_refresh(null)


func _drop_modifiers(stat: Stat, source: StringName) -> void:
	stat.modifiers = stat.modifiers.filter(
			func(modifier: StatModifier) -> bool: return modifier.source != source)


func _add_stat(definition: StatDefinition, starting_values: Dictionary[StringName, float]) -> void:
	var id := definition.id
	if id.is_empty():
		push_error("The stat in '%s' has no ID." % definition.resource_path)
		return
	if _stats.has(id):
		if _stats[id].definition != definition:
			push_error("Two different stats use the ID '%s'. Only the first is used." % id)
		return
	var stat := Stat.new(definition)
	if definition is BaseStat:
		stat.stored = starting_values.get(id, definition.default_value)
	elif definition is CurrentStat:
		# INF is lowered to the maximum by the first refresh.
		stat.stored = INF if definition.starts_full and definition.max_stat \
				else definition.default_value
	_stats[id] = stat


# Recalculates everything first and emits signals last, so listeners never see
# a half-updated character. A null cause means that a save was loaded.
func _refresh(cause: StatChangeCause) -> void:
	var previous_values := get_snapshot()
	_outdated.assign(_stats)
	for id in _stats:
		_update(id)
	# Listeners may change stats again, so this uses the values of this change only.
	var new_values := get_snapshot()
	for id in _stats:
		if new_values[id] != previous_values[id]:
			_stats[id]._announce_change(previous_values[id], new_values[id], cause)
			stat_changed.emit(id, new_values[id])


# A formula that reads another outdated stat updates that one first, through get_value().
func _update(id: StringName) -> void:
	if not _outdated.has(id):
		return
	if id in _updating:
		_report_once("These stats depend on each other in a loop: %s." % " > ".join(
				_updating.slice(_updating.find(id)) + [id]))
		_stats[id].value = 0.0
		return
	_updating.append(id)
	var value := _stats[id].definition.get_value(self)
	_updating.pop_back()
	_stats[id].value = value
	_outdated.erase(id)


func _report_once(message: String) -> void:
	if not _reported.has(message):
		_reported[message] = true
		push_error(message)
