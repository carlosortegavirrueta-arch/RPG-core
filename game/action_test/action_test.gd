extends Node
## Try the stats, skills and actions here. This script plays the part of a real-time
## battle manager: it decides when an action is released and when time passes.

const _LOG_LINES := 7
const _HERO_STATS: Array[StringName] = [
	Stats.STRENGTH, Stats.WEAPON_DAMAGE, Stats.ATTACK_DAMAGE, Stats.STAMINA]
const _ENEMY_STATS: Array[StringName] = [Stats.MAX_HEALTH, Stats.HEALTH, Stats.DEFENSE]

@export_file("*.tscn") var exit_scene: String
@export var strike: Skill
@export var fireball: Skill

var _target: ActionTestActor
var _log: Array[String] = []

@onready var _hero: ActionTestActor = %Hero
@onready var _enemy: ActionTestActor = %Enemy
@onready var _crate: ActionTestActor = %Crate
@onready var _stats_label: Label = %StatsLabel
@onready var _log_label: Label = %LogLabel
@onready var _save_menu: SaveSlotsMenu = %SaveSlotsMenu


func _ready() -> void:
	%StrikeButton.pressed.connect(_use_skill.bind(strike))
	%FireballButton.pressed.connect(_use_skill.bind(fireball))
	%EnemyButton.pressed.connect(_set_target.bind(_enemy))
	%CrateButton.pressed.connect(_set_target.bind(_crate))
	_connect_modifier(%StrengthToggle, _hero, Stats.STRENGTH, StatModifier.Operation.MULTIPLY, 1.5)
	_connect_modifier(%ShieldToggle, _enemy, Stats.DEFENSE, StatModifier.Operation.ADD, 10.0)
	_connect_modifier(%HealthToggle, _enemy, Stats.MAX_HEALTH, StatModifier.Operation.ADD, 20.0)
	%SaveButton.pressed.connect(func() -> void: _save_menu.open(SaveSlotsMenu.Mode.SAVE))
	%LoadButton.pressed.connect(func() -> void: _save_menu.open(SaveSlotsMenu.Mode.LOAD))
	%ResetButton.pressed.connect(func() -> void: SaveManager.start_new_game(scene_file_path))
	%ExitButton.pressed.connect(func() -> void: SceneManager.change_scene(exit_scene))

	for actor: ActionTestActor in [_hero, _enemy, _crate]:
		actor.stats.stat_changed.connect(_update_stats_label.unbind(2))
		actor.stats.get_stat(Stats.HEALTH).reduced.connect(_on_health_reduced.bind(actor))
		actor.defeated.connect(_on_actor_defeated.bind(actor))
	_set_target(_enemy)
	_update_stats_label()
	%StrikeButton.grab_focus()


func save_state() -> Dictionary:
	return {"target": SaveManager.get_reference(_target), "log": _log}


# Runs after the stats of every actor are back.
func load_state(state: Dictionary) -> void:
	_log.assign(state.log)
	_log_label.text = "\n".join(_log)
	_set_target(SaveManager.find_reference(state.target) as ActionTestActor)
	_sync_modifier(%StrengthToggle, _hero, Stats.STRENGTH)
	_sync_modifier(%ShieldToggle, _enemy, Stats.DEFENSE)
	_sync_modifier(%HealthToggle, _enemy, Stats.MAX_HEALTH)
	_update_buttons()
	_update_stats_label()


func _process(delta: float) -> void:
	_hero.stats.advance(delta)


func _use_skill(skill: Skill) -> void:
	var action := Action.create(skill, _hero, _target, _target.global_position)
	if not action.release():
		_write("Not enough stamina for %s." % skill.display_name)
		return
	_write("%s released with %d attack damage." % [
			skill.display_name, action.attacker_stats[Stats.ATTACK_DAMAGE]])
	if skill.delivery == null:
		action.impact()
		return
	var delivery: Node2D = skill.delivery.instantiate()
	add_child(delivery)
	delivery.global_position = _hero.global_position
	delivery.launch(action)


func _set_target(target: ActionTestActor) -> void:
	_target = target
	for actor: ActionTestActor in [_enemy, _crate]:
		actor.set_targeted(actor == target and not actor.is_defeated())


func _connect_modifier(button: Button, actor: ActionTestActor, stat: StringName,
		operation: StatModifier.Operation, value: float) -> void:
	var source := StringName(button.name)
	button.toggled.connect(func(is_on: bool) -> void:
		if is_on:
			actor.stats.add_modifier(stat, operation, value, source)
		else:
			actor.stats.remove_modifiers(source))


func _sync_modifier(button: Button, actor: ActionTestActor, stat: StringName) -> void:
	button.set_pressed_no_signal(actor.stats.get_stat(stat).modifiers.any(
			func(modifier: StatModifier) -> bool: return modifier.source == button.name))


func _on_health_reduced(amount: float, cause: StatChangeCause, actor: ActionTestActor) -> void:
	if cause.is_hit:
		_write("%s hits %s for %d." % [
				cause.action.skill.display_name, actor.data.display_name, amount])


func _on_actor_defeated(actor: ActionTestActor) -> void:
	_write("%s is defeated." % actor.data.display_name)
	_update_buttons()
	var other := _crate if actor == _enemy else _enemy
	if actor == _target and not other.is_defeated():
		_set_target(other)


func _update_buttons() -> void:
	%EnemyButton.disabled = _enemy.is_defeated()
	%CrateButton.disabled = _crate.is_defeated()
	var is_over := _enemy.is_defeated() and _crate.is_defeated()
	%StrikeButton.disabled = is_over
	%FireballButton.disabled = is_over


func _update_stats_label() -> void:
	_stats_label.text = "%s\n\n%s" % [
			_describe(_hero, _HERO_STATS), _describe(_enemy, _ENEMY_STATS)]


func _describe(actor: ActionTestActor, ids: Array[StringName]) -> String:
	var lines: Array[String] = [actor.data.display_name.to_upper()]
	for id in ids:
		var stat := actor.stats.get_stat(id)
		var line := "%s: %d" % [stat.definition.display_name, stat.value]
		if stat.definition is CurrentStat:
			line += " / %d" % stat.definition.get_max(actor.stats)
		elif stat.value != actor.stats.get_base(id):
			line += " (base %d)" % actor.stats.get_base(id)
		lines.append(line)
	return "\n".join(lines)


func _write(line: String) -> void:
	_log.append(line)
	_log = _log.slice(-_LOG_LINES)
	_log_label.text = "\n".join(_log)
