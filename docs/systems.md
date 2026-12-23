# Systems

The features listed here come from Bardo's original module list. How they work is proposed.

## Party

- Stores the characters the player has and which of them are active.
- Holds each member's `CharacterState`, independently of any scene. Placing the player in a different scene connects the new body to the existing state, so health, modifiers and equipment carry over.
- Always stores a list, even when there is only one character.
- Leaves the maximum party size to each game.

## Inventory

The party shares one inventory. It supports:

| Kind | Behavior |
| --- | --- |
| Consumable | Applies its effects, then one is removed |
| Reusable item | Applies its effects and is kept |
| Key item | Cannot be sold or discarded, and can be checked by quests and doors |
| Weapon or tool | Can be equipped, and applies its modifiers to the wielder |

Identical items stack up to the item's maximum. Weapons are stored individually only if they need their own state, such as durability.

The inventory announces when an item is added, removed or used.

## Scene manager

- Switches from one scene to another, with an optional entry point such as "north door".
- Plays a transition around the switch. The core includes basic ones, starting with a fade, and games can add more.

A switch happens in this order:

1. Block player input and play the first half of the transition.
2. Store the state of everything persistent in the current scene.
3. Load the new scene and restore its stored state.
4. Place the player at the entry point.
5. Play the second half of the transition and return input.

## Quest manager

A quest is defined by a `QuestData` resource:

```
QuestData       id, name, description
└─ stages       completed in order
   └─ objectives   for example "defeat 3 slimes"
```

Each quest is in one of four states: **inactive**, **active**, **completed** or **failed**. A stage is finished when all its objectives are met. The quest then moves to its next stage, or completes if there is none.

### Updating quests

Quests listen for events instead of being updated directly. When something happens, the game announces it with a type, an ID and an amount:

| Event | Example |
| --- | --- |
| Enemy defeated | `slime`, 1 |
| Item collected | `iron_ore`, 3 |
| Character talked to | `blacksmith` |
| Area entered | `old_mine` |
| Custom trigger | `bridge_repaired` |

Each active objective checks whether the event matches and updates its own progress. The enemy does not need to know that a quest exists, so quests can be added without changing enemies.
