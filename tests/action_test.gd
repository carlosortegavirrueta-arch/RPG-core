extends Node
## Run with: godot --headless res://tests/action_test.tscn
## Exits with code 1 if any check fails.

const HERO := preload("res://game/action_test/characters/hero.tres")
const ENEMY := preload("res://game/action_test/characters/enemy.tres")
const CRATE := preload("res://game/action_test/characters/crate.tres")
const STRIKE := preload("res://game/action_test/skills/strike.tres")
const FIREBALL := preload("res://game/action_test/skills/fireball.tres")
const TEST_SCENE := preload("res://game/action_test/action_test.tscn")

const ADD := StatModifier.Operation.ADD
const MULTIPLY := StatModifier.Operation.MULTIPLY

var _failures := 0


## A character without a scene, as a turn-based game might use.
class Fighter extends RefCounted:
	var stats: StatSheet

	func _init(data: CharacterData) -> void:
		stats = data.create_stat_sheet()


## Halves every loss and quarters every gain, as a game with its own rule might.
class HalfHealthStat extends CurrentStat:
	func get_loss(amount: float, _stats: StatSheet, _cause: StatChangeCause) -> float:
		return amount / 2.0

	func get_gain(amount: float, _stats: StatSheet, _cause: StatChangeCause) -> float:
		return amount / 4.0


class StrengthBonusStat extends BaseStat:
	func get_base(stats: StatSheet) -> float:
		return super(stats) + stats.get_value(Stats.STRENGTH) * 2.0


class CopyStat extends CalculatedStat:
	var copied_id: StringName

	func get_base(stats: StatSheet) -> float:
		return stats.get_value(copied_id) + 1.0 if stats.has_stat(copied_id) \
				else stats.get_value(copied_id)


func _ready() -> void:
	_test_stat_ids()
	_test_character_data()
	_test_values_and_modifiers()
	_test_max_health()
	_test_signals()
	_test_modules()
	_test_formulas()
	_test_health_rules()
	_test_saving()
	_test_action_steps()
	_test_locked_stats()
	_test_effects()
	await _test_scene()
	print("%d check(s) failed." % _failures)
	get_tree().quit(1 if _failures else 0)


func _test_stat_ids() -> void:
	var constants: Array = (Stats as Script).get_script_constant_map().values()
	var ids := []
	for file in ResourceLoader.list_directory("res://game/stats"):
		if file.ends_with(".tres"):
			ids.append((load("res://game/stats/" + file) as StatDefinition).id)
	constants.sort()
	ids.sort()
	_check(ids.size() > 0 and constants == ids, "Stats lists the ID of every stat resource")


func _test_character_data() -> void:
	var data := CharacterData.new()
	data.modules = CRATE.modules
	var fields := data.get_property_list().map(func(p: Dictionary) -> String: return p.name)
	_check("starting_stats/max_health" in fields and "starting_stats/health" not in fields,
			"the Inspector shows a field for each base stat only")
	data.set("starting_stats/max_health", 70.0)
	ResourceSaver.save(data, "user://character.tres")
	var loaded: CharacterData = ResourceLoader.load("user://character.tres", "",
			ResourceLoader.CACHE_MODE_IGNORE)
	_check(loaded.get("starting_stats/max_health") == 70.0
			and loaded.create_stat_sheet().get_value(Stats.HEALTH) == 70.0,
			"a typed starting value is saved and used")


func _test_values_and_modifiers() -> void:
	var hero := HERO.create_stat_sheet()
	var other := HERO.create_stat_sheet()
	_check(hero.get_value(Stats.ATTACK_DAMAGE) == 20.0, "a calculated stat uses its formula")
	hero.add_modifier(Stats.STRENGTH, MULTIPLY, 1.5, &"buff")
	hero.add_modifier(Stats.STRENGTH, ADD, 10.0, &"ring")
	_check(hero.get_value(Stats.STRENGTH) == 30.0 and hero.get_base(Stats.STRENGTH) == 10.0,
			"modifiers give (base + added) x multiplier and keep the base")
	_check(hero.get_value(Stats.ATTACK_DAMAGE) == 40.0, "a calculated stat follows modifiers")
	_check(other.get_value(Stats.STRENGTH) == 10.0, "characters with the same data don't share values")
	hero.remove_modifiers(&"buff")
	hero.remove_modifiers(&"ring")
	_check(hero.get_value(Stats.ATTACK_DAMAGE) == 20.0, "removing modifiers restores the value")
	_check(not CRATE.create_stat_sheet().has_stat(Stats.STAMINA), "a crate has no stamina")


