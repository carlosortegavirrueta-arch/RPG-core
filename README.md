# RPG Core

A reusable starting point for making RPGs in Godot. It provides the data structures and systems that most RPGs share, so each new game starts from the same workflow. The way data is organized is inspired by RPG Maker's database.

**Status:** design only. There is no Godot project or code here yet.

## What it will include

- **Data:** characters, items, weapons, destructible objects and quests, defined as resources you edit in the Inspector.
- **Characters and party:** stats, health, energy and modifiers.
- **Inventory:** consumables, reusable items, key items, weapons and tools.
- **Persistence:** characters and enemies keep their state between scenes, and in save files.
- **Scene manager:** scene switching with basic transitions.
- **Quest manager:** states, stages and objectives that update when something happens in the game.

It will not include the rules of any specific game. Each game adds its own combat timing, movement, 2D or 3D scenes, and damage rules.

## Documentation

1. [Architecture](docs/architecture.md): how the core and a game fit together.
2. [Data model](docs/data-model.md): the resource classes, runtime state, modifiers and damage.
3. [Systems](docs/systems.md): party, inventory, scene manager and quest manager.
4. [Persistence](docs/persistence.md): enemy IDs, returning to a scene, and saving.
5. [Decisions and build order](docs/decisions.md): what is decided, what is proposed, and what is still open.

Class, method and signal names in these documents are working names until the code exists.
