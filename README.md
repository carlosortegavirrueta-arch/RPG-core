# RPG Core

A reusable starting point for making RPGs in Godot 4.8 with GDScript.

So far it has a root scene that stays loaded, a scene manager with transitions, and two placeholder scenes: a main menu and a battle manager.

## Folders

- `core/`: code shared by every game.
- `game/`: this game's own scenes and settings.
- `tests/`: automated checks.

## Changing scenes

`game/game_root.tscn` is the main scene and is never unloaded. Set its `First Scene` and `Default Transition` in the Inspector. Other scenes are swapped inside its `SceneContainer` node, and can be 2D, 3D or UI.

From any script:

```gdscript
SceneManager.change_scene("res://game/battle/battle_manager.tscn")

# With a specific transition instead of the default one:
SceneManager.change_scene(path, preload("res://core/scene_manager/transitions/wipe.tres"))
```

Use this instead of `get_tree().change_scene_to_file()`, which would unload the root.

If you run a scene on its own with F6, there is no root, so scene changes happen without a transition.

## Adding a transition

Create a `TransitionData` resource and set its durations and color. For a shaped transition, give it a grayscale `Pattern` image: black areas are covered first and white areas last.

## Running the checks

Open the project in the editor once so Godot imports it, then run:

```
godot --headless res://tests/scene_manager_test.tscn
```
