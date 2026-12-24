# TRS Stadium Remaster — Arena Barueri increment

## Goal
**Full suite:** no
**Ignore:** .godot/, .superlite/, .unlazy/

Improve the existing Arena Barueri match view with a readable low-poly crowd and a reusable floodlight tower, without changing simulation behavior or replacing the stadium's blue/yellow identity.

## Scope and rulings
- **Ruling:** start with the stadium because the current renderer already has stands and light towers, but no spectators and only box-shaped light fixtures; this is a direct visible gap.
## Global constraints
- Godot 4.7.2 renderer remains the owner of the match scene; no simulation or input changes.
- Keep the existing Arena Barueri blue/yellow identity and current pitch geometry.
- Use Sculta for initial tower geometry, Blender for refinement/QA/export, and retain `.sculta`, `.blend`, and `.glb` sources.
- Add no unlicensed third-party assets or external textures.

- **Ruling:** use Godot `MultiMeshInstance3D` for the crowd so thousands of silhouettes remain batched; separate scene nodes per spectator are not justified.
- **Ruling:** keep `.sculta`, `.blend`, and `.glb` sources; Sculta authors the tower geometry, Blender refines materials and export, Godot instances the result four times.
- **Not this increment:** all other stadium identities, player/ball mechanics, AI, audio, and new licensed sound assets. Their current status remains open; this slice is not the remaster's final delivery.

## Architecture
`TRSCrowd.create_rows(parent, rows, seed)` creates deterministic, low-poly spectator batches from rows of seat transforms. `TRSMatchView._build_arena()` supplies rows for lower/upper/end stands. A Sculta-authored static floodlight tower is refined and saved in Blender, exported as a Godot GLB, then instanced at the four existing floodlight-mast positions (`x = ±70`, `z = ±50`); the existing structural corner towers at `x = ±80`, `z = ±60` remain intact.

```mermaid
flowchart LR
  Rows[TRSMatchView stand rows] --> Crowd[TRSCrowd MultiMesh]
  Source[Sculta tower source] --> Blender[Blender refinement and QA]
  Blender --> GLB[Godot GLB]
  Crowd --> Match[Match scene]
  GLB --> Match
```

## Contracts
- `TRSCrowd.create_rows(parent: Node3D, rows: Array[Dictionary], seed: int = 1) -> MultiMeshInstance3D`
- Each row dictionary has `start: Vector3`, `direction: Vector3`, `facing: Vector3`, `count: int`, and `spacing: float`; positions and poses are deterministic for a given seed.
- `assets/stadium/arena_floodlight_tower.glb` is a static Godot scene asset, authored in meters, with its origin at the base and a combined tower/lamp mesh.
- No change to `TRSMatch`, its player/ball dictionaries, or the fixed 60 Hz step.

## Approaches
- **Chosen:** one reusable instanced audience module plus one GLB tower, composed in the existing arena builder. Keeps simulation untouched and batches repeated geometry.
- Repeating standalone spectator/tower nodes was rejected because it multiplies scene nodes and draw overhead without improving the broadcast-camera view.

## Task graph
```mermaid
flowchart LR
  T1[Crowd batch module and tests]
  T2[Sculta and Blender tower asset]
  T3[Godot stadium integration]
  %% taskgraph
  T1 --> T3
  T2 --> T3
```

### T1 — Crowd module
**Owns:** `game/trs_crowd.gd`, `tests/test_trs_crowd.gd`  
**Components:** 1  
**LOC owned:** 130  
**Tests:** fast  
**Kind:** design  
**Model:** sonnet  
**Est. time:** 3.0 min  
**Consumes:** none  
**Produces:** `TRSCrowd.create_rows(parent: Node3D, rows: Array[Dictionary], seed: int = 1) -> MultiMeshInstance3D`  
**Review Focus:** zero/negative counts create no instances; repeated calls with the same rows/seed produce identical transforms; a different seed varies pose/color without moving spectators outside their row bounds.  
**Steps:** failing test first; run `godot --headless --path . --script tests/test_trs_crowd.gd`; implement; rerun.

### T2 — Floodlight tower asset
**Owns:** `assets/stadium/arena_floodlight_tower.sculta`, `assets/stadium/arena_floodlight_tower.blend`, `assets/stadium/arena_floodlight_tower.glb`  
**Components:** 3  
**LOC owned:** 120  
**Tests:** fast  
**Kind:** design  
**Model:** sonnet  
**Est. time:** 3.0 min  
**Consumes:** none  
**Produces:** `assets/stadium/arena_floodlight_tower.glb` (static scene asset; base pivot; one combined mesh; at most 2 materials).  
**Review Focus:** Sculta strict export succeeds; Blender QA reports no errors; GLB dimensions match the existing ~7 m by 7 m by 33 m corner tower; no external textures or unlicensed content.

### T3 — Stadium integration
**Owns:** `game/trs_match_view.gd`, `tests/test_trs_scene.gd`, `game/trs_crowd.gd.uid`, `assets/stadium/arena_floodlight_tower.glb.import`  
**Components:** 1  
**LOC owned:** 100  
**Tests:** fast  
**Kind:** design  
**Model:** sonnet  
**Est. time:** 3.0 min  
**Consumes:** `game/trs_crowd.gd` API (T1); `assets/stadium/arena_floodlight_tower.glb`, base pivot, static combined mesh (T2). Use the `TRSCrowd.create_rows(...)` and row-field contract above.  
**Produces:** the live match scene uses batched spectators across all existing stands and exactly four instanced floodlight towers at `x = ±70`, `z = ±50`.  
**Review Focus:** scene tests prove audience bounds and tower count; gameplay entities, pitch boundaries, and camera framing remain unchanged; capture and inspect the in-game stadium view.

## Integration and verification
- T1 and T2 run independently; T3 starts after both outputs are verified.
- Focused checks: `godot --headless --editor --path . --import`, then `godot --headless --path . --script tests/test_trs_crowd.gd` and `godot --headless --path . --script tests/test_trs_scene.gd`; Blender mesh QA and a live screenshot are required for the asset/visual gate.
- Do not claim the complete remaster from this increment.

### Post-delivery import adjustment
The `.blend` source triggered Godot's missing Blender-path message during the first headless editor import. Moved the Sculta and Blender sources into `assets/stadium/source/`, matching the project's existing `.gdignore` convention; the runtime `.glb` remains in `assets/stadium/`. Godot now imports the GLB, and the match view preloads the resulting `PackedScene` once rather than parsing the GLB at each arena build.
