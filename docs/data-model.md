# Data model

Most data lives in Godot resources with variables that can be edited in the Inspector (decided). The class structure below starts from Bardo's `EntityData` idea, with a middle class that knows about health. The details are proposed.

## Definitions and state (proposed)

Data is split in two:

- A **definition** is a resource that describes something and does not change during play. Example: "Slime, max health 20".
- A **state** object holds what changes during play. Example: "this slime has 7 health left".

Godot loads a resource file once and shares it. If current health were stored in the slime's resource, hurting one slime would hurt every slime.

| Definition | State | What the state holds |
| --- | --- | --- |
| `CharacterData` | `CharacterState` | Current health and energy, active modifiers, equipment |
| `DestructibleData` | `DestructibleState` | Current health, whether it is broken |
| `ItemData` | `ItemStack` | Quantity |
| `WeaponData` | `WeaponState` | Which weapon it is, plus optional durability |
| `QuestData` | `QuestState` | Quest state, current stage, objective progress |

Each state refers to its definition by ID.

## Definition classes (proposed)

```
EntityData              id, name, description, icon
├─ DamageableData       max_health, damage_reduction
│  ├─ CharacterData     max_energy, other stats
│  └─ DestructibleData  drops, broken sprite or model
└─ ItemData             price, max stack
   ├─ KeyItemData
   ├─ ConsumableData    effects, reusable or not
   └─ WeaponData        damage, modifiers for the wielder
```

- **`EntityData`** holds only what everything shares, so weapons and items do not inherit health they never use.
- **`DamageableData`** is the middle class that knows about health. Anything that can be hurt extends it.
- **`CharacterData`** covers playable characters and enemies.
- **`ConsumableData`** covers both used-up and reusable items. A setting decides whether using the item removes it.
- **`WeaponData`** covers weapons and tools.

`EntityData`, `DamageableData` and `ItemData` exist to be extended. `QuestData` is separate and is described in [Systems](systems.md#quest-manager).

### Definition IDs

Every definition has a permanent, readable `id`, such as `slime` or `iron_sword`. Save files refer to these IDs, so an ID should not change once a game has been released. The validation check reports blank and repeated IDs. The display `name` can change freely.

These IDs are different from the generated IDs that identify each enemy placed on a map. Those are described in [Persistence](persistence.md#ids-for-placed-enemies-proposed).

## Characters

Decided: a character knows its own stats, and can change `health` and `energy` within `max_health` and `max_energy`. Enemies use the same base as playable characters.

`CharacterState` offers these operations:

- Take damage and heal.
- Spend and restore energy.
- Add and remove modifiers.
- Read the final value of a stat.

It also announces changes with signals, so the UI, quests and battle manager can react. Health and energy stay between 0 and their maximum. If a maximum drops below the current value, the current value drops to match.

## Modifiers

Modifiers can be additive or multiplicative (decided). They always apply in this order (proposed):

```
final = (base + sum of additive modifiers) * product of multiplicative modifiers
```

Example: base attack is 10. A sword adds 5 and a blessing multiplies by 1.2, so the final attack is (10 + 5) * 1.2 = **18**.

Each modifier records the stat it affects, its type, its value and its **source**. Unequipping the sword removes only the modifiers whose source is that sword. The base value is never overwritten, so removing every modifier always returns the original stat.

## Damage (proposed)

The damage formula is its own resource. The core includes this default, and a game can swap in another without editing the core:

```
health = health - damage * (1 - damage_reduction)
```

`damage_reduction` is the fraction blocked, from 0 to 1. With 50 health, 10 damage and a reduction of 0.2, the target loses 8 and has 42 left.

The formula only calculates the amount. The target's state object then applies it, and keeps health at 0 or above. Characters and destructible objects share this path.

## Weapon durability (open question)

It is not decided whether weapons and tools can wear out. If they can, durability belongs in `WeaponState`, because two copies of the same sword can be worn by different amounts. A game that does not need it leaves it off.
