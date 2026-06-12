# C-Robots

A Godot 4 recreation / port of the classic **Crobots** (C-Robots) programming game by Tom Poindexter (1985, released GPLv2 source in 2013).

- Original: https://github.com/tpoindex/crobots (and forks like troglobit/crobots)
- Docs/manual: see the source `crobots-src/docs/crobots_manual.html` or tpoindex.github.io/crobots

## What was converted / ported from the C source

- Core constants, motion model, missile physics, collision, explosion damage tables (from `crobots.h`, `motion.c`, `intrins.c`)
- Robot state (position in meters 0-1000, heading 0=east/90=north, speed, accel lag, reload, damage)
- `scan(degree, resolution)`, `cannon(degree, dist)`, `drive(degree, speed)`, `damage()`, `speed()`, `loc_x/y()` intrinsics (with math ported)
- Robot-robot collisions, wall bounces + damage (COLLISION=2%)
- The interleaved "cycle" simulation concept approximated with Godot `_process` + fixed motion rate + global arena steps
- The 4 classic sample robot programs translated to state-machine GDScript AIs:
  - `rook.r` -> ai_rook.gd (horizontal patrols, cardinal scans, stop+fire)
  - `sniper.r` -> ai_sniper.gd (corner camping, 90° rapid scans, evasive corner switch)
  - `rabbit.r` -> ai_rabbit.gd (random mover, never shoots - target practice)
  - `counter.r` -> ai_counter.gd (ccw scan, chase when far, fire when close, run when hit)
- Visual arena (800x800 px for 1000x1000m), flipping y for screen, grid, colored robots (triangles), live damage bars, flying missile lines, simple explosion viz on hit.

The original used a full C-subset compiler + stack VM (compiler.c/grammar.y/lexanal.l/cpu.c) + curses display. This port focuses on the **game engine + sample behaviors** in GDScript so you get immediate playable battles. Adding new "robots" means writing new AI controllers (no C compiler here).

## Running

1. Open the folder `C-Robots` in Godot 4.6+.
2. Main scene is `scenes/Main.tscn`.
3. Press **START BATTLE**. The 4 classic robots are loaded and will fight.
4. Watch the arena (right), status, and log. One usually wins; rabbit is weak.
5. Use STOP to pause. Press START again for a new randomized match (positions + some state reset inside AIs).

## Extending / Adding your own robots

- Create e.g. `scripts/ai_mycoolbot.gd` that `extends "res://scripts/base_controller.gd"`
- Implement `func think() -> void:` using `robot.drive(deg, spd)`, `robot.scan(...)`, `robot.cannon(...)`, queries like `robot.loc_x()`, `robot.get_damage()`, `robot.rnd(n)` etc.
- Register it: edit `main.gd`, add to `robot_names` / `ai_classes` arrays and the load.
- Or expand UI later for dynamic selection.

See `base_controller.gd` for helpers like `distance_to`, `turn_toward`.

The `Robot` class (scripts/robot.gd) is the sim + intrins host. Arena (scripts/arena.gd) owns global step, viz, win detection.

## Project layout

- `project.godot`
- `scenes/`: Main.tscn (UI + controls), Arena.tscn, Robot.tscn (body triangle + info labels + bar)
- `scripts/`:
  - `crobots_constants.gd` - ported defines, trig table, damage factors
  - `robot.gd` - the robot sim (motion, missiles, scan/cannon/drive impl)
  - `arena.gd` - battle host, viz spawning, collisions, cross damage
  - `base_controller.gd` - AI base
  - `ai_*.gd` - the four ported sample behaviors
  - `main.gd` - wiring, UI, classic load
- `crobots-src/`: Full original C source (1985) by Tom Poindexter. Includes the C-subset compiler, virtual machine, classic robot programs (.r files), manual (`docs/crobots_manual.html`), and DOS binaries. Bundled for reference, comparison, and proper attribution. See also the upstream at https://github.com/tpoindex/crobots

## Original source

The complete original CROBOTS source tree is included in this repository under `crobots-src/`. This contains the historical C implementation (compiler + VM + sample robots) released under GPLv2. The Godot port re-implements the game mechanics and sample AIs in GDScript while preserving the core rules and intrinsics from the original.

## Notes / fidelity

- Timings are re-tuned for smooth 2D visuals (not exact 15/30 cycle counts).
- Robot "programs" here are event-driven state machines (no busy-wait VM instrs).
- Scan cone / angle math approximates the original (with some wrap simplifications).
- No full C compiler or .r loader (future work could add expression eval or simple interpreter).
- Arena is 1000m x 1000m; robots/missiles use float meters.
- Visuals are pure Godot 2D nodes (no external assets beyond icon).

This is a starting point for a fun programmable robot arena in Godot. Hack the AIs, add powerups, sound, better UI, network, or even a live C-like robot editor!

Original Crobots (C) 1985 Tom Poindexter. This Godot port is for learning/fun.
