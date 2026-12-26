# M4-A Step 6 · Windows verification and handback

**Decision — M4-A passed.** The player confirmed successful Windows tray restores during both farming and combat on the three-preset build. The prior local package is preserved under `release/pre-M4-A-7ccf913b`. The promoted EXE, PCK and ZIP matched the compact candidate by SHA-256. No external publication.

## Current candidate · M4-A-Step6-Compact

Run Kronos (`release/M4-A-Step6-Compact/kronos-rpg/Kronos.exe`, local only). Settings and tray offer three preset labels only. The window uses the original aspect ratio and retains the same logical controls. Windows desktop scaling may enlarge the captured sizes.

| Preset | Compact | Settings | Expanded |
|---|---|---|---|
| 1× | 360×162 | 360×270 | 360×324 |
| 2× | 400×180 | 400×300 | 400×360 |
| 3× | 440×198 | 440×330 | 440×396 |

Fresh profiles start at 1×. Main migrates the preview flag to 2× and removes it. Older presets stay selected. DesktopShell maps the preset to a window size. RpgHud shows the original three buttons. Verification covers placement, settings, persisted choices, native tray callbacks and expanded sizes. Physical notification-area interaction was confirmed by the player.

Initial Gameplay 114/117 still expected old expanded dimensions (3ea9ac5eacac475fbaed416f713bc908). Updated those expectations and removed outdated tray dimensions. Final suite 1,101/1,101, 20 matching Gameplay runs and the same five balance results as below. All three tray presets and both native suspension cycles passed. Archive entries matched the export. EXE hash unchanged. PCK SHA-256 `8200154EBAAB1ECEDC45DD83080DCE596BEC5EFE52B15AD851DDDACAE1DDD537`. ZIP SHA-256 `18F12562ADA75229A5A142CC8217D5A77BEA257C2F60C5843C842D31395EB549`.

## Superseded preview · M4-A-Step6-Scale

The resized build (`release/M4-A-Step6-Scale/kronos-rpg/Kronos.exe`, local only) supersedes the initial candidate below. Physical tray verification remains pending. Main, DesktopShell, RpgHud and StateFormat support **1.5×**. New profiles start at this size. Existing profiles retain their chosen preset. The optional v10 scale_150 boolean leaves a compatible 1× fallback for older builds. Integer presets remain available for even pixel widths.

The 480×216 compact view captured at 600×270 with desktop scaling. Settings rendered at 480×360 internally. The Settings handler, drop-up anchoring, expanded 480×432 layout, restart and tray menu callback passed. Native mouse automation could not activate the Settings button reliably. The Windows harness captured Settings directly from the game and passed both tray cycles using the extracted PCK. Separate packaged launches retained a synthetic legacy 2× choice and the new preference.

All 1,101 checks passed including 296 suspension and layout checks. Gameplay passed 117/117 on 20 consecutive matching runs. All five seed outcomes matched the table below. Both extracted files matched. EXE hash unchanged. PCK SHA-256 `EA286885D98603E40C6AFAE04BBE1B7E2747BDECB64EAABE6A9C014ACEF7B92D`. ZIP SHA-256 `B1AC0777586452126BB9186E9ACEC765615AB6A9C664B9D4F9F0EEC5E03357AD`.

## Initial candidate

Godot 4.8 stable, Windows ANGLE D3D11, RTX 4050 Laptop GPU. Started at revision `195c7bd721a4d28dfdcaf9dbe900f8f78fa9b30b` with 88 existing working tree entries. Use the hashes to identify this local build. The prior release remains in place.

| M4-A-Step6 file | SHA-256 |
|---|---|
| Kronos-RPG-Windows.zip | `6DF11DCF02269D47EC19B2CA48E5E3833212CE9155F4B0536B37FE06D38BB45B` |
| Kronos.exe | `582330ED96D4981BC408E6DB5CF2C46033C5E46C43254F229A6AB1EE1711F9EB` |
| Kronos.pck | `7E87FCE8EAB5BC64E233EA7766EBD34325322313B665580E55A6413ECD04C501` |

Both extracted files matched the export. No publication. Verification scripts are excluded from the export.

## Tickets and evidence

