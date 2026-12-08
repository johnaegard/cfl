# Three Downs

Arcade football with Canadian rules, built with Godot 4.7.2. Call a play,
then control one player: the ball carrier on offense or a defender on defense.

## Setup

    bin/install-godot.sh        # Linux x86_64; installs Godot 4.7.2 to ~/.local
    godot --path . --editor     # open the editor
    godot --path .              # play

Play in a browser: https://johnaegard.github.io/cfl/ (rebuilt on every push to `main`).

On Windows, download Godot 4.7.2 from https://godotengine.org/download/archive/
and open `project.godot`.

## Controls

| Action | Keyboard | Xbox-style gamepad | PlayStation gamepad |
|---|---|---|---|
| Move | WASD / arrows | Left stick / D-pad | Left stick / D-pad |
| Sprint (uses stamina) | Shift | RT | R2 |
| Snap / juke (offense) | Space | A | ✕ (Cross) |
| Dive tackle / shed a block (defense, mash) | Space | A | ✕ (Cross) |
| Switch to the defender nearest the ball | Q / Tab | X | □ (Square) |
| Next / previous defender (formation order, wraps) | | RB / LB | R1 / L1 |
| Pick play | 1-4, or arrows + Enter/Space, or click | D-pad + A | D-pad + ✕ (Cross) |

## Rules implemented

110 x 65 yard field, 20-yard end zones, goal posts on the goal line, 12 a side,
3 downs to make 10 yards, 1-yard neutral zone, ball spotted at the hash marks
(24 yards in), touchdowns (6), safeties (2), turnover on downs.
Not yet: passing, kicking (punts, field goals, the single/rouge, kickoffs),
converts, game clock, penalties, unlimited backfield motion.

## Web build

    bin/install-godot.sh --web-templates                    # one-time: web export templates
    godot --headless --path . --export-release "Web" build/web/index.html
    python3 -m http.server -d build/web 8000                # then open http://localhost:8000

`.github/workflows/deploy-web.yml` runs the tests, exports, and deploys to GitHub Pages.

## Development

    godot --headless --path . -s tests/test_rules.gd          # rules unit tests
    godot --headless --path . --fixed-fps 60 --quit-after 6000 -- --autoplay   # CPU vs CPU, logs each play
    godot --path . -s tools/screenshot.gd -- --frames=90 --autoplay --out=/tmp/shot.png

Layout: `scripts/rules.gd` (downs/score/spot), `scripts/playbook.gd` (formations
and plays as data), `scripts/player.gd` (human control + role AI),
`scripts/main.gd` (play cycle, UI, input), `scripts/field.gd` (drawing).
