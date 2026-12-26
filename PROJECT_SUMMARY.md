# Kronos project overview

**M4-F Steps 1 and 2 are complete.** The current local Windows build includes the contract and equipment fixes. The next planned batch covers the player-facing combat recap and formation guidance. Those features are still pending.

[Local setup](README.md#run-a-complete-local-copy) · [Source releases](https://github.com/Unlighted01/Kronos/releases) · [Developer handover](DEV_CONTEXT.md) · [Roadmap](ROADMAP.md#m4-f) · [Open issues](ISSUE_TRACKER.md)

## What you can play

Kronos is a Windows desktop RPG built in Godot 4.8. A party of up to four heroes gathers, builds and fights automatically. The player chooses equipment, paths, support partners, formation and expedition targets. The five combat classes are Paladin, Ranger, Mage, Assassin and Dragoon.

- **Town.** Build housing and services, recruit and train heroes, recover, craft and enhance gear. Equipment sets reward three and five matching pieces. Saved builds support comparisons and switching.
- **Expeditions.** Gather cargo, fight waves and face regional bosses across four regions of five stages each. Return with a survivor to bank cargo. A wipe halves carried materials and resources, rounded down individually.
- **Combat.** Paid signature casts charge follow-ups. Support pairs, substitute guards, status effects and enemy tactics influence survival. Hover over hero letters to inspect roles, links and charge progress. A warning identifies the move and targeted party slot.
- **After the campaign.** Hard rematches offer trophies and contracts. Wards consume resources for protection. Festival sponsorships unlock cosmetic themes and town trim. Royal unlocks at 50 sponsorships.
- **Desktop behavior.** The logical strip is 320 × 144. Compact sizes are 360 × 162, 400 × 180 and 440 × 198 before Windows scaling. Hiding to the tray preserves the live fight. Quitting and restarting uses a safe checkpoint. See [controls and profile recovery](README.md).

## Recent changes

| Tag | M4-F Steps 1 and 2 |
|---|---|
| **Fix** | Contract bonuses count ready combatants when the fight starts. Heroes who fall afterward retain credit. Failed settlement retries cannot pay twice. |
| **Fix** | Shadowstalker now shows its existing +8% attack speed modifier. The font displays comparison signs and parentheses. |
| **Improvement** | Equipment details reflect applied modifiers, accessory effects, rate caps and signatures. Combat values stayed the same. |
| **New developer tools** | Test runs record ready heroes, guard, gear rolls, upgrades, losses and interrupted boss tactics. Windows benchmarking covers frame pacing, saves, memory and tray behavior. |

[Latest results](M4-F_STEPS1-2_RESULTS.md) · Equipment at 1x (`verification-results/M4-F-Steps1-2/shadow1.png`, local only) · [Historical overview and full development log](PROJECT_SUMMARY_HISTORY.md)

## Milestones so far

| Milestone | Delivered | Evidence |
|---|---|---|
| M4-A | Save recovery, reliable settlement, suspension, critical projectile penetration and Windows stabilization | [Stabilization](M4-A_STEP6_RESULTS.md) |
| M4-A.5 | Damage calculations, mana, speed, critical hits, statuses, equipment and enemy balance | [Combat verification](M4-A.5_STEP8_RESULTS.md) |
| M4-B | Campaign access, difficulty, rewards, economy and alternative frontlines | [Campaign results](M4-B_STEP7_RESULTS.md) |
| M4-C | Class abilities, passives, elements, enemy tactics, boss phases and equipment synergies | [Combat systems](M4-C_STEPS7-8_RESULTS.md) |
| M4-D | Expedition prep, contracts, trophies, specialization, build presets and party support | [Progression](M4-D_STEPS7-8_RESULTS.md) |
| M4-E | Packed hero art, Dragoon, formation tactics, festivals, low-health guard protection and warning visibility | [Dragoon](M4-E_STEPS1-2_RESULTS.md) · [Final checks](M4-E_STEPS7-8_RESULTS.md) |
| M4-F | Steps 1 and 2 complete. Steps 3 through 8 remain planned. | [Review](M4-F_REVIEW.md) · [Current plan](ROADMAP.md#m4-f) |

## What the latest tests tell us

The last release passed 10,711 checks across 17 suites. The three gameplay traces matched. All 194 historical formation cases reproduced within the expanded comparisons. Eight scripted routes completed 534 battles including 244 hard wins. These runs share seeds and controls. They do not establish player difficulty or spending preferences.

- **Formation.** Dragoon +3 won 46 of 48. A ward or +4 cleared all 48 without deaths. Mage guarding the ranged trio avoided the 11 deaths seen with Ranger on the same seeds. Mixed Mage parties still took casualties.
- **Boss timing.** In the final 20 hard fights of two long routes, Inferno resolved three times. The boss died during 15 warnings and before two more. Preserve burst kills when testing a future optional challenge.
- **Economy.** Gold shortages prevented seven of 48 planned ward purchases after other town spending. Voluntary purchases after Royal remain untested.
- **Performance.** The M4-E control averaged about 30 FPS in town and sustained boss combat. Inventory averaged 27.5–28.3 FPS under mixed system load. Repeat quiet profiling before attributing slow frames to a specific system. Human warning recognition remains open.

## Where to continue

Start with the [developer handover](DEV_CONTEXT.md) and [M4-F roadmap](ROADMAP.md#m4-f). Steps 3 and 4 should turn fight outcomes into optional feedback without interrupting automatic play. Preserve the current hard encounter as the comparison baseline. The [issue tracker](ISSUE_TRACKER.md) records pending decisions and playtests.
