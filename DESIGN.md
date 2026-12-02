> **Legacy design specification, superseded for the rebuild.** Greek mythology, pixel-art assets and the old interface are retired. The active direction is an illustrated storybook miniature woodland home. Use [the current visual decisions](kronos-game/DESIGN.md), [Shiba art/animation contract](phase2/ART_DIRECTION.md) and [the product contract](phase0/PRODUCT_AND_ART_CONTRACT.md). All current pet artwork is new. The rules below describe the legacy implementation and are not constraints on the new game.

# 🏛️ KRONOS — DESIGN.md
*Master Design System, Craft Floor & Anti-Slop Specification*

---

## 🎨 1. Design Direction: Greco-Roman Pixel Antiquity

Kronos combines the austerity of ancient stone temples with the charm of 16-bit / 32-bit pixel craftsmanship. It rejects the generic SaaS "purple glow / rounded gray card" monoculture in favor of rich obsidian, fluted moonstone marble, weathered parchment, and glowing hearth embers.

---

## 🛡️ 2. The Craft Floor & Absolute Bans (Impeccable & Taste-Skill)

### 🚫 Strict Anti-Slop Bans
1. **No Emoji Icon Substitutes:** Never use raw emojis (🛒, 📝, 💖, 🎒, ⚙️) as interface icons. Use authentic 16×16 / 24×24 pixel art icons (`res://assets/sprites/ui/icons/`) or clean geometric typographic markers (`◈`, `◇`, `›`).
2. **No Lazy Card Nesting:** Containers must be purposeful surfaces with single-layer elevation. Never nest cards inside cards inside cards.
3. **No Gradient Text or Fake Glassmorphism:** Text colors must be solid high-contrast tones (≥ 4.5:1 ratio). Backgrounds are physical materials (ashlar stone, cedar wood, papyrus), never generic CSS backdrop blurs.
4. **No Kickers or Eyebrows:** Headers carry their own weight without decorative subtitles or throat-clearing labels above them.
5. **No Monospace Costuming:** Monospace fonts are reserved strictly for timestamps, code snippets, and terminal readouts, never for narrative UI or headers.
6. **No Dead Clicks:** Every interactive element must provide tactile spring physics (`TRANS_BACK`, `EASE_OUT`) and chiptune acoustic feedback.

---

## 🎨 3. Palette & Token System

```gdscript
# Core Greco-Roman Palette Tokens
const COL_OBSIDIAN_VOID: Color   = Color("#0a0c10") # Base application ground
const COL_ASHLAR_STONE: Color    = Color("#141722") # Primary panel surface
const COL_MARBLE_RIM: Color      = Color("#262c3d") # 1px chiseled stone borders
const COL_GOLD_DRACHMA: Color    = Color("#f59e0b") # Primary currency & focus accent
const COL_GOLD_HOVER: Color      = Color("#fbbf24") # Interactive gold highlights
const COL_CYAN_LETHE: Color      = Color("#38bdf8") # Spirit fire & flowmodoro accent
const COL_HESTIA_CRIMSON: Color  = Color("#e11d48") # Heart warmth & break timer accent
const COL_PAPYRUS_LIGHT: Color   = Color("#f1f5f9") # Primary high-contrast typography
const COL_PAPYRUS_MUTED: Color   = Color("#94a3b8") # Secondary labels & metadata
```

---

## 🎛️ 4. Tactile Micro-Interactions ("Juice")

### 4.1 Tactile Spring Buttons
Every interactive button uses spring physics rather than flat color toggles:
```gdscript
func bind_tactile_spring(btn: Button) -> void:
    btn.pivot_offset = btn.size * 0.5
    btn.button_down.connect(func():
        var tw = btn.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.tween_property(btn, "scale", Vector2(0.92, 0.92), 0.05)
    )
    btn.button_up.connect(func():
        var tw = btn.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
        tw.tween_property(btn, "scale", Vector2.ONE, 0.22)
    )
```

### 4.2 Kinetic Currency Feedback
When focus sprints complete or tasks are checked:
- Spawn 3–5 bouncy pixel coin particles scattering across the floor with slight vertical impulse and bounce gravity.
- Vacuum the particles into the top-right currency badge with a satisfying chime.

---

## 📐 5. Typography Hierarchy

| Level | Size | Weight / Font | Color | Usage |
| :--- | :---: | :--- | :--- | :--- |
| **Title / Banner** | 12–14px | Pixel Bold / Uncapped | `COL_GOLD_DRACHMA` | Studio Header, Room Title |
| **Section Header** | 9–10px | Pixel Bold / Uppercase | `COL_PAPYRUS_LIGHT` | Panel Titles (`AGORA`, `VITALS`, `DTR`) |
| **Body & Details** | 8–9px | Pixel Regular | `COL_PAPYRUS_LIGHT` | Card Questions, Task Descriptions |
| **Metadata / Badges**| 7–8px | Pixel Semi-Bold | `COL_PAPYRUS_MUTED` | Timestamps, Counts, Prices |

---

## 🏛️ 6. Surface Layout Specifications

### LeftPanel (`LeftPanel.tscn`) — 240px Width
- **Tabs:** `AGORA` • `PARCHMENTS` • `TRIALS` • `LAURELS`
- **Stone Border Frame:** 9-slice `frame_panel_9slice.png` with 5px margins.
- **Header:** Chiseled stone header bar featuring active Drachmas badge and close trigger.

### RightPanel (`RightPanel.tscn`) — 240px Width
- **Tabs:** `VITALS` • `SATCHEL` • `SANCTUM`
- **Pet Status:** Companion selector with left/right wings, dynamic mood status, and stamina bars.

### Productivity Studio (`ProductivityStudio.tscn`) — Widescreen 720×460 minimum
- **Tabs:** `DTR & CHRONOTYPE` • `STUDY SCROLLS` • `EPICS & FORECAST`
- **Analytics:** 60-day heatmap with monochromatic/cyan density; 24h peak focus histogram.
