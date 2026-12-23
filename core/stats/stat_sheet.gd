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
# Every stat comes after the ones it depends on.
var _ordered: Array[Stat] = []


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

	var visiting: Array[StringName] = []
	for id in _stats:
		_add_in_order(id, visiting)
	_refresh(StatChangeCause.new())


func has_stat(id: StringName) -> bool:
	return _stats.has(id)


func get_stat_ids() -> Array[StringName]:
	return _stats.keys()


## Returns the stat itself, to connect to its signals.
func get_stat(id: StringName) -> Stat:
	if not _stats.has(id):
		push_error("This character has no stat called '%s'." % id)
		return null
	return _stats[id]


## Returns the value with modifiers, such as 120 max health while a +20 buff is active.
func get_value(id: StringName) -> float:
	var stat := get_stat(id)
	return stat.value if stat else 0.0


## Returns the value without modifiers, such as the 100 max health in the character sheet.
func get_base(id: StringName) -> float:
	var stat := get_stat(id)
	return _get_unmodified(stat) if stat else 0.0


## Permanently changes a base stat, for example when leveling up.
func set_base(id: StringName, value: float) -> void:
	var stat := get_stat(id)
	if stat == null:
		return
	if stat.definition.kind != StatDefinition.Kind.BASE:
		push_error("'%s' is not a base stat, so its base can't be set." % id)
		return
	stat._stored = value
	_refresh(StatChangeCause.new())


## Adds to a current stat, or subtracts if [param amount] is negative. The stat's
## [member StatDefinition.change_rule] decides how much of it gets through.
## Returns the change that was applied, within the limits.
func change(id: StringName, amount: float, cause: StatChangeCause = null) -> float:
	var stat := get_stat(id)
	if stat == null:
		return 0.0
	if stat.definition.kind != StatDefinition.Kind.CURRENT:
		push_error("'%s' is not a current stat. Use set_base() or add_modifier()." % id)
		return 0.0
	if cause == null:
		cause = StatChangeCause.new()
	var rule := stat.definition.change_rule
	if rule and amount < 0.0:
		amount = -maxf(rule.get_loss(-amount, self, cause), 0.0)
	elif rule and amount > 0.0:
		amount = maxf(rule.get_gain(amount, self, cause), 0.0)
	var previous := stat.value
	stat._stored = clampf(previous + amount, stat.definition.min_value, _get_max(stat))
	var applied := stat._stored - previous
	_refresh(cause)
	return applied


## Adds a bonus or penalty that stays until [method remove_modifiers] is called.
## If [param replace] is true, it takes the place of what [param source] had added to this stat.
func add_modifier(id: StringName, operation: StatModifier.Operation, value: float,
		source: StringName, replace := false) -> void:
	var stat := get_stat(id)
	if stat == null:
		return
	if stat.definition.kind == StatDefinition.Kind.CURRENT:
		push_error("'%s' is a current stat, so it can't have modifiers. Use change()." % id)
		return
	if replace:
		_drop_modifiers(stat, source)
	stat.modifiers.append(StatModifier.new(operation, value, source))
	_refresh(StatChangeCause.new())


## Removes everything [param source] added, or only what it added to the stat [param id].
func remove_modifiers(source: StringName, id: StringName = &"") -> void:
	for stat in _ordered:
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
		if stat.definition.kind != StatDefinition.Kind.CALCULATED:
			values[String(id)] = stat._stored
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
func load_save_data(data: Dictionary) -> void:
	for stat in _ordered:
		stat.modifiers = []
		stat._last_max = INF # The saved value already includes any rise of the maximum.
	for id: String in data.values:
		if has_stat(id):
			_stats[StringName(id)]._stored = data.values[id]
	for saved: Dictionary in data.modifiers:
		if has_stat(saved.stat):
			_stats[StringName(saved.stat)].modifiers.append(StatModifier.new(
					int(saved.operation) as StatModifier.Operation, saved.value, saved.source))
	_refresh(StatChangeCause.new())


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
	stat._stored = definition.default_value
	if definition.kind == StatDefinition.Kind.BASE:
		stat._stored = starting_values.get(id, definition.default_value)
	elif definition.kind == StatDefinition.Kind.CURRENT and definition.starts_full \
			and definition.max_stat:
		stat._stored = INF # Lowered to the maximum by the first refresh.
	_stats[id] = stat


func _add_in_order(id: StringName, visiting: Array[StringName]) -> void:
	var stat := _stats[id]
	if stat in _ordered:
		return
	visiting.append(id)
	for needed in _get_dependencies(stat.definition):
		if not _stats.has(needed):
			push_error("'%s' needs the stat '%s', which this character doesn't have." % [id, needed])
		elif needed in visiting:
			push_error("These stats depend on each other in a loop: %s." % " > ".join(
					visiting.slice(visiting.find(needed)) + [needed]))
		else:
			_add_in_order(needed, visiting)
	visiting.pop_back()
	_ordered.append(stat)


func _get_dependencies(definition: StatDefinition) -> Array[StringName]:
	var ids: Array[StringName] = []
	if definition.kind == StatDefinition.Kind.CALCULATED:
		if definition.formula:
			for needed in definition.formula.get_needed_stats():
				ids.append(needed.id)
		else:
			push_error("The calculated stat '%s' has no formula." % definition.id)
	elif definition.kind == StatDefinition.Kind.CURRENT and definition.max_stat:
		ids.append(definition.max_stat.id)
	return ids


# Recalculates everything first and emits signals last, so listeners never see
# a half-updated character.
func _refresh(cause: StatChangeCause) -> void:
	var changed_stats: Array[Stat] = []
	var previous_values: Array[float] = []
	for stat in _ordered:
		var previous := stat.value
		stat.value = _calculate(stat)
		if stat.value != previous:
			changed_stats.append(stat)
			previous_values.append(previous)
	for i in changed_stats.size():
		changed_stats[i]._announce_change(previous_values[i], cause)
		stat_changed.emit(changed_stats[i].definition.id, changed_stats[i].value)


func _calculate(stat: Stat) -> float:
	var definition := stat.definition
	if definition.kind == StatDefinition.Kind.CURRENT:
		var maximum := _get_max(stat)
		if definition.when_max_rises == StatDefinition.WhenMaxRises.RISE_TOO \
				and maximum > stat._last_max:
			stat._stored += maximum - stat._last_max
		stat._last_max = maximum
		stat._stored = clampf(stat._stored, definition.min_value, maximum)
		return stat._stored

	var added := 0.0
	var multiplier := 1.0
	for modifier in stat.modifiers:
		if modifier.operation == StatModifier.Operation.ADD:
			added += modifier.value
		else:
			multiplier *= modifier.value
	return clampf((_get_unmodified(stat) + added) * multiplier,
			definition.min_value, definition.max_value)


func _get_unmodified(stat: Stat) -> float:
	if stat.definition.kind != StatDefinition.Kind.CALCULATED:
		return stat._stored
	var formula := stat.definition.formula
	if formula == null:
		return 0.0
	# A missing stat was already reported when the sheet was created.
	var values: Dictionary[StringName, float] = {}
	for needed in formula.get_needed_stats():
		values[needed.id] = _stats[needed.id].value if _stats.has(needed.id) else 0.0
	return formula.calculate(values)


func _get_max(stat: Stat) -> float:
	var max_stat := stat.definition.max_stat
	return _stats[max_stat.id].value if max_stat and _stats.has(max_stat.id) \
			else stat.definition.max_value
