# Freemen — Medieval Lane Battler

A side-view lane battler built with **Godot 4** (GDScript). Recruit troops, march them across the battlefield, and destroy the enemy building.

## How to Run

1. Install [Godot 4.2+](https://godotengine.org/download/)
2. Open Godot → **Import** → select `project.godot`
3. Press **F5** to play

## How to Play

- Click **"Recruit Halflings (20g)"** to spawn 3 halfling militia at your longhouse
- They march right toward the enemy camp, fighting any enemy troops they meet
- Money generates slowly over time (+5/sec)
- Destroy the enemy camp before they destroy your longhouse!

## Enemy AI

The enemy AI:
- Earns money over time (+8/sec)
- **Saves up** for ~8 seconds, then launches a coordinated attack
- Spawns individual troops when it can afford them between saves

## Project Structure

```
project.godot          # Godot project configuration
scenes/
  main.tscn            # Battle lane (sky, ground, UI, buildings)
  troop.tscn           # Soldier unit (body, head, HP bar)
  building.tscn        # Longhouse / enemy camp
scripts/
  main.gd              # Game state, money, recruiting, win/lose
  troop.gd             # Movement, combat AI, health
  building.gd          # Building health, destruction
  enemy_ai.gd          # Enemy economy and attack logic
```

## Game Mechanics

| Mechanic | Detail |
|----------|--------|
| Starting money | 60g |
| Player income | +5 gold/sec |
| Halfling cost | 20g (spawns 3) |
| Halfling HP | 30 |
| Halfling damage | 5 per attack |
| Halfling speed | 60 px/sec |
| Building HP | 500 |
| Enemy income | +8 gold/sec |
| Enemy save threshold | 60g or 8 seconds |

## Roadmap

- [ ] More troop types (archers, knights, spearmen)
- [ ] Building upgrades (longhouse → fortress)
- [ ] Overview map for territory capture
- [ ] Meta-progression tech tree
- [ ] Real medieval art assets (placeholders currently)
