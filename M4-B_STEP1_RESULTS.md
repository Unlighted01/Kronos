# M4-B Step 1 — Campaign progression and stage access

**Passed.** A normal stage clear opens the next stage in that region. The normal Stage 5 boss opens the next region. Forest → Highlands → Caverns → Wastes. Replays grant their usual rewards without repeating unlock messages. The portal (`verification-results/M4-B-Step1/portal.png`, local only) shows the boss required for each locked region.

## Changes

- [RpgState](kronos-game/rpg/RpgState.gd) uses the highest normal stage cleared plus one, capped by the region's stage count. Locked regions expose zero playable stages. Direct selection, departure, raid start and settlement check access. Switching regions is a town action. When the stage is omitted, changing regions defaults to Stage 1 and remaining in the same region keeps the selection.
- Existing region access is retained. Level, forge and building upgrades still serve the legacy dungeon system but cannot newly open campaign regions. Older profiles retain migrated access without fabricated boss wins. On a safe load an unavailable stage falls back to the highest available one. A locked region selection returns to the Forest. No save schema change.
- Outbreak wins keep XP, gold, drops, lifetime wins, banked town credit and their own counter. They cannot increase normal stage counts or unlock bosses and regions. The normal stage unlock and payout commit together. A failed write leaves the boss uncleared until a successful retry.
- [WorldStrip](kronos-game/rpg/WorldStrip.gd) checks the requested destination before beginning a transition and displays campaign unlocks. [ManagementPanel](kronos-game/rpg/ManagementPanel.gd) suppresses clicks on locked stages and labels the boss and prerequisites.

## Evidence

The first campaign run exposed 27 failures in 151 checks, including direct boss departure, premature region access, Outbreak boss credit and stale saved stage limits. Two additional cases caught legacy stage credit and a locked click signal. The final [campaign suite](kronos-game/verification/RpgCampaignTests.gd) passed 217/217 across all four regions, including sequential clears, failed writes, retries, duplicate clears, invalid requests and reloads.

Godot 4.8 passed 5,502 checks in 13 suites with three matching gameplay traces. 60 combat scenarios (`verification-results/M4-B-Step1/fights.csv`, local only) matched their replays and M4-A.5 Step 8. The final counter fix reproduced those same 60 records. 25 founder battles (`verification-results/M4-B-Step1/founder-routes.jsonl`, local only) matched their replays and the Step 8 routes. The 20-stage campaign tests drive state transitions directly. Combat timing was sampled in Forest 1, Forest 5 and Forest Outbreak. This step did not rebalance later regions.

Verification log (`verification-results/M4-B-Step1/verification.log`, local only) · Windows ZIP (`release/M4-B-Step1/Kronos-RPG-Windows.zip`, local only) · Rollback (`release/M4-A.5-Step8/Kronos-RPG-Windows.zip`, local only)

The extracted files matched the export. Two EXE launches used an isolated profile. Godot console ran [WindowsTraySmoke](kronos-game/verification/WindowsTraySmoke.gd) with the extracted PCK. Portal lock checks and six farm/combat tray cycles passed across 1×, 2× and 3× via native signals. The medium portal screenshot was inspected. No physical tray interaction was required from the player. A disposable schema 10 fixture selected Stage 5 with only Stage 1 cleared. The new EXE repaired the selection to Stage 2 and retained unlocked Orcs and 177 gold. Step 8 and the new build both reopened the copy successfully. To roll back, close Kronos, back up the profile and extract the retained Step 8 archive into a separate folder. The previous binary still has the old progression rules.

ZIP SHA-256 `157F6C84AFE5E11539A7E990C27502D64A5B9B0E22723DE9E62E8C0049AB86A9`. Local build only.

Run from kronos-game with the Godot console executable in $g.

```powershell
python -B verification/run_tests.py --godot $g --timeout 240 --repeat 3
python -B verification/combat_baseline.py --godot $g --output ../verification-results/M4-B-Step1-repeat
```
