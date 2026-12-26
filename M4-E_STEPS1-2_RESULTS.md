# Kronos M4-E Steps 1 and 2

Windows build (`release/M4-E-Steps1-2-verified/kronos-rpg/Kronos.exe`, local only) · ZIP (`release/M4-E-Steps1-2-verified/Kronos-RPG-Windows.zip`, local only) · [Previous results](M4-D_STEPS7-8_RESULTS.md) · [Issue tracker](ISSUE_TRACKER.md)

## Step 1 · Hero texture packing

**IMPROVEMENT** The handoff generator reproduced the source atlas byte for byte and matched the actor metadata. The packer (`kronos-game/tools/PackHeroes.py`, local only) keeps one copy of each distinct 64 × 56 RGBA cell. It decodes the saved output and verifies every logical cell against the source. The shared map in manifest.json preserves the class clips, equipment rows and original timing. The world and management preview use the same lookup. Mobs retain their original coordinates. The existing ContentCatalog cache limit of eight textures remains unchanged.

| Sheet | Dimensions | Raw RGBA |
|---|---|---|
| M4-D | 9,984 × 5,152 | 196.2 MiB |
| Designer handoff | 11,968 × 6,328 | 288.9 MiB |
| M4-E | 6,144 × 6,216 | 145.7 MiB |

All 21,131 logical cells matched. The packed sheet contains 10,608 unique cells. Raw texture storage is about 26% lower than M4-D, with five combat classes. These figures exclude the index map, decoding buffers and driver overhead. GPU residency, frame time and startup time remain unmeasured. Use ImportRpgAssets.py for future rebuilds. Keep heroes.png and manifest.json together.

## Step 2 · Dragoon / Sky Lancer

**NEW** Train a civilian at the Barracks using DRG for 40 gold and one qualifying clear. Assign the graduate to an active slot. Four active slots remain the limit. The new class is optional and existing characters retain their classes. Kael is the sprite base, recruits keep their names.

- **Sky Piercer** spends 85 MP to strike up to three enemies within 78 pixels in front of the caster, nearest first. Each target takes a separate physical hit at 1.65× power. Basic attacks grant 8 MP, plus 6 on a finisher. While guarding, direct hits grant 4 MP, including shield blocks. Periodic damage grants none.
- **Pin** targets the nearest eligible enemy on the third paid cast, including behind the hero. It slows by 18% and grants 8% direct damage reduction for three seconds. Normal status and charge rules apply.
- **Support** gives a paired ally a shield worth 5% of their maximum HP for three seconds. Personal cast shields are 12% of maximum HP or 28% while guarding. Without a living Paladin, Dragoon takes priority over Assassin, Ranger and Mage for substitute guard in a party of at least two eligible members.
- **Builds** offer Sentinel for +3 armor per rank and Lancer for +2 physical attack per rank. Equipment presets, accessory interactions and three- and five-piece sets use the existing systems.
- **Gear** includes protected starter mail and a default iron pike. The Smithy adds 12 recipes across two upgrades. Gale grants +3 armor at three pieces and +5 armor and +5 attack at five. Solar grants +8 armor at three and +16 armor, +10 magic resistance and +9 attack at five. Full bonuses replace the partial bonuses.

Starter (`verification-results/M4-E-Steps1-2/dragoon.png`, local only) · Skills (`verification-results/M4-E-Steps1-2/skill.png`, local only) · Crafting (`verification-results/M4-E-Steps1-2/craft.png`, local only) · Gale (`verification-results/M4-E-Steps1-2/set1.png`, local only) · Solar (`verification-results/M4-E-Steps1-2/set2.png`, local only)

**FIX** Appended the new items to keep the permanent shop's previous first rows. The expanded random wares pool can change future offers. Guard mana now follows the actual guard assignment. The double-Assassin adjustment applies only when an Assassin is guarding with another Assassin in the formation.

## Verification and tracked issues

**B7-06 · Improved, still sensitive to gear.** The first Dragoon build lost all 12 hard fixed-gear trials. After fixing guard eligibility and raising its guard shield from 22% to 28%, it won 9 of 12. Each trial uses level 26, a full final set, no potions and the same six seeds at each enhancement. The other three heroes are Ranger, Mage and Assassin. The Assassin lead therefore tests a double-Assassin party.

