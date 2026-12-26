# Kronos M4-D Steps 1 and 2

Verified Windows build (`release/M4-D-Steps1-2-verified/kronos-rpg/Kronos.exe`, local only) · ZIP (`release/M4-D-Steps1-2-verified/Kronos-RPG-Windows.zip`, local only) · [Baseline](M4-C_STEPS7-8_RESULTS.md) · [Issue tracker](ISSUE_TRACKER.md)

The roadmap ended with M4-C. These steps use the four remaining risks to define expedition preparation, combat readability and optional endgame progression.

## Step 1 · Preparing for a rematch

**NEW** Open Portal → Prep in town. The button shows current potion counts. With the Medical Camp built, the refill quote covers exactly the missing HP and MP potions up to nine each at the existing 25 gold per bottle. The second click confirms the order. Individual purchases remain available. The panel also identifies the substitute guard and gold needed for the selected ward.

**FIX** Refill and trophy purchases leave enough gold for a selected ward. Stale or altered quotes and failed saves leave the wallet and inventory intact. If an unrelated purchase leaves too little gold or stone, the portal blocks departure with that ward until the player cancels or funds it. Selecting another stage or entering an outbreak still clears the selection as before.

**IMPROVEMENT B7-06** Seed 361684 cleared fight 27 on the first attempt after refilling before shopping and upgrades. The earlier run used four HP and four MP potions and wiped. This one used nine of each. Changing purchase order also changes which gear can be afforded. This comparison measures the overall preparation strategy. It cannot isolate the effect of each potion. The game makes no automatic purchases.

All 12 randomized routes used the previous seeds, added the refill-first policy in postgame, and saved and reloaded after every fight. They made 96 refills, won 408/408 fights including 72/72 hard rematches and recorded seven individual deaths. The previous sample had 408/409 wins and ten deaths. These are the same known seeds, so new seeds are still needed. Campaigns (`verification-results/M4-D-Steps1-2/campaigns.csv`, local only)

**IMPROVEMENT B7-08** The three-member ranged formation's designated guard now receives 48% of incoming direct damage at the guard calculation instead of 53%. Eligibility uses the roster so a death cannot activate the adjustment. Four-member parties, solo heroes, periodic damage and melee guards retain their rules.

| Three ranged heroes, nine matched seeds | Before | After |
|---|---:|---:|
| Normal +3 | 9/9 | 9/9 |
| Normal +5 | 9/9 | 9/9 |
| Hard +3 | 1/9 | 7/9 |
| Hard +5 | 7/9 | 9/9 |

Level 26, T3 equipment, no potions or wards. The 90 lower-enhancement control fights included five lineups. The four-hero ranged control won 7/9 hard fights at +3. The +5 baseline comes from M4-C. Only the affected formation was rerun after tuning, across 36 fights. Matched encounters (`verification-results/M4-D-Steps1-2/formation.csv`, local only)

**IMPROVEMENT C3-05** The fixed follow-up indicators now sit inside each hero's camera button, separated from the mana bars. Gold means ready. In-world bars remain. The Windows test staged four heroes with charges 3, 2, 1 and 0 and a boss warning. 1x (`verification-results/M4-D-Steps1-2/meter1.png`, local only) · 2x (`verification-results/M4-D-Steps1-2/meter2.png`, local only) · 3x (`verification-results/M4-D-Steps1-2/meter3.png`, local only)

## Step 2 · Hard victory trophies

**NEW B7-07** Each successful hard Demon Wastes boss rematch earns one engraving opportunity. Normal battles, outbreaks, aborted raids and duplicate settlements earn none. A trophy costs 2,200 gold in Portal → Prep. Titles appear in the portal and expedition camp. Challenger unlocks at 1, Veteran at 3, Champion at 10 and Wastes Legend at 25. Additional trophies increase the collection count. They grant no combat or payout bonuses. Existing saves start at zero because prior saves do not distinguish individual hard clears. Purchase preview (`verification-results/M4-D-Steps1-2/order.png`, local only) · Title (`verification-results/M4-D-Steps1-2/trophy.png`, local only)

All four 79-fight runs reached 60 progression wins, including 40 hard wins, and won 53/53 postgame battles each. Both policies used the same investment rules and no wards. The collection policy purchased one trophy per town visit when eligible and affordable while retaining at least 1,500 gold at purchase. This threshold belongs to the simulation only.

| Seed | Free route final gold | Trophies | Collection final gold | Gold change over last 16 fights with collection |
|---|---:|---:|---:|---:|
| 1 | 81,152 | 35 | 4,152 | −422 |
| 3 | 79,602 | 34 | 4,802 | +1,676 |

The free routes gained 23,778 and 23,676 gold over the same last 16 fights. Spending on trophies substantially reduced the surplus in both simulations. Gold still accumulates when players choose to skip them.

**WEAK POINTS** No automated trial measures whether players will keep engraving trophies after the last title. Check that with players before adding more tiers. Keep the first hard rotation under observation on unseen seeds, verify three-ranged strength beyond the nine matched seeds and confirm charge readability during live crowded play at 1x.

## Verification and repeatability

- Godot 4.8 syntax checks for all edited scripts. 17 suites (`verification-results/M4-D-Steps1-2/regression.txt`, local only) passed 8,713 checks counting gameplay once, with identical traces on three runs. The 281 economy checks include quote tampering, failed writes, reloads, eligibility, caps and rank boundaries.
- Comparison script (`verification-results/M4-D-Steps1-2/compare.py`, local only) validates the retained JSONL runs and generates the comparison tables. Wallet ledger (`verification-results/M4-D-Steps1-2/ledger.csv`, local only) checks continuous balances and stage progression. The stress tests and campaign totals are separate samples.
- Extracted the ZIP and matched both file hashes. Booted the extracted Windows executable twice using a disposable copy of the M4-C Steps 7–8 save. The packaged Windows test (`verification-results/M4-D-Steps1-2/windows.txt`, local only) passed purchases, four charge rows and tray restoration during farming and combat at all three sizes.
- ZIP SHA-256 `E99FFCF7580272C269C675C12D1A5EF8994C08F5392166EB471A1AB4B369ED79`. The previous verified release is retained.
