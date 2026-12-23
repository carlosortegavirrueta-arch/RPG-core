@tool
class_name Persistent
extends Node
## Add this as a child of anything whose state must be saved, such as an enemy, a chest
## or a fireball. Works with 2D, 3D and plain nodes.
##
## It saves its parent's stats, its transform and the properties listed in the Inspector.
## For anything else, give the parent these methods. Either can be left out:
## [codeblock]
## func save_state() -> Dictionary:
##     return {"is_open": _is_open}
##
## func load_state(state: Dictionary) -> void:
##     _is_open = state.is_open
## [/codeblock]
## [code]load_state()[/code] runs after [code]_ready()[/code], once the stats and
## transforms of the whole scene are back.
##
## The parent's ID is automatic. When you place or duplicate it in a scene, the editor
## gives that copy its own ID and saves it with the scene. You never need to edit it.

const GROUP := &"persistent"
## The metadata of the parent that holds its ID. It isn't stored in this node because
## Godot doesn't save changes made to the inner nodes of a placed scene.
const ID_META := &"persistent_id"
## The reference of the scene itself.
const SCENE_KEY := "scene"
const _RESOURCE_KEY := "__resource"

@export var save_transform := true
## Variables of the parent to save, such as [code]velocity[/code]. They can hold numbers,
## text, vectors, lists and dictionaries, and a resource that is its own file.
@export var saved_properties: Array[StringName]
## Variables that your code sets on the parent when it creates one while playing, such as
## [code]data[/code]. They are set again before [code]_ready()[/code]. Objects placed in a
## scene don't use this, because the scene already has their values.
@export var spawn_properties: Array[StringName]
## If true, the state is kept when the player leaves the scene and comes back.
## Turn it off for things that only matter in a save file, such as a fireball.
@export var is_remembered_after_leaving := true

## True for something created while playing, instead of placed in the scene.
var is_spawned := false

## The node being saved.
var target: Node:
	get:
		return get_parent()


## Returns the component of [param node], or null.
static func of(node: Node) -> Persistent:
	for child in node.get_children():
		if child is Persistent:
			return child
	return null


static func create_id() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()


func _enter_tree() -> void:
	add_to_group(GROUP)
	if Engine.is_editor_hint():
		_replace_duplicated_id()
		_check_id_in_editor.call_deferred()


## Gives an ID to something created while playing.
func prepare() -> void:
	if target.owner == null and not is_spawned and target != SceneManager.current_scene:
		is_spawned = true
		target.set_meta(ID_META, create_id())


## Returns the name of the target in save files, unique within [param scene]. It joins the
## IDs of the persistent parents, so a camp can be placed twice with the same enemies.
func get_key(scene: Node) -> String:
	if target == scene:
		return SCENE_KEY
	if not target.has_meta(ID_META):
		return ""
	var ids := PackedStringArray()
	var node := target
	while node and node != scene:
		if node.has_meta(ID_META):
			ids.insert(0, node.get_meta(ID_META))
		node = node.get_parent()
	return "/".join(ids)


func capture() -> Dictionary:
	var state := {}
	var stats := StatSheet.of(target)
	if stats:
		state.stats = stats.to_save_data()
	if save_transform and &"transform" in target:
		state.transform = target.get(&"transform")
	if not saved_properties.is_empty():
		state.properties = _read_properties(saved_properties)
	if target.has_method(&"save_state"):
		state.custom = target.call(&"save_state")
	# A copy, because lists and dictionaries would still change with the game.
	return state.duplicate(true)


## Returns what is needed before the target can enter the scene again.
func capture_spawn_properties() -> Dictionary:
	return _read_properties(spawn_properties).duplicate(true)


func restore_spawn_properties(properties: Dictionary) -> void:
	_write_properties(properties, spawn_properties)


## The first half of loading: everything except the parent's own [code]load_state()[/code].
func restore(state: Dictionary) -> void:
	var stats := StatSheet.of(target)
	if stats and state.has("stats"):
		stats.load_save_data(state.stats)
	if state.has("transform") and &"transform" in target:
		target.set(&"transform", state.transform)
	_write_properties(state.get("properties", {}), saved_properties)


func restore_custom(state: Dictionary) -> void:
	if target.has_method(&"load_state"):
		target.call(&"load_state", state.get("custom", {}))


func _read_properties(names: Array[StringName]) -> Dictionary:
	var values := {}
	for property in names:
		if property not in target:
			push_error("'%s' has no property '%s' to save." % [target.name, property])
			continue
		var value: Variant = target.get(property)
		if value is Resource:
			if value.resource_path.is_empty() or "::" in value.resource_path:
				push_error("'%s' of '%s' must be saved as its own file." % [property, target.name])
				continue
			value = {_RESOURCE_KEY: ResourceUID.path_to_uid(value.resource_path)}
		elif value is Object:
			push_error("'%s' of '%s' is a node or object, so it can't be saved." % [
					property, target.name])
			continue
		values[property] = value
	return values


# Names that are no longer in the list are skipped.
func _write_properties(values: Dictionary, names: Array[StringName]) -> void:
	for property: StringName in values:
		if property not in names:
			continue
		var value: Variant = values[property]
		if value is Dictionary and value.has(_RESOURCE_KEY):
			if not ResourceLoader.exists(value[_RESOURCE_KEY]):
				push_warning("'%s' of '%s' no longer exists." % [property, target.name])
				continue
			value = load(value[_RESOURCE_KEY])
		target.set(property, value)


# A copy still has the ID of the original. The one entering the scene is the copy, so this
# can't wait. The insides of a placed scene keep their IDs: the placed scene's own ID
# already makes them different.
func _replace_duplicated_id() -> void:
	var scene := get_tree().edited_scene_root
	if scene == null or not scene.is_ancestor_of(target) or not target.has_meta(ID_META):
		return
	if target.owner != null and target.owner != scene:
		return
	for other: Persistent in get_tree().get_nodes_in_group(GROUP):
		if other != self and other.get_key(scene) == get_key(scene):
			_set_id_in_editor(create_id())
			return


# Runs a moment later, when the editor has finished placing the parent.
func _check_id_in_editor() -> void:
	if not is_inside_tree():
		return
	var scene := get_tree().edited_scene_root
	if scene == target:
		# Copies of this scene must not start with an ID, or they would all share it.
		if target.has_meta(ID_META):
			_set_id_in_editor(null)
	elif scene == null or not scene.is_ancestor_of(target):
		return
	elif target.owner == scene:
		if not target.has_meta(ID_META):
			_set_id_in_editor(create_id())
	elif not target.has_meta(ID_META):
		push_warning("'%s' has no ID. Open %s and save it once." % [
				scene.get_path_to(target), target.owner.scene_file_path])
	else:
		for other: Persistent in get_tree().get_nodes_in_group(GROUP):
			if other != self and other.get_key(scene) == get_key(scene):
				push_warning("'%s' and '%s' would share save data. Add a Persistent node to %s." % [
						scene.get_path_to(target), scene.get_path_to(other.target),
						target.owner.scene_file_path])
				return


func _set_id_in_editor(id: Variant) -> void:
	target.set_meta(ID_META, id) # Null removes it.
	# EditorInterface can't be written directly, because exported games don't have it.
	Engine.get_singleton(&"EditorInterface").call(&"mark_scene_as_unsaved")
