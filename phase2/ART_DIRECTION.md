# Shiba art and animation foundation

Confirmed direction: miniature woodland home, illustrated storybook. User-selected personality: **lively and cheeky**.
One original russet-and-cream Shiba, with alert triangular ears, a broad cream muzzle, sturdy short legs, dark warm contours and a distinct curled tail. No legacy pet art, pixel-art constraints, mythology or productivity imagery is used.

## Visual decisions

- Soft gouache forms with restrained shading; avoid texture detail that disappears at native size.
- Native standing pet height approximately 62–71 logical pixels, with a roughly 66-pixel-wide standing silhouette. Sleeping height approximately 33 pixels.
- Fur: warm russet #B96332, amber #DE9B53 and cream #F4DCB5; contour #7C442C. Shell/paper #F3EDDC, ink #3F392E, woodland green #55755C. These are target swatches; generated paint contains natural color variation.
- Right-facing source poses; mirror the complete pose and all socket coordinates together. Turn uses an intermediate three-quarter view before flipping.
- Environment art, actual costume art and food art are not part of this phase. The gallery uses outlines/markers to inspect attachment and bite positions.

## Source and export

Sources are three unmodified alpha PNGs in ../kronos-game/content/shiba. Built-in image_gen produced the original raster artwork; exact prompts and source identifiers are in art-provenance.json. These are flattened raster masters, not layered paintings or rig files. No layered master is claimed.

The motion page uses a regular 4×4 layout. The expression page has four columns in its first three rows and five in its last row; explicit regions prevent accidental grid slicing. Sleep/wake uses four poses across a wide strip. BuildShibaManifest.gd analyzes each source cell's largest opaque component and records regions, stable ground origins and authored attachment coordinates without rewriting PNGs.

There are 37 mapped source poses. Sixteen named animation clips share those regions. Pose cells vary in size: the original 128×128-cell proposal was replaced with explicit source regions and a consistent logical display scale, preserving paint detail while keeping imported pages bounded.

Each atlas is imported losslessly with alpha, linear filtering, no mipmaps, no 3D compression promotion and a 1024-pixel maximum edge. Imported dimensions are 1024×1024, 1024×1024 and 1024×341. Base RGBA8 payload totals 9,785,344 bytes (9.33 MiB). Engine/driver allocations are measured separately; this byte count is not process RAM.

Initial pet budget: at most three resident atlas pages and 10 MiB base RGBA8, within a 16 MiB engine-texture ceiling in either visible window. Hidden mode must clear the resource cache and release the actor. No room textures are admitted to this budget.

## Motion and attachment contract

ShibaAnimations.gd owns shared frame durations and presentation cues. ShibaActor.gd advances a one-shot timer only at pose changes; it has no per-frame or physics callback. Authored clips cover idle/breath/blink, walk, turn, sit, sleep/wake, anticipation/jump/fall/land, pet reaction, eat/chew and happy/play-bow reactions.

The ground origin stays at local (0,0); grounded poses align to that origin. Jump/fall visual lift is a preview offset, not collision motion. Phase 3 must integrate authoritative movement and validate foot contacts against actual velocity before claiming a no-slide physical walk.

Head, face, neck and body sockets are authored for each pose. Child anchors share mirroring and jump offsets, with layers behind (-1), body (5), neck (10), head (20) and face (30). Attachments must use these anchors rather than reconstruct positions from world bounds. This phase validates representative geometric probes, not a finished costume catalog.

Footstep, bite, swallow, land, takeoff and reaction cues carry a monotonically increasing action token within one actor lifetime. Tokens reset when the actor is recreated and are not persistent transaction IDs. Cancelling replaces the active clip and timer; pending cues from the old action do not run. Completion is separate from cancellation. Cues are cosmetic: future inventory/food transactions must own a separate durable action identity and commit once, independently of frame callbacks. There is no food consumption or item system yet.

## Review surface

Launch res://pet/gallery.tscn for native-size, 2×, left-facing and silhouette views. Select a clip, use quarter/half playback, pause/step, and show attachment or costume/bite probes. Cancel returns to idle. Gallery captures are in gallery-captures. Inactive-mode performance is measured in the player shell, not the gallery.

The visible player uses a short low-frequency authored showcase sequence. It is not the future autonomous pet brain. Clicking the pet triggers a reaction. Keep one species and these bounded atlases until motion/physics and the one-room slice are ready.
