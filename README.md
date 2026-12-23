# RPG Core

A reusable starting point for making RPGs in Godot 4.8 with GDScript.

So far it has a root scene that stays loaded, a scene manager with transitions, character stats, skills that work in real-time and turn-based games, and save slots. To try the stats and skills, run the project and choose **Stats and actions test** in the main menu.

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

## Stats

| Piece | What it is |
|---|---|
| `StatDefinition` | One stat, as a resource. Its class says how it works: see [Formulas](#formulas). |
| `StatModule` | A reusable group of stats, such as everything needed to have health. |
| `CharacterData` | The character sheet: its modules and its own starting numbers. Crates and other breakable objects use it too. |
| `StatSheet` | The live values of one character. |

**Add a stat:** create a `BaseStat` or `CurrentStat` resource in `game/stats/`, add its ID to `game/stats/stats.gd`, and put it in a module.

**Add a character:** create a `CharacterData` and drag modules into it. A field appears for each base stat.

```gdscript
var stats := data.create_stat_sheet()

stats.get_base(Stats.MAX_HEALTH)    # 100, from the character sheet
stats.get_value(Stats.MAX_HEALTH)   # 120, with modifiers
stats.change(Stats.HEALTH, -10)
stats.add_modifier(Stats.STRENGTH, StatModifier.Operation.MULTIPLY, 1.5, &"war_cry")
stats.remove_modifiers(&"war_cry")
stats.get_stat(Stats.HEALTH).reduced.connect(_on_health_reduced)  # (amount, cause)
```

### Formulas

Every stat inherits the same functions from `StatDefinition`. A stat that needs its own formula is a class that overrides one of them.

| Class | For | Override |
|---|---|---|
| `BaseStat` | A number typed in the character sheet, such as strength | `get_base()`, to add a formula to the typed number |
| `CalculatedStat` | A formula only, such as attack damage | `get_base()` |
| `CurrentStat` | Goes up and down within a maximum, such as health | `get_loss()` and `get_gain()`, to decide how much of a change gets through |

This game's own formulas are in `game/stats/`. Changing one changes everything that uses that stat:

- `attack_damage_stat.gd`: strength + weapon damage.
- `health_stat.gd`: defense is subtracted from hits. Every skill, trap or potion that changes health goes through it.

For example, to make max health grow with strength:

```gdscript
@tool
class_name MaxHealthStat
extends BaseStat

func get_base(stats: StatSheet) -> float:
	return super(stats) + stats.get_value(Stats.STRENGTH) * 5.0
```

Then create a resource of that class. To convert an existing stat, change the `Script` of its resource in the Inspector, then fill in its fields again, because Godot clears them. Start each stat script with `@tool`, as its parents do.

Raising max health leaves current health unchanged. To raise both, set `When Max Rises` in `game/stats/health.tres`.

Call `stats.advance()` to let time pass for regeneration: with `delta` every frame in real time, or with 1 each turn.

## Skills and actions

A `Skill` is a resource with costs and a list of effects. An effect only holds the skill's own numbers, such as 1.5 x attack damage. The target's health class decides the rest. Extend `SkillEffect` to create new kinds.

Using a skill creates an `Action`, which has three steps:

```gdscript
var action := Action.create(skill, hero, enemy)  # intent
action.release()                                 # pays the cost, locks the attacker's stats
action.impact()                                  # applies the effects, using the target's current defense
```

The battle manager decides when each step happens. In a turn-based game, create the action when the command is chosen and release it when the character's turn comes. In real time, release it at once and let a projectile call `impact(whoever_it_hit)`.

The user and target can be any object with a `StatSheet` in a variable called `stats`, so `core/` doesn't depend on 2D or 3D. `game/action_test/` has a 2D example of both an instant skill and a projectile.

## Saving

```gdscript
SaveManager.save_to_slot(1)
SaveManager.load_slot(1)
SaveManager.start_new_game("res://game/first_map.tscn")
```

A save is a snapshot of the current scene, plus the last state of every scene visited before. It works at any moment, so your game sets the rule: call it only from save points, or from a pause menu to allow saving anywhere. `game/save_menu/save_slots_menu.tscn` is an example menu with a picture of each save.

**Make something savable:** add a `Persistent` node as a child of its root. It saves the stats, the position and the variables you list in `Saved Properties`. For anything else, add `save_state()` and `load_state()` to the parent, as `game/action_test/projectile.gd` does. Put one under the root of a scene to save things such as whose turn it is.

**IDs are automatic.** Placing or duplicating an object in a scene gives the copy its own ID, which is saved with the scene. If you add `Persistent` to something already placed in other scenes, open and save those scenes once. If a scene that holds persistent objects, such as a camp, is placed twice, give the camp a `Persistent` node too. The editor warns you about this.

**Objects created by code** are created again when loading. If your code sets variables on them, such as `data`, list those in `Spawn Properties`.

| Restored | Not restored |
|---|---|
| Stats, modifiers, position and listed variables | Tweens and `create_timer()` timers |
| Projectiles in the air, with the attack they locked | Code waiting on an `await` |
| Commands waiting for their turn, if `save_state()` stores them with `Action.to_save_data()` | Animations, particles and sounds, unless `save_state()` stores where they were |
| Destroyed objects, which stay destroyed | Random numbers: the next roll can be different |

To make an attack savable halfway, keep its progress in variables, such as `_time_left`, instead of in a timer or an `await`. References to other objects are saved with `SaveManager.get_reference()` and read with `SaveManager.find_reference()`.

Loading doesn't emit `reduced` or `depleted`, so a dead enemy doesn't die and give its reward again. Set its defeated look in `load_state()`.

## Running the checks

Open the project in the editor once so Godot imports it, then run:

```
godot --headless res://tests/scene_manager_test.tscn
godot --headless res://tests/action_test.tscn
godot --headless res://tests/save_test.tscn
```
