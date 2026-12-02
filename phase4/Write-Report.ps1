param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='care-release-verified')
$ErrorActionPreference='Stop'
$accepted=Get-Content (Join-Path $PSScriptRoot 'acceptance.json') -Raw | ConvertFrom-Json
if(-not $accepted.accepted -or $accepted.run -ne $RunName){throw 'Report requires accepted evidence for this run'}
$run=Join-Path $PSScriptRoot $RunName
$summary=Get-Content (Join-Path $run 'summary.json') -Raw | ConvertFrom-Json
$inactiveRun=$accepted.inactive_run
$integration=Get-Content (Join-Path (Join-Path $PSScriptRoot $inactiveRun) 'integration-results.json') -Raw | ConvertFrom-Json
$previous=Get-Content (Join-Path (Split-Path -Parent $PSScriptRoot) 'phase3/physics-release/summary.json') -Raw | ConvertFrom-Json
$rows=@($summary.modes | ForEach-Object {
    $old=$previous.modes | Where-Object mode -EQ $_.mode
    '| '+$_.mode+' | '+[math]::Round($_.sample_span_sec/60,2)+' | '+$_.private_mib.mean+' / '+$_.private_mib.max+' | '+$_.private_working_set_mib.mean+' | '+$_.cpu_machine_pct+'% | '+$_.engine_texture_mib.max+' | '+[math]::Round($_.private_mib.mean-$old.private_mib.mean,2)+' |'
})
$text=@"
# Phase 4 — autonomous care and expressive feeding

Reference release accepted on rebuild/game-only on 2026-12-02. Exact production-source and artifact hashes are recorded in acceptance.json and build-manifest.json. Earlier phase players and benchmark evidence remain intact. No commit, push or release publication was made.

## What changed

The Shiba is autonomous by default: it explores the collision room and chooses food, rest or play according to gentle needs. Player actions suggest a destination or care activity. Phase 3's direct movement buttons/keys were testing tools; they now appear only with --movement-test=true. Normal play has no movement-key takeover.

The bed supports approach, settling into the cushion, sleep and a wake/stretch. Play approaches the cloth ball, closes the gap after it rolls and nudges it before reacting. Dragging/throwing remains physical and bounded. The chase selects a perch on the ball's support surface rather than the ledge above it, and replans when the ball moves. The bowl supports berry bites, a porridge meal and water from a leaf-green cup.

Care follows approach, reservation, anticipation, action and release. Food shows three stages, a mouth cue, chewing/lapping, a durable swallow and a preference reaction. Berries are currently the favorite. A full pet refuses and keeps the portion. Bed/play rewards have cooldowns. A small trust reward is the current progression loop; the free prototype pantry is not a finished stock/crafting/economy system.

The room remains a collision graybox. Finished woodland environment illustration, costumes, sounds, additional rooms and deeper progression are later work. The new props are original storybook art, not legacy media. Compact care view is 480×280; expanded is 768×432 over the same 480×180 physics world.

## Durable food and inactivity

Each prepared food unit has a stable ID and three portions. Each successful swallow saves one receipt and portion atomically. The final swallow increments the consumed-unit count and trust once. Old action tokens, repeated clicks and duplicate animation events cannot replay a portion. Failed writes leave the previous committed state intact. Receipt history is capped at 32; trust is capped at 1000.

Schema 1 migrates to schema 2, preserving existing IDs/preferences and a valid old backup. The care ledger persists needs, food, cooldowns, trust and pet/ball positions. A real exported-process restart preserved a partial berry and completed that same unit once. An in-flight animation is cancelled and receives a new action identity after restoration.

Hide checkpoints partial food and positions, releases the presentation, physics world, render target and all cached pages, pauses physics and disables rendering. No consumption, trust or care simulation runs hidden. Return applies bounded elapsed-time need adjustments once; offline time never consumes food or grants trust.

## Verification

$($accepted.test_checks_passed) automated checks passed across core/save protection, art/animation/gallery, movement/collision/input, care transactions, animated interactions and six ball placements. Physics, care flow and ball reachability pass at 15/30/60 simulated render cadences. The six ball cases include steps, the upper ledge, the floor beneath it and gaps between perches. The durable ledger also completes 360 meals with bounded receipts and trust.

$($integration.passed) separate inactive/restoration checks passed, plus 19 capture-run checks and ten real-process restart checks. The active run completed twenty hide/restore cycles and reached inactive warmup with no logged check failures; the user then closed it because the intentional cycling looked like glitching. Its completed active samples are retained. A separate five-minute hidden run warmed all pet/prop pages, preserved a partial meal, drew zero frames, advanced no world/care simulation and consumed no food. Tray restoration recreated an autonomous pet and completed the same partial unit once. Player packaging contains both content manifests and excludes verification scripts.

