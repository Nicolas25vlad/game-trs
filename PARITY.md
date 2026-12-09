# TRS parity backlog

Reference: official `https://github.com/Traficas-Revolution-Soccer/game-trs`, branch `main`, commit `13f0ae3d21b89d0c8e71029cd207e28a681f5e36` (package version `0.7.0`, acquired 2026-12-08). Read-only checkout: `/home/vlad/.local/share/trs-reference/game-trs`.

| Feature | Original source / behavior | Godot destination | Verification | Status / remaining differences |
|---|---|---|---|---|
| Player motion and contact | `js/football/physics.js:speeds`, `movePlayer`, `bodies`, `bodyMass`, `fatigue`, `dribbleBall` | `game/trs_physics.gd` and `game/trs_match.gd:step`, `apply_human`, `contacts` | `tests/test_trs_physics.gd`, `tests/test_trs_simulation.gd` | Partial: source formulas, 60 Hz movement, body resolution, fatigue, possession and command-driven movement are integrated; one-second fixed-seed state matches source; renderer and UI input routing remain. |
| Ball physics | `js/football/physics.js:ballStep`, `ballIntegrate`, `goalFrame`, pass-flight methods; constants in `js/football/world.js` | `game/trs_physics.gd:step_free_ball`, `integrate_ball`; `game/trs_match.gd:ball_step`, `check_ball`, `score_goal` | `tests/test_trs_physics.gd`, `tests/test_trs_actions.gd`, `tests/test_trs_simulation.gd` | Partial: free-ball movement/substeps, spin, bounce, frames, pass/shot wiring, boundaries and scoring are integrated; replay/render effects and further differential edge cases remain. |
| Match world and lifecycle | `js/football/world.js`, `js/football/restarts.js:kickoffAfterGoal` | `game/trs_match.gd:step`, `phase_step`, `game/trs_modes.gd` | `tests/test_trs_simulation.gd`, `tests/test_trs_match.gd`, `tests/test_trs_modes.gd`, `tests/test_trs_lifecycle.gd` | Partial: fixed-seed initial and one-second states, human kickoff pass, AI kickoff, clock, period decisions, goal restart and shootout state are covered; replay, rendering and full-game differential verification remain. |
| Rules/restarts/actions/AI | `js/football/{referee,restarts,actions,ai}.js`, `js/rules.js` | `game/trs_rules.gd`, `game/trs_match.gd`, `game/trs_ai.gd` | `tests/test_trs_rules.gd`, `tests/test_trs_actions.gd`, `tests/test_trs_referee.gd`, `tests/test_trs_restarts.gd`, `tests/test_trs_lifecycle.gd`, `tests/test_trs_ai.gd`, `tests/test_trs_simulation.gd` | Partial: laws/actions/restarts/penalties and AI decisions are integrated into the fixed-step loop, including save resolution; broader match-state comparisons and visual behavior remain. |
| Input and local multiplayer | `js/input/input.js`: logical commands from keyboard/gamepads/remotes; README controls | `project.godot` InputMap, `game/trs_match.gd:apply_human`, `set_command` | `tests/test_trs_simulation.gd` | Partial: source logical commands, human movement, charging and restart execution are implemented; InputMap-to-command routing, second keyboard, gamepad, rebinding and device routing remain. |
| Catalog and persistence | `js/data.js`, `js/catalog.js`, `data/catalog_br_2026.json`; browser storage/migrations | `data/catalog_br_2026.json`, `game/trs_data.gd:load_catalog` | `tests/test_trs_data.gd` | Partial: all 40 source clubs, countries, leagues, seeded player attributes, XI selection, benches, and default kits load; browser saves, custom club editing/import/export, migrations, and image storage remain. |
| Rendering, stadium, cameras, characters | `js/gfx/*.js`; procedural geometry and WebGL2/Canvas2D fallback | Not ported | Native screenshots at reference resolution | Not started; actual original browser capture is blocked by Brave headless timeout so far. |
| Menus/HUD/modes | `index.html`, `styles.css`, `css/trs26.css`, `js/ui/*.js`; quick match, Cup, Germinare | Not ported | Original E2E plus native UI checks/screenshots | Not started. |
| Audio/settings/editors/mobile | `js/audio.js`, settings UI, `js/kit.js`, `js/catalog.js`, mobile integration documented in README | Not ported | Existing tests and native UI/integration checks | Not started. |

## Source-to-destination outline

- `js/football/world.js` + `physics.js` + `actions.js` + `referee.js` + `restarts.js` + `ai.js` → typed GDScript simulation modules, retaining fixed-step timing and source constants.
- `js/input/input.js` → Godot InputMap plus logical command translation.
- `js/gfx/*` → native Godot 3D rendering/scenes; must reproduce original generated geometry and camera, not generic player stand-ins.
- `index.html`, CSS and `js/ui/*` → Godot Control scenes and signals, preserving menu flow/layout.
- `data/*`, `js/data.js`, `js/catalog.js` → native data resources/loaders and local persistence, preserving catalogue and migrations.

Original architecture confirmed by README and `index.html`: vanilla JavaScript, global `MD` modules loaded in explicit script order; deterministic simulation is DOM-independent and tested in Node; browser runtime uses custom WebGL2 renderer with Canvas 2D fallback. No third-party dependencies declared.