| Ticket | Principal files | Reproduction and outcome |
|---|---|---|
| [K-001](M4-A_K001_RESULTS.md) | RpgGameplayTests.gd, run_tests.py | Unseeded stalls and unsafe shop access. All 20 fresh runs matched at seed 20261218. The empty-stock injection returned one diagnostic at 90/91 and the intentional stall hit the four-second watchdog. Both failed as intended. |
| [K-006, K-016](M4-A_STEP2_RESULTS.md) | SaveRepository.gd, StateFormat.gd, ProfileLease.gd, Main.gd | Malformed saves and contested profiles previously risked replacement. Profile Recovery passed 56/56. |
| [K-005](M4-A_STEP3_RESULTS.md) | RpgState.gd, WorldStrip.gd, RpgView.gd, Main.gd | Reproduce with wipe, repeated return or failed settlement. Authoritative outcome and retry passed 78/78. |
| [K-002, K-009](M4-A_STEP4_RESULTS.md) | Main.gd, TraySnapshot.gd, WorldStrip.gd, SaveRepository.gd, RpgState.gd | Hiding previously lost encounters or reset gathering. Suspension and layout passed 290/290. |
| [K-008](M4-A_STEP5_RESULTS.md) | CombatResolver.gd, WorldStrip.gd, RpgState.gd | Mage basic and Ranger skill lost critical penetration on impact. All 314 projectile checks passed. |
| Step 6 save feedback | desktop/DesktopShell.gd, verification/RpgSuspensionTests.gd, verification/run_tests.py | A failed write squeezed the fixed-height stage and clipped the Save and Quit row. A non-interactive label now overlays the strip below the HUD. Seven new checks cover both menu directions at three heights and dismissal. |
| Step 6 native checks | verification/WindowsTraySmoke.gd | Windows-only external harness loads the main scene, emits the close request, then the tray press for farm and Show Kronos menu signal for combat. It verifies hidden and restored native window state, paused rendering, cache release, game data, ticks, enemy count, remaining farm time and subsequent simulation progress. |

## Windows observations

- Original extracted build under `%TEMP%\kronos-test-7884d5375c5b469a82b220b950907800` reproduced clipping. In an isolated profile, create a directory named `state.staging.json` after boot and press Save. Rename only that fixture directory before retrying.
- Corrected EXE under `%TEMP%\kronos-test-e1b7ea19967b4517971eab8a7efc165a` showed the full warning and intact controls at 1×, 2× and 3×. Observed Settings at 400×300, 800×600 and 1200×900 captured pixels. Compact and expanded captures were 400×180 and 400×360 at 1×. The primary file hash stayed unchanged through failure. Autosave cleared the warning after repair. Manual Save succeeded, Ctrl+Q released the lock and reopening retained the Scene backdrop. R opened the expedition panel. The automation tool intermittently returned “foreground window did not report a process id” during mouse input. No Windows shell taskbar was listed.
- The release EXE did not run the external script. Its bounded launch ended without a test result. Godot console with the exact extracted PCK produced `WINDOWS_TRAY_FAILURES 0` on Windows. Logs in the corrected directory include desktop.log, reopen.log, tray.log and tray-pack.log. The harness drove native signals, bypassing mouse input to the notification icon.
- Manual reproduction on the extracted EXE with a fresh isolated profile — depart Stage 1, hide during gathering, wait, restore via the Windows icon, and verify the timer continues. Start combat, hide with enemies active, then restore via Show Kronos. Verify the fight resumes without a reset, missing enemies or duplicate settlement. Quit cleanly. Repeat the gate if runtime code changes.

## Test results and recovery

All edited scripts passed syntax checks. Core 240, Profile Recovery 56, Settlement 78, Suspension 290, Projectile 314 and Gameplay 117 total 1,095/1,095. All 20 Gameplay repetitions passed 117/117 with matching traces. There were no unexpected suite failures. Run `python verification/run_tests.py --godot <console-exe> --repeat 20` in kronos-game.

| Seed | Outcome | Kills | Hero deaths | Peak mob HP loss | Invariant violations |
|---|---|---|---|---|---|
| 1 | Victory | 13 | 0 | 45 | None |
| 2 | Victory | 13 | 0 | 52 | None |
| 3 | Victory | 13 | 1 | 45 | None |
| 4 | Victory | 13 | 0 | 48 | None |
| 5 | Victory | 13 | 0 | 52 | None |

