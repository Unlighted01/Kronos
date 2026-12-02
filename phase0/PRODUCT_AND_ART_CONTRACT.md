# Phase 0 product and art contract

Confirmed with user, 2026-12-01: game-only Kronos; every visual asset new; new theme and art style;
miniature woodland home with illustrated storybook art.

## Player experience

A small illustrated pet lives in a woodland home, explores connected spaces and reacts to food, toys, furniture and the player.
The game is pleasant to glance at and rewarding to visit briefly. Pet care and discovery provide progression without productivity tasks.
Background play never requires alerts, frequent feeding or punishment for absence.
The player can pet/feed/play in compact mode and open a larger view for exploration and customization.

Target first: Windows 10/11, offline, one process. Keep Godot; pin installed 4.7.2 for initial source work;
obtain matching release templates before treating any performance result as a release gate.
The installed runtime was verified through --version/help and an actual source launch, not inferred from README claims.

## Initial content and loop

One Shiba-inspired woodland companion; new body design and name/presentation, not a traced/recolored old sprite.
Three spaces: snug woodland bedroom/home, pantry/kitchen nook and garden clearing.
First-release scope remains one species, three rooms, twelve interactables, six foods and eight costume pieces.
Use the agreed phased plan: only one pet and one room are implemented before the Phase 4 slice gate.

Loop: curiosity/exploration -> discover materials -> prepare food/unlock toy or furnishing -> care/play -> trust -> new behavior/room discovery.
No earnings from focus sessions, flashcards or study tasks. Background outcomes use a capped eight-hour catch-up interval initially.
Trust unlocks expressive behavior; no pet death, lost possessions or harsh hunger decay while away.

## New visual direction

Illustrated 2D storybook diorama: rounded organic shapes, warm wood, moss, fabric, soft foliage and readable expressive characters.
Use controlled painted shading and clear silhouettes, not the old Greek temples, celestial HUD, tiny pixel fonts or 32x32 sprite constraints.
The exact palette and finished character designs are Phase 2 prototype decisions, not artwork already approved by this document.
No image generation or replacement art is part of Phase 0.

Proposed production defaults to validate at native size:
- Compact viewport candidate: 480x240 logical pixels; test a 360x180 small preset. Expanded play increases usable area rather than adding dense sidebars.
- A seated/standing pet should read at roughly 48-64 logical pixels tall. Export common animation cells at 128x128 pixels for 2x presentation;
  permit carefully specified larger cells for tails/props, keeping a stable ground-contact origin.
- Room art authored at 2x target display size; individual room backgrounds should start around 960x480 rather than unbounded painted panoramas.
- UI body text starts at 12 logical pixels; icon-first compact controls need tooltips and clear hit regions. Validate at 100/125/150/200% DPI.
- Source masters retain layers; exported PNGs have clean alpha. Store provenance/license and export settings alongside masters.
- Room and pet/costume atlases remain separate. Maximum initial atlas page 2048x2048 (16 MiB base RGBA8 before other overhead);
  prefer smaller pages when they permit unloading. Never put all future rooms into one always-resident texture.
- Proposed art/audio budgets are hypotheses for the release measurements, not guarantees based on compressed file size.

## Animation and prop contract

One animation catalog names idle, blink, walk, turn, sit, sleep/wake, anticipate, jump/fall/land, pet reaction, eat/chew and delight.
Separate frame cadence from render/physics rates. Use authored timing and poses; smoothness alone is not the animation goal.
Every frame maintains ground/pivot alignment and records head, face, neck and body attachment points as needed.
Costume-facing, layering and occlusion rules are part of the pet prototype before accessory production.
Events mark footstep, bite, swallow and reaction; inventory effects belong to a transaction, not to an animation frame callback alone.
Each interactable defines approach point(s), reachability, reservation, action sequence, prop feedback, interruption and cooldown.
Physics moves the pet/toys; animation adds anticipation and follow-through without fighting authoritative collision position.

## Runtime rules

Compact visible: cap rendering at 30 FPS; lower-frequency autonomous decisions; event-driven reactions.
Expanded: responsive movement and bounded active physics; optional 60 FPS only if profiling allows it.
Hidden/tray: no drawing/physical simulation; aggregate elapsed-time progression and restore a safe state on return.
Keep only current-room visual resources and required pet/item appearances resident, with explicitly bounded caches.
Default quiet; optional room ambience and occasional short effects. All sound content is new, including old code-generated sounds.
Use a new game-only save namespace and explicit schema version; existing real saves are not migrated or deleted in Phase 0.

## Phase 0 exit evidence

Required: asset/code audit, asset reset manifest and verified deletion, recorded machine, valid source-runtime baseline,
explicit release-build measurement gap, confirmed theme/style and a bounded Phase 1 handoff.
The final report records which performance metrics were collected and any unavailable counters.
No claim of low-end hardware support or exported-release budget compliance follows from the current workstation measurement.
