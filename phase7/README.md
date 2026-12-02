# Woodland Home — visual benchmark

Run **release/game-only-phase7/Kronos.exe** with Kronos.pck beside it. The local player stays 320×144 and transparent. Previous phase players are preserved.

This is Phase 7A: polish Home and establish the look before extending the rest of the game. Home has a painted woodland doorway/acorn lantern, small terracotta ferns and the existing storybook care props. **No ramps, platforms, floor strip or terrain** appear. Both playable rooms use one invisible ground, including their collision routes.

The small dotted-grip button moves Kronos. The satchel button or F1 opens its 420×320 menu; Back to pet closes it. Care and Wardrobe have separate tabs. Serve prepares food; Nap, Play and Wake invite care. Try/Equip/Remove manage clothes, and leaving the wardrobe or closing the menu discards try-ons. Use the room selector or doorway to travel; a small home icon calls the Shiba back from the garden. The Shiba remains autonomous. Click the potted fern for a short sway. Drag the cloth ball, click the Shiba to pet it, or click the bed/bowl to invite an interaction.

Escape/close/minimize enters inactive mode; restore through the system tray. Ctrl+Q quits. Hidden mode releases the live room and cache and stops rendering/physics/care simulation. Room discovery, equipment and partial meals still persist through schema 4. Normal profile remains `%APPDATA%/Godot/app_userdata/KronosGame/game-only`; test profiles are isolated under phase7/.work.

[Home on a light background](home-capture-final/home-on-light.png) · [Home on a dark background](home-capture-final/home-on-dark.png) · [Care](home-capture-final/home-care.png) · [Wardrobe](home-capture-final/home-wardrobe.png) · [measured report](PHASE7_HOME_REPORT.md).

The background colors in those two screenshots belong only to the capture fixture. The player itself has true alpha; an exported empty-world check verifies no rendered floor/ramps/platforms. Artwork was made with built-in image generation; [full prompts, source and saved asset path](art-provenance.json). The final Home page imports at 512×256 / 0.5 MiB base RGBA8, lossless without mipmaps. Its arch and fern share one atlas; outgoing room art is evicted, keeping the full warm content cache at eight pages. UI icons are geometric linework, not painted scenery or Unicode placeholders.

Build and verify from the repository root:

```powershell
./phase7/Build-Home.ps1 -Test -Benchmark
./phase7/Measure-Home.ps1 -Stage capture -RunName my-home-capture
./phase7/Measure-Home.ps1 -Stage benchmark -RunName my-home-run -SampleSeconds 60
./phase7/Summarize-Home.ps1 -RunName my-home-run
```

Choose new run names to retain evidence. The memory run warms all shared pages, clothes, menu tabs and 100 room allocations, then samples both rooms, the menu, another measured 100 swaps, both settled rooms and one inactive interval. Each measured stage lasts 60 seconds after 10 seconds of stage warmup. No repeated native hide/show loop or physical desktop input is used. Automated route tests walk the actual flat room; allocation stress places the pet at the doorway. Framebuffer readback runs separately from memory measurement.

Only Home receives the new art direction in this pass. Garden visual expansion, wider interactables and progression remain later Phase 7 work after review. Physical OS suspend/resume, alternate DPI/monitors, screen-reader interoperability and 8-GB iGPU validation remain open. No commit, push or publication was made.
