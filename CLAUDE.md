# CLAUDE.md

Arcade football with Canadian rules ("Three Downs"), in Godot 4.7.2 using GDScript.
The player calls a play, then controls one player: the ball carrier on offense or a defender on defense.
It should be an original game in the style of old arcade football games, not a copy of any specific game. Don't use real CFL team names or logos.

## Commands

```sh
bin/install-godot.sh                                     # installs the pinned Godot (4.7.2) as ~/.local/bin/godot
godot --path .                                           # play
godot --headless --path . --import                       # re-import after adding/renaming files
godot --headless --path . -s tests/test_rules.gd         # rules unit tests (exit code 1 on failure)
godot --headless --path . --fixed-fps 60 --quit-after 12000 -- --autoplay   # CPU vs CPU, prints one line per play
godot --path . -s tools/screenshot.gd -- --frames=90 --autoplay --out=<png> # opens a window briefly, saves a frame
bin/install-godot.sh --web-templates                     # adds web export templates (downloads 1.2 GB, keeps ~20 MB)
godot --headless --path . --export-release "Web" build/web/index.html  # web build (output is gitignored)
```

To check gameplay changes, run autoplay and look at the average gain and who makes the tackles in the log (`(role@time)`). Before the current tuning, CPU vs CPU averaged about 1 yard a carry; it now averages about 2.5–3 yards with an occasional touchdown.

## Layout

- `scripts/rules.gd`: downs, distance, score, ball spot. Pure logic with no nodes; covered by `tests/test_rules.gd`.
- `scripts/playbook.gd`: formations and plays as const data.
- `scripts/player.gd`: one player. Holds per-play state and runs either human control or role AI (block, pursue, carry).
- `scripts/main.gd`: the play cycle (`SELECT → PRESNAP → LIVE → DEAD`), tackles, scoring, separation, camera, HUD/menu, and the input map.
- `scripts/field.gd`, `scripts/ball.gd`: drawing only.
- `scenes/main.tscn` is just a root node with `main.gd`. Everything else, UI included, is built in code.

## Conventions

- **Coordinates are in yards; drawing is in pixels.** Multiply by `YD` (16 px per yard) only when setting `position` or drawing.
  World x runs along the field: HOME's goal line is x=0 and HOME attacks toward +x; AWAY's goal line is x=110 and AWAY attacks toward −x. End zones are 20 yards deep. y runs across the field, 0..65.
- **Playbook coordinates are relative to the ball, from the offense's point of view:** x is downfield, y is lateral, with −y on the offense's left. `main._to_world()` mirrors them by `rules.dir()`. Defenders must start at x ≥ 1 because of the one-yard neutral zone.
- Use `preload()` constants (`const Rules := preload(...)`) rather than `class_name`, so headless runs and `-s` scripts work without the editor's global class cache.
- Node references are untyped (`var p = ...`). Don't use `:=` on values read from them, because the GDScript parser can't infer the type. Write an explicit type instead, e.g. `var x: float = carrier.pos.x`.
- The input map (`move_*`, `action`, `sprint`, `switch`, `switch_next`, `switch_prev`) is registered in `main._setup_input()`, not in `project.godot`.
- Whenever controls change, update the Controls table in `README.md`, including both its Xbox and PlayStation columns (and the in-game help bar in `main._build_ui()`) in the same commit.
- Commit the `.uid` files Godot generates next to scripts. `.godot/` is ignored.
- Implement Canadian rules, not American: 12 players a side, 3 downs, a 110×65 field, goal posts on the goal line, hash marks 24 yards in from each sideline, and the single (rouge) point. Where a rule is simplified for now (for example, possession after a TD or safety starts at the receiving team's own 35 in place of a kickoff), mark it with a comment.

## Web

The game ships to GitHub Pages (https://johnaegard.github.io/cfl/) through `.github/workflows/deploy-web.yml` on every push to `main`. The workflow runs the rules tests first, so a failing test blocks the deploy.
- The export preset is single-threaded (`variant/thread_support=false`), so it needs no COOP/COEP headers and runs on any static host. Keep it that way unless the host can send those headers.
- Keep the Compatibility renderer; it's the only one the web export supports.
- Check `OS.has_feature("web")` for behaviour that differs in a browser (for example, Esc-to-quit is disabled there).
- If you bump `GODOT_VERSION` in `bin/install-godot.sh`, CI's cache key changes automatically, because the key hashes that file.

## Git

Commit and push straight to `main`. Create a branch only when asked.
