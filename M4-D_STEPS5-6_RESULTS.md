# Kronos M4-D Steps 5 and 6

Windows build (`release/M4-D-Steps5-6-verified/kronos-rpg/Kronos.exe`, local only) · ZIP (`release/M4-D-Steps5-6-verified/Kronos-RPG-Windows.zip`, local only) · [Previous results](M4-D_STEPS3-4_RESULTS.md) · [Issue tracker](ISSUE_TRACKER.md)

## Step 5 · Class specialization

**NEW** Open Hero → Build in town. Choose a specialization and confirm. Base removes the choice. Existing profiles start on Base. All choices are reversible and free. Ranks unlock at levels 5, 15 and 25. Each bonus below is per rank, with normal combat caps applied afterwards.

| Hero | Defensive choice | Offensive choice |
|---|---|---|
| Paladin | Bastion +4 armor | Crusader +2 physical attack |
| Ranger | Scout +9 HP | Sniper +2 percentage points of armor penetration |
| Mage | Warden +5 magic resistance | Sage +2 magic power |
| Assassin | Duelist +12 HP | Reaper +4 percentage points of critical damage |

Only one choice applies at a time. Choosing a defensive path does not reassign the party guard. Current gear, sets and affixes still determine the final build. Build screen (`verification-results/M4-D-Steps5-6/build.png`, local only)

## Step 6 · Equipment presets

**NEW** Each trained hero gets two free slots. Select A or B and Save to record the specialization and all seven equipment slots. Save again to replace a preset. The optional third slot costs 5,000 gold per hero after one hard victory and grants no stats. Confirming the purchase leaves funds reserved for a selected ward.

**IMPROVEMENT** Load displays a preview. Use the numbered + control to review stat changes (`verification-results/M4-D-Steps5-6/load0.png`, local only), current set (`verification-results/M4-D-Steps5-6/load1.png`, local only), proposed set (`verification-results/M4-D-Steps5-6/load2.png`, local only), signature changes when applicable and gear (`verification-results/M4-D-Steps5-6/load3.png`, local only). Presets reference the original items, so enhancements follow the item. Missing gear or another wearer blocks the entire load. Return the gear to the stash or overwrite the preset. Empty slots are restored too.

**FIX** The transaction checks final stash occupancy before making changes. A full stash can still accommodate a one-for-one swap. The game rechecks the quote before saving. Stale confirmations, failed writes, and attempts during combat leave the hero unchanged. Changing HP paths preserves the existing health share. Increasing maximum MP through equipment no longer adds free mana during a swap.

## Matched results and remaining risks

**B7-06 · Improved, monitor.** Six carried-wallet campaigns reached all 26 progression wins each. Both full refills and small packs won 102/102 fights. The prior pack strategy won 102/103. Seed 361684 cleared the first hard rotation using five HP and three MP potions with the pack. A single success on this difficult seed is insufficient to recommend always buying the smaller pack. Recorded postgame mixed lineups used Scout, Sniper, Sage and Reaper. Presets A and B were saved at build selection.

**B7-08 · Monitor.** At +3, hard ranged trios improved from 9/12 to 12/12 wins and individual deaths fell from 23 to 11. At +5, wins rose from 10/12 to 11/12 and deaths fell from 11 to 3. These are the same 12 seeds at each level. The lower gear cleared one more encounter but lost more heroes. Retest on a larger independent sample before adjusting enemy or ranged damage.

**B7-07 · Open.** Both long routes won 79/79 encounters each, including 40 hard wins per run. Each earned 35 trophies. They retained 4,221 and 3,498 gold. Neither purchased slot C under the policy of continuing trophy purchases and keeping 1,500 gold at purchase. The purchase and rollback paths passed isolated tests. A separate fixed-cost replay deferred trophies after 25 and could afford one 5,000-gold slot before fight 67 or 68. It ended with 33 trophies and 3,621 gold or 32 trophies and 5,098 gold. This is a budget estimate assuming unchanged raid and investment results. The extra slot is an optional alternative to ongoing trophy purchases. Real demand remains unmeasured.

**C3-05 · Monitor.** The previous charge indicators remain in place. The packaged Windows test staged four distinct charge values during crowded combat at 1x (`verification-results/M4-D-Steps5-6/meter1.png`, local only), 2x (`verification-results/M4-D-Steps5-6/meter2.png`, local only) and 3x (`verification-results/M4-D-Steps5-6/meter3.png`, local only). Player recognition during live play remains unmeasured.

## Verification

- Godot 4.8 syntax checks on edited scripts. 17 suites (`verification-results/M4-D-Steps5-6/regression.txt`, local only) passed 8,851 checks counting gameplay once. Three gameplay traces matched. The equipment suite includes 98 new checks across class ranks, save reloads, HP rounding, conflicts, inventory limits, stale quotes, failed writes and purchases.
- Comparison (`verification-results/M4-D-Steps5-6/comparison.csv`, local only), campaigns (`verification-results/M4-D-Steps5-6/campaigns.csv`, local only), ledger (`verification-results/M4-D-Steps5-6/ledger.csv`, local only) and replay checks (`verification-results/M4-D-Steps5-6/compare.py`, local only). Repeat the Steps 3–4 policies with --builds and add --extra-slot to the long routes. These comparisons measure combined builds and player policies. They cannot isolate every bonus.
- Packaged Windows test (`verification-results/M4-D-Steps5-6/windows.txt`, local only) exercised both preset saves, restoring the original armor and then the five-piece set, confirmation pages and tray restoration during farming and combat. Extracted files matched the candidate. The extracted EXE launched twice on an isolated copy of the previous save.
- ZIP SHA-256 `ECE5F4E4AEAD2055D15553D008FD3BBB173F9E7C686175B8E99D1013563FDFA7`. The previous verified release remains available.
