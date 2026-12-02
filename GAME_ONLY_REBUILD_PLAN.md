# Kronos: game-only rebuild plan

Status reviewed 2026-12-02: Phases 0–6 foundations are built; Phase 7A Home visual benchmark is ready for review before expansion. The current 320×144 transparent player has flat invisible ground, no ramps/platforms, new woodland Home props and Care/Wardrobe tabs. 907 automated checks and 100 measured room swaps pass; Home is close to the 150-MiB private-memory goal. See [Phase 7A report](phase7/PHASE7_HOME_REPORT.md). Physical sleep/display and low-end hardware checks remain open.
Board: https://whimsical.com/2MVuAqYTSbRDneqtVA4YGX

## Direction and scope

Build a small, persistent 2D desktop pet game: observe, care, play, explore, collect and personalize.
TBH: Task Bar Hero is the reference for compact desktop presence, autonomous progress and brief optional interactions.
Kronos keeps its own pet/world identity. Combat, online accounts and trading are not assumed requirements.

Recommended starting assumptions: Windows 10/11 first; offline single player; Godot standard/GDScript with Compatibility rendering; one process.
Choose and pin a verified stable engine/export-template version during Phase 0; existing version claims in project documentation are not authoritative.
Confirmed new direction: miniature woodland home with illustrated storybook art. Every legacy art asset is discarded; Greek mythology and pixel-art constraints are retired. See phase0/PRODUCT_AND_ART_CONTRACT.md for the new brief and proposed production sizes.
No productivity features in the new runtime: no focus timer, DTR, tasks, study decks, AI tutor, productivity rewards or analytics.
Developer profiling is allowed and remains separate from player-facing features.

Use the existing repository on rebuild/game-only and preserve commit 1f81a0a as the legacy reference.
Phase 0 removed legacy asset files after measurement and marked PRODUCT.md/DESIGN.md as historical. No branch/tag, commit or push was created. The initial embedded-release check updated normal legacy save files; the incident is recorded in phase0/legacy-save-incident.json. Accepted measurements use a separate profile.
Implement the new entry point separately from the legacy entry point, then retire old runtime paths when the slice passes.
Review legacy code as reference; keep selected behavior concepts through explicit contracts, rather than copying global coupling. No legacy visual or sound content is approved for reuse.

## First-release boundary

- One playable species: Shiba. Other species become later content packs after this foundation passes.
- Three compact connected spaces: woodland home, pantry/kitchen nook and garden clearing.
- Twelve meaningful interactables: bed, cushion, ball, bowl; pantry, preparation counter, stove, wash basin; seed planter, watering can, dig spot, insect perch.
- Six foods sharing one feeding system: three hand-held/bite foods, two bowl meals and one drink.
- Eight costume pieces across head, neck and body slots; ensure all eight combinations are not required as unique full-body sheets.
- A small inventory, discovery collection and unlock screen within the game; a saved room/prop/relationship state.
- Compact companion mode, expanded play mode and hidden/tray mode; quiet/reduced-motion controls.
- One repeatable loop: explore -> discover materials -> prepare food or unlock toys/furniture -> care/play -> build trust -> discover the next room.
- Background rewards are capped and resumable; leaving the game alone causes no death, inventory loss or punitive care spiral.

Explicitly deferred: extra species, breeding, combat, multiplayer, online marketplace, procedural infinite worlds, mobile/macOS/Linux releases,
whole-desktop roaming and collisions with other applications, and continuous physical simulation in unseen rooms.

## Performance contract (proposed targets, not measured results)

TBH's store describes lightweight operation but gives no measured process-RAM benchmark. Its system requirements are not process memory.
Phase 0 must identify the actual reference PC and record CPU model/logical-core count, GPU, RAM, Windows build, display/DPI and power mode.
Aim for an 8-GB Windows PC with integrated graphics, but record the machine actually used.

Measure an exported release executable, outside the editor/debugger, with the same resolution, content and settings.
Record process private committed bytes, private working set, total working set, CPU, GPU/VRAM, frame times, loaded resources/nodes and startup/transition peaks.
The RAM budgets below govern private committed bytes; the separate resident-memory measurements prevent paging from disguising usage.
CPU is process CPU as a percentage of whole-machine capacity, averaged over five minutes. State the core count with every result.
Do not compare core-relative and whole-machine percentages or treat disk/ZIP size as runtime RAM.

