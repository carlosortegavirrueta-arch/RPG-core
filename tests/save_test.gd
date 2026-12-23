extends Node
## Run with: godot --headless res://tests/save_test.tscn
## Exits with code 1 if any check fails.

const GAME_ROOT := preload("res://game/game_root.tscn")
const MENU := "res://game/main_menu/main_menu.tscn"
const TEST_SCENE := "res://game/action_test/action_test.tscn"
const ACTOR := "res://game/action_test/actor.tscn"
const ENEMY_DATA := preload("res://game/action_test/characters/enemy.tres")

var _failures := 0


func _ready() -> void:
	SaveManager.save_folder = "user://test_saves"
	for slot in range(1, 5):
		SaveManager.delete_save(slot)
	add_child(GAME_ROOT.instantiate())
	await SceneManager.scene_change_finished

	await _test_fireball_in_the_air()
	await _test_same_ending()
	await _test_dead_caster()
	await _test_removed_and_spawned()
	await _test_leaving_and_returning()
	await _test_turn_based_intent()
	await _test_menu()
	await _test_bad_files()
	print("%d check(s) failed." % _failures)
	get_tree().quit(1 if _failures else 0)


func _test_fireball_in_the_air() -> void:
	await _start()
	var enemy := _actor("Enemy")
	enemy.stats.change(Stats.HEALTH, -30.0)
	_scene().get_node("%StrengthToggle").button_pressed = true
	_press("CrateButton")
	_press("FireballButton")
	await _wait_physics(20)
	var ball := _fireball()
	var position: Vector2 = ball.position
	var stamina := _actor("Hero").stats.get_value(Stats.STAMINA)
	_check(SaveManager.save_to_slot(1) == OK, "the game is saved with a fireball in the air")

	# What happens after saving must not matter.
	_scene().get_node("%StrengthToggle").button_pressed = false
	_press("EnemyButton")
	enemy.stats.change(Stats.HEALTH, -500.0)
	await _wait_physics(30)
	await _load(1)
	_check(_fireball() != null and _fireball().position.is_equal_approx(position),
			"the fireball is back where it was, and hasn't moved while loading")
	_check(_actor("Enemy").stats.get_value(Stats.HEALTH) == 70.0
			and _actor("Hero").stats.get_value(Stats.STAMINA) == stamina,
			"health and stamina are back")
	_check(_scene().get_node("%StrengthToggle").button_pressed
			and _actor("Hero").stats.get_value(Stats.STRENGTH) == 15.0,
			"the strength buff and its button are back")
	_check(_scene()._target == _actor("Crate"), "the chosen target is back")
	_check(not get_tree().paused, "the game continues after loading")
	await _actor("Crate").stats.get_stat(Stats.HEALTH).reduced
	_check(_actor("Crate").stats.get_value(Stats.HEALTH) == 12.5,
			"the loaded fireball hits its target with the attack locked before saving")


func _test_same_ending() -> void:
	# From one save, every load must end the same way.
	var endings := []
	for i in 2:
		await _load(1)
		var frames := 0
		while _fireball():
			await get_tree().physics_frame
			frames += 1
		endings.append([frames, _actor("Crate").stats.get_value(Stats.HEALTH)])
	_check(absi(endings[0][0] - endings[1][0]) <= 1 and endings[0][1] == endings[1][1],
			"loading twice gives the same ending")


func _test_dead_caster() -> void:
	await _start()
	_press("FireballButton")
	await _wait_physics(5)
	_actor("Hero").get_node("Persistent").free() # The save can't refer to the caster any more.
	print("The next warning, about the caster, is expected:")
	SaveManager.save_to_slot(2)
	await _load(2)
	_check(_fireball()._action.source == null, "a fireball can be loaded without its caster")


func _test_removed_and_spawned() -> void:
	await _start()
	_actor("Enemy").stats.change(Stats.HEALTH, -500.0)
	for i in 2:
		var minion := _spawn_minion("Minion%d" % i)
		minion.stats.change(Stats.HEALTH, -10.0 * (i + 1))
	_check(SaveManager.get_reference(_scene().get_node("Minion0"))
			!= SaveManager.get_reference(_scene().get_node("Minion1")),
			"enemies created by code get different IDs")
	_actor("Crate").queue_free()
	SaveManager.save_to_slot(3)

	await _start()
	SaveManager.load_slot(3)
	var defeats := []
	SaveManager.scene_restored.connect(func(_restored: Node) -> void:
			_actor("Enemy").defeated.connect(func() -> void: defeats.append(1)), CONNECT_ONE_SHOT)
	await SceneManager.scene_change_finished
	_check(_get_healths() == {"Hero": [100.0], "Enemy": [0.0, 90.0, 80.0]},
			"enemies created by code return with their own data, and a destroyed crate doesn't")
	_check(defeats.is_empty() and not _actor("Enemy").monitorable
			and "is defeated" in _scene().get_node("%LogLabel").text
			and _scene().get_node("%LogLabel").text.count("is defeated") == 1,
			"a defeated enemy stays defeated, without being defeated a second time")

	SaveManager.save_to_slot(3)
	await _load(3)
	_check(_get_healths() == {"Hero": [100.0], "Enemy": [0.0, 90.0, 80.0]},
			"saving and loading again changes nothing")


