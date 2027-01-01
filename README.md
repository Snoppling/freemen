# Tower Defence

A classic tower defence game built with **Godot 4** (GDScript).

## How to Run

1. Install [Godot 4.2+](https://godotengine.org/download/)
2. Open Godot → **Import** → select `project.godot`
3. Press **F5** to play

## How to Play

- Click **"Start Wave"** to send enemies down the path
- Click **"Build Tower (50g)"** then click on the map to place a tower
- Right-click to cancel tower placement
- Towers automatically shoot enemies in range
- Earn gold for each kill and for completing waves
- Don't let enemies reach the end — you have 20 lives!

## Project Structure

```
project.godot          # Godot project configuration
scenes/
  main.tscn            # Main game scene (board, UI, containers)
  enemy.tscn           # Enemy unit
  tower.tscn           # Defence tower
  projectile.tscn      # Tower projectile
scripts/
  main.gd              # UI, input, tower placement
  game_manager.gd      # Wave spawning, gold, lives, game state
  enemy.gd             # Enemy movement along path, HP, death
  tower.gd             # Targeting, shooting, range
  projectile.gd        # Homing projectile behaviour
```

## Game Mechanics

| Mechanic | Detail |
|----------|--------|
| Starting gold | 200 |
| Starting lives | 20 |
| Tower cost | 50 gold |
| Tower damage | 10 per shot |
| Tower range | 150 px |
| Tower fire rate | 1 shot/sec |
| Wave scaling | Enemies get more numerous, faster, and tankier each wave |