| State | Private committed RAM goal / ceiling | Average CPU target | Rendering and simulation |
|---|---|---|---|
| Compact visible | <=150 MiB / <=250 MiB | <=1% on the reference PC | Cap at 30 FPS; lower sprite cadence; small event-driven decisions |
| Expanded active play | <=250 MiB / <=350 MiB | <=3% on the reference PC | Default 30 FPS, optional 60; fixed physics independent of render FPS |
| Hidden/tray | <=150 MiB / <=200 MiB after settling | <=0.2% on the reference PC | No drawing or physical world; batched elapsed-time simulation |
| Startup/transition | Log separately; target <=400 MiB peak | Short-lived spikes logged | Bound overlapping scene/resource lifetimes |

GPU utilization and VRAM must be recorded on the reference integrated GPU; establish defensible ceilings in Phase 1.
Phase 1 reference result: this available PC has an RTX 3050, not integrated graphics. The art-free release passed 64 MiB each dedicated/shared GPU memory and <=1% visible / <=0.2% inactive average busiest-engine use. Integrated-GPU validation remains open; see the recorded hardware and raw counters in phase1/release-verified.
The initial budgets are decision gates, not promises. If an empty/reduced Godot release exceeds the agreed ceiling, stop content work:
identify engine/driver overhead and test a minimal alternative runtime before committing to more assets.
A budget change must name the measurement and tradeoff; never silently relax it.

Operational rules:
- Load the current room and required pet/costume/food assets on demand. Avoid a global preload registry that retains the whole world.
- Use per-room/per-species atlases where useful; a single all-content atlas would defeat unloading.
- Share immutable textures and definitions. Bound caches; count persistent resources after transitions.
- Redraw custom CanvasItems when visual state changes. Continuous effects may still require frame rendering; low-processor mode is not a guarantee.
- Offscreen pets/rooms are data and scheduled events, not hidden live scene trees.
- Only physical toys and props near active play simulate; cap concurrent bodies/effects and sleep or recycle settled objects.
- Separate sprite frame timing, AI decisions and physics; animation quality does not require simulating every system at 60 Hz.
- Record performance after every phase. Optimization is not postponed to Phase 8.

## Architecture boundaries

DesktopShell owns window, tray, DPI, monitor bounds and display state.
WorldSession owns current room, stable pet/object IDs, simulation clock and mode transitions.
PetController handles movement/state transitions; BehaviorScheduler selects actions; PetAnimator handles frames/events; PetAppearance handles sockets/layers.
InteractionController owns approach, reservation, validation, action, interruption and completion.
Inventory and Progression own items/recipes/unlocks/rewards; room scenes do not directly grant arbitrary rewards.
ContentCatalog loads validated PetDefinition, AnimationDefinition, RoomDefinition, InteractableDefinition, FoodDefinition and CostumeDefinition resources.
SaveRepository owns versioned validation, migrations, temporary writes, recovery and completion status. Use a new save namespace for the game-only build.
Event messages report specific changes; avoid replacing GameState with a second all-purpose singleton.
Keep architecture proportional: small modules with explicit responsibilities, no networking/service framework.

## Phase 0 — Product contract, baseline and content audit

Build:
- Confirm pet-centered exploration loop, compact vs expanded interaction model, first-release limits and art reference.
- Inventory legacy assets and licenses; delete all legacy asset files after baseline collection, as requested. Do not create replacement art in Phase 0.
- Record current release resource usage if it can be built; record an empty export separately in Phase 1.
- Select reference hardware and benchmark scenes; define compact viewport candidate and DPI tests.
- Define consistent art grid, pet bounding box, pivots, ground contact and costume socket names.
- Specify trust/discovery progression and capped offline progression on paper.
- Plan legacy preservation and a new save namespace; old productivity data stays archived.

Exit: confirmed woodland/storybook contract, asset/code audit and verified asset reset; recorded hardware and source-runtime baseline, with any release-measurement gap explicit. Matching exported-release budget validation remains mandatory in Phase 1. No second species or mass redraw.

## Phase 1 — Lean desktop foundation and clean game runtime