func _test_max_health() -> void:
	var hero := HERO.create_stat_sheet()
	hero.add_modifier(Stats.MAX_HEALTH, ADD, 20.0, &"buff")
	_check(hero.get_value(Stats.HEALTH) == 100.0, "health stays when max health rises, by default")
	hero.change(Stats.HEALTH, 50.0)
	_check(hero.get_value(Stats.HEALTH) == 120.0, "healing stops at the raised maximum")
	hero.add_modifier(Stats.MAX_HEALTH, ADD, 20.0, &"buff", true)
	_check(hero.get_value(Stats.HEALTH) == 120.0, "renewing a max health buff loses no health")
	hero.remove_modifiers(&"buff")
	_check(hero.get_value(Stats.HEALTH) == 100.0, "health is lowered to a reduced maximum")

	var maximum := _make_stat(BaseStat.new(), &"max_shield")
	maximum.default_value = 100.0
	var shield := _make_stat(CurrentStat.new(), &"shield")
	shield.max_stat = maximum
	shield.when_max_rises = CurrentStat.WhenMaxRises.RISE_TOO
	var sheet := _make_sheet([maximum, shield])
	sheet.change(&"shield", -30.0)
	sheet.add_modifier(&"max_shield", ADD, 20.0, &"buff")
	_check(sheet.get_value(&"shield") == 90.0, "a stat can be set to rise with its maximum")


func _test_signals() -> void:
	var hero := HERO.create_stat_sheet()
	var events := []
	var health := hero.get_stat(Stats.HEALTH)
	health.reduced.connect(func(amount: float, cause: StatChangeCause) -> void:
			events.append([amount, cause.is_hit]))
	health.depleted.connect(func(_cause: StatChangeCause) -> void: events.append("depleted"))
	hero.change(Stats.HEALTH, -30.0)
	var applied := hero.change(Stats.HEALTH, -500.0, StatChangeCause.new(true))
	hero.change(Stats.HEALTH, -1.0)
	_check(events == [[30.0, false], [70.0, true], "depleted"] and applied == -70.0,
			"signals give the real amount and cause, and depleted is sent once")


	# Lowering max health also lowers health. The reaction changes health again.
	var other := HERO.create_stat_sheet()
	var losses := []
	other.get_stat(Stats.MAX_HEALTH).reduced.connect(
			func(_amount: float, _cause: StatChangeCause) -> void: other.change(Stats.HEALTH, -5.0))
	other.get_stat(Stats.HEALTH).reduced.connect(
			func(amount: float, _cause: StatChangeCause) -> void: losses.append(amount))
	other.set_base(Stats.MAX_HEALTH, 80.0)
	losses.sort()
	_check(losses == [5.0, 20.0], "a change made by a reaction is announced once")


func _test_modules() -> void:
	var hero := HERO.create_stat_sheet()
	hero.change(Stats.STAMINA, -40.0)
	hero.advance(2.0)
	_check(hero.get_value(Stats.STAMINA) == 26.0, "stamina is refilled as time passes")

	var defense := _make_stat(BaseStat.new(), &"defense")
	var first := StatModule.new()
	first.stats = [defense]
	var second := StatModule.new()
	second.stats = [defense]
	_check(StatSheet.new([first, null, second]).get_stat_ids().size() == 1,
			"a stat listed by two modules exists once")


