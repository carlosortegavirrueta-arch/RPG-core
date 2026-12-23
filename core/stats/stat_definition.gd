@tool
class_name StatDefinition
extends Resource
## Describes one stat, such as max health. Shared by every character that has it.
##
## It never holds a character's own numbers: those live in [StatSheet].

enum Kind {
	## A number typed in the character sheet. Example: strength.
	BASE,
	## The result of a formula. It is never set directly. Example: attack damage.
	CALCULATED,
	## Goes up and down within a limit. Example: health.
	CURRENT,
}

enum WhenMaxRises {
	## 80/100 becomes 80/120.
	KEEP_VALUE,
	## 80/100 becomes 100/120.
	RISE_TOO,
}

## The name used in code and save files. Don't change it once a game has saves.
@export var id: StringName
@export var display_name: String
@export var kind := Kind.BASE:
	set(value):
		kind = value
		notify_property_list_changed()

## Used by characters that don't set their own value.
@export var default_value := 0.0
## How the value is calculated from other stats, for every character that has this stat.
@export var formula: StatFormula

## The stat that limits this one, such as max health for health.
@export var max_stat: StatDefinition
## If true, a new character starts at the maximum. If false, it starts at the default value.
@export var starts_full := true
@export var when_max_rises := WhenMaxRises.KEEP_VALUE
## Decides how much of each change gets through, such as subtracting defense from hits.
## It applies to everything that changes this stat. Leave it empty to apply changes as they are.
@export var change_rule: StatRule

@export_group("Limits")
@export var min_value := 0.0
## For a current stat, this is only used when it has no max stat.
@export var max_value := INF


func _validate_property(property: Dictionary) -> void:
	var is_used := true
	match property.name:
		"default_value":
			is_used = kind != Kind.CALCULATED
		"formula":
			is_used = kind == Kind.CALCULATED
		"max_stat", "starts_full", "when_max_rises", "change_rule":
			is_used = kind == Kind.CURRENT
	if not is_used:
		property.usage &= ~PROPERTY_USAGE_EDITOR
