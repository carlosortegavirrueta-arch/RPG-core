# Persistence

Decided: characters and enemies keep their data. An enemy that comes back on screen is as the player left it, and the player keeps their data in a new scene. The methods below are proposed.

## IDs for placed enemies (proposed)

Each enemy placed on a map needs its own ID so the game can find its saved data. Typing IDs by hand is easy to forget, and two enemies with the same ID would share save data. The editor therefore creates them:

1. The base enemy scene leaves `persistent_id` blank.
2. When you place an enemy on a map, an editor script gives that copy a random ID, which is saved with the map.
3. When you duplicate an enemy, the copy finds that its ID is already used on that map and gets a new one.
4. A validation check reports any blank or repeated IDs.

The full save key is the **map's Godot UID plus the enemy's ID**. A map duplicated inside the Godot editor gets its own UID, so its enemies do not share data with the original.

### Where the ID is stored

The ID must be a property on the **root node** of the enemy scene, not on a child node. Godot does not save changes to an instance's child nodes in the map unless "Editable Children" is turned on for that instance, so an ID on a child would be lost. This was checked with Godot 4.8. The code that generates and checks IDs can still be shared by enemies, chests, doors and pickups.

### What to expect

- Renaming an enemy, or moving it within its map, keeps its saved data.
- Moving an enemy to a different map gives it a new save key, so data in existing saves no longer applies to it.
- Copying a map file outside Godot also copies its UID. Duplicate maps inside the editor instead.
- If a room scene containing enemies is placed twice on one map, both rooms' enemies have the same IDs. The validation check must report this case.

### Enemies created during play

The spawner has the permanent ID. Each enemy it creates uses that ID plus a number, such as `<spawner id>/1`. Throwaway enemies can skip saving.

## When enemies reset (proposed)

Each placed enemy has a setting:

| Setting | The enemy's stored state is cleared |
| --- | --- |
| Never | Only when a new game starts |
| On rest | When the party rests |
| On new game cycle | When the player restarts the story and keeps progress ("New Game+") |

Starting a completely new save always begins with no stored state. Each game decides what counts as resting.

## Moving between scenes

Persistent objects store their state in a central world state when their scene closes, and read it back when it opens. If there is no stored state, the object starts from its definition. A defeated enemy is stored as defeated, so it does not reappear until it resets.

## Saving and loading (proposed for the first version)

Saving uses the same state objects, so it is designed in from the start. A save file contains:

- A save format version, so that older saves can be converted when the format changes.
- The current scene and entry point.
- The party, inventory and quest states.
- The world state: every stored enemy, chest, door and pickup.

Save files store state and definition IDs, never the definitions themselves. If you rebalance the slime's maximum health, existing saves use the new value.

The suggested format is JSON, which is readable while debugging. Loading saves as Godot resources is not recommended, because a resource file can contain scripts that run when it is loaded.
