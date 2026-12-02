# Phase 0: keep, rebuild and retire

Source reviewed: 1f81a0a0668ee3aa4676c637a3bcb536677b013c. No production gameplay rewrite in Phase 0.

## Confirmed direction

The user requested a 100% game-only Kronos, all-new assets, a new theme and a new art style.
Selected direction: **miniature woodland home, illustrated storybook style**.
Greek mythology, the old pixel-art treatment, palette, frames, icons, sounds and scenery are not constraints on the rebuild.
TBH informs compact desktop presence and autonomous progress; it does not supply assets or dictate combat/trading.

## Asset inventory before deletion

The tracked assets.zip contains 954 files: 476 PNGs, 476 Godot import sidecars, and 2 Python helpers.
The existing unpacked assets directory contains only 390 PNGs and 390 import sidecars, so it is stale relative to the archive.
The archive was restored only into a disposable benchmark snapshot; production assets were not updated.

| Category | PNG files in archive | Decision |
|---|---:|---|
| Pet sprites, eight species and action frames | 177 | Delete all; redesign only the first pet initially |
| Rooms, furniture, architecture and backgrounds | 142 | Delete all; build woodland interiors and garden later |
| Items, foods, feeding stages and costumes | 103 | Delete all; use new interaction/animation contracts |
| UI backgrounds, frames, buttons and icons | 46 | Delete all; create a small readable storybook game interface |
| Plants | 8 | Delete all; new room-specific living scenery |

476 PNGs occupy 5,197,903 bytes on disk. Their base RGBA8 pixel payload is approximately 16.99 MiB before mipmaps,
import compression, driver allocations, caching and nodes. This is not process RAM or a measured VRAM allocation.
Room/UI categories dominate pixel size. The inventory contains high-resolution/preview variants and identical files under multiple names;
see asset-summary.json and asset-details.csv. Deduplication alone is not the new strategy because the user wants all-new art.

Representative visual inspection: Shiba idle, bunny idle, croissant bite stage, canopy bed and mythic background.
The old collection mixes tiny sprites and detailed painted backgrounds. No visual asset is selected for reuse.
Frame names and sampled files are evidence of the old pipeline, not templates for the new visual identity.

Additional asset-bound material: icon.png/import, the companion showcase screenshot, pixel_theme.tres,
PetFrameAnchors.gd and pet_frame_anchors.json. Regenerate socket coordinates from the NEW anatomy/frames; do not reuse old numeric anchors.
Delete archive copies, old exported release ZIP, and generated Godot import/cache material so the active checkout has no retained game-art payload.
Audit manifests contain paths, dimensions and hashes only; no pixel copies. Git history remains the archival recovery source.

No external audio files or fonts were found in the tracked game asset archive. AudioManager.gd synthesizes sounds and six ambience loops in code.
Those old synthesis recipes, procedural pet drawing, procedural room drawing and visual scene definitions remain legacy source for review only;
they are marked REBUILD/RETIRE, not approved reuse. Physical code removal belongs to Phase 1/feature replacement, not asset-file deletion.
Asset slicing tools contain machine-specific paths and hand-authored crop coordinates; retire them rather than repair them for new art.
The README claims MIT but a root LICENSE file is absent; the archive supplies no asset provenance/license record. New assets need source/license records.

## Code decisions

KEEP means preserve a capability or small extractable algorithm, not copy an entire old file into the new runtime.
Legacy files remain reference source until the new entry point replaces them. No keep decision bypasses tests.