func _test_formulas() -> void:
	var strength: StatDefinition = load("res://game/stats/strength.tres")
	var bonus := _make_stat(StrengthBonusStat.new(), &"bonus")
	bonus.default_value = 100.0
	var sheet := _make_sheet([bonus, strength])
	_check(sheet.get_value(&"bonus") == 120.0,
			"a stat can add a formula to its typed number, in any order of stats")
	sheet.set_base(Stats.STRENGTH, 11.0)
	_check(sheet.get_value(&"bonus") == 122.0, "a formula follows the stats it reads")

	var first := _make_stat(CopyStat.new(), &"first")
	var second := _make_stat(CopyStat.new(), &"second")
	first.copied_id = &"second"
	second.copied_id = &"first"
	print("The next two errors, about a loop and a missing stat, are expected:")
	_check(_make_sheet([first, second]).has_stat(&"first"), "a loop is reported and doesn't freeze")
	first.copied_id = &"nothing"
	_check(_make_sheet([first]).get_value(&"first") == 0.0, "a formula's missing stat counts as 0")


func _test_health_rules() -> void:
	var enemy := ENEMY.create_stat_sheet()
	enemy.change(Stats.HEALTH, -10.0)
	_check(enemy.get_value(Stats.HEALTH) == 90.0, "changes that aren't hits ignore defense")
	enemy.change(Stats.HEALTH, -10.0, StatChangeCause.new(true))
	_check(enemy.get_value(Stats.HEALTH) == 85.0, "a hit without a skill, such as a trap, meets defense")
	enemy.change(Stats.HEALTH, -2.0, StatChangeCause.new(true))
	_check(enemy.get_value(Stats.HEALTH) == 84.0, "a hit always does the minimum")

	# The same skills against a health class with other rules.
	var health := _make_stat(HalfHealthStat.new(), Stats.HEALTH)
	health.starts_full = false
	health.default_value = 100.0
	var hero := Fighter.new(HERO)
	var target := Fighter.new(CRATE)
	target.stats = _make_sheet([health])
	for skill: Skill in [STRIKE, FIREBALL]:
		var action := Action.create(skill, hero, target)
		action.release()
		action.impact()
	_check(target.stats.get_value(Stats.HEALTH) == 75.0, "one health class decides for every skill")
	target.stats.change(Stats.HEALTH, 20.0)
	_check(target.stats.get_value(Stats.HEALTH) == 80.0, "a health class can also change healing")


func _test_saving() -> void:
	var hero := HERO.create_stat_sheet()
	hero.set_base(Stats.STRENGTH, 14.0)
	hero.add_modifier(Stats.MAX_HEALTH, ADD, 50.0, &"blessing")
	hero.change(Stats.HEALTH, 30.0)
	var text := JSON.stringify(hero.to_save_data())
	var data: Dictionary = JSON.parse_string(text)
	data.values["removed_stat"] = 5.0
	var restored := HERO.create_stat_sheet()
	restored.load_save_data(data)
	_check(restored.get_snapshot() == hero.get_snapshot() and "attack_damage" not in text,
			"stats survive a JSON save, without storing calculated ones")


func _test_action_steps() -> void:
	var hero := Fighter.new(HERO)
	var enemy := Fighter.new(ENEMY)
	var action := Action.create(STRIKE, hero, enemy)
	_check(hero.stats.get_value(Stats.STAMINA) == 50.0, "the intent costs nothing")
	print("The next error, about release(), is expected:")
	_check(not action.impact() and enemy.stats.get_value(Stats.HEALTH) == 100.0,
			"an action can't hit before it is released")
	hero.stats.add_modifier(Stats.STRENGTH, ADD, 10.0, &"ally_buff")
	_check(action.release() and hero.stats.get_value(Stats.STAMINA) == 40.0, "release pays the cost")
	action.impact()
	_check(enemy.stats.get_value(Stats.HEALTH) == 75.0,
			"a buff between the menu choice and the turn counts")

	hero.stats.change(Stats.STAMINA, -35.0)
	_check(not Action.create(STRIKE, hero, enemy).release()
			and hero.stats.get_value(Stats.STAMINA) == 5.0, "an unaffordable skill takes nothing")
	_check(not Action.create(STRIKE, Fighter.new(CRATE), enemy).release(),
			"a user without the cost's stat can't use the skill")