# What each kind of character has, by its data, in the order of the scene.
func _get_healths() -> Dictionary:
	var healths := {}
	for child in _scene().get_children():
		if child is ActionTestActor:
			healths.get_or_add(child.data.display_name, []).append(
					child.stats.get_value(Stats.HEALTH))
	return healths


func _test_leaving_and_returning() -> void:
	await _start()
	_actor("Enemy").stats.change(Stats.HEALTH, -25.0)
	_press("FireballButton")
	await SceneManager.change_scene(MENU)
	SaveManager.save_to_slot(4)
	await _start()
	_check(_actor("Enemy").stats.get_value(Stats.HEALTH) == 100.0, "a new game forgets everything")
	await _load(4)
	_check(_scene().scene_file_path == MENU, "a save opens the scene it was made in")
	await SceneManager.change_scene(TEST_SCENE)
	_check(_actor("Enemy").stats.get_value(Stats.HEALTH) == 75.0,
			"an enemy in a scene visited before saving keeps its health")
	_check(_fireball() == null, "a fireball isn't kept when the player leaves the scene")


func _test_turn_based_intent() -> void:
	await _start()
	var hero := _actor("Hero")
	var data := Action.create(load("res://game/action_test/skills/strike.tres"),
			hero, _actor("Enemy")).to_save_data()
	var stored: Dictionary = bytes_to_var(var_to_bytes(data))
	var action := Action.from_save_data(stored)
	_check(not action.is_released and action.source == hero and action.target == _actor("Enemy"),
			"a command that is waiting for its turn can be saved")
	_check(action.release() and action.impact()
			and _actor("Enemy").stats.get_value(Stats.HEALTH) == 85.0, "and used after loading")


func _test_menu() -> void:
	await _start()
	var menu: SaveSlotsMenu = _scene().get_node("%SaveSlotsMenu")
	SaveManager.delete_save(1)
	_press("SaveButton")
	_check(get_tree().paused, "the slots menu pauses the game")
	_slot_button(menu, 1).pressed.emit()
	var info := SaveManager.get_slot_info(1)
	_check(info != null and info.title == "Action Test", "a slot is saved from the menu")
	var modified := FileAccess.get_file_as_bytes("user://test_saves/slot_1.save")
	_slot_button(menu, 1).pressed.emit()
	_check(FileAccess.get_file_as_bytes("user://test_saves/slot_1.save") == modified,
			"a used slot isn't replaced by a single press")
	_slot_button(menu, 1).pressed.emit()
	_check(FileAccess.get_file_as_bytes("user://test_saves/slot_1.save") != modified,
			"a second press replaces it")
	menu.close()
	_check(not get_tree().paused, "closing the menu resumes the game")

	await SceneManager.change_scene(MENU)
	_press("LoadButton")
	_slot_button(_scene().get_node("%SaveSlotsMenu"), 1).pressed.emit()
	await SceneManager.scene_change_finished
	_check(_scene().scene_file_path == TEST_SCENE and not get_tree().paused,
			"a save can be loaded from the main menu")


func _test_bad_files() -> void:
	var before := _scene()
	_check(SaveManager.load_slot(99) == ERR_FILE_NOT_FOUND, "an empty slot can't be loaded")
	var file := FileAccess.open("user://test_saves/slot_1.save", FileAccess.WRITE)
	file.store_string("this is not a save")
	file.close()
	print("The next errors, about a damaged file, are expected:")
	_check(SaveManager.get_slot_info(1) == null and SaveManager.load_slot(1) != OK
			and _scene() == before and not get_tree().paused,
			"a damaged save is refused and the game goes on")


func _start() -> void:
	SaveManager.start_new_game(TEST_SCENE)
	await SceneManager.scene_change_finished


func _load(slot: int) -> void:
	SaveManager.load_slot(slot)
	await SceneManager.scene_change_finished


func _spawn_minion(minion_name: String) -> ActionTestActor:
	var minion: ActionTestActor = load(ACTOR).instantiate()
	minion.name = minion_name
	minion.data = ENEMY_DATA
	_scene().add_child(minion)
	return minion


func _wait_physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _scene() -> Node:
	return SceneManager.current_scene


func _actor(actor_name: String) -> ActionTestActor:
	return _scene().get_node("%" + actor_name)


func _fireball() -> ActionTestProjectile:
	for child in _scene().get_children():
		if child is ActionTestProjectile and not child.is_queued_for_deletion():
			return child
	return null


func _slot_button(menu: SaveSlotsMenu, slot: int) -> Button:
	return menu.get_node("%Slots").get_child(slot - 1)


func _press(button_name: String) -> void:
	var button: Button = _scene().get_node("%" + button_name)
	button.pressed.emit()


func _check(passed: bool, description: String) -> void:
	print("%s: %s" % ["PASS" if passed else "FAIL", description])
	if not passed:
		_failures += 1
