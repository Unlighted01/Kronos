# Kronos M4-D Steps 7 and 8

Windows build (`release/M4-D-Steps7-8-verified/kronos-rpg/Kronos.exe`, local only) · ZIP (`release/M4-D-Steps7-8-verified/Kronos-RPG-Windows.zip`, local only) · [Previous results](M4-D_STEPS5-6_RESULTS.md) · [Issue tracker](ISSUE_TRACKER.md)

## Step 7 · Party support

**NEW** In town, open Portal → Prep → Pair Heroes. Select two active heroes of different classes. Read both effects and save. Pair On reopens the editor. Clear Saved Pair removes the link. Benching either partner also clears it. Existing profiles start unpaired. The link applies across equipment presets. It never changes the guard or party order.

Each paid signature skill can help its living partner once. Follow-ups, hits and periodic damage cannot chain support. The caster determines the effect.

| Caster | Effect on partner |
|---|---|
| Paladin | Shield worth 7% of the partner’s max HP for four seconds. Preserves a stronger shield. |
| Ranger | Removes one effect in priority order, slow, mark, armor reduction, then magic resistance reduction. |
| Mage | 25% fire ward for four seconds. |
| Assassin | 6% brace for three seconds. |

**IMPROVEMENT** Pair preview (`verification-results/M4-D-Steps7-8/pair.png`, local only) and preparation (`verification-results/M4-D-Steps7-8/prep.png`, local only) show the saved choice and both benefits. A cyan bracket connects paired health rows. Charge bars still show progress toward the next follow-up. Prep recommends full potion belts when using a substitute guard on hard rematches and highlights the optional 5,000 gold preset after 25 trophies.

## Step 8 · Recovery and verification

**FIX** A downed hero could gain enough HP from leveling to pass the revival threshold and still miss the next fight. A saved Assassin reached 478/478 HP with incapacitation still set. Town return and town load now reconcile the existing threshold without granting HP. Field reloads and heroes below the threshold retain incapacitation.

**FIX** Campaign logs now record who could fight at raid entry. Survivor counts exclude inactive heroes. Earlier mixed roster wins remain outcome records, but the roster alone cannot establish that every hero contributed. Reassess class balance using the new logs. Successful support applications count refreshes as well as new effects. They do not measure damage prevented.

### Four tracked weak points

**B7-06 · Improved** Six randomized mixed campaigns won 204/204, including 36/36 hard encounters with no hard deaths. All four entered ready in those 36 fights. Earlier stages still included recovery time. For example, the Assassin missed fights 13–15 on seed 84103 and later cast 268 signatures across six hard fights, up from zero in the pre-fix trial. Keep recording readiness and follow-up counts.

| Policy | Seeds | Hard wins | Support applications |
|---|---|---|---|
| Assassin guard + Mage partner | 361684, 84103, 84104 | 18/18 | 971 |
| Assassin on offense + Ranger partner | 361684, 85311, 85312 | 18/18 | 808 |
| Default paths without pairing | 361684 | 6/6 | 0 |

All three policies used two Rangers, a Mage and an Assassin on hard. On 361684 the control and Mage pairing had identical logs through fight 26. Incoming hard damage totaled 11,352 unpaired and 11,249 paired, a 0.9% reduction. The alternate policy changed two variables. Only ten of its applications were Ranger cleanses. Avoid increasing damage bonuses on this evidence. Next compare recovery downtime and damage taken with fewer supplies.

**B7-08 · Monitor** In 48 fixed-gear hard runs without potions, the two Rangers and Mage won 46. Standard paths won 12/12 at +3 and 11/12 at +5 with 9 and 3 deaths. Reversed paths won 11/12 and 12/12 with 13 and 0 deaths. The Mage provided the support in this fixture. The Ranger found no eligible effects on the Mage. Both wipes were on seed 83944. Four unpaired replays showed the standard +5 wipe persisted and the alternate +3 became a win with one death. Both paired wipes became wins with zero deaths using the existing ward. Recommend the ward for difficult rematches. Investigate targeting and timing on this seed before tuning the Ranger or assuming pairing always helps.

**C3-05 · Monitor** Checked the bracket and charge indicators on 1x (`verification-results/M4-D-Steps7-8/meter1.png`, local only), 2x (`verification-results/M4-D-Steps7-8/meter2.png`, local only) and 3x (`verification-results/M4-D-Steps7-8/meter3.png`, local only) packaged captures. In a playtest ask which two heroes are linked and who is one cast from a follow-up. Player recognition remains unmeasured.

**B7-07 · Open** Both long campaigns won 79/79 including 40 hard wins each. Both bought slot C before fight 61, claimed 13 supplies rewards and ended with 39 trophies. Seeds 1 and 3 retained 6,691 and 5,506 gold. All nine campaign ledgers balanced across gold, wood and stone. The previous routes ended at 35 trophies without a slot. Recovery, pairing and spending policy changed together. Affordability is established for this strategy. Test voluntary purchases and wallet growth beyond 40 hard wins before changing prices.

### Release checks

Godot 4.8 syntax checks and 17 regression suites (`verification-results/M4-D-Steps7-8/regression.txt`, local only) passed 8,892 checks counting gameplay once. Three gameplay runs matched. The ability suite grew from 120 to 161. Packaged Windows verification (`verification-results/M4-D-Steps7-8/windows.txt`, local only) passed with zero tray failures across farming and combat. The extracted EXE and PCK matched the candidate and the EXE launched twice on a cloned earlier profile. The previous build remains available for rollback.

ZIP SHA-256 `795282ED3388E2942B9B6538E02AD6BE26D4AE99B8B65F09F11A20414818C827`.

## Reproduction

Run Godot 4.8 with separate temporary test roots. Use the following flags in addition to the profile and seed. Campaign metrics (`verification-results/M4-D-Steps7-8/campaigns.csv`, local only) · Wallet checks (`verification-results/M4-D-Steps7-8/ledger.csv`, local only) · Comparison script (`verification-results/M4-D-Steps7-8/compare.py`, local only)

- EconomyRoute mixed runs use --randomized --extended --invest --allow-stall --restock --rotate --hard --early --builds --prepare --disk --contracts --pack --support. The alternate policy adds --alternate --flank to invert path choices and select Ranger instead of Mage. The control omits --support. Support starts after 20 normal stage clears.
- Long routes use --longer --marathon --invest --hard --trophies --contracts --builds --save-slot --support --disk. Pause trophies after 25 until the first extra slot fits with 1,500 gold left at purchase.
- FrontlineRoute uses --trio --paired --builds --support, with --lower for +3 and --alternate for the second path policy. Seeds 83941 through 83952. Keep fixed-gear trials separate from continuous campaigns.

## Dragoon handoff review

Existing pixels match across all 92 named rows after mapping each by name. The 21 added rows all contain visible pixels in the added columns. Only the actors section of the manifest changed. The atlas grows from 9,984 × 5,152 to 11,968 × 6,328. At four bytes per pixel that is 196.2 to 288.9 MiB before any extra copies. These are raw size estimates. Actual GPU memory was not measured. Keep the handoff isolated. Prototype a separate class sheet with shared layers and test import, load costs and the existing four heroes before gameplay integration. No live assets or classes changed.
