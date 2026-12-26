# M4-C Steps 5–6 — Enemy abilities, elites and bosses

Windows ZIP (`release/M4-C-Steps5-6-verified/Kronos-RPG-Windows.zip`, local only) · Step 4 rollback (`release/M4-C-Step4-verified/Kronos-RPG-Windows.zip`, local only) · [Issue tracker](ISSUE_TRACKER.md)

## Step 5

**FIX C5-01** — Blood Fiends now select the farthest living, able hero within 175 pixels. Previously an unreachable hero could block a legal shot. Downed heroes are excluded from target searches.

**NEW C5-02** — Goblin melee finishers mark a survivor for 5% increased damage taken for two seconds. Orcs retain their third-hit weaken, Blood Fiends retain ranged attacks and demons retain their fire abilities.

**NEW C5-03** — Each elite has one signature tactic. The elite name appears at spawn. The target gets a 0.8-second warning once in range. These tactics use the existing attack and status systems without changing health, rewards or art.

| Elite | Target | Effect |
|---|---|---|
| Goblin Scout | Rear | Mark for 6% more damage taken for 3s |
| Orc Banner | Front | Brace the orc and living allies within 90 px for 8% less direct damage for 3s |
| Blood Fiend Hex | Rear | Weaken outgoing damage by 12% for 3s |
| Demon Sunder | Front | Remove 35% of current shield, rounded up. No HP spillover |

**IMPROVEMENT C5-04** — Enemy Brace applies to direct melee and projectile impacts. It leaves periodic damage untouched. Overlapping Brace uses the existing strongest effect rule. Shield loss never converts to health damage. Avoid assuming every Sunder changed a shield when reading the telemetry.

## Step 6

**NEW C6-01** — Every regional boss can use two one-time actions. Each locks a hero within 175 px for 1.2 seconds and warns above the selected hero. Front selection favors the Paladin or substitute guard. Rear means farthest in range. If the target falls or leaves range, the action is spent without redirecting. Killing the boss cancels the warning. The second phase waits for a two-second recovery even if one hit crosses both thresholds. Ordinary attacks retain their timing.

| Boss | At or below 70% HP | At or below 35% HP |
|---|---|---|
| Goblin King | Hunt marks the rear hero for 10% for 3s | Ambush slows the rear hero by 18% for 3s |
| Orc Warlord | Rally gives nearby allies 12% Brace for 3s | Crush strips 12 armor from the front for 4s |
| Blood Overlord | Curse weakens the rear hero by 18% for 3s | Drain halves the rear shield and slows by 15% for 3s |
| Demon Overlord | Break halves the front shield and strips 12 magic resistance for 4s | Inferno burns the rear hero for 3s using 12% of attack, minimum 2 per tick |

**IMPROVEMENT C6-02** — Phase, remaining delay and target ID survive tray suspension independently from the regular attack. Small window (`verification-results/M4-C-Steps5-6/meter1.png`, local only) · Large window (`verification-results/M4-C-Steps5-6/meter3.png`, local only)

## Combined verification

- Godot 4.8 syntax checks, 81 focused tactics checks and 7,644 checks in total across 17 suites. Gameplay ran three times with matching traces. Verification log (`verification-results/M4-C-Steps5-6/verification.log`, local only)
- All 12 randomized profiles finished the story and six hard rematches. There were 408 wins in 409 encounters, including 72 wins in 73 hard rematches. The mixed party on seed 361684 wiped once and recovered. All 12 tactics resolved during the sample. Ambush was least frequent with eight resolutions. Campaigns (`verification-results/M4-C-Steps5-6/campaigns.csv`, local only) · Economy ledger (`verification-results/M4-C-Steps5-6/ledger.csv`, local only)
- Two seed-1 marathons with disk reloads each won all 32 postgame fights with no hero deaths. Gold rose from 3,158 to 50,389 without wards and to 20,389 with 20 wards. Stone ended at 894 and 494 respectively.
- The extracted EXE launched twice on an isolated copy of a Step 4 profile. Character records and progression matched. Only 240 offline gold was added. Godot loaded the extracted PCK for three farm and three combat tray cycles. A staged Demon Overlord warning survived suspension with the same target and timer. Screenshots were inspected. No manual campaign playthrough was performed.
- ZIP SHA-256 `A032414B4FE6ACAE54748808396A8D3C21B97D0B542A61BEA9981DDDA83AAFE8`

### Controlled hard fights

144 matched encounters (`verification-results/M4-C-Steps5-6/frontline.csv`, local only) used the Step 4 lineup, seed, difficulty and level 26 advanced gear with +5 upgrades, no potions and no ward. All 45 normal fights cleared in both builds. Mana and follow-up totals reconciled.

| Party | Step 4 wins | Current wins | Hero deaths before → after |
|---|---:|---:|---:|
| Standard Paladin | 9/9 | 9/9 | 1 → 2 |
| Two Rangers, Mage, Assassin | 10/27 | 9/27 | 71 → 73 |
| Two Assassins, Ranger, Mage | 19/27 | 15/27 | 36 → 52 |
| Two Rangers, Mage | 9/9 | 8/9 | 6 → 8 |
| Three Rangers, Mage | 24/27 | 24/27 | 23 → 26 |
| Total | 71/99 | 65/99 | 137 → 161 |

**WEAK POINT** — Increased pressure affected double Assassin most. Four ranged heroes still cleared 24/27, and the mixed frontline won only 9/27. These are combined results. They cannot isolate one ability or establish population win rates. Prioritize a guard uptime and burst damage comparison before further damage increases.

**Workflow** — [Development context](DEV_CONTEXT.md), [roadmap](ROADMAP.md) and [tracked issues](ISSUE_TRACKER.md) are the compact handoff. Steps 7–8 have not started.
