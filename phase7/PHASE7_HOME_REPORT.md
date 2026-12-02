# Phase 7A — woodland Home visual benchmark

Built and reference-verified 2026-12-02 using official Godot 4.7.2 Windows x86_64 release. This is the requested single-room visual benchmark for review before extending the look or implementing the rest of Phase 7. No commit, push or publication was made; previous phase players remain available.

## Visual direction and controls

Home is an open miniature woodland arrangement on the desktop: a warm root doorway with painted acorn lantern, terracotta ferns, woven pet bed, wooden bowl and cloth ball. The Shiba and its clothes retain the storybook gouache identity. **No ramps, raised platforms, rendered floor strip or floating terrain.** Both playable rooms use only an invisible ground and outer safety boundaries, with every route waypoint at y=170. Collision geometry was removed, not merely hidden. Existing elevated saved positions fall safely onto the new ground. Historical graybox verification remains separate from the production care/exploration view.

The 320×144 transparent native window is retained, including saved position and accessibility scale. Two small cream buttons replace the text toolbar: the dotted grip moves the window; the satchel opens the menu (also F1). A contextual home icon and destination label appear when needed. Icons use authored geometric linework, keyboard focus and accessibility names. Home's idle label/paper strip is absent, leaving open desktop space.

The 420×320 menu uses warm paper, brown ink, a moss-green Serve action and separate Care/Wardrobe tabs. Room selection stays available in both tabs. Try-on cancellation is shown only when needed; switching back to Care or closing the menu discards previews. Bed/bowl hover cues and doorway intent use small markers rather than debug rectangles. Clicking the potted fern gives one short, interruptible sway; repeated touches replace the prior running tween and the plant returns to rest. There is no perpetual ambient loop or particle system.

This establishes a visual direction; garden illustration, wider room content, progression/economy and the rest of Phase 7 remain for later work after review. The user's no-platform direction applies to both playable rooms immediately.

## Assets and resource contract

New Home art uses one original built-in image-generation atlas: [saved asset and complete prompts](art-provenance.json). The source PNG is unchanged; authored alpha regions isolate the arch/lantern and potted fern. Imported size is 512×256, lossless RGBA8, no mipmaps: **0.5 MiB**, replacing the prior Home page's 0.125 MiB (+0.375 MiB base payload). Shared Shiba/care/costume payload remains 6.8125 MiB, so full warm Home/Garden base payload is 7.3125 MiB. Actual render targets, fonts, driver and CPU allocations are measured independently. The terrain draft was rejected after the user clarified the flat-overlay requirement; it is outside production content and is not exported.

Only one room/world/pet is live. The outgoing room's page is evicted; the full warm content cache remains bounded at eight pages and becomes zero while inactive. UI caret/icon resources are tiny and are separate from the game-content cache. Hidden mode frees the presentation and physics world, stops rendering/physics/care simulation, and resolves at most one scheduled journey in data on return. Schema 4, durable partial food, outfit ownership, discovery and per-room ball state remain intact.

## Verification

907 automated checks passed: the previous suites plus 20 new flat-world/visual-system checks. They cover all-ground waypoints in both rooms, bounded atlas size, transparent doorway pixels, paper/ink text contrast, tab visibility/layout, accessible compact controls, preview cancellation, fern animation lifetime and real flat doorway travel. Existing exploration/care tests now exercise the flattened production rooms; physics graybox tests continue to verify the movement engine independently.

Final exported captures verify alpha, menu bounds, actual autonomous travel and an empty room rendering no floor/ramps/platforms. Light and dark background captures were visually inspected at shipped size; these backgrounds exist only in the capture fixture. Real process restart restores discovery, one pet, equipped costume and partial food. The isolated offline fixture adjusts only its own timestamp by 30 seconds; it is not a physical suspend test. The runtime reports no errors, player packaging excludes verification scripts, production source/artifact hashes match and legacy save hashes are unchanged since the Phase 0 incident.

310 resource-run checks pass, including 100 measured room swaps after a separate 100-swap allocation warmup. Each transition has one pet/viewport, eight cache pages and no outgoing cached room art. Same-room node/resource counts stay constant. One final hide/restore verifies zero hidden rendered/world/care ticks and one safe scheduled arrival.

## Reference memory and CPU

Ryzen 5600 / 12 logical processors, 16 GB, RTX 3050, Windows 11, outside editor/debugger. Each stage lasts 60 wall-clock seconds following a 10-second stage warmup. Shared pet pages, all clothes, menu tabs and room allocations are warmed first. Capture/readback runs separately. OS sample boundaries exclude two seconds; CPU is whole-machine capacity. Private committed memory differs from resident memory. The benchmark export shares player gameplay code and adds instrumentation overhead; the normal player was not measured separately in this pass. These short phase-specific samples do not replace physical sleep/DPI/monitor or 8-GB iGPU checks, which remain open.

| Mode | Private mean / max MiB | CPU mean | Texture max MiB | Cache |
|---|---|---|---|---|
| home_visible | 148.2928 / 148.3906 | 0.486% | 11.0813 | 8 |
| garden_visible | 147.3715 / 148.3281 | 0.5428% | 11.0813 | 8 |
| menu_garden | 146.1758 / 146.1992 | 0.4266% | 11.7552 | 8 |
| settled_home | 149.9616 / 149.9766 | 0.4694% | 11.0813 | 8 |
| settled_garden | 144.2071 / 144.2227 | 0.5455% | 11.0813 | 8 |
| inactive_tray | 136.4036 / 140.2734 | 0.0238% | 0.3203 | 0 |

| Same room before/after measured swaps | Before mean MiB | After mean MiB | Delta MiB | Nodes / resources after |
|---|---|---|---|---|
| home_visible | 148.2928 | 149.9616 | 1.6688 | 185 / 41 |
| garden_visible | 147.3715 | 144.2071 | -3.1644 | 185 / 41 |

Original mean private-memory goals (150 MiB compact/hidden, 250 menu), process ceilings, CPU/GPU budgets and 16-MiB visible engine-texture ceiling pass. Home settles at 149.9616 MiB against the 150-MiB mean goal, leaving very little reference headroom for further content. Neither same-room mean grows by more than 8 MiB; final-minute last/first 15-sample mean increases stay below 2 MiB. Decreases are allowed; OS/allocator variation is not an exact art cost. Sampled whole-run private peak: 154.9883 MiB; shorter peaks may be missed. Hidden cache is zero and texture allocation stays below 1 MiB; CPU/driver allocators may retain process memory after resources are released.

[Play and controls](README.md) · [compact on light background](home-capture-final/home-on-light.png) · [compact on dark background](home-capture-final/home-on-dark.png) · [Care menu](home-capture-final/home-care.png) · [Wardrobe menu](home-capture-final/home-wardrobe.png) · [summary](home-release-final/summary.json) · [release checks](home-release-final/integration-results.json) · [acceptance](acceptance.json) · [package](package-checks.json) · [hashes](build-manifest.json).

The icon-only controls use Godot's [Control accessibility-name property](https://docs.godotengine.org/en/stable/classes/class_control.html#class-control-property-accessibility-name); OS screen-reader interoperability has not been independently certified.
