# Kronos M4-D Steps 3 and 4

Windows build (`release/M4-D-Steps3-4-verified/kronos-rpg/Kronos.exe`, local only) · Windows ZIP (`release/M4-D-Steps3-4-verified/Kronos-RPG-Windows.zip`, local only) · [Previous baseline](M4-D_STEPS1-2_RESULTS.md) · [Tracked issues](ISSUE_TRACKER.md)

## Step 3 · Repeatable objectives

**NEW** Open Portal → Contracts in town. Each hard Demon Wastes boss victory earns one point. Matching the current objective adds one point. Every four points earns one choice and advances the objective. Unspent rewards and extra points carry over. There is no requirement to change a party or pay gold.

| Bonus rotation | What qualifies |
|---|---|
| Class diversity | At least three different classes |
| Ranged formation | At least three Rangers or Mages in any combination |
| Matching armor | At least two heroes with three or more matching set pieces each |
| Alternative frontline | At least one Assassin and no Paladin |

The game evaluates the active roster including fallen members at victory. A defeated ally cannot change the bonus condition. Older saves retain their hard wins and trophies and begin contract progress at zero. Settlement records points alongside victory in the same save. Normal encounters, outbreaks, retreats, losses and duplicate settlement calls award no points.

## Step 4 · Player choices

**NEW** When the portal shows Claim, choose up to five HP and five MP potions, 25 wood or 25 stone per reward. Confirm the exact quantity shown. Potions only fill missing capacity. A full belt or insufficient storage leaves the reward banked. Reward screen (`verification-results/M4-D-Steps3-4/contracts.png`, local only)

**FIX** The verification ledger previously treated all increases before a fight as invalid spending. It now separates material grants from raid income and spending. The comparison checks reward quantities, claims and point totals against the recorded victories. Wallet ledger (`verification-results/M4-D-Steps3-4/ledger.csv`, local only)

**IMPROVEMENT B7-06** Portal → Prep now offers a smaller pack alongside Fill Both. A pack buys up to three of each missing potion at normal prices, at most 150 gold. Ward protection and confirmation apply to either choice. Pack quote (`verification-results/M4-D-Steps3-4/pack.png`, local only)

Six randomized campaigns used the mixed early rotation with two Rangers, a Mage and an Assassin after the swap. All reached 26 progression wins. After the campaign boss, the simulation purchased either the small pack or the full refill before town investments. Both strategies retained ordinary restocking attempts after shopping and chose contract supplies when possible.

| Seed | Full refill | Small pack |
|---|---:|---:|
| 361684 | 34/34 | 34/35 |
| 84103 | 34/34 | 34/34 |
| 84104 | 34/34 | 34/34 |

**WEAK POINT B7-06** On seed 361684, the first hard rematch consumed nine of each potion with full preparation. The pack route used five HP and three MP, wiped and won the retry. Recommend full preparation for the first hard swap when affordable. Different gear purchases and subsequent restocking can also affect the result. Campaign results (`verification-results/M4-D-Steps3-4/campaigns.csv`, local only)

**IMPROVEMENT B7-07** Cosmetic ranks continue after Wastes Legend at 25 trophies. Legend +1 unlocks at 30, +2 at 35 and another rank every five trophies. No damage or currency bonus.

Each extended run won 79/79 battles, reached 60 progression wins and cleared 40 hard rematches. Each earned 54 points, claimed 13 rewards and carried two points forward. Both tested all four objectives. The scripted policy bought trophies while retaining at least 1,500 gold at purchase.

| Seed | Trophies | Previous final gold | With contracts |
|---|---:|---:|---:|
| 1 | 35 | 4,152 | 4,243 |
| 3 | 34 | 4,802 | 4,932 |

All 38 automated campaign claims chose potions under the supplies-first policy. Wood and stone were covered separately by transaction tests, with stone also claimed in the packaged Windows test.

**WEAK POINT B7-07** These are scripted purchasing policies. They do not establish whether players will keep buying after the first 25. Observe player decisions before changing prices.

**WEAK POINT B7-08** Twelve independent seeds (83941–83952) tested a level 26 three-hero ranged party on hard with T3 gear, no potions and no ward. It won 9/12 at +3 and 10/12 at +5. No combat coefficients changed. The small gap does not establish dominance or parity.

**IMPROVEMENT C3-05** A ready ability now adds a bright bar above the hero's camera button letter as well as the three lit segments below it. 1x (`verification-results/M4-D-Steps3-4/meter1.png`, local only) · 2x (`verification-results/M4-D-Steps3-4/meter2.png`, local only) · 3x (`verification-results/M4-D-Steps3-4/meter3.png`, local only). **WEAK POINT** Staged captures verify visibility. Live play feedback is still needed to assess readability.

## Verification

- Godot 4.8 syntax checks on all edited scripts. 17 suites (`verification-results/M4-D-Steps3-4/regression.txt`, local only) passed 8,753 checks counting gameplay once. Three identical gameplay traces. The 321 economy checks include storage limits, modified quotes, duplicate and stale claims, rollback, reload, rotating bonuses and rank boundaries.
- Comparison script (`verification-results/M4-D-Steps3-4/compare.py`, local only) checks the retained runs. The mixed routes used the M4-B early2 flags with the indicated seed plus --prepare --contracts --disk and optionally --pack. Long routes used --longer --marathon --invest --hard --trophies --contracts --disk. Ranged trials used --trio --paired with optional --lower.
- Windows smoke log (`verification-results/M4-D-Steps3-4/windows.txt`, local only) covers changing a reward choice, a confirmed claim, a partial pack, four charge indicators, staged boss warnings and farming and combat tray restoration at all three sizes. The extracted EXE and PCK matched their originals. Two isolated launches used a copy of the Steps 1–2 save.
- ZIP SHA-256 `A226EFB42473256B2AB32F7271F3F2F1A4C4243B70794E548AA9D4C714679D77`. The previous release remains available for rollback.