Visual captures were inspected from the exported game's own framebuffer; no physical desktop input was injected. The instrumented native window is unfocusable and ignores mouse/GUI input, preventing accidental player actions during the scripted test. PNG readback is confined to the separate capture run so its temporary allocations do not enter the performance workload. The benchmark-only fixture serves food repeatedly to exercise all three prototypes; normal gameplay does not create food automatically.

## Memory and CPU

The official Godot 4.7.2 Windows x86_64 release ran outside the editor/debugger on Ryzen 5600 / 12 logical CPUs, 16 GB RAM, RTX 3050 and Windows 11. Measurement covers 15 wall-clock minutes in compact mode, 15 expanded, and a separate five-minute hidden run, excluding warmups and OS boundary margins. The player pack is byte-identical across both runs; only verification instrumentation changed to add a hidden-only stage. Visible rendering is capped at 30 FPS with 60-Hz interpolated physics. CPU is a share of the whole machine; private committed, private resident and GPU memory are separate measurements.

| Mode | Minutes sampled | Private mean / max MiB | Private resident mean MiB | CPU mean | Engine textures max MiB | Private mean Δ vs Phase 3 reference |
|---|---|---|---|---|---|---|
$($rows -join "`n")

Original mean private-RAM goals of 150/250/150 MiB and CPU goals of 1/3/0.2% for compact/expanded/hidden passed, along with original process ceilings and reference GPU limits. Sampled startup/transition private peak was $($summary.sampled_private_peak_mib) MiB. Sampling can miss shorter peaks. Deltas include allocator/workload changes and are not per-prop allocation costs.

The first 1024px-pet import experiment left compact memory too close to its 150-MiB mean goal. Phase 4 now imports the unchanged original Shiba PNGs at a 768px maximum edge, reducing their base RGBA8 payload from 9.33 to 5.25 MiB. The one 512×512 care page adds 1 MiB: combined payload 6.25 MiB, with mipmaps off. Exported compact/expanded captures retain readable silhouettes and food cues. Engine texture allocation retains the original 16-MiB reference ceiling; hidden textures remain below 1 MiB. Process/driver allocators can retain committed memory after all content pages are released.

The initial capture/short-budget attempts and interrupted care-release run are development evidence. Accepted active measurements are in $RunName; its instrumented pack matches the final capture/restart runs and is archived separately. Accepted inactive measurements are in $inactiveRun with the added hidden-only probe branch. The active process was user-terminated after its cycle checks, so its status is deliberately not relabelled as a fully completed run. The separate hidden sample warms every page and a partial meal, but does not establish five-minute allocator retention immediately after the entire active soak. Both evidence sets and their distinct instrumentation hashes are recorded in acceptance.json. No production files changed between them, and the player pack hash is identical.

## Run and review

Run ../release/game-only-phase4/Kronos.exe with Kronos.pck beside it. [Controls and repeatable verification](README.md). Try a meal, interrupt it with Hide, restore, invite a nap and drag the ball beneath the ledge. The next review is visual clarity and enjoyment before costumes or multiplying rooms.

Real OS suspend/resume, alternate physical DPI/monitor configurations and an 8-GB integrated-GPU machine remain hardware follow-up. Current tests use isolated profiles. Normal legacy save hashes remain unchanged since the disclosed Phase 0 incident; the rebuild never reads legacy credentials.

Evidence: [combined summary]($RunName/summary.json), [active exit record]($RunName/interrupted.json), [inactive checks]($inactiveRun/integration-results.json), [active care telemetry]($RunName/care-samples.csv), [inactive care telemetry]($inactiveRun/care-samples.csv), [hardware]($RunName/hardware.json), [capture checks](care-capture-verified/integration-results.json), [restart](care-restart-resume-verified/integration-results.json), [art budget](art-budget.json), [package](package-checks.json), [current hashes](build-manifest.json), [active hashes](active-build-manifest.json), [acceptance](acceptance.json), [compact](care-capture-verified/compact.png), [feeding](care-capture-verified/berry-bite.png), [nap](care-capture-verified/nap.png), [expanded](care-capture-verified/expanded.png).
"@
$text | Set-Content (Join-Path $PSScriptRoot 'PHASE4_REPORT.md')
Write-Output 'Phase 4 report written.'

