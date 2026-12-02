> **Legacy product specification, superseded for the rebuild.** The confirmed direction is a game-only miniature woodland home with illustrated storybook art and all-new assets. Use [the product/art contract](phase0/PRODUCT_AND_ART_CONTRACT.md), [current Home visual benchmark](phase7/README.md) and [rebuild plan](GAME_ONLY_REBUILD_PLAN.md). Productivity and mythology requirements below are historical reference.

# ⏳ KRONOS — PRODUCT.md
*Durable Product Architecture & Design Contract (Powered by Impeccable & Taste Skill)*

---

## 🏛️ 1. Product Identity & Purpose
**Kronos** is an indie desktop productivity companion and active recall study ecosystem. It eliminates remote work and study isolation by pairing an autonomous 2D pixel companion living inside interconnected Greek mythological biomes with a high-yield study studio.

- **Stack:** Godot Engine 4.7.1 (GDScript 2.0) • Pure Procedural Pixel Art (`_draw()`) & 32×32 Pixel Sprite Engine
- **Primary Audience:** Focused developers and students (Kian) who reject bloated web dashboards and crave a tactile, aesthetic, distraction-free study sanctum.
- **Form Factor:** Dual-surface desktop application:
  1. **Companion Widget (Experience Mode):** Frameless, transparent, Always-On-Top desktop pet resting unobtrusively on screen.
  2. **Productivity Studio (Operate Mode):** Widescreen secondary dashboard toggled via `[📊 Studio]` or `Ctrl+D` / `F1`.

---

## 🎯 2. Surface Modes & Design Principles

### Surface 1: The Sanctuary Widget (`MainWorkspace.tscn`) — **EXPERIENCE MODE**
- **Principle:** The world leads; chrome recedes.
- The companion, room lighting, weather (sunbeams, rain, snow, embers), and diurnal day/night cycles are the focal experience.
- UI drawers (`LeftPanel`, `RightPanel`) slide out smoothly with physical weight and snap shut when not in use.
- The digital timer floats cleanly within the virtual pixel canvas without obscuring room navigation.

### Surface 2: Productivity Studio (`ProductivityStudio.tscn`) — **OPERATE MODE**
- **Principle:** Tactical precision, high scanability, and honest data states.
- 60-Day Consistency Heatmap: Honest representation with zero vanity decoration.
- 24-Hour Chronotype Flow Histogram: Direct hourly yield distribution.
- SuperMemo SM-2 Leitner Deck: Active recall cards reviewed with keyboard shortcuts (`1`, `2`, `3`).
- Socratic AI Exam Sanctuary: Oral exam arena exclusively gated inside the Vintage Library (`Tower of Urania`).

---

## 📜 3. Classical Mythological Vocabulary (Anti-Slop Lexicon)

Generic SaaS and AI clichés are strictly banned. All in-game elements use thematic terminology:

| Generic / AI Cliché | Kronos Mythological Term | In-Game Context |
| :--- | :--- | :--- |
| **Coins / Currency** | **Gold Drachmas (G)** / **Obols** | Currency earned per 10s of focus sprint or flashcard mastery. |
| **Shop** | **Agora** / **Panoply** | Merchant terrace where biomes, treats, and cosmetics are acquired. |
| **Tasks** | **Parchments** / **Epics** | Checklists of daily milestones and focus targets. |
| **Quests** | **Oracles** / **Trials** | Daily companion trials yielding bonus drachmas. |
| **Trophies** | **Laurels** | Milestones honoring deep work and consistency. |
| **Inventory / Bag** | **Satchel** | Storage for snacks, grimoires, and equipped garments. |
| **Flashcard Deck** | **Scrolls of Urania** / **Grimoire** | Active recall decks categorized by discipline. |
| **AI Assistant / Tutor** | **Socratic Oracle / Scholar** | Opinionated ancient companion offering concise, rigorous feedback. |

---

## 🔄 4. Core Game & Productivity Loops

```mermaid
flowchart LR
    A["Focus Sprint (Flowmodoro / Pomodoro)"] -->|Continuous Yield| B["Earn Gold Drachmas & Companion EXP"]
    B -->|Rest & Refresh| C["Feed Treats in Hearth of Hestia"]
    C -->|Study Ritual| D["Socratic Exam in Tower of Urania"]
    D -->|Mastery Level Up| E["Unlock Biomes & Celestial Outfits"]
    E --> A
```

---

## 🚫 5. Anti-AI Slop Persona Rules (`AIService.gd`)
When interacting via AI Socratic Tutor:
1. **Never use generic flattery or throat-clearing:** Banned words include *"Delve"*, *"Certainly!"*, *"Great job!"*, *"Testament"*, *"Remember that"*, *"Landscape"*.
2. **Species-Driven Character Voices:**
   - **Barnaby (Owl):** Dry, classical academic pedant. Demands conceptual rigor in ≤ 2 sentences.
   - **Kitsune (Fox):** Playful, cryptic, challenges edge cases with leading questions.
   - **Cappy (Capybara):** Unbothered, zen master. Answers in calm, minimalist analogies.
   - **Kronos (Shiba):** Loyal co-worker. Punchy, eager, keeps you on task.
3. **Conciseness Floor:** All feedback, follow-up hints, and ELI5 analogies must be 1–2 crisp sentences maximum.
