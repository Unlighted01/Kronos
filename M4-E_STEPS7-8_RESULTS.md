# Kronos M4-E Steps 7 and 8

## Step 7 · Substitute guards and town progression

- **[NEW] Brace.** A living substitute guard at or below half HP takes 15% less direct damage after existing guard modifiers. The check uses HP before impact. Healing above half ends the benefit. There is no new timer, save field, roll, or bonus on damage ticks. The existing Paladin role and non-guards keep their rules.
- **[IMPROVEMENT] Town Festival.** Grove, Dawn, Frost and Royal add two-color banners at 15, 20, 30 and 50 sponsorships. Existing counts qualify immediately. Portal / Prep / Festival displays the next goal, remaining purchases and star pattern. Switching or turning off a theme stays free. Each sponsorship still requires one earned hard win and 2,000 gold. After Royal only the repeating pattern changes.
- **[FIX] Combat feedback.** A live warning now identifies both the move and one-based target slot in the lower left, with a red frame on the target's hero letter. The HUD prioritizes a boss, then the earliest warning of the same priority. It clears stale targets and returns to the stage readout. Hover cards stay inside the window. The formation screen explains the half-HP threshold.
- **[FIX] Verification.** Updated strict suite totals and added per-hero stat checks to the comparison. The initial mixed Mage and ranged Mage cases changed paths or gear. Both were retained as separate scenarios and rerun with matched settings. Only the matched rows support historical comparisons.

## Step 8 · Verification and decisions

Controlled trials (`verification-results/M4-E-Steps7-8/formation.csv`, local only) use hard Demon Wastes stage 5. Wins include fights with casualties. The first three seed blocks are 86110–86121, 83941–83952 and 91820–91831. Comparisons use the [Step 6 baseline](M4-E_STEPS5-6_RESULTS.md).

| Party and conditions | Result | Decision |
|---|---|---|
| Ranger guard, ranged trio +5 with Cast First | 36/36 with seven deaths. Seed 83944 went from wipe to victory with one death. | Viable in this sample. Retain the Mage alternative. |
| Mage guard, ranged trio +3 | 12/12 without deaths on 86110–86121, unchanged | Keep this lower-gear option. |
| Dragoon guard +3 | 34/36, still lost 83942 and 86113. Ward cleared both without deaths. | Keep the ward and gear recommendation. |
| Assassin guard +3 with Sentinel Dragoon | 12/12 with zero deaths, previously one death | No further Assassin bonus. |
| Mixed Mage guard +4 | Same paths on 86110–86121 gave nine deaths both times. Specializing Mage defensively instead yielded five. | On 91829 the defensive Mage party wiped. A ward cleared that seed without deaths. |
| Dragoon +4 | 24/24 and no deaths across 86110–86121 and 91820–91831 | Prefer this setup for reliability in the tested mixed party. |

Across 194 separate trials, 191 wins and three wipes. These include targeted ward retries. On 91820–91831 mixed Mage with the original paths won 12/12 with five deaths, compared with 11/12 and ten deaths with Mage specialized defensively. The benefit of switching specializations did not generalize.

### Replay

Run verification/FrontlineRoute.gd with --paired --builds --support and repeated --seed=N. Use --lancer for the mixed team or --trio for ranged. Add --lower for +3 or --middle for +4. Default is +5. Use --mage-guard or --assassin-guard for overrides. Use --lock-paths to keep the automatic guard's specialization when changing guards. Use --cast-first for the Ranger cases. Use --ward for the protected cases. The files holdMage4Matched and freshMFixed keep Sentinel on Dragoon. The rangedMatched file is +3 with Mage specialized. The ranged file tests +5 with paths locked.

Run EconomyRoute.gd with --fifty --marathon --invest --hard --trophies --contracts --builds --save-slot --support --disk --dragoon --stop25 --festival and --seed=1 or --seed=3. These routes keep the Paladin. Run compare.py (`verification-results/M4-E-Steps7-8/compare.py`, local only) and verification/economy_ledger.py on fest1 and fest3. Campaigns (`verification-results/M4-E-Steps7-8/campaigns.csv`, local only) · Ledger (`verification-results/M4-E-Steps7-8/ledger.csv`, local only)

Both campaigns cleared 93/93 battles including 50 hard wins, with zero deaths. The comparison verified the same actions, balances, combat outcomes and gear as Steps 5 and 6. Each route paid for three trims and 22 sponsorships, qualifying for Grove and Dawn. The 30 and 50 thresholds were tested separately.

### Release checks

- Godot 4.8 checked each edited script. Regression log (`verification-results/M4-E-Steps7-8/regression.txt`, local only) records 10,591 passing checks in 17 suites, counting gameplay once. All three gameplay traces matched.
- Packaged Windows test (`verification-results/M4-E-Steps7-8/windows.txt`, local only) passed all farming and combat tray cycles at 1x, 2x and 3x. The extracted EXE and PCK matched the candidate. Two launches on a cloned Step 6 save preserved the wallet, five character IDs, preferred guard and support pair. All seven themes and Off passed the staged UI checks.
- Boss warning (`verification-results/M4-E-Steps7-8/charges.png`, local only) · Hover (`verification-results/M4-E-Steps7-8/hover1.png`, local only) · Royal (`verification-results/M4-E-Steps7-8/festival7.png`, local only)
- Local ZIP (`release/Kronos-RPG-Windows.zip`, local only) SHA-256 `B80047F04DBCD3A87D371F43FE33B39492B4DA33E90518DC8711D5FB6042AE2F`. Rollback files remain under release/M4-E-Steps5-6-verified.

### Remaining questions

Test whether a player can name the threatened slot before impact during a crowded fight and whether they choose to sponsor after unlocking the last theme. Automated purchases cannot answer either question. Monitor casualties by gear and guard choice before adjusting mitigation again. See the [tracker](ISSUE_TRACKER.md).
