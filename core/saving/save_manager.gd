extends Node
## Autoload that saves the game in slots and remembers the scenes the player has left.
##
## [codeblock]
## SaveManager.save_to_slot(1)
## SaveManager.load_slot(1)
## [/codeblock]
##
## A save holds the state of every object with a [Persistent] node. It can be made at any
## moment: the game decides when to allow it by choosing when to call this.

## Emitted when a loaded or revisited scene has its state back, while the screen is covered.
signal scene_restored(scene: Node)

const _VERSION := 1
const _PICTURE_WIDTH := 320

## Tests change this so they don't touch real saves.
var save_folder := "user://saves"

# The last state of each visited scene, by scene UID.
var _scenes: Dictionary = {}
# The objects placed in the current scene, to know later which ones were destroyed.
var _placed_keys: Array[String] = []
# Takes the place of _scenes when the scene of a save opens.
var _next_scenes: Dictionary = {}
var _is_replacing_game := false


func _ready() -> void:
	SceneManager.scene_closing.connect(_on_scene_closing)
	SceneManager.scene_changed.connect(_on_scene_changed)
	SceneManager.scene_change_finished.connect(_on_scene_change_finished)


## Forgets everything and opens the first scene.
func start_new_game(scene_path: String, transition: TransitionData = null) -> Error:
	return _replace_game({}, scene_path, transition)


## Saves the game as it is now. Uses the current screen when [param picture] is null, so
## a menu should call [method take_picture] before it opens and pass the result here.
func save_to_slot(slot: int, picture: Image = null) -> Error:
	var scene := SceneManager.current_scene
	if scene == null:
		push_error("There is no scene to save. Run the game from its root scene.")
		return ERR_UNAVAILABLE
	if SceneManager.is_changing_scene:
		return ERR_BUSY

	var scene_id := ResourceUID.path_to_uid(scene.scene_file_path)
	_scenes[scene_id] = _capture_scene(scene, false)
	if picture == null:
		picture = take_picture()
	var header := {
		"version": _VERSION,
		"title": String(scene.name).capitalize(),
		"saved_at": Time.get_unix_time_from_system(),
		"picture": picture.save_jpg_to_buffer() if picture else PackedByteArray(),
	}
	return _write_file(_get_path(slot), header, {"scene": scene_id, "scenes": _scenes})