Schema remains v10. The optional encounter ID defaults to zero. Keep the v9 rollback copy when migrating. Primary, previous and pending saves are checked in order. Unknown newer saves or uncertain ownership require read-only handling. Follow [profile recovery](README.md#profile-recovery-on-windows). Retry pending rewards with R in the running session. Restart keeps committed progress and discards transient combat. For rollback close all instances, preserve the entire profile and launch the retained build with a separate pre-upgrade copy. Never share a live profile between versions.

## Temporary logs

Use `%TEMP%\kronos-test-<id>.log` and the matching .console for runner logs.

- Empty stock f2b0cdd41a4147cb804778d31be295a3
- Watchdog 97bd5c33cb0a4d2e9d600fee66e0e82e
- Initial layout suite 752b1245374449e9a387e12caa0d9947
- Core 20261218 · dd459a540c024034b7c2e065fda013f7
- ProfileRecovery 20261218 · ef428a1b378f47e6b3f5c817a1892b5a
- Settlement 20261218 · aadb6bef473a4a5c90e517941fb6dc5d
- Suspension 20261218 · de3f1774d7f14f95a4bc3c7fc6b7e062
- Projectile 20261218 · aacc9114d96f4f02b871993bc94c1607
- Gameplay 20261218 · 495d0729021b40e2a45290e1640ea70f
- Gameplay 20261218 · d7c614e98512496cac4fe8445c2900e9
- Gameplay 20261218 · 3f8b1d0ab34c4a29a112d6797a4ac068
- Gameplay 20261218 · 8a4e3127938542e49a644f1c6acdc4e6
- Gameplay 20261218 · e26a3e1c13a745819974b5621e90c6a9
- Gameplay 20261218 · 3b9561bd50e44482bbdd7d82691e207e
- Gameplay 20261218 · cab47448473d4bd1ba7420430353f685
- Gameplay 20261218 · a3313a01d4cf4640be092bda920ff525
- Gameplay 20261218 · 3cbf18241351403388974f2d65512bb7
- Gameplay 20261218 · 48f8f0ece5934e3dad8ed8f905ea67c6
- Gameplay 20261218 · f6e6c3165e2b49c399051b77fd3e99f6
- Gameplay 20261218 · 8a0aa660e5eb47da91c1c47a9820f9cd
- Gameplay 20261218 · bc2e45e4cef842b094aea5c916715ead
- Gameplay 20261218 · 392574348c2e41e3845f4407465f3c32
- Gameplay 20261218 · 8460df7e097c4aaf851f0472aba07ac0
- Gameplay 20261218 · 6eb729330a2e485283295fe7aa18c970
- Gameplay 20261218 · 7cbcb20baf0b46b5957f556fb0b9849d
- Gameplay 20261218 · 7b59e987ba8749f1885041a391b7bf1f
- Gameplay 20261218 · df64279cc6094dd3a2a8af101e665f6a
- Gameplay 20261218 · 81e3280023a2447cb56786972bcdb568
- Gameplay 1 · f519e6a5098d45e1851a51087ddba9a8
- Gameplay 2 · b51baa8807d844acb914ce6f6f8d410b
- Gameplay 3 · 28116266a6234d97a71f5854c0a2a855
- Gameplay 4 · 5545ab7930384d88a35982aad2367286
- Gameplay 5 · be2c9f5fbe0b41f6bbae070c4dd2d38a


## Medium-size verification logs

- Windows game 7219a98ce21941bf99cccc46ac395e48
- Windows harness profile and Settings image 88097705202d449ab3aed6a0900b3d59
- Legacy and medium profiles 3918c0205a514bd3808c2bf0e3f22316
- Core 20261218 · 143e4124d5ba4ae7ae4b19f0bdab75f1
- ProfileRecovery 20261218 · 59fc4e58849f444baf89f5c7753ce154
- Settlement 20261218 · 51f7168664844cc8a5961198bdf5d87b
- Suspension 20261218 · a0104ec95c1c4391ba77ba66a36a5822
- Projectile 20261218 · cef49be0e27c4cf08dade94770d7021a
- Gameplay 20261218 · d2522161c06b4b5badc7c4c1b054026e
- Gameplay 20261218 · 8003c29618854d0c82e70409084df346
- Gameplay 20261218 · ca994b93aa3a42e8b99a635096a902a4
- Gameplay 20261218 · 93516a5b30754bec97a7f024309ab661
- Gameplay 20261218 · 75b98dc4cc4d4bdd96c9348ae37e018f
- Gameplay 20261218 · ec57baeaa2124a159962b98589694613
- Gameplay 20261218 · 53ad7a0808574e618a078fcc3b18d023
- Gameplay 20261218 · 81348302f1204893bbbb3c1c2e898eaf
- Gameplay 20261218 · 56ee8e1136d64c24b9c5395ce855f000
- Gameplay 20261218 · 6881c6a5ba0143a6aaea791e72777dc6
- Gameplay 20261218 · 40e5b024d1534820be3d106f43a160dd
- Gameplay 20261218 · 317b2ba2bb934821982e9319d800f364
- Gameplay 20261218 · b4c9040f203e4ee9b0b972bc4f46ebd8
- Gameplay 20261218 · c7235b1c292545b38053cb70f2a398e1
- Gameplay 20261218 · 1fb7cb4208084742a9d02a3c90a3e0a6
- Gameplay 20261218 · 30b7c3f4c47d49aba9d7513cc20b308d
- Gameplay 20261218 · dcd734ac542d4e98bcd4c173cd00de06
- Gameplay 20261218 · eeff63fcf04046cfbe163531dcb8d2f7
- Gameplay 20261218 · 3028e1ae01c24a3fa2860a9cad4b7d1f
- Gameplay 20261218 · 7a427b22641d4acd9b158da6ba32629c
- Gameplay 1 · c9a7a33ce4eb4fb098dafbc48aae6ee2
- Gameplay 2 · f9932473ad1d40928b7b8d5c7a3ade55
- Gameplay 3 · 4202e5040ef84ef8b68ca373dc8d3ce8
- Gameplay 4 · a608e100e20441e89e97adcb7f453abc
- Gameplay 5 · d57c652cff27490cba87788855f36870


## Three-preset verification logs

- Native settings and tray 7f816e36125043fbbb2cd02cc0071806
- Profile compatibility 44a33fc4e5834dabaf9708d14218ea9d
- Core 20261218 · 796aed0fae24448fac98fb98507180ce
- ProfileRecovery 20261218 · 5f3786dfdbf6460aa5e2da89589ae2c8
- Settlement 20261218 · 9e444cdbdb754bc988ae4935b3cd9b2f
- Suspension 20261218 · 8c20da60bbb64cbdb9d7d6b3c0601506
- Projectile 20261218 · 4ed2ef68ea554a5fa8a1cc8d2a558451
- Gameplay 20261218 · b2785ea1b7da47d5b602c2717572c70e
- Gameplay 20261218 · 522e441ee0834cddafe42084af803b40
- Gameplay 20261218 · db9fb9c302604a5d9b245b729fdb573d
- Gameplay 20261218 · 46d9a5f1bd03436ea20983f0747671f1
- Gameplay 20261218 · dfc48b1f81404509b8dad55219c528d9
- Gameplay 20261218 · e301060262724badabda9b79487c463a
- Gameplay 20261218 · a8f420c7c4e94f5bbd33edded3e3de7d
- Gameplay 20261218 · 9a0e36c38d1f4af8bebb8165bfb6b36f
- Gameplay 20261218 · d26233d40ff14b79867317564fc0a684
- Gameplay 20261218 · 9b40b92d734d4131b5392edec41aa757
- Gameplay 20261218 · 4665447d98fb48febb0858fc747f103b
- Gameplay 20261218 · 5d7473bc2e064682abb86db2f1b3d41b
- Gameplay 20261218 · 9bb0e481a7404e5e99ac5064125a1b69
- Gameplay 20261218 · 08f7f6fafba84075810e29ca285b56f8
- Gameplay 20261218 · 450a286b19b5469cb675da147ebdafe4
- Gameplay 20261218 · 762096f1f7f148c595d12b13077a9ec4
- Gameplay 20261218 · df8a0ec4dc5746cda9ac9d20564483ac
- Gameplay 20261218 · 4d45618895e349ae9d6b47ceb3e8b097
- Gameplay 20261218 · 7bf12db24ce645c982fe82da10b73b0c
- Gameplay 20261218 · 0611b98d22f447d7b840d24e5d05f1bc
- Gameplay 1 · bf7ed53cd42241d787b89548dc05a6ac
- Gameplay 2 · 6cd46ea431c841439c4b73b83a25919f
- Gameplay 3 · a6d9a73e49f04006a84e47a6605df09c
- Gameplay 4 · 136151396dec4d999f039a1e5c5c7836
- Gameplay 5 · 9b0296ab655d49c8850b59e7dca39ddb
