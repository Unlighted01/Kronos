# M4-C Step 1 — Partial armor sets (C-011)

**Verified locally.** The roadmap listed C-011 without specifying the order. This step introduces a reward during equipment upgrades. Step 2 remains pending.

## What changed

**C1-01 NEW** — Three or four matching pieces in the five compatible armor slots grant the following bonus. Weapons and accessories never count. The fifth piece replaces the partial award with the original full bonus, including any signature and full-set visuals. A 3+2 split earns just the majority set. All bonuses derive from equipped items, with no new save fields.

| Class | T2 partial | T3 partial |
|---|---:|---:|
| Paladin | +2 armor | +10 armor |
| Ranger | +2% attack speed | +4% attack speed |
| Mage | +2 magic power | +6 magic power |
| Assassin | +2 physical attack | +4 physical attack |

**C1-02 FIX** — The equipment card previously showed full-set stats even below the requirement. It now distinguishes the next reward (`verification-results/M4-C-Step1/set2.png`, local only), active partial (`verification-results/M4-C-Step1/set3.png`, local only) and full set (`verification-results/M4-C-Step1/set5.png`, local only).

**C1-03 IMPROVEMENT** — The equipment preview includes partial stat changes and signals both loss and gain when a single swap changes the majority set. Existing full-set totals, item costs and combat rules outside equipment are unchanged.

## Verification

- 7,414 checks in 15 isolated Godot suites, including 4,789 equipment checks. All 256 combinations of set and occupied slots were checked for stat totals, thresholds, signatures and full-set visuals. Gameplay passed 117/117 three times.
- The 12 previous randomized profiles (`verification-results/M4-B-Step7/seeds.csv`, local only) were replayed from fresh starts with the same seeds and shopping policies. All completed 20 story stages and six optional hard rematches. There were 408 wins in 409 attempts including 72/73 hard fights. Equipment records show 454 individual hero appearances with three or four matching pieces. The previous run finished 11 of 12 rematch sequences. Changes to combat timing can also change later loot and purchases. These comparisons do not isolate the bonus as the cause of a win.
- Campaigns (`verification-results/M4-C-Step1/campaigns.csv`, local only) · Wallet continuity and spending (`verification-results/M4-C-Step1/ledger.csv`, local only) · Test log (`verification-results/M4-C-Step1/verification.log`, local only)
- A cloned M4-B Step 7 profile retained equipment, roster progression, inventory, buildings, campaign and workshop. Offline recovery changed mana, status and gold (+240).
- The extracted Windows EXE launched twice in isolation. The external tray script timed out through the release EXE, so Godot 4.8 ran it against the extracted PCK. All six farm and combat tray cycles passed at three sizes. Equipment screenshots were reviewed. This was automated testing with screenshot review, without a manual campaign playthrough.
- Windows archive (`release/M4-C-Step1-verified/Kronos-RPG-Windows.zip`, local only) · Previous build (`release/M4-B-Step7-verified/Kronos-RPG-Windows.zip`, local only)
- ZIP SHA-256 `5E721F4F5E91CC24FC79291352206CEE7003A7A5F1C129A4D40ECFE5DFD3D2A8`

## Open weak points

| ID | Evidence | Follow-up |
|---|---|---|
| B7-06 High | Seed 361684 wiped once on the first hard fight with a level 21 Ranger, then cleared all six. | Test readiness warnings and reserve mentoring on more seeds. |
| B7-07 Medium | The previous long runs still had surplus. These shorter routes end with 3,001–9,309 gold. | Repeat long runs before designing new discretionary spending. |
| B7-08 Medium | All four ranged routes finished with zero deaths. All started with a Paladin. | Compare lower tiers and earlier swaps on new seeds. |
| C1-04 Medium | A stronger individual piece can still break a three-piece bonus. The compact full-set card truncates long summaries. | Review total tradeoffs in a detailed comparison view before adding more effects. |
