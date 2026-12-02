# Phase 7A: Home visual benchmark

The current player is an open woodland arrangement on the desktop, 320×144 at 100% scale. **No ramps, raised platforms, floating island, rendered floor strip or terrain.** The user explicitly rejected platforms because they clash with the app underneath. Both playable rooms use a flat invisible ground; remove raised colliders as well as their art. Preserve true alpha around and through props.

Home combines a warm root doorway/acorn lantern, small terracotta ferns and the existing woven bed/bowl/ball. No wall or painted rectangular background. The pet remains the visual lead. A brush of the fern produces one short settling sway, with one running tween and no always-on effect loop. Home's arch/fern share one 512×256 lossless page, no mipmaps, 0.5 MiB RGBA8.

Quiet compact controls use authored brown line icons on cream: dotted Move grip, care satchel, contextual Home. Give icon-only buttons accessibility names, tooltips and keyboard focus. Hide the idle Home label; show destination intent only when useful. The on-demand menu is 420×320: Care/Wardrobe tabs, warm paper #F4EDDA, ink #443C2C, moss #4E6541 primary action. Status describes the pet without a Trust counter. The room selector lives alongside the tabs. Try-ons cancel on leaving wardrobe or compact/hidden entry.

Home is the single-room visual benchmark for review before further illustration or progression. This explicit direction supersedes the historical ramp/support and persistent-toolbar text below.
# Woodland Shiba foundation

Phase 6 desktop contract: the normal player is a 320×144 logical-pixel transparent native pet strip at 100% scale. Keep the desktop visible around pet, props and thin supports. Do not add a full-window paper/room background to compact mode. Move/Menu, a small location label and a contextual Home return button are the compact controls; F1/Menu opens the 420×320 care/wardrobe view, whose controls use opaque paper for readability. Close menu returns to the small view, and relaunch starts compact. Window position and accessibility scale remain user-controlled.

The first three costumes are a soft woodland cap, berry-red stitched bandana and moss quilt vest. They share the established gouache contours and cream edging. Per-frame head/neck/body sockets, mirrored parent transforms, three stance variants and authored lowered-head offsets keep them fitted. Body cloth stays below neck/head layers and mouth cues. Preview is the existing live pet; cancel/menu-close/hide discards preview and releases unused texture references. Costume imports cap at 384×128 with no mipmaps, 0.5625 MiB combined base RGBA8. Original painted sources and four pose sheets are retained in Phase 5.

The active visual direction is a miniature woodland storybook home. Personality: lively and cheeky. Legacy Greek mythology, pixel art and productivity UI are retired.

The pet leads. Use a compact, sturdy red-and-cream Shiba with clear ears, muzzle and curled tail, soft gouache shading and warm brown outlines. Keep paint legible around 64 logical pixels tall. No decorative particles, extra species or environment catalog belongs in the pet foundation.

Paper #F3EDDC and ink #3F392E support the illustrated art; woodland green #55755C anchors quiet controls. Fur targets are #B96332, #DE9B53, #F4DCB5 and #7C442C. Painted assets may contain subtle color variation. The native system font remains for compact operational controls; it is not the final narrative type system.

Player surface: Experience. The new art should remain easy to glance at in a small desktop window. The animation gallery is an Operate review tool: quiet labels, direct controls, native-size and enlarged previews, and optional QA overlays. Do not put resource metrics or implementation explanations into the player flow.

Animations share explicit pose regions, timings and head/face/neck/body sockets. Preserve a ground origin, mirror artwork and sockets as one unit, and keep timer cadence separate from physics. Preview jump offsets do not drive collisions. The hidden state releases the presentation and textures, pauses physics and renders no frames.

See [the detailed art contract](../phase2/ART_DIRECTION.md), [generation provenance](../phase2/art-provenance.json), [contact sheet](../phase2/shiba-contact-sheet.png) and [Phase 2 verification instructions](../phase2/README.md). Flat raster sources exist; layered painting masters are not claimed.

Phase 3 adds a collision graybox with a fixed 480×180 isolated physics world, fitted into either widget size. The Shiba's body uses interpolated 60-Hz movement and distance-driven walk poses; the art gallery keeps its authored pose timings. Room buttons use opaque woodland green and white labels; game keys take priority over focused header-button defaults. The floor, steps, ledge, perch dots, ball and crate are simple functional geometry. They establish physics and input behavior before finished room illustration. Hidden mode releases the whole physics world and render target. See [Phase 3 controls and evidence](../phase3/README.md).

Phase 4 makes autonomous care the player default. A moss-green woven bed, wooden bowl, leaf-green cup and red cloth ball share one 512px storybook atlas. Berry bites, porridge portions and water levels change on the same authored swallow events that save progress. A reusable face cue supplies the bite, crumbs or water ripple; no unbounded particle system runs. Refusal preserves food, and returning to exploration clearly releases a care request. The compact care window is 480×280 so the 24px care buttons and status fit below the room. Buttons accept normal keyboard focus; movement keys are reserved for the optional test view.

Shiba imports now cap at 768px, reducing their base RGBA8 payload to 5.25 MiB while retaining the original full-resolution PNG sources and 37 pose/socket definitions. With care props the payload is 6.25 MiB. Native and expanded exported captures verify legibility; the gallery remains a separate review tool. Finished woodland room illustration, audio and further movement/contact polish remain later work.

Phase 6 connects Home and Moss Garden with painted open branch arches. Preserve genuine alpha through the doorway, the surrounding desktop and room edges. Warm tint distinguishes the home arch; mirrored garden supports and sparse fern clusters suggest a second space without an opaque backdrop. A destination label and arch outline show intent before travel. Only the current room atlas is loaded (home 256×128, garden 512×256, no mipmaps). Stream one physics world; retain per-room object data. Room selection fits in the existing care row at 420px. Full environmental dressing remains Phase 7.