Implementation and reference release measurement passed: Godot 4.7.2, matching Windows templates, 43 core checks and 36 exported integration checks. Five-minute mean private memory: compact 111.7 MiB, expanded 112.6 MiB, inactive 104.2 MiB. Inactive mode drew no frames and ran no world simulation. Native pinning works through DesktopShell without the legacy helper. Sleep/clock reconciliation and display bounds have synthetic tests; physical suspend/resume and additional display/hardware sign-off are still pending. No Phase 2 assets were added.

Build:
- New game-only entry point without productivity autoloads, scenes or reward dependencies.
- Minimal DesktopShell, WorldSession, ContentCatalog and SaveRepository; placeholder pet and room.
- Compact, expanded and tray modes; always-on-top toggle; desktop-safe click handling, drag and monitor clamping.
- Validate the existing pinner workaround rather than assume it is still needed; isolate any required Windows helper behind DesktopShell.
- Versioned game save with validation, checked write/replace outcomes, last-known-good recovery and stable IDs.
- One shared elapsed-time policy for visible, hidden and resumed play; clamp negative/implausible wall-clock changes.
- Minimal reproducible release export and performance capture routine.

Exit: start/close/reopen, mode switches, sleep/resume and corrupt-save recovery pass.
Meet initial RAM/CPU gates on a reduced release build; define GPU/VRAM ceilings.
No content production if the basic desktop/runtime choice fails this test.

## Phase 2 — Pet art and animation foundation

Delivered: one lively, cheeky storybook Shiba; three original alpha atlases; 37 mapped poses; 16 timer-driven clips; pose-specific mirrored head/face/neck/body sockets; cancellation-safe presentation cues; and a separate review gallery. Imported base RGBA8 payload is 9.33 MiB, under a 10-MiB pet ceiling. The five-minute reference measured compact 134.6 MiB, expanded 134.3 MiB and hidden 125.4 MiB private memory. All RAM/CPU/reference-GPU goals passed. A final short confirmation follows two muzzle-region and one border correction, with original images/import settings unchanged. See the Phase 2 report for exact build/sample distinctions. Physical no-slide walking is a Phase 3 integration check; no room, costume catalog, food system or movement brain is introduced here.

Build:
- Redesign one Shiba at the chosen grid/scale; create silhouette/palette sheet and animation contact sheets.
- Idle/breath/blink, walk, turn, sit, sleep/wake, anticipation/jump/fall/land, pet reaction, eat/chew and happy reaction.
- Frame durations, grounded contact points, directional mirroring and head/face/neck/body sockets.
- Animation events for footstep, bite, swallow and effect/audio timing; action cancellation contract.
- A gallery scene for state transitions, slow playback, both directions and socket overlays.
- Use shared animation resources and a deliberate layer order; preserve procedural effects only where useful.

Exit: readable at native size and target scaling; no foot sliding, sudden pivot shifts or socket drift.
Representative feeding/costume poses are validated now; full systems arrive later.
No additional species or all-costume catalog.

## Phase 3 — Movement, collisions and tactile physics

Delivered: isolated fixed 480×180 room at 60 physics Hz; interpolated character movement; acceleration/braking, buffered/coyote jumps, solid steps/ledge/walls/ceiling; six authored reachable perches; distance-driven walk cadence; draggable, sleeping ball/crate with CCD and velocity limits; safe input release and in-session hidden-mode snapshots. Tests pass at 15/30/60 simulated cadences; the ten-minute simulated roam visits all perches without recovery or node growth. The exported five-minute reference averages 135.1/137.2/131.0 MiB private memory in compact/expanded/hidden modes and passes original RAM/CPU goals. Final control-theme/keyboard/export refinements passed a shorter confirmation; exact build distinctions are in the report. No decorative room art or Phase 4 interactions were added.

Build:
- One graybox room; solid floor/platforms, small steps, reachability/approach anchors and safe boundaries.
- Character movement with controlled acceleration, gravity, jumps and responsive landing animation.
- Autonomous reachable-target selection; begin with simple authored paths, not a general pathfinding framework.
- A draggable ball with bounded release velocity and collision layers; prototype movable prop and sleeping-body limits.
- Window dragging and prop dragging must have distinct hit regions. Pet pickup/drop is optional after ball handling works.
- Establish a fixed physics rate through testing, not the legacy 20-Hz setting by default.

