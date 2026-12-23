extends Node
## Autoload that switches scenes inside the persistent [SceneRoot].
##
## Call it from anywhere:
## [codeblock]
## SceneManager.change_scene("res://game/battle/battle_manager.tscn")
## [/codeblock]

## Emitted when a change begins, before the screen is covered.
signal scene_change_started(scene_path: String)
## Emitted while the screen is covered, just before the old scene is removed.
signal scene_closing(scene: Node)
## Emitted when the new scene is in the tree, while the screen is still covered.
signal scene_changed(scene: Node)
## Emitted when the screen is fully visible again and input is accepted.
signal scene_change_finished

var current_scene: Node:
	get:
		return _current_scene if is_instance_valid(_current_scene) else null

var is_changing_scene: bool:
	get:
		return _is_changing_scene

var _root: SceneRoot
var _current_scene: Node
var _is_changing_scene := false


## Called by [SceneRoot] when it is ready. Games don't need to call this.
func register_root(root: SceneRoot) -> void:
	_root = root


## Replaces the current scene with the one at [param scene_path].
## Uses the root's default transition when [param transition] is null.
## Requests made while another change is running are ignored.
func change_scene(scene_path: String, transition: TransitionData = null) -> void:
	if _is_changing_scene:
		push_warning("Scene change to '%s' ignored: another one is running." % scene_path)
		return
	if not ResourceLoader.exists(scene_path, "PackedScene"):
		push_error("Scene '%s' does not exist." % scene_path)
		return
	if not is_instance_valid(_root):
		# A scene was run on its own (F6), so there is no root to swap it in.
		get_tree().change_scene_to_file(scene_path)
		return

	if transition == null:
		transition = _root.default_transition

	_is_changing_scene = true
	scene_change_started.emit(scene_path)

	# Load in the background while the screen is being covered.
	ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	await _root.overlay.cover(transition)
	var packed_scene := await _finish_loading(scene_path)
	var new_scene: Node = packed_scene.instantiate() if packed_scene else null

	if new_scene:
		_swap_current_scene(new_scene)
	else:
		push_error("Scene '%s' could not be loaded. Keeping the current scene." % scene_path)

	await _root.overlay.reveal(transition)
	_is_changing_scene = false
	scene_change_finished.emit()


func _finish_loading(scene_path: String) -> PackedScene:
	while ResourceLoader.load_threaded_get_status(scene_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(scene_path) != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	return ResourceLoader.load_threaded_get(scene_path) as PackedScene


func _swap_current_scene(new_scene: Node) -> void:
	if is_instance_valid(_current_scene):
		scene_closing.emit(_current_scene)
		_root.scene_container.remove_child(_current_scene)
		_current_scene.queue_free()
	_current_scene = new_scene
	_root.scene_container.add_child(new_scene)
	scene_changed.emit(new_scene)
