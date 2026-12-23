class_name Formula
extends RefCounted
## A math expression typed in the Inspector, such as [code]strength + weapon_damage[/code].
##
## Names are stat IDs. Skill effects put [code]attacker.[/code] or [code]target.[/code]
## in front of them. Functions such as [code]max()[/code] and [code]sqrt()[/code] work.
## Whole numbers are read as decimals, so [code]1 / 2[/code] is 0.5.

const _RESERVED: Array[String] = ["and", "or", "not", "in", "true", "false", "PI", "TAU", "INF", "NAN"]

static var _cache: Dictionary[String, Formula] = {}

## The stats this formula reads, exactly as they are written in it.
var names: Array[StringName] = []

var _text: String
var _expression := Expression.new()
var _is_valid := false


## Returns the formula for [param text], parsing it only the first time.
static func from_text(text: String) -> Formula:
	if not _cache.has(text):
		_cache[text] = Formula.new(text)
	return _cache[text]


func _init(text: String) -> void:
	_text = text
	var whole_numbers := RegEx.create_from_string("(?<![\\w.])\\d+(?![\\w.])")
	var source := whole_numbers.sub(text, "$0.0", true)

	# Expression variables can't contain dots, so "target.defense" becomes "target__defense".
	var name_pattern := RegEx.create_from_string("\\b[A-Za-z_]\\w*(?:\\.\\w+)*\\b(?!\\s*\\()")
	var parsed := ""
	var position := 0
	for found in name_pattern.search_all(source):
		var name := found.get_string()
		parsed += source.substr(position, found.get_start() - position)
		parsed += name.replace(".", "__")
		position = found.get_end()
		if name not in _RESERVED and StringName(name) not in names:
			names.append(StringName(name))
	parsed += source.substr(position)

	var variables := PackedStringArray()
	for name in names:
		variables.append(String(name).replace(".", "__"))
	_is_valid = _expression.parse(parsed, variables) == OK
	if not _is_valid:
		push_error("Formula '%s' can't be read: %s" % [_text, _expression.get_error_text()])


## Calculates the result. [param get_number] receives each name and returns its value.
func evaluate(get_number: Callable) -> float:
	if not _is_valid:
		return 0.0
	var inputs := []
	for name in names:
		inputs.append(float(get_number.call(name)))
	var result: Variant = _expression.execute(inputs, null, false)
	if _expression.has_execute_failed() or not (result is float or result is int):
		push_error("Formula '%s' failed: %s" % [_text, _expression.get_error_text()])
		return 0.0
	if not is_finite(result):
		push_error("Formula '%s' has no finite result. Does it divide by zero?" % _text)
		return 0.0
	return result