Exit: stable behavior at 15/30/60 render FPS, corner/platform tests and repeated ball drops.
No physics outside the active room; no whole-desktop collisions.
Replace the graybox's basic collision geometry before decorative room art.

## Phase 4 — Room interactions and expressive feeding

Delivered: autonomous exploration/care is the normal player mode; manual movement is an optional test view. A new storybook bed, cloth ball and bowl/cup support naps/waking, support-aware chase/nudge, berry bites, porridge and water. Stable food/action IDs, durable per-swallow receipts, bounded trust/cooldowns and schema-1 migration preserve partial meals through cancellation, hide and restart. Shiba imports were right-sized to 768px while original sources remain intact; pet plus props total 6.25 MiB base RGBA8. The reference means were 139.15/142.61/118.62 MiB private memory for compact/expanded/hidden. Thirty active minutes completed; after the user closed the intentional hide/show stress test, five hidden minutes were measured separately with identical production/player files. Exact instrumentation and allocator-retention limits are documented in [the Phase 4 report](phase4/PHASE4_REPORT.md). Room illustration, costumes and economy are not part of this slice. Enjoyment/clarity review is next.

Build:
- Reusable interaction lifecycle: discover -> approach -> reserve -> anticipate -> act -> complete -> release.
- Clear hover/selection feedback, reachability checks, cooldowns, autonomous/player action priorities and cancellation.
- Bed (approach/curl/sleep), ball (chase/nudge/react), bowl (approach/eat/lick).
- Three prototype foods: bite food, bowl meal and drink.
- Feeding sequence: look/sniff -> approach -> bite/sip -> food stage changes -> chew/swallow -> preference reaction.
- Food object has stable ID and one consumption transaction; animation events provide feedback without duplicating inventory effects.
- Handle rejected food, interrupted approach, repeated clicks, room exit, hidden mode and save/reload mid-action.
- Small care/trust reward so the slice has a reason to repeat; later economy expands it.

Exit: a playable one-pet/one-room slice with three interactions and three foods, plus 30-minute resource-budget pass.
Consume each item exactly once across interruption and reload.
Review enjoyment and visual clarity here before costumes or room multiplication.
This is the first major playable milestone.

## Phase 5 — Costumes and inventory

Delivered: woodland cap (head), berry bandana (neck), quilted moss vest (body); starter ownership counts, preview/equip/remove, cancellation and schema-3 persistence. The same pet supplies the live preview. Three shared 384×128 strips total 0.5625 MiB base RGBA8, with pose variants, mirrored sockets and lowered-head fitting overrides. Four pose sheets cover all 37 poses both ways; 336 animation/item/frame/facing matrix checks are recorded. Exported tests verify actual GPU preview release, 100 preview cancellations, 100 equipment changes, real restart and hidden unloading. The requested desktop redesign makes the default game 320×144 and truly transparent; Menu/F1 opens care and wardrobe at 420×320. Sixty-second per-stage reference samples passed original budgets; full-outfit compact averaged 132.90 MiB private memory, menu 141.53 MiB and hidden 139.39 MiB. These short samples are distinct from the earlier Phase 4 soak. See [Phase 5 evidence](phase5/PHASE5_REPORT.md). Connected rooms and the remaining five first-release pieces have not started.

Build:
- Three slots: head, neck and body; three prototype pieces before the eight-piece first-release set.
- Per-frame socket attachment, mirror rules, layer/occlusion rules and pose-specific overrides for sleep, jumping and eating.
- Preview/equip/unequip, ownership, inventory counts and persistence through a focused game menu.
- Share textures/definitions and cap preview caching; unload unused previews.
- Record a matrix of every shipped item against every shipped pet animation, both facing directions.

Exit: no sliding, wrong-side mirroring or major clipping; equipment restores correctly and previews do not grow memory.
No per-item pet logic or full-body sheet for every possible outfit combination.

## Phase 6 — Connected rooms and exploration (foundation delivered)

