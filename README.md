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

## Movement and Combat

- Troops spawn behind their building and receive fixed lanes round-robin: `540`, `560`, `580`, and `600` on the Y axis.
- They spread into their assigned lane after clearing the building. Unobstructed troops keep their lane.
- A stationary ally blocking the path triggers a deterministic check of the adjacent lanes. If both are occupied, the troop waits in its current lane.
- Fighters stay in position and can attack enemies in their own or an adjacent lane. Troops do not push through each other.
- Stationary blocked troops explicitly wait and leave the walk animation immediately. Each troop receives a random initial walk phase and slight playback-speed variation; restarts preserve that phase instead of randomly snapping to a new frame.

## Tests

```bash
godot --headless --path . --script res://tests/troop_movement_test.gd
```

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
