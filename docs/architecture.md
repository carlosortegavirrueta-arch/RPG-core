# Architecture

## Foundations (decided)

- **Engine:** the latest stable Godot, using GDScript. That is Godot 4.8, released on 10 December 2026.
- **2D and 3D:** both are supported. The core does not depend on either.
- **Reuse:** each game starts from a copy of this repository. It is a template, not an addon.
- **Combat:** the core does not assume turn-based or real-time combat.
- **Party:** the core handles a party of characters. A game with one hero has a party of one.

## Core and game folders (proposed)

```
core/              shared by every game
  data/            resource classes
  state/           runtime state classes
  systems/         party, inventory, scenes, quests, saving
  editor/          ID generation and validation
game/              specific to one game
  data/            the actual characters, items and quests (.tres files)
  scenes/          maps, enemies, UI
  rules/           damage formula, battle manager, stat behavior
docs/
```

Code in `game/` may use `core/`, but code in `core/` never refers to `game/`.

The cost of using a template is that a fix made here does not reach games already copied from it. Keeping the folders separate makes the update manageable: replace the game's `core/` folder with the newer one, then test the game. This only works if a game never edits files inside `core/`.

## What each game adds

| Part | The core provides | The game provides |
| --- | --- | --- |
| Characters | Stats, modifiers and state | 2D or 3D body, movement, animation, AI |
| Combat | Actions such as "apply damage" and "add modifier" | A battle manager that decides when actions happen |
| Damage | A simple default formula | Its own formula, if needed |
| Scenes | Switching and basic transitions | Maps and any custom transitions |
| Quests | Progress tracking | Quest content |

### 2D and 3D

Stats, inventory and quests are plain data, with no positions or physics. A game's `CharacterBody2D` or `CharacterBody3D` scene holds a reference to a character's state and displays it. The same character data can therefore be used in either kind of game.

### Battle manager

A turn-based battle manager calls an action when a character's turn arrives. A real-time one calls the same action when an attack lands. The effect on stats is the same, and only the timing differs.

Modifiers that expire need a unit of time, such as turns or seconds. The core does not count either. The battle manager decides when a modifier expires and removes it.
