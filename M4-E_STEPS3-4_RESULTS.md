# Kronos M4-E Steps 3 and 4

Windows game (`release/M4-E-Steps3-4-verified/kronos-rpg/Kronos.exe`, local only) · ZIP (`release/M4-E-Steps3-4-verified/Kronos-RPG-Windows.zip`, local only) · [Previous baseline](M4-E_STEPS1-2_RESULTS.md) · [Issue tracker](ISSUE_TRACKER.md)

## Step 3 · Frontline and combat

**FIX** Sky Piercer checks the forward lane at the strike frame. When all targets die or move out of reach during windup, the attack spends no mana, grants no cast shield or partner support and adds no follow-up charge.

**IMPROVEMENT** Dragoon can start a ready thrust within 54 pixels, up from the basic 25-pixel melee threshold. The nearest enemy takes 2.15× power and the next two take 1.65× each. The hit range stays at 78 pixels. Regular attack reach and mana cost are unchanged.

**IMPROVEMENT** A Mage assigned to guard gains 8 MP per qualifying direct hit, including shield blocks. Direct damage uses a guard multiplier of 0.32 with three active slots and 0.37 otherwise. Back-row Mage defense, periodic damage and the Ranger's 6 MP guard rule are unchanged. Direct mitigation alone left the Mage unable to sustain the line consistently. At 8 MP, 15 hits can fund a 120 MP spell, matching the Ranger's 90 MP at 6 MP per hit.

## Step 4 · Formation controls

**NEW** In town, open Portal → Prep → Formation (`verification-results/M4-E-Steps3-4/tactics.png`, local only). Select an active substitute by slot or choose Auto Guard. The preview shows who would guard now. Choose a back-row tactic and Save Formation. Cancel discards the draft. No fees or party reordering.

- A ready Paladin still leads. With no ready Paladin and at least two eligible heroes, Auto prefers Dragoon, Assassin, Ranger, then Mage. A downed preferred hero triggers fallback. Moving the preferred hero to reserve clears the guard preference. The ranged choice persists.
- Retreat First remains the default. Cast First lets a ranged back-row hero with a ready signature start casting before moving away from a nearby enemy. If the skill cannot start, retreat logic still runs. Guard selection is fixed at raid entry.
- **IMPROVEMENT** The Prep screen (`verification-results/M4-E-Steps3-4/prep.png`, local only) shows the substitute slot, explains the cyan pair bracket and orange guard marker, and shows available gold toward slot C after ward reservations at 25 trophies. The combat marker follows the actual living substitute. 1x (`verification-results/M4-E-Steps3-4/meter1.png`, local only) · 2x (`verification-results/M4-E-Steps3-4/meter2.png`, local only) · 3x (`verification-results/M4-E-Steps3-4/meter3.png`, local only)

## Findings and remaining weak points

**B7-06 · Monitor.** Three mixed campaigns trained Dragoon, rotated out Paladin and cleared 102/102 fights with zero deaths. All four were ready for all 18 hard fights. Hard runs averaged 125.7 seconds versus 125.6 previously. Across the same six +5 fixed-gear fights, total combat time fell from 21,608 to 20,618 ticks (4.6%). The more favorable fixed-gear result did not carry over to sustained campaign speed.

| Level 26 hard fixture | Wins | Team deaths |
|---|---|---|
| Dragoon guard +3 | 9/12 | 19 |
| Dragoon guard +4 | 10/12 | 15 |
| Dragoon guard +5 | 6/6 | 1 |
| Dragoon guard +3 and +4 with ward | 24/24 | 0 |
| Assassin guard +4 with Dragoon | 6/6 | 0 |
| Mage guard +4 with Dragoon | 5/6 | 16 |

Without potions, the ward removed the observed intermediate gear losses. The guard trials assign specializations according to the selected guard. They compare complete builds. Next test Assassin guard on a larger sample with weaker equipment and isolate the effect of path selection.

**B7-07 · Open.** Two runs on seed 1 each won 93/93, purchased slot C before encounter 64 and earned 50 hard victories. Keeping trophy purchases going left 5,083 gold at 40 hard victories and 6,164 at 50. Stopping at 25 trophies left 27,083 and 50,164. The final difference equals 20 trophies at 2,200 gold. Supply claims and hard combat time matched. Cosmetic demand remains unknown. Test an optional repeatable town customization purchase before adjusting general income.

**B7-08 · Monitor.** The two Rangers and Mage cleared 24/24 with Mage guard and zero deaths across +3 and +5. Results were much weaker for Mage in a mixed lineup. The automatic Ranger with Cast First won 6/6 at +3 with inverted paths and 5/6 at +5 with standard paths. On 83944 the +3 case improved from a wipe. The +5 wipe persisted and cleared with a ward. Keep both choices available. Test fresh seeds before changing defaults.

**C3-05 · Monitor.** Windows verified the marker, same-class selection by slot, cancel, fallback and tray restoration at three sizes. Player recognition still needs a live test. Ask which hero guards, which two are paired and who is ready for a follow-up.

## Verification

- Godot 4.8 checked edited scripts. 17 regression suites (`verification-results/M4-E-Steps3-4/regression.txt`, local only) passed 10,486 checks counting gameplay once. Three gameplay traces matched. Ability coverage grew to 363 checks.
- Campaigns (`verification-results/M4-E-Steps3-4/campaigns.csv`, local only) · Ledger (`verification-results/M4-E-Steps3-4/ledger.csv`, local only) · Formation trials (`verification-results/M4-E-Steps3-4/formation.csv`, local only) · Comparison script (`verification-results/M4-E-Steps3-4/compare.py`, local only). All five ledgers balanced. Repeat the previous mixed Dragoon flags on 361684, 84103 and 84104. For the shared long policy add --fifty and compare with --stop25.
- FrontlineRoute uses --paired --builds --support, with --lancer or --trio. Use --lower for +3, --middle for +4 and neither for +5. Ranged +3 uses --alternate. Seeds begin at 83941. The CSV lists guard and stance. The mage, guard and tank prefixes are earlier tuning trials. The spell prefix identifies final Mage guard values. The remaining cases used other guards. The ward prefix adds --ward. CastWard replays 83944.
- Packaged Windows verification (`verification-results/M4-E-Steps3-4/windows.txt`, local only) passed with zero failures. The extracted files matched the candidate and the EXE launched twice with a cloned previous profile. ZIP SHA-256 `D636544169C9BE3C3C46F019CC03815061AA38E71B0DD5A683841F07BA39861E`.
