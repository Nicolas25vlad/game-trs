# Gameplay mocap validation

The match uses Quaternius upper-body locomotion synchronized to simulated distance, retaining the established lower-body planting and IK. Rohr excerpts supply pass, shot and skill poses. Physics remains authoritative: the release tick captures the ball position and picks the nearer foot on clearly lateral contacts; the visual solver adjusts the ankle within bounded reach. No ball movement is applied by the renderer.

The single-player experiment compared the same TRS rig and speed of 5.8 m/s: stopping traveled 0.444 m in the original run and 0.341 m with extra grip. In the match only neutral-input braking receives that extra grip; applying it to all turns regressed the sprint-versus-low-speed cut test. The new regression tests the neutral-input case below 0.36 m.

The [Godot motion matching extension](https://github.com/GuilhermeGSousa/godot-motion-matching) is native C++ and needs clips with root motion and a ground-level root. The free locomotion set here lacks a transition/turn corpus sufficient for replacing the controller with pose search. [EA's public notes](https://www.ea.com/games/ea-sports-fc/fc-26/news/pitch-notes-fc26-gameplay-responsiveness-update) describe animation coverage, ball distance, angle, speed and responsiveness as important factors; they do not establish how to reproduce the proprietary system.

## Observed in Godot 4.7.2

- Scripted 22-player match: two passes attempted and completed; separate attack scenario: one shot and one goal. Local captures and replay code are under `.mcp/godot-runtime/mocap/`.
- Uncapped short 22-player run without recording: physics p95 1.283 ms, actor poses p95 1.695 ms, frame interval p95 3.393 ms. Static allocation monitor reported 85.2 MB for the process, not animation-only allocation. Derived animation JSON is about 102 KiB on disk; no pose-search pass runs.
- First movement in the shot scenario occurred on the first simulation tick. This is not a measurement of controller-to-display latency or a long-match FPS guarantee.
- Accelerated headless 22-player regulation match, configured for one real minute: one interval, full time at 90:00, score 1–0, 4,566 simulation ticks. Physics p95 1.240 ms; pose updates sampled every six ticks p95 1.848 ms. This checks runtime behavior through full time, not sustained rendered FPS.
- Focused tests: physics, simulation, stride, actions, scene, remaster, playtest, restarts, celebration and AI all passed. The action test also verifies left and right lateral passes choose the nearby foot without moving the ball at launch.

## Scope limits

The `CharacterBody3D`/`RigidBody3D`/two-state `AnimationTree` experiment ran in isolation. The match does not adopt those nodes as a second physics or animation authority. Reception, shielding, tackles and keeper actions still use the existing match behavior. The new dribble excerpt supplies a pose for a skill; the prototype did not demonstrate ball contact from that excerpt. The 22-player capture is a short scripted sequence, not a controller playtest or a full-duration match.
