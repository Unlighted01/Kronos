> **Game-only rebuild — Phase 7A Home visual benchmark.** Run release/game-only-phase7 or open [kronos-game/project.godot](kronos-game/project.godot) in Godot 4.7.2. An autonomous storybook Shiba lives in a 320×144 transparent overlay with woodland props, a quieter menu and no ramps/platforms. Review Home before expanding the look. [Controls/build](phase7/README.md) · [visual and measured report](phase7/PHASE7_HOME_REPORT.md) · [roadmap](GAME_ONLY_REBUILD_PLAN.md). Physical sleep/display and low-end hardware checks remain open. Documentation below describes the historical productivity project.

<div align="center">

# 🐾 KRONOS
### *Cozy Pixel-Art Pomodoro Desktop Widget & Tamagotchi Workspace*

[![Godot Engine](https://img.shields.io/badge/Godot_Engine-4.3+-478cbf?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![GDScript](https://img.shields.io/badge/GDScript-4.x-478cbf?style=for-the-badge&logo=godotengine&logoColor=white)](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/)
[![SQLite](https://img.shields.io/badge/SQLite-Local_DB-003B57?style=for-the-badge&logo=sqlite&logoColor=white)](https://sqlite.org/)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)

<br />

**Kronos** is a lightweight, frameless desktop productivity widget designed for deep-work focus and active learning. It blends a flexible **Flowmodoro Engine**, an **Active Recall Flashcard System**, and a **Daily Time Record (DTR) tracker** with an autonomous **2D pixel-art companion**, interactive multi-room house, and local item economy.

Built with **Godot Engine 4 (Forward+ / GL Compatibility)** in `kronos-godot/`.

---

</div>

## ✨ Key Features

### 🐾 1. Interactive 2D Pixel Pet & Tamagotchi Companion
* **Multi-Species Household**: Unlock and adopt unique pixel-art companions, each with their own distinct identity, animations, and behaviors:
  * 🐕 **Shiba Inu**: Energetic quadruped with tail wags, golden fur, and loyal desk focus.
  * 🐧 **Chubby Penguin**: Round, bipedal tuxedo penguin with a cute waddle and a red scarf.
  * 🐰 **Snowy Bunny**: Floppy-eared rabbit with hopping walk cycles and carrot snacks.
  * 🦊 **Red Fox**: Vibrant amber fox with a huge fluffy brush tail and curious leaps.
  * 🐈 **Cat**: Classic companion with animated tail wagging, ear twitches, blinking eyes, and blush cheeks.
* **Autonomous Room Wandering**: Companion independently roams connected rooms based on house topology or stays with you during focus sessions.
* **Instant Summon HUD**: Call your companion to your current room anytime with a single click.
* **Non-Repetitive AI Behavior Engine**: Procedurally cycles through realistic focus and break states:
  * 💻 **Deep Focus**: Typing on mini laptop with glowing screen reflection.
  * 🍵 **Warm Drink Break**: Sipping warm tea/coffee with animated steam particles.
  * 💤 **Napping**: Curled up peacefully with floating 'z' bubbles.
  * 💖 **Click-to-Pet**: Interactive petting generates floating heart bursts and boosts pet happiness and Joy stats in real-time.

---

### 🏠 2. Cozy Multi-Room House & Biomes
Navigate between rooms using interactive pixel-art doors and rustic ladders rendered on a fixed **240×140 virtual canvas** with smooth transitions:

* 🛏️ **Study Bedroom**: Indigo diamond wallpaper, patchwork quilt bed, sunset painting, oak workstation desk, and real-time day/night cycle sky.
* 🛋️ **Living Room Lounge**: Crackling brick fireplace with animated embers, cozy sofa, floor lamp, and wall-mounted Attic Ladder.
* 📚 **Attic Library**: Warm timber rafters, gold-trimmed bookshelves, reading armchair, and floor trapdoor leading downstairs.
* 🥐 **Bakery Kitchen**: Red brick hearth, espresso machine, hanging copper cookware, and pastry display counter.
* 🌿 **Sunlit Greenhouse**: Glass atrium ceiling with sunbeams, potted monsteras, hanging ivy vines, and sprouting seedlings.
* ☀️ **Real-Time Day/Night Cycle**: Window skies automatically shift between Dawn, Noon, Golden Sunset, and Starry Night based on system clock.

---

### 🖥️ 3. Single-Window 3-Panel Workspace
A frameless, transparent desktop widget that collapses and expands smoothly:

```
┌─────────────────────────┬─────────────────────────┬─────────────────────────┐
│       LEFT PANEL        │      MIDDLE PANEL       │       RIGHT PANEL       │
│         (220px)         │         (240px)         │         (200px)         │
├─────────────────────────┼─────────────────────────┼─────────────────────────┤
│ 🛍️ SHOP & SETTINGS      │ 🐾 PET PLATFORM & TIMER │ 📊 VITALS, BAG & DTR    │
│ - Tab 1: Treats & Snacks│ - 100% Uncovered Pet    │ - Tab 1: Pet Vitals     │
│ - Tab 2: Cosmetics      │ - Digital Clock Timer   │ - Tab 2: Inventory Bag  │
│ - Tab 3: Decor Catalog  │ - Floating Action Dock  │ - Tab 3: DTR Focus Logs │
│ - Tab 4: Config/Timers  │ - Dynamic HUD Status    │   (Filter & CSV Export) │
└─────────────────────────┴─────────────────────────┴─────────────────────────┘
```

* **Window Scale Presets**: Instantly cycle between `1x`, `1.25x`, and `1.5x` dimensions with crisp pixel-art scaling.
* **Always-on-Top & Dragging**: Frameless titlebar dragging and pinning toggle.
* **Independent Panel Collapsing**: `◀` (Left) and `▶` (Right) buttons collapse side drawers while keeping the center widget anchored.

---

### ⏱️ 4. Flowmodoro Engine & Active Recall Flashcards
* **Flowmodoro vs Pomodoro**: Choose between rigid 25-minute Pomodoro sprints or flexible Flowmodoro count-up sessions that dynamically calculate your break time based on your focus duration.
* **Active Recall Study Deck**: Create and review flashcards during breaks. Self-grade your answers to earn Knowledge Points (KP), tying your pet's progression directly to real-world learning.
* **Configurable Intervals**: Retro sound chimes alert you when phases transition.
* **Economy & EXP System**: Completing focus sessions rewards Coins and Pet EXP to level up your companion.
* **Local Data Persistence**: Saves pet stats, inventory items, and session history locally in user data storage.
* **CSV Export**: 1-click export of focus history for daily time recording and productivity tracking.

---

## 🛠️ Project Structure

```
kronos/
├── docs/                        # Design documentation & asset reviews
├── kronos-godot/                # Godot 4 Native Engine Project
│   ├── assets/                  # Pixel-art audio, fonts, and sprite assets
│   ├── scenes/
│   │   ├── main/                # MainWorkspace & WindowController
│   │   ├── panels/              # LeftPanel (Shop/Config), RightPanel (Vitals/Bag/DTR)
│   │   ├── pet/                 # PetBrain, procedural sprite renderers, cosmetics
│   │   └── rooms/               # BaseRoom, Bedroom, LivingRoom, Library, Kitchen, Greenhouse
│   ├── scripts/
│   │   └── autoload/            # EventBus, GameState, TimerEngine, DatabaseManager
│   ├── themes/                  # Custom retro dark pixel UI theme
│   └── project.godot            # Engine settings & autoload configuration
└── README.md
```

---

## 🚀 Getting Started

### Prerequisites
* [Godot Engine 4.3+ (or 4.4 / 4.7)](https://godotengine.org/download/) — Standard (GDScript) version. (For development/Contributors!)

### 🎮 How to Play (No Installation Required! For Testers!)

Kronos is a portable desktop widget. You do **not** need to install Godot or any other software to play it.

1. **Download:** Go to the [**Releases Page**](https://github.com/Unlighted01/Kronos/releases) and download the latest `.zip` file.
2. **Extract:** Right-click the `.zip` file and select **"Extract All..."** (save it anywhere, like your Desktop).
3. **Play:** Open the folder and double-click **`Kronos.exe`**!

### 💻 Development (For Contributors)

1. Clone the repository.
2. Run **`setup.bat`** (or `setup.ps1` in PowerShell) in the root folder to unpack `assets.zip` into `kronos-godot/assets`.
3. Open **Godot Engine**.
4. Click **Import** and select the [`kronos-godot/project.godot`](file:///c:/Users/netne/Kronos/Kronos%20Project/kronos-godot/project.godot) file.
5. Click **Import & Edit**.
6. Press **F5** (or click the Play button in the top right) to launch Kronos!

## 📄 License
This project is open-source under the [MIT License](LICENSE).

