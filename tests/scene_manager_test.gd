extends Node
## Run with: godot --headless res://tests/scene_manager_test.tscn
## Exits with code 1 if any check fails.

const GAME_ROOT := preload("res://game/game_root.tscn")
const MENU := "res://game/main_menu/main_menu.tscn"
const BATTLE := "res://game/battle/battle_manager.tscn"

var _failures := 0


class InputProbe extends Node:
	var received := false

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_select"):
			received = true
			get_viewport().set_input_as_handled()


func _ready() -> void:
	var root: SceneRoot = GAME_ROOT.instantiate()
	add_child(root)
	await SceneManager.scene_change_finished
	_check(_current_path() == MENU, "the game opens on the main menu")

	var menu := SceneManager.current_scene
	_press("BattleButton")
	_check(SceneManager.is_changing_scene, "the menu button starts a change")
	SceneManager.change_scene(MENU) # Must be ignored.
	_check(await _is_input_blocked(root), "input is blocked during a change")
	await SceneManager.scene_change_finished
	_check(_current_path() == BATTLE, "the battle opens and a second request is ignored")
	_check(not is_instance_valid(menu), "the old scene is freed")
	_check(root.is_inside_tree() and root.scene_container.get_child_count() == 1,
			"the root stays loaded with exactly one scene")
	_check(not root.overlay.visible, "the overlay is hidden after a change")
	_check(not await _is_input_blocked(root), "input works again after a change")

	get_tree().paused = true
	_press("ExitButton")
	await SceneManager.scene_change_finished
	get_tree().paused = false
	_check(_current_path() == MENU, "changes also finish while the game is paused")

	for scene: Node in [Node2D.new(), Node3D.new()]:
		var path := "user://%s.tscn" % scene.get_class()
		var packed := PackedScene.new()
		packed.pack(scene)
		ResourceSaver.save(packed, path)
		await SceneManager.change_scene(path)
		_check(SceneManager.current_scene.get_class() == scene.get_class(),
				"%s scenes can be opened" % scene.get_class())
		scene.free()

	var before := SceneManager.current_scene
	print("The next error is expected:")
	await SceneManager.change_scene("res://missing.tscn")
	_check(SceneManager.current_scene == before and not SceneManager.is_changing_scene,
			"a missing scene keeps the current one")

	print("%d check(s) failed." % _failures)
	get_tree().quit(1 if _failures else 0)


func _current_path() -> String:
	return SceneManager.current_scene.scene_file_path


func _press(button_name: String) -> void:
	var button: Button = SceneManager.current_scene.get_node("%" + button_name)
	button.pressed.emit()


func _is_input_blocked(root: SceneRoot) -> bool:
	var probe := InputProbe.new()
	root.scene_container.add_child(probe)
	var event := InputEventAction.new()
	event.action = &"ui_select"
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame
	var blocked := not probe.received
	probe.free()
	return blocked


func _check(passed: bool, description: String) -> void:
	print("%s: %s" % ["PASS" if passed else "FAIL", description])
	if not passed:
		_failures += 1