## Opens a saved game. It stays paused until the screen is visible again.
func load_slot(slot: int, transition: TransitionData = null) -> Error:
	if not has_save(slot):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(_get_path(slot), FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	if _read_header(file).is_empty():
		return ERR_FILE_UNRECOGNIZED
	var game: Variant = file.get_var()
	if not (game is Dictionary and game.get("scene") is String and game.get("scenes") is Dictionary):
		push_error("The save in slot %d is damaged." % slot)
		return ERR_FILE_CORRUPT
	return _replace_game(game.scenes, game.scene, transition)


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(_get_path(slot))


func delete_save(slot: int) -> Error:
	return DirAccess.remove_absolute(_get_path(slot))


## Returns null if the slot is empty or can't be read.
func get_slot_info(slot: int) -> SaveSlotInfo:
	if not has_save(slot):
		return null
	var file := FileAccess.open(_get_path(slot), FileAccess.READ)
	var header := _read_header(file) if file else {}
	if header.is_empty():
		return null
	var info := SaveSlotInfo.new()
	info.slot = slot
	info.title = header.title
	var time_zone_minutes: int = Time.get_time_zone_from_system().bias
	info.date = Time.get_datetime_string_from_unix_time(
			int(header.saved_at) + time_zone_minutes * 60, true).left(-3)
	var picture := Image.new()
	if not header.picture.is_empty() and picture.load_jpg_from_buffer(header.picture) == OK:
		info.picture = ImageTexture.create_from_image(picture)
	return info


## Returns a small copy of the last frame drawn, or null when there is no screen.
func take_picture() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var picture := get_viewport().get_texture().get_image()
	if picture == null or picture.is_empty():
		return null
	picture.resize(_PICTURE_WIDTH, maxi(1, _PICTURE_WIDTH * picture.get_height() / picture.get_width()),
			Image.INTERPOLATE_LANCZOS)
	return picture


## Turns an object of the current scene into text for [code]save_state()[/code].
## It is empty for null and for objects without a [Persistent] node.
func get_reference(object: Object) -> String:
	if not is_instance_valid(object):
		return ""
	var node := object as Node
	if node and node == SceneManager.current_scene:
		return Persistent.SCENE_KEY
	var persistent := Persistent.of(node) if node else null
	if persistent == null:
		push_warning("%s has no Persistent node, so a save can't refer to it." % object)
		return ""
	persistent.prepare()
	return persistent.get_key(SceneManager.current_scene)


## Finds the object again in [code]load_state()[/code]. Returns null if it is gone.
func find_reference(reference: String) -> Node:
	if reference.is_empty():
		return null
	if reference == Persistent.SCENE_KEY:
		return SceneManager.current_scene
	for persistent in _get_persistents(SceneManager.current_scene):
		if persistent.get_key(SceneManager.current_scene) == reference:
			return persistent.target
	return null


func _replace_game(scenes: Dictionary, scene_path: String, transition: TransitionData) -> Error:
	if SceneManager.is_changing_scene:
		return ERR_BUSY
	if SceneManager.current_scene == null:
		push_error("Games can only be loaded when running from the root scene.")
		return ERR_UNAVAILABLE
	if not ResourceLoader.exists(scene_path, "PackedScene"):
		push_error("The scene '%s' no longer exists." % scene_path)
		return ERR_FILE_NOT_FOUND
	_next_scenes = scenes
	_is_replacing_game = true
	get_tree().paused = true
	SceneManager.change_scene(ResourceUID.ensure_path(scene_path), transition)
	return OK


func _on_scene_closing(scene: Node) -> void:
	if not _is_replacing_game:
		_scenes[ResourceUID.path_to_uid(scene.scene_file_path)] = _capture_scene(scene, true)


func _on_scene_changed(scene: Node) -> void:
	if _is_replacing_game:
		_scenes = _next_scenes
	_placed_keys.clear()
	for persistent in _get_persistents(scene):
		var key := persistent.get_key(scene)
		if not persistent.is_spawned and not key.is_empty():
			_placed_keys.append(key)

	var scene_id := ResourceUID.path_to_uid(scene.scene_file_path)
	if _scenes.has(scene_id):
		_restore_scene(scene, _scenes[scene_id])
		scene_restored.emit(scene)


func _on_scene_change_finished() -> void:
	if _is_replacing_game:
		_is_replacing_game = false
		_next_scenes = {}
		get_tree().paused = false


func _capture_scene(scene: Node, is_leaving: bool) -> Dictionary:
	var objects := {}
	var spawned := []
	var removed := _placed_keys.duplicate()
	for persistent in _get_persistents(scene):
		var target := persistent.target
		var key := persistent.get_key(scene)
		removed.erase(key)
		if is_leaving and not persistent.is_remembered_after_leaving:
			continue
		if key.is_empty():
			push_error("'%s' has no ID, so it wasn't saved. Open its scene in the editor and save it."
					% scene.get_path_to(target))
			continue
		if objects.has(key):
			push_error("'%s' has the same ID as another object, so it wasn't saved."
					% scene.get_path_to(target))
			continue
		if persistent.is_spawned:
			if target.scene_file_path.is_empty():
				push_error("'%s' isn't the root of a scene, so it can't be created again."
						% scene.get_path_to(target))
				continue
			spawned.append(_describe_spawned(persistent, scene))
		objects[key] = persistent.capture()
	return {"objects": objects, "spawned": spawned, "removed": removed, "is_leaving": is_leaving}


func _describe_spawned(persistent: Persistent, scene: Node) -> Dictionary:
	var target := persistent.target
	# The parent is found from the nearest persistent node, since names can change.
	var anchor := target.get_parent()
	while anchor != scene and Persistent.of(anchor) == null:
		anchor = anchor.get_parent()
	return {
		"id": target.get_meta(Persistent.ID_META),
		"scene": ResourceUID.path_to_uid(target.scene_file_path),
		"anchor": get_reference(anchor),
		"path": String(anchor.get_path_to(target.get_parent())),
		"properties": persistent.capture_spawn_properties(),
	}


func _restore_scene(scene: Node, record: Dictionary) -> void:
	for persistent in _get_persistents(scene):
		# What _ready() just created again is replaced by its saved version.
		var is_replaced: bool = persistent.is_spawned \
				and (persistent.is_remembered_after_leaving or not record.is_leaving)
		if is_replaced or persistent.get_key(scene) in record.removed:
			persistent.target.queue_free()
	for description: Dictionary in record.spawned:
		_spawn(description)

	# Everything exists by now, and everything has its stats before any load_state() runs.
	# Objects added to the scene after the save was made have no state and are left as they are.
	var states: Dictionary[Persistent, Dictionary] = {}
	for persistent in _get_persistents(scene):
		var key := persistent.get_key(scene)
		if record.objects.has(key):
			states[persistent] = record.objects[key].duplicate(true)
	for persistent in states:
		persistent.restore(states[persistent])
	for persistent in states:
		persistent.restore_custom(states[persistent])


func _spawn(description: Dictionary) -> void:
	var anchor := find_reference(description.anchor)
	var parent := anchor.get_node_or_null(NodePath(description.path)) if anchor else null
	if parent == null or not ResourceLoader.exists(description.scene, "PackedScene"):
		push_warning("Something created while playing couldn't be restored: %s" % description)
		return
	var node: Node = (load(description.scene) as PackedScene).instantiate()
	var persistent := Persistent.of(node)
	if persistent:
		persistent.is_spawned = true
		node.set_meta(Persistent.ID_META, description.id)
		persistent.restore_spawn_properties(description.properties)
	parent.add_child(node)


# Parents come before their children. Objects that are being deleted are left out.
func _get_persistents(scene: Node) -> Array[Persistent]:
	var result: Array[Persistent] = []
	for persistent: Persistent in get_tree().get_nodes_in_group(Persistent.GROUP):
		if scene.is_ancestor_of(persistent) and not _is_being_deleted(persistent, scene):
			persistent.prepare()
			result.append(persistent)
	result.sort_custom(func(a: Persistent, b: Persistent) -> bool:
			return b.target.is_greater_than(a.target))
	return result


func _is_being_deleted(node: Node, scene: Node) -> bool:
	while node != scene:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false


func _get_path(slot: int) -> String:
	return save_folder.path_join("slot_%d.save" % slot)


# Writes to another file first, so a crash while saving can't ruin the previous save.
func _write_file(path: String, header: Dictionary, game: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(save_folder)
	var temporary_path := path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var is_written := file.store_var(header) and file.store_var(game)
	file.close()
	if not is_written:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temporary_path, path)


# Returns an empty dictionary if the file isn't a save this version can read.
func _read_header(file: FileAccess) -> Dictionary:
	var header: Variant = file.get_var()
	if not (header is Dictionary and header.get("version") is int):
		push_error("'%s' isn't a save file, or it is damaged." % file.get_path())
		return {}
	if header.version > _VERSION:
		push_error("'%s' was made by a newer version of the game." % file.get_path())
		return {}
	return header
