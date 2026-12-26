# Kronos roadmap

[Overview](PROJECT_SUMMARY.md) · [Developer handover](DEV_CONTEXT.md) · [Tracked risks](ISSUE_TRACKER.md) · [Historical plan](M4-A_STABILIZATION_PLAN.md)

| Milestone | State | Scope |
|---|---|---|
| M4-A | Complete | Saves, settlement, suspension and Windows stability |
| M4-A.5 | Complete | Combat calculations, mana, triggers, statuses, equipment and encounters |
| M4-B | Complete | Four-region progression, economy and party viability |
| M4-C 1–4 | Complete | Partial sets, ability architecture, class follow-ups and elemental interactions |
| M4-C 5–6 | Complete | Enemy abilities, elite variants and regional boss phases |
| M4-C 7–8 | Complete | Accessory synergies, equipment comparisons, guard balance, greater wards and integrated verification |
| M4-D 1–2 | Complete | Expedition preparation, guard balance, charge visibility and hard victory trophies |
| M4-D 3–4 | Complete | Repeatable contracts, formation bonuses, banked reward choices and trophy ranks |
| M4-D 5–6 | Complete | Class specialization, equipment presets and build comparisons |
| M4-D 7-8 | Complete | Party support, town recovery, campaign readiness, ranged trials and endgame spending |
| M4-E 1-2 | Complete | Packed hero frames, Dragoon training, equipment, combat and progression |
| M4-E 3-4 | Complete | Dragoon refinement, preferred guard, ranged tactics and spending comparison |
| M4-E 5-6 | Complete | Town festival, permanent trim, formation advice, Assassin targeting and hero hover details |
| M4-E 7-8 | Complete | Low-health brace, boss target warnings, four late themes and milestone verification |

## M4-F

**Steps 1 and 2 verified. Steps 3 and 4 are next.** [Current results](M4-F_STEPS1-2_RESULTS.md). [Review and evidence](M4-F_REVIEW.md) · [Open issues](ISSUE_TRACKER.md). The prior control is [M4-E Steps 7 and 8](M4-E_STEPS7-8_RESULTS.md). The goal is to make repeat expeditions reward informed party choices. Priority reflects player impact and risk. Step order also accounts for dependencies. Effort is relative.

| Step | Priority / effort | Work | Acceptance before moving on |
|---|---|---|---|
| 1 | Complete | **[NEW] Reliable comparisons.** Capture entry roster, actual guard, pair, paths, gear rolls, enhancements, ward, tactic outcomes and end-of-raid losses. Establish performance baseline. | Reproduce the M4-E controls. Reject an intentionally mismatched build. Record p95 frame time, hidden idle, memory and save time. No change to combat RNG or payout. |
| 2 | Complete | **[FIX] Contract eligibility and equipment text.** Test incapacitated starters. Use one eligibility rule for preview and settlement. Include the missing Shadowstalker speed modifier. | Correct bonus for a sidelined starter and an in-fight casualty. No duplicate award after retry or tray restore. All set details correspond to applied stats at 1x. |
| 3 | P1 / M | **[NEW] Last-fight recap.** First down, source, formation, potion and ward use, banked rewards and one relevant Prep shortcut. | Victory, retreat, wipe and failed-save retry produce one accurate recap after settlement. No automatic interruption or new save dependency. |
| 4 | P1 / M | **[IMPROVEMENT] Warning clarity and formation guidance.** Test C3-05 and the B7-06 / B7-08 gear and guard matrix. | Time target recognition at 1x–3x. Keep human sign-off pending if unavailable. Report wins, casualties, time and ward cost on matched seeds. No blanket buff. |
| 5 | P1 / M | **[NEW] One optional Wastes challenge.** Preview a backline threat and counterplay. Instrument warning and resolution separately. | Two distinct parties can clear it. Compare with current hard on identical seeds. Preserve earned burst kills, existing progression, suspension and reward rules. |
| 6 | P2 / M | **[IMPROVEMENT] Regional replay and builds.** If the challenge improves decisions, trial a second regional objective and suggest compatible saved builds. | Different objective changes a viable preparation choice. No locked stage access, lost banked claims, forced respec or extra currency. Stop expansion if the first challenge only adds time. |
| 7 | P2 / S | **[IMPROVEMENT] Voluntary endgame spending.** Compare four spending policies and test a star-pattern selector on an endgame profile. | Report resource surplus, ward affordability and post-Royal choices separately. Keep B7-07 open without voluntary player evidence. |
| 8 | Release gate / M | **[VERIFICATION] Integrated review.** Fix measured performance regressions, repeat full campaigns, check saves and rebuild the local Windows package. | All suites and three matching gameplay traces, archived seed comparisons, new campaigns, older save, Windows tray and package hashes pass. Document remaining human checks separately. |

### Paired workflow

- **1–2** establish trustworthy results and fix display and eligibility issues before adding features.
- **3–4** use the same recorded events for the recap, warning tests and preparation advice.
- **5–6** prototype one challenge first. Preserve the existing hard fight as a control.
- **7–8** assess the economy, resolve regressions and verify the milestone.

For each pair, reuse the latest verified baseline, check edited scripts and focused tests, then run one integrated regression and one local release. Retain the previous package. Use seeds 83941–83952, 86110–86121 and 91820–91831 plus a fresh block. Keep focused retries separate. Run the two carried-wallet controls and at least two fresh seeds for each changed campaign policy. Include a Paladin-free party, a missing starter and a player who saves gold. Keep the three short documents current. No external publishing.
