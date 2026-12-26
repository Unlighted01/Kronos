# Kronos M4-F Steps 1 and 2

[Roadmap](ROADMAP.md#m4-f) · [Open issues](ISSUE_TRACKER.md) · [Review](M4-F_REVIEW.md) · [Prior control](M4-E_STEPS7-8_RESULTS.md)

## What changed

- **[FIX] F-01.** [Contract scoring](kronos-game/rpg/RpgState.gd#L1918) counts active combatants with positive HP who are conscious when a fight actually starts. Civilians do not qualify. The contract preview updates with the ready party. Recovery during farming can change that preview. The encounter stores its gain after entry succeeds, so later casualties cannot change the result. Suspension retains the same state object. Cold recovery restarts from a safe checkpoint and evaluates a new team. No new save fields. Abort and wipe have no reward. A failed save retries the pending receipt once.
- **[FIX] F-02.** The Ranger's full Shadowstalker display includes the existing +8% attack speed modifier. [Equipment details](kronos-game/rpg/ManagementPanel.gd) use applied stats for partial sets, full sets and accessory links. CAP lists the total limits from CombatResolver. The numbers above it are raw contributions, so actual improvement can be smaller near a cap. Signature text remains separate. Pixel lettering now includes comparison signs and parentheses. No combat values changed. 1x (`verification-results/M4-F-Steps1-2/shadow1.png`, local only) · 2x (`verification-results/M4-F-Steps1-2/shadow2.png`, local only) · 3x (`verification-results/M4-F-Steps1-2/shadow3.png`, local only)
- **[NEW]** [Test observers](kronos-game/verification/CombatBaseline.gd) capture the entry roster and ready IDs, actual substitute guard, pair, paths, health, mana, traits, levels, seven equipment slots when worn, ward charge and remaining potions. Item records hold template, rarity, enhancement, roll multiplier, affixes and signature. Empty guard means no substitute, including Paladin teams. The audit also records tick and hero for each casualty, boss thresholds, warnings, resolutions, target losses and caster deaths. All records stay in test output.
- **[IMPROVEMENT]** The comparison (`verification-results/M4-F-Steps1-2/compare.py`, local only) isolates changed factors. Five deliberately altered item records were rejected. Two pre-change fights matched after the changes apart from sampling time. Three additional trials excluded an incapacitated Mage from actual participation. Tests cover partial sets, ranged and diverse teams, healing, casualties, retry, abort, wipe and eight tray combat restores.

## Findings and recommendations

### F-03 · Boss timing explained

Across the ten earliest and ten latest hard fights on each of two established campaigns, Inferno resolutions fell from 20/20 to 3/20. All twenty late fights reached the 35% threshold. Fifteen bosses died during the warning, two died before the warning, and none lost the target. Preserve successful burst kills. For Step 5, test an earlier threat in an optional challenge and leave the current route as the control. The hero equipment template IDs stayed constant in those hard fights, yet each route used six different enhancement configurations. A template-only comparison hid that progression.

### B7-06 and B7-08 · Fixed gear

All rows use Demon Wastes stage five hard mode. Four blocks of 12 seeds start at 83941, 86110, 91820 and 94730. Each row covers the same 48 seeds. Deaths count individual heroes including those in wipes. Mean time includes losses and excludes town time.

| Party and setup | Victories | Deaths | Mean seconds |
|---|---:|---:|---:|
| Mixed, Dragoon +3 | 46/48 | 17 | 117.3 |
| Same with ward | 48/48 | 0 | 112.4 |
| Same at +4 without ward | 48/48 | 0 | 111.8 |
| Mixed, Assassin +3, paths unchanged | 48/48 | 3 | 112.6 |
| Mixed, Mage +4, Dragoon retains defensive path | 48/48 | 25 | 125.2 |
| Mixed, Mage +4, Mage takes defensive path | 47/48 | 22 | 121.9 |
| Ranged trio, Ranger +5, Cast First | 48/48 | 11 | 151.0 |
| Same with Mage holding the line | 48/48 | 0 | 141.7 |
| Ranged trio, Mage +3, defensive path, move first | 48/48 | 2 | 146.5 |

Results by block (`verification-results/M4-F-Steps1-2/formation.csv`, local only). The 432 fights include 429 victories. The two +3 wipes on 83942 and 86113 and the mixed Mage wipe on 91829 each lost the Assassin first. A separate ward retry cleared 91829. No change to global mitigation is justified. For Step 4, surface the Mage choice on the ranged trio, keep Dragoon as the mixed-party recommendation and explain ward affordability. Distinguish the guard role from specialization. Include first-down context in the Step 3 recap.

All 194 historical trials matched every recorded field, including ticks and outcomes. This comparison reuses overlapping rows from the matrix, plus a separate 12-seed ranged control and the Mage ward retry. Historical and new counts must not be added together.

### B7-07 · Economy and roster choices

Eight campaign runs (`verification-results/M4-F-Steps1-2/campaigns.csv`, local only) completed 534 fights including 244 hard wins with zero deaths. They use four distinct seeds. The two longer M4-E controls reproduced all 186 existing rows, including timing, rewards, outcomes and wallet balances. The six shorter runs share the same first 20 stage clears for each respective seed. They use disk saves after each attempt. Reconciled ledger (`verification-results/M4-F-Steps1-2/ledger.csv`, local only).

| Policy | Seeds | Hard wins per run | Final gold |
|---|---|---:|---|
| 25 trophies, preset C, 22 sponsorships | 1 and 3 | 50 | 6,164 / 5,177 |
| Save after progression costs | 17 and 23 | 24 | 53,587 / 53,640 |
| Same with wards when affordable | 17 and 23 | 24 | 22,086 / 23,640 |
| Rotate Paladin out after campaign, save | 17 and 23 | 24 | 59,329 / 59,876 |

Ward purchases succeeded 21 and 20 times respectively. All seven skips had enough stone but too little gold after other spending. The rotated party used two Rangers, Mage and Dragoon, with Dragoon guarding. Those results show that one alternative works in a continuous campaign. The carried-wallet and fixed-gear tests answer different questions. Keep spending voluntary. The scripted campaigns cannot establish demand after Royal, and none reached 50 sponsorships.

### C3-05 · Perception

Packaged checks (`verification-results/M4-F-Steps1-2/windows.txt`, local only) verified warning priority, target clearing, charge display and resume. Warning capture (`verification-results/M4-F-Steps1-2/charges.png`, local only). The player recognition test remains open for Step 4. Observe at least three people on five unseen warnings per size and record correct slots and reaction times. Keep the proposed 80% target per size separate from automated pass counts.

## Performance

Frame summary (`verification-results/M4-F-Steps1-2/frames.csv`, local only) · Individual samples (`verification-results/M4-F-Steps1-2/samples.csv`, local only) · [Windows harness](kronos-game/verification/WindowsPerformance.gd) · Reproduction script (`verification-results/M4-F-Steps1-2/benchmark.ps1`, local only)

The control was the verified M4-E Steps 7 and 8 Windows PCK under the Godot 4.8 console with ANGLE D3D11 and an RTX 4050 Laptop GPU. This establishes a baseline for future comparisons. It does not measure a speedup from M4-F. Three 60-second samples per size and scenario were retained. Frame gaps are wall time between rendered frames, including the 30 FPS limiter. The table reports the median of three per-run p95 values. The headless audit separately times the complete instrumented simulation step in microseconds. Neither is a GPU-only timer.

| Median p95 frame gap | 1x | 2x | 3x |
|---|---:|---:|---:|
| Stationary town | 36.4 ms | 36.6 ms | 37.4 ms |
| Camera pan | 37.3 ms | 36.5 ms | 36.4 ms |
| Inventory open | 42.6 ms | 45.8 ms | 46.8 ms |
| Sustained boss | 37.5 ms | 46.1 ms | 42.3 ms |

Across 63,475 frame intervals, 1,338 exceeded 50 ms, including 965 in inventory. Average FPS was about 30 for town and boss, 27.5–28.3 for inventory and 28.6–30.0 while panning. A 2x pan sample hit a 282.5 ms stall. Look at individual captures as well as the median.

- First rendered frame at 3.092 seconds on the original startup, including fresh profile setup. This is a single process start, without a controlled cold disk cache. Ten checkpoint saves had a 26.51 ms median and 27.07 ms maximum.
- The sustained hidden interval used 0.32% of one CPU core. All ten hides paused and released presentation. Static engine memory after restore changed by 1,088 bytes from first to last. Sampled private memory fluctuated, and peak sampled working set was 536 MiB. These figures exclude GPU residency and do not establish long-term leak freedom.
- The stress scene maintains one boss and four enemies using inflated enemy HP, weak enemy attacks and party health replenishment. This measures ongoing presentation and simulation, not balance. The initial run ended early. Named batches completed the remaining samples. The analyzer discards one inventory sample with a closed panel and one boss sample at the wrong size. The pilot and incomplete performance logs are excluded.
- Earlier inventory samples overlapped several headless simulations. In the first three samples p95 was 63.9–67.1 ms. With those jobs finished, the replacement pass at 1x, 2x and 3x measured 37.8, 44.0 and 46.8 ms. Repeat under controlled machine load before tuning. Profile the open panel, repeated stat lookups, and redraws first. Retain rapid warning updates. Do not infer an engine bottleneck from this mixed-load run.
- Run benchmark.ps1 with -Godot pointing to the Godot 4.8 console for a fresh run, or run performance.py (`verification-results/M4-F-Steps1-2/performance.py`, local only) for the saved measurements. Use a quiet desktop and avoid interacting with the test window. The original full-run inputs are baseline, inventory0, inventory6, pan4, boss0 and boss4. Each has a JSONL and a CPU/memory CSV.

## Integrated verification and replay

- Godot 4.8 syntax checks on edited scripts. 17 suites (`verification-results/M4-F-Steps1-2/regression.txt`, local only) passed 10,711 checks counting gameplay once. All three gameplay traces matched. CLI from kronos-game uses `python -B verification/run_tests.py --godot $g --repeat 3 --timeout 300`.
- Packaged Windows (`verification-results/M4-F-Steps1-2/windows.txt`, local only) verified extracted EXE/PCK hashes, two successful launches with an isolated M4-E save, saved gold, roster IDs, preferred guard and support pair. All farming and combat tray cycles passed at the three sizes. ZIP (`release/Kronos-RPG-Windows.zip`, local only) SHA-256 `E89DAE88E7EAD97AF62D1B256100CBB3D61A217E84E2FBCD8692723B47A492D7`. Rollback in release/M4-E-Steps7-8-verified.
- Run compare.py (`verification-results/M4-F-Steps1-2/compare.py`, local only) in place. It contains the EconomyRoute flags and FrontlineRoute scenarios. FrontlineRoute uses --paired --builds --support plus each scenario and one --seed=N per seed. Additional controls use --lancer --middle --mage-guard --ward on 91829, --trio --mage-guard --lock-paths on the 86110 block, and --trio --cast-first --missing on 83944, 86110 and 91829. entryBefore and entryAfter use --lancer --lower on 86113 and 86110 in that order. Use a fresh isolated root per run. Keep the entryBefore file as a control.
- Run `python -B verification/economy_ledger.py ../verification-results/M4-F-Steps1-2 fest1 fest3 save17 save23 rotate17 rotate23 protect17 protect23` from kronos-game.
