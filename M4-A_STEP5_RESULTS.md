# M4-A Step 5 · Critical projectile penetration

K-008 · Godot 4.8 stable · Windows candidate

## Scope

Starting revision `195c7bd721a4d28dfdcaf9dbe900f8f78fa9b30b` had 45 modified and 39 untracked entries, including earlier stabilization work. Changes were made on top of that working tree.

| File | Step 5 change |
|---|---|
| [CombatResolver.gd](kronos-game/rpg/CombatResolver.gd) | Share mitigation between immediate hits and completed launch rolls. The impact function accepts no RNG. |
| [RpgState.gd](kronos-game/rpg/RpgState.gd) | Pass the rolled critical multiplier and probability through for diagnostics. |
| [WorldStrip.gd](kronos-game/rpg/WorldStrip.gd) | Preserve the roll on basic projectiles and Piercing Rain. Resolve current defense, shred, mark and target health at impact. |
| [RpgProjectileTests.gd](kronos-game/verification/RpgProjectileTests.gd) and [runner](kronos-game/verification/run_tests.py) | Add an isolated regression suite and require its complete result. |

No balance constants, trajectories, collision behavior, visuals or save fields changed. Critical projectiles can deal more damage against defended enemies.

## Reproduction and result

The original test passed 12/14. Launch against zero defense, then change the target to 120 defense and apply 20 shred before impact. The Mage basic hit dealt 8 instead of 9 and the Ranger skill dealt 11 instead of 12. The basic Ranger result rounded identically either way. The same test passed 14/14 after the fix.

The expanded suite passed 314/314 twice. It covers 96 direct and delayed comparisons across physical and magical attacks, ordinary and critical rolls, 0/100/400 defense, 0/45% penetration, 0/20 shred and Sunder Edge off/on. With 100 attack, coefficient 1.25, critical multiplier 1.75 and 100 defense without shred or Sunder Edge, the expected results are below.

| Base penetration | Critical | Effective defense | Final damage |
|---|---|---|---|
| 0% | No | 100 | 63 |
| 0% | Yes | 90 | 115 |
| 45% | Yes | 50 | 146 |

Six runtime cases cover ordinary and critical Ranger, Mage and Piercing Rain attacks. The fixture places a selected projectile on the target, isolating impact from flight. It checks the Ranger skill's 25 additional penetration points, final HP, unchanged RNG and unchanged critical streak at impact. The other arrows are excluded from this single-hit check.

## Verification

All four edited GDScript files passed syntax checks. Run `python verification/run_tests.py --godot <Godot-console-path> --repeat 20` from kronos-game. Core 240/240, Profile Recovery 56/56, Settlement 78/78, Suspension 283/283, Projectile 314/314 and Gameplay 117/117 total 1,088 checks for one pass. All 20 Gameplay repetitions passed with identical traces at seed 20261218.

Seeds 1–5 passed 6/6 each with 13 kills, victory and no one-shots. Seed 3 had one hero death. Peak individual mob HP losses were 45, 52, 45, 48 and 52 respectively. Seed 2 previously recorded 44 on Step 4. These smoke tests do not establish overall balance.

Both extracted ZIP entries matched the export by SHA-256. The extracted EXE opened and reopened an isolated v10 profile headlessly, released its lock and logged no errors. Native Windows interaction remains pending Step 6. Roll back using the retained Step 4 build and a copied profile. No publication or migration.

ZIP SHA-256 `6E6172AAD3FD8728ECE9DAF2E9CE694E8DBBCBDBE846AB00C9A0D70087CCDA15` in `release/M4-A-Step5/`.

## Temporary evidence

Logs use `%TEMP%\kronos-test-<id>.log`. Packaged logs are in the named directory.

- Reproduction d6105d8c6b7f4644927826dbfb574d2b
- Fixed 5a804625e66d48aea9754ce61f4fb119
- Expanded 55e720ab33c84ac584189e5715d073b9
- Packaged 5b1717a248c444aa9858ee2f3562f61c
- Core 20261218 · 14ec27337e7e4bfbb49180089f443392
- ProfileRecovery 20261218 · cab528a862b6499e801949207a54c92e
- Settlement 20261218 · 403e7cafa2714068b7da5940b3b2e1c6
- Suspension 20261218 · 2afefc95444247109ad5a352d94d8ced
- Projectile 20261218 · ed1f299005014a96aa9cb56a19658c91
- Gameplay 20261218 · c4d39bfefe70418abeb7ee745947477d
- Gameplay 20261218 · 82f5036da93d4b1a8addc487e6e3067e
- Gameplay 20261218 · c66518dedbb745a9bba666a170731e57
- Gameplay 20261218 · 1b5fa1989da5412cb3829ed73b56f215
- Gameplay 20261218 · 9f73266365ef46f988cc13c45f61bd5e
- Gameplay 20261218 · 67c1309319f0494c9fee153dd808e9fc
- Gameplay 20261218 · 179f14fdea0c4057bdd52d8df92bf7e5
- Gameplay 20261218 · ecdc4db0d30c44aa847abd351b9b53b5
- Gameplay 20261218 · 74e6665c62a8487dab8bd9c69934f635
- Gameplay 20261218 · 425f943767d24ae9803f500b9def0d85
- Gameplay 20261218 · 5faf041121b44588b3c7475ccfc63585
- Gameplay 20261218 · 346ae925dc1644469e76f827debe11eb
- Gameplay 20261218 · 83c9720b0b6f41abbfc5d4bc2a73dd0b
- Gameplay 20261218 · 485ee5f301124e23acbf6225fbc05701
- Gameplay 20261218 · eb5a3276adbd46a197fdfd3f87406cd6
- Gameplay 20261218 · 7602ceae8f7f45b2befa0e3622e6115e
- Gameplay 20261218 · b5e39f395793485c9c50d514c4894067
- Gameplay 20261218 · 63f200af1d9144ccbad3fc1ee94ea303
- Gameplay 20261218 · f4f88d4eeca34f0c806d38e516a1a0eb
- Gameplay 20261218 · b3f2ed6908d74911bd51803eeeff94ab
- Gameplay 1 · 0c39dd9bca0b4a3c83030759eaf234f4
- Gameplay 2 · a06ed970f68547f5abe7f0bf169820a4
- Gameplay 3 · 6baba1b8fdea410ba0325954613f7da9
- Gameplay 4 · f36fe7fc297c43128864780614507709
- Gameplay 5 · 8f63492625424ac09cbca081a4dbe416