func _test_locked_stats() -> void:
	var hero := Fighter.new(HERO)
	var enemy := Fighter.new(ENEMY)
	var action := Action.create(FIREBALL, hero, enemy)
	action.release()
	hero.stats.add_modifier(Stats.STRENGTH, ADD, 100.0, &"late_buff")
	enemy.stats.add_modifier(Stats.DEFENSE, ADD, 10.0, &"shield")
	action.impact()
	_check(enemy.stats.get_value(Stats.HEALTH) == 85.0,
			"attack is locked at release and defense is read at impact")

	var caster: ActionTestActor = preload("res://game/action_test/actor.tscn").instantiate()
	caster.data = HERO
	add_child(caster)
	var last_action := Action.create(FIREBALL, caster, enemy)
	last_action.release()
	caster.free()
	_check(last_action.impact() and last_action.source == null
			and enemy.stats.get_value(Stats.HEALTH) == 70.0,
			"an action still works after its caster is gone")


func _test_effects() -> void:
	var hero := Fighter.new(HERO)
	var crate := Fighter.new(CRATE)
	var health: StatDefinition = load("res://game/stats/health.tres")
	var buff := AddModifierEffect.new()
	buff.stat = load("res://game/stats/strength.tres")
	buff.operation = MULTIPLY
	buff.value = 2.0
	buff.source = &"war_cry"
	var heal := ChangeStatEffect.new()
	heal.stat = health
	heal.direction = ChangeStatEffect.Direction.RESTORE
	heal.scaling_stat = load("res://game/stats/strength.tres")
	heal.is_hit = false
	var skill := Skill.new()
	skill.effects = [buff, heal]

	hero.stats.change(Stats.HEALTH, -50.0)
	for i in 2:
		var action := Action.create(skill, hero, hero)
		action.release()
		action.impact()
	_check(hero.stats.get_value(Stats.STRENGTH) == 20.0, "a buff that can't stack is replaced")
	_check(hero.stats.get_value(Stats.HEALTH) == 80.0, "a skill can heal")

	var on_crate := Action.create(skill, hero)
	on_crate.release()
	_check(on_crate.impact(crate) and not crate.stats.has_stat(Stats.STRENGTH),
			"effects skip stats the target doesn't have")
	_check(not on_crate.impact(self), "something without stats can't be hit")


func _test_scene() -> void:
	var scene := TEST_SCENE.instantiate()
	add_child(scene)
	var enemy: ActionTestActor = scene.get_node("%Enemy")
	var crate: ActionTestActor = scene.get_node("%Crate")
	_press(scene, "StrikeButton")
	_check(enemy.stats.get_value(Stats.HEALTH) == 85.0, "Strike hits the enemy instantly")

	_press(scene, "FireballButton")
	_check(enemy.stats.get_value(Stats.HEALTH) == 85.0, "Fireball takes time to arrive")
	scene.get_node("%ShieldToggle").button_pressed = true
	await enemy.stats.get_stat(Stats.HEALTH).reduced
	_check(enemy.stats.get_value(Stats.HEALTH) == 70.0,
			"Fireball hits, and a shield raised in time helps")

	_press(scene, "CrateButton")
	crate.stats.change(Stats.HEALTH, -40.0)
	_press(scene, "StrikeButton")
	_check(crate.stats.get_value(Stats.HEALTH) == 0.0 and scene.get_node("%CrateButton").disabled,
			"the crate breaks and can't be targeted")
	scene.queue_free()


func _make_stat(stat: StatDefinition, id: StringName) -> StatDefinition:
	stat.id = id
	return stat


func _make_sheet(stats: Array[StatDefinition]) -> StatSheet:
	var module := StatModule.new()
	module.stats = stats
	return StatSheet.new([module])


func _press(scene: Node, button_name: String) -> void:
	var button: Button = scene.get_node("%" + button_name)
	button.pressed.emit()


func _check(passed: bool, description: String) -> void:
	print("%s: %s" % ["PASS" if passed else "FAIL", description])
	if not passed:
		_failures += 1