Build:
- Add a second room through an authored doorway/route; player selects destinations in expanded mode and the pet walks to them.
- Autonomous doorway use has visible intent and sensible cooldowns; compact mode provides a return/call action.
- Stream the current room; retain only essential state for inactive rooms; prevent old callbacks firing into replacement rooms.
- Save room/object IDs, object state, pet location and discovered routes.
- Hidden/tray exploration resolves scheduled outcomes in data; restore to a safe reachable point rather than replaying unseen physics.
- Handle transition during feeding, prop drag, costume preview, saving and sleep/resume.

Exit: 100 repeated transitions settle to a memory plateau after warm-up; no duplicate pets, lost items, orphan nodes or stuck navigation.
Record expected cache size and loaded resources; investigate a sustained post-warm-up increase.
Keep only two rooms until loading/unloading passes.

## Phase 7 — Lively environments, progression and first-release content

Current step: **7A — one polished Home visual benchmark for review before expansion.** No ramps/platforms or rendered floor strip; both production rooms use flat invisible ground. New Home arch/fern art and Care/Wardrobe tabs preserve the 320×144 transparent overlay. See [Phase 7A](phase7/README.md). The wider content/progression list below remains future work.

Build:
- Add third room and finish the 12 interactables; each has approach point, pet action, visible prop response and cooldown.
- Room-specific ambience: home warmth/rest, kitchen food activity, garden plants/insects.
- Day/night, small weather variations, bounded particles and occasional authored events; static art stays separate from animated layers.
- Pet curiosity, favorite foods/toys, trust-based behaviors and nonrepetitive choices.
- Finish six foods and eight costume pieces through the established pipelines.
- Discovery/materials/recipes/unlocks replace ALL focus/study income. Reward novel activities; cap repeat-click farming.
- Offline catch-up is capped at eight hours initially, tunable after playtest; only one claim per elapsed interval.
- Low-attention design: no mandatory alarm, rapid hunger collapse, death or loss from being away.

Exit: the full observe/care/explore/collect/personalize loop is playable without productivity.
Three rooms feel behaviorally different, not just visually different.
All first-release content and per-phase budget checks pass. No new species or fourth biome.

## Phase 8 — Release hardening and performance proof

Build/verify:
- Eight-hour visible/hidden/mixed-mode soak; stable private memory after cache warm-up, with no monotonic growth.
- Five-minute samples per runtime mode, transition peaks, GPU/VRAM and frame-time spikes on reference hardware.
- 100 room switches, 100 equipment changes and repeated feeding cancellation/reload.
- Sleep/resume and clock changes: no duplicate offline rewards or runaway accumulation.
- Missing/corrupted save, recovery backup and schema-migration fixtures; check actual failure outcomes.
- Windows DPI 100/125/150/200%, negative-coordinate monitors, taskbar positions/auto-hide, monitor disconnect and fullscreen-app coexistence.
- Quiet/reduced-motion controls, readable small UI, optional effects, reliable pause/tray/exit and no unnecessary focus stealing.
- Reproducible portable release, engine/export version record, asset licensing/credits and short first-run guidance.
- Test optional 60 FPS against the same resource contract; default to 30 if the budget requires it.

Exit: ship only when performance and save-integrity gates pass.
Expansion backlog: next species, more rooms, richer recipes, additional interactions. Revisit platforms/engine only against measured needs.

## Keeping phases separate

Only one implementation phase is active. Later work remains queued except a clearly named dependency needed by the active phase.
Each change identifies its phase, deliverable and evidence. A gate failure keeps the phase active; fix it before adding scope.
Every asset follows: reference/spec -> one prototype -> in-engine native-scale review -> behavior/costume validation -> performance check -> variants.
Do not redesign all rooms or foods in advance of their reusable interaction and animation contracts.
At every gate retain a playable release snapshot, performance record and save fixture.
No calendar deadline is implied: estimate remaining work after Phases 1 and 4 expose engine and art throughput.

## References and evidence limits

- TBH official store: https://store.steampowered.com/app/3678970/TBH_Task_Bar_Hero/
- Godot desktop integration/performance: https://docs.godotengine.org/en/stable/tutorials/ui/creating_applications.html
- Source review baseline: commit 1f81a0a. GameState mixes productivity and game domains; PetBrain directly references TimerEngine;
  PetRenderer queues redraw every process frame; room scripts animate continuously; RoomManager preloads room scenes.
- These observations motivate the plan. No current Kronos or TBH runtime resource measurement has been performed in this planning task.


