# RPG Core

A reusable starting point for making RPGs in Godot 4.8 with GDScript.

So far it has a root scene that stays loaded, a scene manager with transitions, character stats, and skills that work in real-time and turn-based games. To try the stats and skills, run the project and choose **Stats and actions test** in the main menu.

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
| `StatDefinition` | One stat, as a resource. It is **base** (typed in), **calculated** (a formula) or **current** (goes up and down within a maximum, like health). |
| `StatModule` | A reusable group of stats, such as everything needed to have health. |
| `CharacterData` | The character sheet: its modules and its own starting numbers. Crates and other breakable objects use it too. |
| `StatSheet` | The live values of one character. |

**Add a stat:** create a `StatDefinition` in `game/stats/`, add its ID to `game/stats/stats.gd`, and put it in a module.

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

### Formulas and rules

Both are resources attached to the stat, so changing one changes it everywhere.

- **`Formula`** on a calculated stat says where its value comes from. `attack_damage` uses a `SumFormula`: strength x 1 + weapon damage x 1.
- **`Change Rule`** on a current stat decides how much of each change gets through. `health` uses a `DefenseRule`, which subtracts defense from hits. Every skill, trap or potion that changes health goes through it.

To write your own, extend `StatFormula` or `StatRule` in `game/` and choose it in the stat's Inspector:

```gdscript
class_name ArmorRule
extends StatRule

func get_loss(amount: float, stats: StatSheet, cause: StatChangeCause) -> float:
	if not cause.is_hit:
		return amount
	return amount * 100.0 / (100.0 + stats.get_value(Stats.DEFENSE))
```

Raising max health leaves current health unchanged. To raise both, set `When Max Rises` in `game/stats/health.tres`.

Call `stats.advance()` to let time pass for regeneration: with `delta` every frame in real time, or with 1 each turn.

## Skills and actions

A `Skill` is a resource with costs and a list of effects. An effect only holds the skill's own numbers, such as 1.5 x attack damage. The target's stat decides the rest with its rule. Extend `SkillEffect` to create new kinds.

Using a skill creates an `Action`, which has three steps:

```gdscript
var action := Action.create(skill, hero, enemy)  # intent
action.release()                                 # pays the cost, locks the attacker's stats
action.impact()                                  # applies the effects, using the target's current defense
```

The battle manager decides when each step happens. In a turn-based game, create the action when the command is chosen and release it when the character's turn comes. In real time, release it at once and let a projectile call `impact(whoever_it_hit)`.

The user and target can be any object with a `StatSheet` in a variable called `stats`, so `core/` doesn't depend on 2D or 3D. `game/action_test/` has a 2D example of both an instant skill and a projectile.

## Running the checks

Open the project in the editor once so Godot imports it, then run:

```
godot --headless res://tests/scene_manager_test.tscn
godot --headless res://tests/action_test.tscn
```