| Frontline | +3 wins | +5 wins | Total team deaths |
|---|---|---|---|
| Dragoon | 3/6 | 6/6 | 20 |
| Paladin | 6/6 | 6/6 | 2 |
| Assassin | 4/6 | 6/6 | 9 |

Replaying the three +3 Dragoon wipes with the ward produced three victories with no deaths. Avoid another global buff until testing intermediate gear on a larger sample.

In the continuous campaign the fourth hero trained normally. After rotating Paladin out, two Rangers and a Mage fought alongside either Dragoon or Assassin. Each lineup won 102/102 encounters across three seeds. All 36 hard encounters started with four heroes ready and ended without deaths. Dragoon teams had no deaths overall. Assassin teams had four earlier deaths. Hard encounters averaged 125.6 seconds with Dragoon and 109.1 with Assassin. This is a trade-off between survival and speed in these runs. The sample does not establish a universal ranking.

**B7-07 · Open.** The two long runs retained Paladin and trained Dragoon. Both won 79/79 including 40 hard wins. Each paid 5,000 gold for preset C before fight 65 and finished with 35 trophies and 3,962 or 3,541 gold. All eight campaign ledgers reconciled. The standing policy pauses trophy spending after 25 until one slot is affordable while keeping 1,500 gold. Demand and wallet growth beyond 40 hard victories remain unmeasured. Keep the price until player choices are available.

**B7-08 · Monitor.** On seed 83944 the ranged trio still wiped with alternate paths at +3 and standard paths at +5. Both ward replays won without deaths. Prep now suggests the ward even at full potion stock when a substitute is assigned for hard mode and no ward is selected. Do not assume this settles the underlying timing issue.

**C3-05 · Monitor.** The Prep legend (`verification-results/M4-E-Steps1-2/prep.png`, local only) explains pairing and the three-cast follow-up. Captures at 1x (`verification-results/M4-E-Steps1-2/meter1.png`, local only), 2x (`verification-results/M4-E-Steps1-2/meter2.png`, local only) and 3x (`verification-results/M4-E-Steps1-2/meter3.png`, local only) cover the crowded HUD. Ask players to identify the linked heroes and next follow-up without prompting them on colors.

## Evidence and replay

- 17 suites (`verification-results/M4-E-Steps1-2/regression.txt`, local only) passed 10,461 checks counting gameplay once. Three gameplay traces matched. Godot 4.8 checked edited scripts. All 113 atlas rows passed runtime bounds checks.
- Campaigns (`verification-results/M4-E-Steps1-2/campaigns.csv`, local only) · Ledger (`verification-results/M4-E-Steps1-2/ledger.csv`, local only) · Frontline (`verification-results/M4-E-Steps1-2/frontline.csv`, local only) · Replay checks (`verification-results/M4-E-Steps1-2/compare.py`, local only). Repeat the M4-D mixed pack policy on 361684, 84103 and 84104, with and without --dragoon. Repeat the long saving policy on 1 and 3 with --dragoon. The long and Assassin comparison runs began before the Dragoon guard fixes. Neither policy used a Dragoon substitute guard. Dragoon rotation runs were repeated after tuning.
- FrontlineRoute uses --dragoon --paired --builds --support on 83941 through 83946. Add --lower for +3 and --ward for retries. Repeat the ranged trio policy on 83944.
- Windows checks (`verification-results/M4-E-Steps1-2/windows.txt`, local only). The extracted EXE and PCK matched the archive source. An earlier candidate failed to launch once with an empty log. One packed tray check ended before completion. Neither cause was established. The final extracted EXE passed five headless launches with a cloned M4-D profile. Gear preview fixtures now commit the loadout before reading cached stats. The packaged tray test reran with both five-piece sets, the correct weapon IDs and farming and combat restoration.
- ZIP SHA-256 `CEBD78CACC9FB1E54F181925524BBAF240984DB0CC7D278220636597A596DC97`. Keep M4-D Steps 7 and 8 for rollback.
