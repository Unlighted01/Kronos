# M4-A Step 4 · Expedition suspension and restoration

K-002 and K-009 · Godot 4.8 stable · Windows candidate only

## Findings and changes

The initial reproduction passed 2 of 5 checks. Freeing the view lost the 32-second gathering countdown and a short raid. At 30 seconds, offline recovery also changed expedition state.

- Main keeps the RPG state, combat RNG and pending transactions. TraySnapshot captures plain values, reconnecting heroes by character ID and enemies by spawn serial. WorldStrip reattaches enemies without replaying spawn events.
- Hidden saves and quit retain the hide timestamp. Town applies offline progress once, capped at eight hours. Expeditions and portal transitions pause until restored.
- On restart, SaveRepository preserves pending defeat for normal evacuation. Survivors pause in exploration with **R** for a fresh fight or **Return** to leave. The [player guide](README.md#expedition-suspension-and-restart-step-4-candidate) lists what is discarded. Save schema v10 is unchanged. A failed reward write still needs a successful retry before exit.
- Keep the snapshot field lists current when adding simulation state. No tuning, art or projectile damage changes were made.

## Verification

All six changed GDScript files passed headless syntax checks. The final isolated run passed **774/774**. Run `python verification/run_tests.py --godot <Godot-console-path> --repeat 20` from kronos-game to run all suites and repeat Gameplay.

| Suite | Result |
|---|---|
| Core | 240/240 |
| Profile Recovery | 56/56 |
| Settlement | 78/78 |
| Suspension | 283/283 twice on fresh profiles |
| Gameplay | 117/117 in 20 consecutive runs with identical traces at seed 20261218, then 117/117 on the final suite run |
| Balance | Seeds 1–5 each passed 6/6 with victory, 13 kills and no one-shots. One hero fell on seed 3. |

The controlled clock covered 5, 29, 30 and 300 seconds for town construction and care, gathering with a depleted oak, waves and elites, a sealed outbreak boss, in-flight damage, both portal directions and final defeat. The suite ran 31 complete hide/restore cycles, checking the released scene and texture, empty cache, 4 FPS, paused physics and rendering, one restored presentation and signal count. A ten-hour interval tested the cap.

A reconstructed scene matched the original after 150 combat ticks. After a 300-second hide the restored game matched the continuing control for another 150 ticks, including RNG and RPG data. A failed write left the disk copy unchanged and the pending kill retried once. The quit handler ran with only tree exit intercepted. Reopening covered town, gathering, combat, outbreak, defeat and victory. During test development the town setup needed its Smithy prerequisite and JSON loot quantities needed numeric comparison by item.

## Packaged checks and limits

Two separate headless Windows profiles each reopened twice. A defeated party received 2 wood, 1 stone and 1 fang once from 5, 3 and 3, with encounter 50 advancing to 51. Survivors kept encounter 50, two banked clears, all carried items, 20 HP and 10 MP per hero and a spent gauge. Both released the profile lock. The native tray menu, visible checkpoint text and desktop rendering still need the Step 6 Windows smoke test.

Both archive entries matched their exported files. ZIP SHA-256 `909A671C3601A55A2B21A34EDE3E79227885777F4CB62BF549958266A3308A80`. The candidate is in `release/M4-A-Step4/`. Earlier builds remain intact. To roll back, close Kronos and use Step 3 with a copy of the pre-Step 4 profile.

## Temporary evidence

Logs follow `%TEMP%\kronos-test-<id>.log`. Packaged logs are inside the corresponding directories.

- Core 48a360e27ed04ed8af5f83bc98118571
- Profile Recovery b9fc523cdba943d4b07b87fed08f8c03
- Settlement f7d6e40b072d4038a5612610db6ef20c
- Suspension a26e02d4a5ae47b7a0da555ec2eb7a29, 1a43ce31e4014430b389523008e5cb7e
- Gameplay 7edaeece22344fcba119b7f5f0ffa922
- Packaged cdd7a85193b541a7a795a969c341b536, 5934ed43ad804489aacab90f7aa6deb5
- Gameplay repetitions 37bbe6646dda40d88b296073af0c0516, 22ca86e5b5314fb29bd643a638c38e63, 6b97845629ce47b79d1d4c7307babda0, e46030a24a1e425b8b4fc154f5ab7b9a, 0fb431785886486e9eaf62dab0823d50, 3105b7ef8e8f4fc584ed87107fd78414, 3572c753df5e434d8e08131383f0b0eb, 20ef500fd2e0430aa729d3c88ed9efeb, 79fe28ed70684855a5f5363c242e6912, 10afcccdcbad4029b711ecc1781133b7, 514cdfaf9a37421db31a26fa587c148b, e6d61c3665794e70a431b70ef03f751e, 95fd9550dfa84c868a6193b3118c8713, d68f8be7729b4415bd7b1aae35ec5d5b, 29dc79d9dec2480ea8956abe0cf34a5b, 015e492d56f74b99ada6d195fff2d732, 0964fc19889940478d19b0fbf8707cfa, 1f1df3f756ef43798551e149ba5aaff7, e404ad3e275d45afae54fbb555a69974, 8137d378ea4f4f679f8a22fcfbcde451
