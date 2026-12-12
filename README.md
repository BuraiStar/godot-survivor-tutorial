# Exile Onslaught

A Vampire Survivors x Path of Exile style game, made with Godot 4.7 (4.7.2).

## How a run works

Main menu → **Play** → pick a hero → floor map. Climb 10 floors from the
start room to the boss. Monster rooms: survive 30s. Elite rooms: survive 45s
against magic and rare enemies. Event rooms: something happens on the map.
Boss: kill it to win. Your level, items and health carry over between rooms.

## Controls

| Key | Action |
|---|---|
| W A S D | Move |
| I | Equipment + inventory |
| O | Skill gems + inventory |
| C | Character sheet |
| Esc | Close panels / pause menu |

Drag items between the inventory, equipment slots and gem sockets. Support
gems only fit skills with a matching tag (e.g. Multiple Projectiles needs a
Projectile skill). The "A" row is your basic weapon attack: you can't remove
it, but you can link supports to it.

Skills can need a weapon type (Fireball: a Wand or Staff; Heavy Strike: an
Axe, Sword or Mace). Attack skills deal a share of your weapon's damage, so
better weapons make them stronger. Items can need a level and Str/Dex/Int;
heroes gain attributes each level. All weapons and armour are listed in
`scripts/items/item_catalog.gd`.

## Code layout

- `scripts/characters/` – `BaseCharacter`, the Witch, Ranger and Barbarian classes, and `Enemy`
- `scripts/characters/enemies/` – Zombie and Skeleton
- `scripts/enemy_spawner.gd` – spawns enemies around the player
- `scripts/weapons/` – `Weapon`, projectiles and the starting weapons
- `scripts/skills/` – weapons granted by skill gems, and `SkillTags` (the tag list)
- `scripts/items/` – items, gems, equipment, inventory, skill slots
- `scripts/map/` – floor map rooms and the map generator (rules are at the top)
- `scripts/autoload/` – `SceneTransition` (fades) and `RunState` (hero, map, progress)
- `scripts/game.gd` – one room (objectives, room cleared, boss)
- `scripts/ui/` – HUD, panels, menus, hero select and map screen
- `scenes/` – `main_menu`, `hero_select`, `map` and `game`
