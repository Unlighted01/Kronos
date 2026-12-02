# Phase 5 — small transparent game and Shiba costumes

Reference verified on 2026-12-02 with Godot 4.7.2 official Windows x86_64 release. No commit, push or publication was made. Earlier phase players are preserved.

The player now defaults to a 320×144 native transparent window at 100% scale, with a small Move handle and Menu button. The opaque full-window paper and room backdrop were removed. Only the pet, props, supports and small controls draw in compact mode. Exported framebuffer checks prove real alpha pixels and visible content. A fresh profile starts above the taskbar; existing position/scale are retained. F1/Menu opens a focused 420×320 care and wardrobe panel; closing it returns to the pet strip. Relaunch starts compact. The Shiba remains autonomous.

Three original storybook pieces ship: woodland cap (head), berry bandana (neck), moss quilt vest (body). Try previews on the moving pet, Equip persists, Remove clears one slot, and Cancel/menu-close/hidden entry discards unsaved previews. Counts and slot compatibility are validated; the three owned copies are prototype starter gifts, not a crafting/economy implementation. Schema 3 migrates game-only schemas 1/2 while preserving care and progress. A real process restart restored all equipped pieces.

Each costume shares one imported 384×128 strip with three pose variants. Base RGBA8 payload is 0.1875 MiB per item / 0.5625 MiB total, no mipmaps; pet + care props + costumes total 6.8125 MiB. Original PNG sources are unchanged. Head/neck/body sockets drive fitting and mirroring; shared bow/stretch offsets correct lowered-head poses. Layer order keeps the body under neck/head and food cues above them. No costume-combination pet sheets or per-item pet behavior were added. [Built-in image-generation assets and full prompts](art-provenance.json).

Unused preview resources are removed from the bounded cache and their retained canvas draw commands are cleared. Exported checks verify the GPU texture allocation returns to baseline after preview cancellation. One live pet supplies the preview; no additional pet/gallery scene is retained in normal play. Hidden mode cancels previews, saves equipment/care, frees the presentation and all content pages, pauses physics and renders no frames.

## Verification

850 automated checks passed, including 354 inventory/attachment checks and 336 item/animation/frame/facing matrix entries. Earlier physics, care, save and input regressions pass. Four rendered pose sheets cover all 37 mapped poses facing both ways, each piece alone and all three combined; visually reviewed for floating, mirroring, face/leg occlusion and sleep/eating/bow fit. The final export passed compact alpha/layout checks, GPU preview release and real-process equipment persistence.

11 resource-run checks passed, including 100 live preview cancellations and 100 equipment changes without node growth, inactive unloading and outfit restoration. The final player excludes verification scripts and includes all three content manifests. All runtime tests use isolated profiles, and legacy save hashes are unchanged since the Phase 0 incident.

## Reference performance

Ryzen 5600 / 12 logical processors, 16 GB, RTX 3050, Windows 11, outside the editor/debugger. Each stage has a 10-second warmup and 60-second wall-clock sample; OS boundary margins are excluded. The outfit stages are cumulative: bare, cap, cap+bandana, then cap+bandana+vest. All three pet pages are warm in every visible stage. Expanded has the full outfit and wardrobe controls. Capture/large pose-sheet readback runs separately. CPU is whole-machine capacity; private committed and resident memory are distinct. These are short phase-specific samples, not another 30-minute soak, and stage RAM deltas include allocator/workload noise rather than an exact item cost.

| Mode | Private mean / max MiB | CPU mean | Engine texture max MiB | Cached pages |
|---|---|---|---|---|
| bare_compact | 134.3209 / 134.4102 | 0.3968% | 9.5391 | 4 |
| cap_compact | 134.639 / 134.7617 | 0.3837% | 9.7891 | 5 |
| bandana_compact | 132.8682 / 134.3164 | 0.4648% | 10.0391 | 6 |
| vest_compact | 132.9038 / 132.957 | 0.3466% | 10.2891 | 7 |
| expanded_full | 141.534 / 142.0508 | 0.6158% | 11.0879 | 7 |
| inactive_tray | 139.3878 / 139.4492 | 0.0612% | 0.32 | 0 |

Original mean private-memory goals of 150 MiB compact, 250 MiB menu and 150 MiB hidden, original process ceilings, CPU goals and reference GPU limits passed. Visible engine textures stayed below 16 MiB; hidden below 1 MiB. Sampled startup/transition private peak: 144.0195 MiB; sampling can miss shorter peaks. The hidden sample rendered zero frames, advanced no world/care simulation and retained zero cached pages. OS/driver allocators can retain memory after content release.

## Run and review

Run ../release/game-only-phase5/Kronos.exe with Kronos.pck beside it. [Controls, inventory and repeatable checks](README.md). The old manual movement view remains an explicit test flag; normal play is autonomous. The repeated hide/show behavior in Phase 4 was a stress test; this phase uses one hidden transition. Finished room illustration, connected rooms, the remaining five release costume pieces and economy are later work.

Physical OS suspend/resume, alternate physical DPI/monitor configurations and an 8-GB integrated-GPU machine remain open hardware checks. The transparent framebuffer and native flags were verified on this Windows reference; physical desktop input was not injected. Original costume PNGs, bounds metadata, prompts and pose matrices remain reviewable.

Evidence: [summary](costume-release-verified/summary.json), [release checks](costume-release-verified/integration-results.json), [capture checks](costume-capture-verified/integration-results.json), [real restart](costume-restore-verified/integration-results.json), [matrix data](costume-tests.json), [combined pose sheet](matrix/combined-matrix.png), [compact capture](costume-capture-verified/compact.png), [wardrobe capture](costume-capture-verified/wardrobe.png), [hashes](build-manifest.json), [acceptance](acceptance.json), [package](package-checks.json).