| System / evidence | Decision | Reason and future destination |
|---|---|---|
| project.godot: Compatibility renderer, 30-FPS cap, native transparent windows | Keep capabilities; rebuild config | Sound desktop basis, but old fixed sizes, pixel snapping and productivity autoloads are inappropriate for the new art/runtime |
| WindowController.gd: drag deltas, monitor clamping, scaling | Extract small algorithms; rebuild shell | Separate window duties from timer HUD, drawers, studio and minigames; validate DPI and monitor changes |
| bin/src/kronos_pinner.cpp | Keep as conditional technical reference | Tiny Win32 topmost workaround; only rebuild/use if the new pinned runtime reproduces the problem; current call lacks platform/error handling |
| EventBus.gd | Keep typed-event principle; replace signal catalog | Current bus is heavily mixed with productivity. New events belong to pets, props, inventory and world state |
| GameState.gd (3,145 lines) | Rebuild | Mixes tasks, SRS, study rewards, catalog, pets, progression and save serialization. Separate domain modules and typed content resources |
| DatabaseManager.gd | Rebuild | No explicit schema version. Deletes old save before rename and ignores fallback-copy success; preserve the intent of backup/recovery, not the claimed atomicity |
| PetBrain.gd (2,468 lines) | Rebuild controller and behavior scheduler | Direct TimerEngine coupling; movement, needs, reactions, room rules and interaction sequences mixed together |
| PetBrain.gd physics | Replace movement model | Horizontal move_and_slide exists, but vertical position is forced toward scripted target levels and hops are tweens. This is not a reusable jumping/platform physics foundation |
| PetRenderer.gd | Replace renderer/animation resources | Keep concepts of timed frames, facing, action events and short-lived effects; retire all old drawings, palettes and sprite-name fallbacks. Requests redraw every _process |
| CosmeticLayer.gd | Keep socket/layering concept; rebuild data and presentation | Per-frame sockets, mirroring and occlusion are useful; exact anchors and item adjustments depend on discarded art |
| RoomManager.gd | Keep single-current-room concept; rebuild loader/navigation | Already frees old room nodes and spawns pets in the viewed room. Constant preloaded scene registry still retains room resources; use on-demand catalog loads |
| BaseRoom + five concrete rooms | Rebuild scenes, art and interactables | Fixed floor/desk/nap/drink anchors and hard-coded rectangles suit the old presentation. New authored approach points and collision geometry must match new art |
| WeatherRenderer.gd | Keep bounded ambience concept; rebuild visuals/scheduling | Weather count limits are useful. Pause visuals offscreen and avoid every-system per-frame decisions |
| AudioManager.gd | Rebuild all sound content and loading | Builds 11 SFX and 6 PCM ambience loops at startup. New quiet, room-local/streamed sounds replace old recipes; do not merely delete nonexistent WAV files |
| NotificationManager.gd | Retire productivity nudges; rebuild optional game notices | Timer/hunger alerts conflict with low-attention play. Default quiet, no forced taskbar flashing |
| TimerEngine, AIService, DocumentParser, productivity scenes, timer/flashcard UI | Retire from new runtime | Outside the confirmed game-only scope; legacy source remains until Phase 1 removes runtime dependencies |
| Shop/inventory/reward logic | Keep game concepts; rebuild implementation | New discovery/care economy, no focus-generated currency. Validate one-time item/reward transactions |
| ThoughtBubble.gd | Rebuild content/renderer | Keep short optional nonintrusive reactions; replace old voices, emojis/theme and large phrase tables |
| Existing minigames | Defer; no first-release dependency | Do not carry legacy minigame UI and study coupling into the vertical slice |
| tests/TestRunner and visual harnesses | Retain as historical evidence; replace assertions/fixtures | Some pass counts advance without behavior assertions; old visual fixtures are deleted. New tests target saves, transactions, movement and unloading |
| tools/*.py and setup scripts | Retire old asset pipeline | Hard-coded external paths, pixel-specific cleanup and deleted ZIP dependency; new reproducible asset pipeline is a later-phase deliverable |

Runtime audit finding: opening the current studio reports missing nodes referenced by TasksStudioTab.gd @onready fields,
including ModalOverlay/Center/TaskModal/VBox/MetaRow2/StatusOption and PomodoroSpinBox. See observed-runtime-errors.json.
The expanded benchmark therefore describes the legacy studio's observed idle state with known defects, not a healthy full-feature interaction flow.
Do not spend this rebuild fixing that retired productivity scene.

## Performance risks to test, not assume

- Continuous custom redraw in the pet and room animation can erase low-processor savings.
- All room PackedScenes are preloaded even though only the current room is instantiated.
- Audio startup builds every ambience into PCM memory. Six mono 6-second, 44.1-kHz, 16-bit loops total about 3.03 MiB of base PCM;
  this is an avoidable startup/content cost, not enough to explain most process memory by itself.
- Visible=false does not itself disable pet processing; verify removal/suspension and offscreen scheduling separately.
- Studio and drawers retain productivity nodes/resources and can alter a nominal compact benchmark.
- Old dimensions and 20-Hz physics settings are legacy choices, not evidence of optimal values.
- Removing art/ZIPs does not prove lower runtime memory. Future release measurements must separate engine, assets, scene and audio overhead.

## Asset removal boundaries

Remove game content and generated game caches inside this repository, including disposable benchmark copies after measurement.
Keep Git history, source scripts/scenes, development-skill assets, C++ helper source, user saves, manifests and measurement data.
The old main scene will deliberately be non-runnable after asset removal. This is an asset reset, not a finished game-only runtime.
Do not silently add replacement placeholders or repair old resource references during Phase 0. Phase 1 owns the clean entry point.
