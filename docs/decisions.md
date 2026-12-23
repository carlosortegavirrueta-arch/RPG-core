# Decisions and build order

- **Decided:** confirmed by Bardo.
- **Proposed:** recommended, but not confirmed.
- **Open:** needs an answer.

## Decided

| Topic | Decision |
| --- | --- |
| Engine | Latest stable Godot, with GDScript |
| Dimensions | 2D and 3D, with specific behavior attached per project |
| Reuse | Copied template, not an addon |
| Combat | Neutral core, with a battle manager added per project |
| Characters | Party support |
| Data | Mostly resources with editable variables, inspired by RPG Maker |
| Game rules | None for any specific game yet |

## Proposed

| Topic | Proposal | Details |
| --- | --- | --- |
| Folders | Shared code in `core/`, each game's work in `game/` | [Architecture](architecture.md#core-and-game-folders-proposed) |
| Definitions and state | Fixed data in resources, changing data in state objects | [Data model](data-model.md#definitions-and-state-proposed) |
| Class tree | `EntityData`, then `DamageableData` and `ItemData` | [Data model](data-model.md#definition-classes-proposed) |
| Modifier order | Additions first, then multiplications | [Data model](data-model.md#modifiers) |
| Damage | Formula is a swappable resource | [Data model](data-model.md#damage-proposed) |
| Quests | Updated by game events | [Systems](systems.md#updating-quests) |
| Enemy IDs | Generated and checked by the editor | [Persistence](persistence.md#ids-for-placed-enemies-proposed) |
| Enemy reset | A setting on each enemy | [Persistence](persistence.md#when-enemies-reset-proposed) |
| Saving | Included in the first version | [Persistence](persistence.md#saving-and-loading-proposed-for-the-first-version) |

## Open

- Can weapons and tools wear out or break? Until this is answered, durability is documented as optional.

## Build order (proposed)

Each step depends on the ones before it.

1. **Data and IDs:** definition classes, generated enemy IDs and the validation check.
2. **Characters and modifiers:** state, health, energy, damage and the party.
3. **Inventory:** items, consumables, key items, weapons and equipment.
4. **Persistence and saving:** world state, enemy resets and save files.
5. **Scene manager:** switching, entry points and transitions.
6. **Quest manager:** stages, objectives and events.
