$ErrorActionPreference='Stop'
$status=Get-Content (Join-Path $PSScriptRoot 'measurement-status.json') -Raw | ConvertFrom-Json
if(-not $status.completed){throw 'Wait for full measurement before writing final reports.'}
$summary=Get-Content (Join-Path $PSScriptRoot 'baseline-summary.json') -Raw | ConvertFrom-Json
$hardware=Get-Content (Join-Path $PSScriptRoot 'hardware.json') -Raw | ConvertFrom-Json
$removal=Get-Content (Join-Path $PSScriptRoot 'asset-removal-result.json') -Raw | ConvertFrom-Json
$lines=@(
    '# Phase 0 performance baseline',
    '',
    'Measured current legacy source in standalone Godot 4.7.2, without editor UI or an attached debugger. This is an editor-capable/debug runtime, NOT an exported release. Do not treat these numbers as release-budget compliance.',
    '',
    '## Reference machine',
    '',
    ('- CPU: '+$hardware.cpu.Name.Trim()+'; '+$hardware.cpu.NumberOfCores+' physical cores / '+$hardware.cpu.NumberOfLogicalProcessors+' logical processors.'),
    ('- RAM: '+[math]::Round($hardware.computer.TotalPhysicalMemory/1GB,2)+' GiB reported physical memory (16-GB class).'),
    ('- GPU: '+$hardware.gpu[0].Name+'; driver '+$hardware.gpu[0].DriverVersion+'.'),
    ('- OS: '+$hardware.os.Caption+' '+$hardware.os.Version+' build '+$hardware.os.BuildNumber+'.'),
    '- Display: 1920x1080, 100 Hz; benchmark window DPI 96 (100%); High performance power plan.',
    '- This is not an 8-GB integrated-graphics machine. Do not extrapolate low-end support.',
    '',
    '## Method',
    '',
    '- Source commit 1f81a0a0668ee3aa4676c637a3bcb536677b013c. Current archive assets restored into a disposable snapshot, not the stale unpacked collection.',
    '- Only project name/save namespace and a measurement autoload were changed in the snapshot. No optimization or gameplay rewrite was applied.',
    '- Separate fresh Kronos_Phase0_20261201_Final profile; default state and autonomous behavior, no copied personal data or AI configuration.',
    '- Three 300-second mode windows, after startup/transition warmups. In-engine monitors sampled at 1 Hz; OS counters about 1 Hz, private resident/GPU counters every fifth sample.',
    '- CPU is cumulative process CPU-time delta divided by wall time and all 12 logical processors. The OS sample window omits three seconds at each mode boundary.',
    '- Actual drawer, studio, native-window mode and dimensions were logged. All accepted mode samples must pass state validation.',
    '- Real system clock, evening/night cycle and autonomous pet behavior were allowed to change. This is an observed app baseline, not an isolated rendering microbenchmark.',
    '',
    '## Results',
    '',
    '| Observed state | Engine span (s) | Private MiB mean / max | Private resident MiB mean | Total resident MiB mean | CPU % | FPS mean | Nodes mean |',
    '|---|---:|---:|---:|---:|---:|---:|---:|'
)
foreach($mode in $summary.modes) {
    $lines+='| '+$mode.mode+' | '+[math]::Round($mode.engine_sample_span_sec,1)+' | '+[math]::Round($mode.private_mib.mean,1)+' / '+[math]::Round($mode.private_mib.max,1)+' | '+[math]::Round($mode.private_working_set_mib.mean,1)+' | '+[math]::Round($mode.working_set_mib.mean,1)+' | '+[math]::Round($mode.cpu_machine_pct,3)+' | '+[math]::Round($mode.fps.mean,2)+' | '+[math]::Round($mode.nodes.mean,1)+' |'
}
$lines+=@('', '## GPU and engine counters', '', '| State | GPU busiest engine % mean | GPU dedicated MiB mean | GPU shared MiB mean | Engine textures MiB mean | Engine render MiB mean | Draw calls mean |', '|---|---:|---:|---:|---:|---:|---:|')
foreach($mode in $summary.modes) {
    $lines+='| '+$mode.mode+' | '+$mode.gpu_busiest_engine_pct.mean+' | '+$mode.gpu_dedicated_mib.mean+' | '+$mode.gpu_shared_mib.mean+' | '+$mode.engine_texture_mib.mean+' | '+$mode.engine_render_mib.mean+' | '+[math]::Round($mode.draw_calls.mean,1)+' |'
}
$lines+=@(
    '',
    ('Sampled whole-run private-memory peak: '+$summary.sampled_overall_private_peak_mib+' MiB; sampled total resident peak: '+$summary.sampled_overall_working_set_peak_mib+' MiB. These are sample maxima, not high-frequency startup/transition peak traces.'),
    '',
    'GPU counters describe the process, and utilization is its busiest GPU engine, not a board-power reading. Engine render/texture counters are not complete driver VRAM allocation. Null/unavailable counters must remain unknown.',
    '',
    'Process/physics monitor timings and p95 sample statistics are in baseline-summary.json. They are not complete presentation frame-time or input-latency measurements.',
    'FPS is the engine monitor, not verified presented-frame cadence. Minimized render counters may retain the last rendered values; they cannot establish ongoing drawing by themselves.',
    '',
    '## Interpretation and limits',
    '',
    '- The compact source run exceeds the proposed 150-MiB goal. Compare its measured maximum to the 250-MiB ceiling as context only; a release pass/fail is deferred.',
    '- Opening the legacy studio adds many nodes and retained UI/resources. Expanded state includes both drawers and the DTR studio idle, not future expanded gameplay.',
    '- The legacy studio emitted six missing-node errors across DeckStudioTab and TasksStudioTab. Its resource measurements are real, but no healthy interactive studio flow is claimed.',
    '- Minimized legacy state follows opening the studio, with the studio hidden and the main window minimized. It is not the future optimized tray/offline mode. Legacy idle-nudge behavior was not disabled; transient notices may contribute to this observed state.',
    '- The source still updates simulated state and holds loaded resources. A new runtime must explicitly suspend visuals/physics and bound caches; minimizing alone is not the design.',
    '- No long soak, deterministic content fixture, 100-transition leak test, active physics/food/costume test or low-end-machine test was performed in Phase 0.',
    '- Matching 4.7.2 release templates were unavailable. The bundled 4.7.1 release had embedded older content; those failed/invalid attempts and interrupted trials are excluded.',
    '- Initial bundled-release investigation touched normal legacy save files. See legacy-save-incident.json; no pre-run backup exists and no blind rollback was attempted. Accepted measurements use the separate Final profile.',
    '',
    '## Phase 1 measurement gate',
    '',
    'Obtain matching export templates, export the minimal new entry point, and repeat controlled five-minute mode samples. Establish engine-only overhead, true frame timing, GPU/VRAM limits, startup/transition peaks and inactive-mode behavior before art production.',
    '',
    'Raw evidence: hardware.json, window-state.json, engine-samples.csv, process-samples.csv, baseline-summary.json, observed-runtime-errors.json and measurement-status.json.'
)
$lines | Set-Content (Join-Path $PSScriptRoot 'PERFORMANCE_BASELINE.md')
$report=@(
    '# Phase 0 report',
    '',
    'Completed: source/asset audit, confirmed new direction, source-runtime measurement and requested legacy asset reset. Exported-release budget validation remains an explicit Phase 1 gate.',
    '',
    '## Confirmed direction',
    '',
    'Miniature woodland home with illustrated storybook art. All visual and sound content must be new. Windows-first, offline, game-only pet care/exploration/collection. No mythology, pixel-art or productivity constraints carried forward.',
    '',
    '## Keep and rebuild',
    '',
    'Keep the Godot/Compatibility desktop foundation, small drag/clamping algorithms, typed-event principle, per-frame costume socket concept and single-current-room concept. Rebuild the pet controller, animation data/rendering, physical movement, interactions, room loader, content catalog, inventory/progression and saves. Retire productivity, AI/study, old minigame dependencies and the old asset/sound generation pipeline.',
    '',
    'Full rationale: CODE_AND_ASSET_AUDIT.md. Product/art rules: PRODUCT_AND_ART_CONTRACT.md. Bounded implementation scope: PHASE1_HANDOFF.md.',
    '',
    '## Asset reset',
    '',
    'Audited 476 PNGs in the tracked archive: 177 pet, 142 room, 103 item, 46 UI and 8 plant images. The local folder had only 390 PNGs.',
    ('Deleted '+$removal.removed_files+' files / '+[math]::Round($removal.removed_bytes/1MB,2)+' MiB including duplicate benchmark copies, import caches and old release packaging. This disk total is not a runtime-memory saving.'),
    'Removed old assets/, assets.zip, old release ZIP, icon, showcase image, pixel theme, old numeric socket data and disposable benchmark artifacts. Removal manifest hashes record the exact scope; verified target paths are absent.',
    'Legacy source scripts/scenes, C++ helper source/binary utility, developer-skill assets, Git history and user-save files remain. Old procedural drawing/audio recipes remain only as retired legacy source; none is approved for the new game.',
    'The legacy main scene is intentionally non-runnable after this reset. No placeholder art or gameplay rewrite was added. Phase 1 owns the clean entry point.',
    '',
    '## Performance baseline',
    '',
    'See PERFORMANCE_BASELINE.md for measured mode tables, hardware, counters, caveats and the release-build gap. Accepted data uses source commit 1f81a0a in a matching standalone 4.7.2 runtime without editor UI; it is not an exported release.',
    '',
    '## Save incident',
    '',
    'The initial bundled old-release launch updated normal legacy save files. This was disclosed during the task. There is no pre-run snapshot, so they were left in place rather than restored blindly. Metadata/hashes are recorded in legacy-save-incident.json; real save contents are not copied into this repository. Accepted sampling uses an isolated profile.',
    '',
    '## Verification',
    '',
    'Collector/deletion PowerShell scripts parsed successfully. The probe completed all three windows and exited cleanly; actual mode states and durations validated. The old studio produced six recorded missing-node errors. Asset removal verified every bounded target absent. No old-game test pass is claimed after deleting its dependencies.',
    '',
    'No commit or push performed. Phase 1 has not started.'
)
$report | Set-Content (Join-Path $PSScriptRoot 'PHASE0_REPORT.md')
Get-Item (Join-Path $PSScriptRoot 'PERFORMANCE_BASELINE.md'),(Join-Path $PSScriptRoot 'PHASE0_REPORT.md') | Select-Object Name,Length
