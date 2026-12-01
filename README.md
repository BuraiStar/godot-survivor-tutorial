# godot-survivor-tutorial

A Vampire Survivors x Path of Exile style game, made with Godot 4.2.

## Controls

| Key | Action |
|---|---|
| W A S D | Move |
| I | Equipment + inventory |
| O | Skill gems + inventory |
| C | Character sheet |
| Esc | Close panels / pause menu |

Drag items between the inventory, equipment slots and gem sockets.

## Code layout

- `scripts/characters/` – `BaseCharacter`, the Witch, Ranger and Barbarian classes, and `Enemy`
- `scripts/characters/enemies/` – Zombie and Skeleton
- `scripts/enemy_spawner.gd` – spawns enemies around the player
- `scripts/weapons/` – `Weapon`, projectiles and the starting weapons
- `scripts/skills/` – weapons granted by skill gems
- `scripts/items/` – items, gems, equipment, inventory, skill slots
- `scripts/ui/` – HUD, panels and menus
- `scenes/` – `main_menu.tscn` and `game.tscn`
