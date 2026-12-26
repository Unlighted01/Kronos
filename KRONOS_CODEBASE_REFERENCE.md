# Kronos — Codebase & Gameplay Systems Reference

> Historical reference. The original findings and version numbers below belong to this audit. [Current overview](PROJECT_SUMMARY.md) · [Handover](DEV_CONTEXT.md) · [Roadmap](ROADMAP.md#m4-f)

**Audit Date:** 2026-12-08  
**Engine & Target:** Godot 4.7.2 (`GL Compatibility` / ANGLE D3D11), Windows borderless transparent desktop widget  
**Internal Resolution:** `320×144` logical viewport over a `1280×144` horizontal side-scrolling strip (`1×`, `2×`, `3×` nearest-neighbor integer window scaling)  
**Save Schema Version:** `v5` (seamless migration from `v1 → v2 → v3 → v4 → v5`)  
**Audit Method:** Direct read-only inspection of all 19 runtime scripts in `kronos-game/` (no code, saves, assets, or balance values modified)

### Status Legend Used Throughout This Document
- **IMPLEMENTED:** Fully wired in runtime state, world simulation, UI, persistence, and automated tests.
- **PARTIALLY IMPLEMENTED:** Core hook or basic version exists, but key designer-expected depth, controls, or feedback are absent.
- **PLACEHOLDER:** Functional temporary prototype using placeholder numbers, placeholder sprites/icons, or cosmetic-only interactions pending design/art sign-off.
- **PLANNED / NOT IMPLEMENTED:** Mentioned in design discussions, roadmap notes, or reserved inputs, with **zero runtime implementation** in the current codebase.

---

## Executive Snapshot for Game Systems Designers

Before diving into individual systems, here are the **five most important architectural truths** in the current codebase that directly shape future design decisions:

1. **The 3-Hero Party Shares One Core Stat Block & One Health Pool:** Although Paladin, Ranger, and Mage visibly walk, gather, build, and fight together simultaneously, there is only **one shared `hero` record** (`hp`, `max_hp`, `level`, `xp`, `atk`, `def`). Enemies only attack Paladin; Ranger and Mage cannot take damage or die independently. Per-hero differentiation currently exists only in **combat roles/ranges/cooldowns**, **SAFE task preferences**, and **1 weapon slot per hero** (`equipped_items`).
2. **Only Blacksmith Provides an Active Building Service (and It Lives in the `ITEMS` Tab):** Cottage, Town Hall, Barracks, and Medical Camp are **passive stat/rule modifiers + ambient animation anchors**. Clicking a built Town Hall, Barracks, or Medical Camp in the world only spawns a floating summary text popup; none of them have a dedicated building management window, worker assignment, crafting queue, or active button.
3. **Construction Is Driven by Dungeon Clears, Not Timers:** Players select a building and Camp plot in the `BUILD` tab (`approve_build`). Heroes gather missing Wood/Stone and swing 3 times to pay the resource cost and break ground (`break_ground`). From that point on, the building finishes strictly via **successful dungeon clears** — and **only** clears for raids that started *after* groundbreaking (`raid_eligible == true`).
4. **Resource Replenishment Is Also Driven by Dungeon Clears (Zero Offline Wood/Stone):** Oaks (`4W` each) refill after `1` successful clear; depleted Stone Deposits (`3S` each) refill after `2` successful clears. Failed or aborted raids never advance construction or replenish nodes. Offline time grants **0 Wood and 0 Stone**, restoring only HP and (if Town Hall is built) passive Gold tax.
5. **Kill Loot Is Instant, Clear Loot Is Conditional:** Gold and XP from individual enemy kills are committed immediately on each enemy's death (even if the player later aborts or loses the raid). Clear bonus Gold/XP, stage unlocks, node replenishment, and construction progress occur **only** on full wave clear.

---

## 1. Building Systems

### 1.1 Camp Plot Layout & Placement Rules — **IMPLEMENTED**
- **Source:** `kronos-game/rpg/RpgBalance.gd:51-66`, `kronos-game/core/StateFormat.gd:49-56, 268-319`, `kronos-game/rpg/RpgState.gd:157-252`, `kronos-game/rpg/WorldStrip.gd:187-241, 901-910`
- The Camp District spans `x = 0..620` of the `1280px` strip and contains **5 designated, non-overlapping plots**:

| Plot ID | Label | World X (`x`) | Hero Build Stand X | Allowed Buildings | Default State |
| :--- | :--- | :---: | :---: | :--- | :--- |
| `plot_0` | `P0` | `56.0` | `88.0` | **Cottage only** (locked) | Pre-assigned `"cottage"` (stage 0 stakes) |
| `plot_1` | `P1` | `158.0` | `186.0` | Any unique guild building | Empty (`""`) — shows wooden stakes `P1` |
| `plot_2` | `P2` | `296.0` | `296.0` | Any unique guild building | Empty (`""`) — shows wooden stakes `P2` |
| `plot_3` | `P3` | `438.0` | `432.0` | Any unique guild building | Empty (`""`) — shows wooden stakes `P3` |
| `plot_4` | `P4` | `556.0` | `556.0` | Any unique guild building | Empty (`""`) — shows wooden stakes `P4` |

- **Constraints:**
  - Maximum simultaneous active construction projects: `MAX_ACTIVE_PROJECTS = 2` (`RpgBalance.gd:51`).
  - Each guild building (`smithy`, `town_hall`, `barracks`, `medical_camp`) has `max_instances = 1` and `max_stage = 1` (`RpgBalance.gd:29-35`, `StateFormat.gd:17-21`).
  - Once a hero completes groundbreaking (`break_ground`, `RpgState.gd:238-251`), the plot is permanently occupied (`plots[plot_id] = bkey`), resources are deducted, and the project can **no longer be cancelled**. There is currently **no demolish or relocate** mechanic (**NOT IMPLEMENTED**).
  - Unpaid projects (`status == "approved"`, `cost_paid == false`) can be cancelled from the `TOWN` drawer tab (`RpgState.gd:220-228`, `RpgHud.gd:190-203`).

---

### 1.2 Detailed Building-by-Building Breakdown

#### A. Starter Cottage (`cottage`) — **IMPLEMENTED** *(Passive progression + fallback rest anchor; no dedicated management UI)*
- **Source:** `RpgBalance.gd:20-30`, `RpgState.gd:105-123, 257-260, 370-372`, `HeroBrain.gd:72-75, 108-130`, `WorldStrip.gd:188-191, 821-836`
- **Current Gameplay Purpose:** Multi-stage home shelter (`Stage 0` Stakes → `Stage 1` Footing → `Stage 2` Timber → `Stage 3` Plaster → `Stage 4` Cottage) that raises shared Max HP, increases camp HP regen rate, and unlocks Blacksmith at Stage 1.
- **Construction Requirements, Costs & Upgrades:**
  - Fixed on `plot_0` (`x = 56.0`); unlocked from start until Stage 4.
  - Stage `0 → 1`: `5 Wood, 3 Stone, 0 Gold` · **`1` qualifying dungeon clear**
  - Stage `1 → 2`: `8 Wood, 3 Stone, 0 Gold` · **`1` qualifying dungeon clear**
  - Stage `2 → 3`: `10 Wood, 4 Stone, 0 Gold` · **`1` qualifying dungeon clear**
  - Stage `3 → 4`: `12 Wood, 6 Stone, 0 Gold` · **`2` qualifying dungeon clears**
- **Passive Bonuses (per completed stage):**
  - `+15` shared `hero.max_hp` and immediate `+25` HP heal (`RpgState.gd:258-260`).
  - `+0.8 HP/sec` added to `camp_regen_per_sec()` (`REGEN_BASE = 3.2`, so `3.2 → 4.0 → 4.8 → 5.6 → 6.4 HP/sec` before Medical Camp multiplier; `RpgBalance.gd:10-11`, `RpgState.gd:370-372`).
  - Reaching Stage 1 unlocks Blacksmith (`smithy_unlocked()`, `RpgState.gd:124-125`).
- **Active Effects / Services:** None.
- **Player Click Behavior (`WorldStrip.gd:821-836`):**
  - If an upgrade project is `under_construction`: popup `"BUILD X/Y"`.
  - If an upgrade project is `approved` and affordable: prioritizes a hero to break ground + popup `"BREAK GROUND"`.
  - If an upgrade project is `approved` and unaffordable: popup `"NEED XW YS"`.
  - Otherwise: informational popup `"COTTAGE X/4"`. Does **not** open any UI.
- **Hero Interaction:**
  - Groundbreaking: a hero (Paladin preferred) walks to `stand_x = 88.0` and performs 3 melee build swings (`PartyCoordinator.gd:9, 331-346, 436-439`).
  - Critical HP recovery (`hp_ratio < 0.30` until `>= 0.92`): when Medical Camp is not built, the party walks to `COTTAGE_X = 88.0` and heals at `camp_regen_per_sec()` (`HeroBrain.gd:72-75, 108-130`).
  - Defeat respawn: when Medical Camp is not built, party respawns at `x = 136.0` with `65%` Max HP (`RpgState.gd:713-715`).
- **Management Interface:** None dedicated; upgrades are approved via `MENU → BUILD → COT`.
- **Implemented vs. Placeholder:** Fully implemented as a passive shelter. No interior, villager housing, or resting buffs exist.

---

#### B. Blacksmith (`smithy`) — **IMPLEMENTED** *(Only building with an active upgrade service, though accessed via `ITEMS` tab rather than a Blacksmith screen)*
- **Source:** `RpgBalance.gd:31, 38, 45, 121-122, 218-228`, `RpgState.gd:124-128, 261-264, 315-327, 676-685`, `HeroBrain.gd:49-70, 133-158`, `WorldStrip.gd:207-217, 608-620, 805-808, 923-934`, `RpgHud.gd:232-233, 559-581`
- **Current Gameplay Purpose:** Unlocks repeatable manual Gear Forging (`gear_level`), grants a one-time combat stat bump, and unlocks Town Hall.
- **Construction Requirements, Costs & Upgrades:**
  - **Unlock Prerequisite:** Cottage Stage `>= 1` (`RpgState.gd:124-125`).
  - **Placement:** Any empty guild plot `plot_1..plot_4`.
  - **Cost & Time:** `8 Wood, 4 Stone, 0 Gold` · **`1` qualifying dungeon clear**.
  - **Max Stage:** `1` (unique; cannot be upgraded further).
- **Sub-Props Spawned When Built (`WorldStrip.gd:207-217`):**
  - `anvil` (`px + 42`), `weapon_rack` (`px + 52`), `barrel` (`px + 56`).
- **Passive Bonuses (one-time on completion):**
  - `+2` shared `hero.atk`, `+1` shared `hero.def` (`RpgState.gd:263-264`).
  - Unlocks Town Hall (`town_hall_unlocked()`, `RpgState.gd:130-131`).
- **Active Service — Manual Gear Forging (`RpgState.gd:315-327, 676-685`):**
  - Accessed in the `ITEMS` drawer tab (`FORGE +1` button, `RpgHud.gd:559-581`).
  - **Gear Cap:** `0 → 5` without Town Hall; `0 → 20` with Town Hall (`RpgBalance.gd:121-122`, `RpgState.gd:315-316`).
  - **Cost Formula (`RpgBalance.gd:218-228`):**
    - `gold = 30 + gear_level * 20` (e.g., Lv `0→1` costs `30G`; Lv `4→5` costs `110G`; Lv `5→6` costs `130G`).
    - For `gear_level < 5`: `0 Wood, 0 Stone`.
    - For `gear_level >= 5` (`over = gear_level - 4`): `wood = 1 + floor(over / 3)`, `stone = 1 + floor(over / 4)`.
  - **Effect per Forge:** `gear_level += 1`, shared `hero.atk += 3`, shared `hero.def += 1` (applied immediately; also queues a 2-cycle visual Anvil forging animation for Paladin).
  - **Progression Tie-in:** Forging Gear `+1` is one of the OR paths to unlock Dungeon Stage 2; Gear `+3` unlocks Stage 3; Gear `+5` unlocks Stage 4 (`RpgState.gd:389-394`).
- **Player Click Behavior (`WorldStrip.gd:805-808, 821-833`):**
  - While under construction / approved: shows project progress or prioritizes groundbreaking.
  - Once built: clicking either `smithy` or `anvil` queues **a purely cosmetic 2-cycle Anvil hammering animation** (`brain.queue_forge(2)`) + popup `"FORGE!"`. **It does NOT open a UI and does NOT perform a stat upgrade.**
  - `weapon_rack` and `barrel` are decorative and not clickable (`click_order` at `WorldStrip.gd:795`).
- **Hero Interaction:**
  - When `forge_cycles_left > 0`, **only Paladin** walks to `anvil_stand_x` (`anvil.x - 19`), swings a procedural pixel mallet (`WorldStrip.gd:923-934`), flashes anvil/barrel, and spawns sparks + `sparkle_burst` VFX (`HeroBrain.gd:133-158`). Ranger and Mage remain unlocked and continue SAFE coordination.
  - Auto-queues 2 cosmetic forge cycles on the exact clear that finishes building the Smithy (`WorldStrip.gd:765-766`).
- **Management Interface:** **PARTIALLY IMPLEMENTED** — forging exists as a compact side panel inside the `ITEMS` tab (`RpgHud.gd:559-581`), not a dedicated Blacksmith building screen. No recipe crafting, dismantling, or item enchanting exists.

---

#### C. Town Hall (`town_hall`) — **IMPLEMENTED (Passive Modifiers Only)** *(Zero active building services or UI)*
- **Source:** `RpgBalance.gd:32, 39, 46, 122-123`, `RpgState.gd:130-134, 265-266, 315-316, 367-368, 391-392, 754-759`, `PartyCoordinator.gd:417-421`, `WorldStrip.gd:218-221, 837-838`
- **Current Gameplay Purpose:** Economic multiplier, late-game forge cap unlocker, offline Gold tax enabler, and Stage 3 unlock qualifier.
- **Construction Requirements, Costs & Upgrades:**
  - **Unlock Prerequisite:** Blacksmith Stage `>= 1` (`RpgState.gd:130-131`).
  - **Placement:** Any empty guild plot `plot_1..plot_4`.
  - **Cost & Time:** `12 Wood, 6 Stone, 60 Gold` · **`2` qualifying dungeon clears**.
  - **Max Stage:** `1` (unique).
- **Sub-Prop Spawned When Built:** `notice_board` (`px + 54`, `WorldStrip.gd:218-221`) — **purely decorative**, not clickable, no quests/bounties.
- **Passive Bonuses (All Implemented):**
  1. **+25% Gold Multiplier (`TOWN_HALL_GOLD_MULT = 1.25`):** Applied to every enemy kill Gold reward (`floor(base_gold * stage_gold_mult * 1.25)`, `RpgState.gd:738-739`), every dungeon clear bonus Gold (`floor(clear_gold * 1.25)`, `RpgState.gd:545`), and offline Gold tax (`RpgState.gd:755`).
  2. **Forge Gear Cap Raised `5 → 20`** (`RpgState.gd:315-316`).
  3. **Unlocks Barracks and Medical Camp** (`RpgState.gd:136-143`).
  4. **Enables Offline Passive Gold Tax:** `min(240, floor(offline_minutes * 1.25))` Gold after `>= 30s` away, up to `8h` cap (`RpgState.gd:748-760`).
  5. **Dungeon Stage 3 Unlock Path:** Satisfies the OR condition (`hall >= 1 or gear >= 3 or lv >= 6`) once Stage 2 is cleared (`RpgState.gd:391-392`).
- **Active Effects / Services:** **NONE.** No tax collection button, no town policies/edicts, no notice-board bounties, no resource storage caps, no villager/worker management.
- **Player Click Behavior (`WorldStrip.gd:837-838`):** Floating popup `"HALL +25%G"` only (when built).
- **Hero Interaction:** Ambient fallback only — if Mage has no work and Medical Camp is not yet built, Mage walks to `town_hall.x + 34` and idles facing it (`PartyCoordinator.gd:417-421`). No gameplay effect.
- **Management Interface:** None. (`TOWN` tab in the bottom drawer displays active build projects and resource node stocks, not Town Hall services.)

---

#### D. Barracks (`barracks`) — **IMPLEMENTED (Passive Combat Buffs + Cosmetic Training Dummy)** *(Zero active services)*
- **Source:** `RpgBalance.gd:33, 40, 47, 124-126`, `RpgState.gd:136-140, 267-268, 329-365, 393-394`, `PartyCoordinator.gd:240-241, 399-403, 447-452`, `WorldStrip.gd:222-225, 652-658, 839-840`
- **Current Gameplay Purpose:** Permanent party-wide offensive stat booster and Stage 4 unlock qualifier.
- **Construction Requirements, Costs & Upgrades:**
  - **Unlock Prerequisite:** Town Hall Stage `>= 1` (`RpgState.gd:136-137`).
  - **Placement:** Any empty guild plot `plot_1..plot_4`.
  - **Cost & Time:** `12 Wood, 6 Stone, 100 Gold` · **`2` qualifying dungeon clears**.
  - **Max Stage:** `1` (unique).
- **Sub-Prop Spawned When Built:** `training_dummy` (`px + 52`, `WorldStrip.gd:222-225`) — animated visual prop, not clickable.
- **Passive Bonuses (All Implemented):**
  1. **`+4` Shared Base ATK** (`BARRACKS_ATK_BONUS = 4`) — boosts Paladin, Ranger, and Mage base damage rolls (`RpgState.gd:331, 353`).
  2. **`15%` Critical Strike Chance (`BARRACKS_CRIT_CHANCE = 0.15`) at `1.6×` Damage (`BARRACKS_CRIT_MULT = 1.6`)** — applies to Paladin melee and Ranger/Mage base rolls (`RpgState.gd:349-365`).
  3. **Dungeon Stage 4 Unlock Path:** Satisfies the OR condition (`brks >= 1 or med >= 1 or gear >= 5`) once Stage 3 is cleared (`RpgState.gd:393-394`).
- **Active Effects / Services:** **NONE.** No hero recruitment, no class switching, no skill upgrades, no active training drills, no formation editor.
- **Player Click Behavior (`WorldStrip.gd:839-840`):** Floating popup `"+4ATK 15%CRIT"` only (when built).
- **Hero Interaction (Cosmetic Only!):** When Paladin has no active work in SAFE mode and Barracks is built, `PartyCoordinator` assigns ambient task `"train"` (`PartyCoordinator.gd:400-402, 447-452`). Paladin walks to `training_dummy.x - 18` and swings at the dummy every `1.9s`, triggering dummy flash, shake, and `hit_slash` VFX (`WorldStrip.gd:652-658`). **This grants `0 XP`, `0 ATK`, and `0` temporary buffs.**
- **Management Interface:** None.

---

#### E. Medical Camp (`medical_camp`) — **IMPLEMENTED (Passive HP/Regen/Respawn Buffs + Rest Location)** *(Zero active services)*
- **Source:** `RpgBalance.gd:12, 34, 41, 48, 127`, `RpgState.gd:142-146, 269-272, 370-372, 393-394, 706-716`, `HeroBrain.gd:72-75, 108-130`, `PartyCoordinator.gd:412-416`, `WorldStrip.gd:226-229, 841-842`
- **Current Gameplay Purpose:** Permanent survivability upgrade, faster camp healing, safer defeat respawn, and Stage 4 unlock qualifier.
- **Construction Requirements, Costs & Upgrades:**
  - **Unlock Prerequisite:** Town Hall Stage `>= 1` (`RpgState.gd:142-143`).
  - **Placement:** Any empty guild plot `plot_1..plot_4`.
  - **Cost & Time:** `10 Wood, 5 Stone, 90 Gold` · **`2` qualifying dungeon clears**.
  - **Max Stage:** `1` (unique).
- **Sub-Prop Spawned When Built:** `herb_cauldron` (`px + 50`, `WorldStrip.gd:226-229`) — animated boiling cauldron prop, not clickable.
- **Passive Bonuses (All Implemented):**
  1. **`+30` Shared Max HP** (`MEDICAL_MAX_HP_BONUS = 30`) + immediate `+30` HP heal on completion (`RpgState.gd:271-272`).
  2. **`2.0×` Camp HP Regeneration Multiplier (`MEDICAL_REGEN_MULT = 2.0`)** during SAFE `REST` mode (`RpgState.gd:370-372`).
     - *Codebase Discrepancy Note:* The floating click popup at `WorldStrip.gd:842` displays `"2.5X HEAL +30HP"`, whereas the actual formula in `RpgBalance.gd:12` and `RpgState.gd:372` (and `BUILD` tab text in `RpgBalance.gd:34`) is **`2.0×`**.
  3. **Upgraded Defeat Respawn:** When Paladin dies in a raid, the party respawns at Medical Camp's plot X with **`85%` Max HP** instead of Cottage (`x = 136`) with `65%` Max HP (`RpgState.gd:711-715`).
  4. **Upgraded `REST` Location:** When HP drops below `30%` in SAFE mode, the party walks to Medical Camp's plot X to recover to `92%` (`HeroBrain.gd:72-75, 108-130`).
  5. **Dungeon Stage 4 Unlock Path:** Satisfies the OR condition (`brks >= 1 or med >= 1 or gear >= 5`) once Stage 3 is cleared (`RpgState.gd:393-394`).
- **Active Effects / Services:** **NONE.** No "Heal Now" button, no potion crafting or consumables, no injury/fatigue/status-cure mechanics, no paid healing service.
- **Player Click Behavior (`WorldStrip.gd:841-842`):** Floating popup `"2.5X HEAL +30HP"` only (when built).
- **Hero Interaction:**
  - `REST` anchor during critical HP recovery (`HeroBrain.gd:72-75`).
  - Ambient visual fallback for Mage: when Mage has no SAFE work, Mage stands at `herb_cauldron.x - 18` facing the cauldron (`PartyCoordinator.gd:412-416`). **No potions or buffs are brewed.**
- **Management Interface:** None.

---

#### F. Tavern — **PLANNED / NOT IMPLEMENTED**
- **Evidence:** Zero references in `StateFormat.gd`, `RpgBalance.gd`, `RpgState.gd`, `WorldStrip.gd`, `WorldProp.gd`, `RpgHud.gd`, or `content/rpg/manifest.json`.
- **Current Architectural Readiness:** Explicitly excluded from M3-C per design review. Adding a Tavern later would require adding a new building entry to `BUILDING_KEYS` / `BUILDING_META` / `BUILDING_COSTS` / `BUILDING_CLEARS`, adding a 5th guild plot (since `plot_1..plot_4` currently fit the 4 existing guild buildings 1:1), adding prop art to `props.png` + `manifest.json`, and authoring its gameplay service.

---

## 2. Hero and Party Systems

### 2.1 Party Roster & Shared vs. Individual State — **IMPLEMENTED (Shared Stat Core + Per-Hero Roles/Slots)**
- **Source:** `StateFormat.gd:58-84`, `RpgBalance.gd:14-18, 69-119`, `RpgState.gd:277-366, 687-731`, `WorldStrip.gd:21, 328-363`, `HeroUnit.gd:8-43, 104-144`
- All three heroes appear and act simultaneously from minute 0:

| Hero ID | Display Tag | Combat Role (`HeroUnit.combat_role`) | Sprite Sheet Row (`heroes.png`) | Individual State | Shared State |
| :--- | :---: | :--- | :--- | :--- | :--- |
| `paladin` | `PAL` | `"melee"` (Frontline Tank — **melee-only**, `can_shoot() == false`) | Rows `0–6` | Position `x`, animation/CDs, `equipped_items["paladin"]`, SAFE role affinity, `show_hp_bar = true` | `hero.hp`, `hero.max_hp`, `hero.level`, `hero.xp`, `hero.atk`, `hero.def`, `gear_level`, Barracks buff |
| `ranger` | `RNG` | `"ranged_bow"` (Midline Archer — **ranged-only in combat**, `can_melee("combat") == false`) | Rows `7–13` | Position `x`, animation/CDs, `attack_speed_mult`, `equipped_items["ranger"]`, SAFE role affinity | Shares all base stats (`atk`, `level`, `xp`, `hp`, `max_hp`, `gear_level`, Barracks crit/ATK) |
| `mage` | `MAG` | `"ranged_magic"` (Backline Caster — **ranged-only in combat**, `can_melee("combat") == false`) | Rows `14–20` | Position `x`, animation/CDs, `equipped_items["mage"]`, SAFE role affinity | Shares all base stats (`atk`, `level`, `xp`, `hp`, `max_hp`, `gear_level`, Barracks crit/ATK) |

#### Critical Designer Notes on Shared vs. Individual Stats
1. **Base Starting Stats (`StateFormat.gd:76-84`):**
   - `level = 1`, `xp = 0`, `hp = 100`, `max_hp = 100`, `atk = 14`, `def = 2`, `x = 160.0`.
   - Walk speed for all 3 heroes: `WALK_SPEED = 56.0 px/s` (`HeroUnit.gd:8`).
2. **Leveling Curve (`RpgBalance.gd:14-18, 215-216`, `RpgState.gd:718-731`):**
   - XP needed to advance from `level` to `level + 1`: `55 + (level - 1) * 45` (Lv1→2: `55`, Lv2→3: `100`, Lv3→4: `145`, Lv4→5: `190`...).
   - Per level-up (applied to shared `hero` record): `+12 Max HP`, `+2 ATK`, `+1 DEF` on even levels (`level % 2 == 0`), and instant heal of `max(12, round(new_max_hp * 0.30))`.
3. **Single Party Health Pool:**
   - Enemies (`EnemyUnit.gd:41-82`, `WorldStrip.gd:497-499, 719-727`) exclusively track and strike `world.hero` (Paladin).
   - Ranger and Mage have **no independent damage intake, aggro, or death state** (`HeroUnit.take_hit` is never called on `companions`). When Paladin dies (`hp <= 0`), the raid fails and all 3 heroes respawn together (`WorldStrip.gd:773-785`).
4. **No Mana, Stamina, Individual Levels, Talent Trees, or Active Skills:** All of these are **NOT IMPLEMENTED**.

---

### 2.2 SAFE-Mode Behavior & PartyCoordinator — **IMPLEMENTED**
- **Source:** `HeroBrain.gd:58-193`, `PartyCoordinator.gd:1-469`
- Every tick in SAFE mode, `HeroBrain.step_party()` resolves a strict priority hierarchy:
  - **Tier 0 — Defeat / Active Dungeon Raid (`HeroBrain.gd:81-105`):** If Paladin is dead (`FALL`) or `phase == "dungeon"`, `coordinator.clear_all()` immediately suspends all SAFE tasks/reservations and enters combat formation.
  - **Tier 1 — Critical Party Recovery (`HeroBrain.gd:107-131`):** If `hp / max_hp < 0.30` (or already in `"REST"` and `< 0.92`), all SAFE tasks and forging clear. All 3 heroes walk to Medical Camp (if built) or Cottage (`x = 88`) and Paladin heals continuously at `camp_regen_per_sec()` (`3.2 + 0.8 * cottage_stage`, doubled if Medical Camp built).
  - **Tier 2 — Manual Anvil Forge (`HeroBrain.gd:133-158`):** If `forge_cycles_left > 0` and Smithy is built, **only Paladin** is added to `locked_ids` to perform the Anvil hammering animation (`18` animation steps per cycle at `12 steps/sec` = `1.5s/cycle`). Ranger and Mage stay free to gather or break ground.
  - **Tier 3–5 — Shared SAFE Party Coordination (`PartyCoordinator.step_safe()`, `PartyCoordinator.gd:192-465`):**
    1. **Project-Only Work Rule (`PartyCoordinator.gd:299-329`, `RpgState.gd:439-488`):** Heroes **never** auto-gather or auto-build unless the player has approved at least one building project in `state.data.projects`. With 0 approved projects, all 3 heroes stay in ambient Camp roles.
    2. **Task Candidates & Scoring (`PartyCoordinator.gd:20-24, 299-368`):**
       - Groundbreak candidate (`build:<plot_id>`): base priority `300.0` (primary objective) or `260.0` (secondary project), eligible only when `state.can_break_ground(plot_id)` and unreserved resources cover the cost.
       - Gather candidate (`gather:<node_key>`): base priority `220.0`, generated **only** when `missing_wood - pending_yield().wood > 0` (for harvestable `oak_1`/`oak_2`) or `missing_stone - pending_yield().stone > 0` (for harvestable `stone_deposit_1`/`stone_deposit_2`).
       - Total score: `priority + role_affinity - min(32.0, distance_px / 25.0)`.
       - **Soft Role Affinities (`PartyCoordinator.gd:20-24`):**
         - `paladin`: `build +45`, `train +35`, `guard +25`, `gather_stone +20`, `gather_wood +10`
         - `ranger`: `gather_wood +45`, `scout +30`, `gather_stone +15`, `build +10`
         - `mage`: `gather_stone +45`, `support +35`, `gather_wood +15`, `build +10`
       - Because these are **soft scores** (not locks), if Paladin is busy forging, Ranger or Mage will step in to break ground on a ready project.
    3. **Conflict & Anti-Overgather Protections:**
       - `node_reservations[node_key] = hero_id`: at most 1 hero per tree/stone node.
       - `build_reservations[plot_id] = {owner_id, building, swings, cost}`: at most 1 hero breaks ground per plot, and `_committed_build_cost()` prevents two projects from double-spending the same resources.
       - `pending_yield()`: subtracts `1` per active gatherer from missing resource demand so excess heroes don't over-gather.
       - **Committed Task Lock (`PartyCoordinator.gd:237-269, 286`):** Heroes on non-ambient tasks keep their task until completed, invalid (node depleted / cost no longer met), or superseded by a player click (`priority = 1000.0`).
    4. **Ambient Fallbacks (`PartyCoordinator.gd:397-423, 447-465`):** When no useful work is available (no approved projects, all needed nodes depleted, or blocked by Gold):
       - **Paladin:** Swings at `training_dummy` every `1.9s` if Barracks built (`"train"`), otherwise guards Camp gate at `x = 632` (`"guard"`).
       - **Ranger:** Patrols back and forth along Woodland edge `x = 662..712` (`"scout"`; stands still at `672` in `CALM` reduced-motion mode).
       - **Mage:** Stands near `herb_cauldron` (if Medical Camp built), else `town_hall` (if built), else `campfire` at `x = 398` (`"support"`).

---

### 2.3 Combat Roles, Targeting, Damage Calculations & Recovery — **IMPLEMENTED**
- **Source:** `HeroBrain.gd:194-258`, `HeroUnit.gd:9, 78-128`, `RpgState.gd:329-366, 687-716`, `EnemyUnit.gd:57-115`, `WorldStrip.gd:536-556, 622-705, 719-785`

#### Strict Role Enforcement & Positioning in DUNGEON Phase
| Hero | Role & Restriction | Combat Reach / Kiting Band | Attack Cooldown | Attack Animation |
| :--- | :--- | :--- | :--- | :--- |
| **Paladin** | Frontline melee-only (`can_shoot() == false`) | Approaches to `20px`, swings at `<= 25px` (`MELEE_REACH`); hit check `<= 34px` | `0.72s` (`HeroUnit.gd:111`) | Alternates `attack01` (sweep) and `attack02` (leap slam, `+2` flat bonus dmg + `crit_impact` VFX) |
| **Ranger** | Midline ranged-bow only (`can_melee("combat") == false`) | Kites back if `< 32px`, shoots `32..118px`, ideal stand `44px` back | `1.55s / attack_speed_mult` (`1.348s` w/ Whisperwood Bow; `HeroUnit.gd:122-123`) | `attack03` fires arrow projectile (`210 px/s`, `hit_slash` VFX) |
| **Mage** | Backline ranged-magic only (`can_melee("combat") == false`) | Kites back if `< 46px`, casts `46..142px`, ideal stand `66px` back | `2.05s` (`HeroUnit.gd:122`) | `attack03` fires cyan arcane bolt (`210 px/s`, `lightning_strike` VFX) |

*Note:* During SAFE mode, Ranger and Mage *are* allowed to use `trigger_melee("gather:...")` / `trigger_melee("build:...")` for harvesting and groundbreaking (`HeroUnit.gd:78-81` restricts only `context == "combat"`).

#### Exact Damage Formulas (Audited Directly from Code)
Let `shared_atk = hero.atk + (4 if barracks_stage >= 1 else 0)` and `crit_mult = 1.6` (with `15%` chance if `barracks_stage >= 1`, else `0%`).

1. **Paladin Melee Hit (Physical — `RpgState.gd:352-365`, `WorldStrip.gd:696-698`, `EnemyUnit.gd:84-94`):**
   - `base = shared_atk + paladin_item.phys_atk` (`+8` with Sunforged Mace)
   - `rolled = round(base * 1.6)` if crit else `base`
   - `raw = rolled + (2 if clip == "attack02" else 0)`
   - `dealt = max(1, raw - enemy.def)` *(uses Physical Armor `def`; ignores `mres`)*
2. **Ranger Arrow Hit (Physical — `RpgState.gd:352-365`, `WorldStrip.gd:633-649`, `EnemyUnit.gd:84-94`):**
   - `base_bow = max(1, round(shared_atk * 0.85))`
   - `rolled = round(base_bow * 1.6)` if crit else `base_bow`
   - `raw = max(1, round(rolled * 0.40)) + ranger_item.phys_atk` (`+6` with Whisperwood Bow — **added after crit & 0.40× scaling**)
   - `dealt = max(1, raw - enemy.def)` *(uses Physical Armor `def`; ignores `mres`)*
3. **Mage Arcane Bolt Hit (Magic — `RpgState.gd:352-365`, `WorldStrip.gd:632-649`, `EnemyUnit.gd:84-94`):**
   - `base_mag = max(1, round(shared_atk * 0.85))`
   - `rolled = round(base_mag * 1.6)` if crit else `base_mag`
   - `raw = max(1, round(rolled * 0.50)) + mage_item.magic_power` (`+10` with Azure Focus Staff — **added after crit & 0.50× scaling**)
   - `effective_mres = max(0, floor(enemy.mres * (1.0 - mage_item.magic_pen_pct)))` (`0.05` pen with Azure Focus Staff)
   - `dealt = max(1, raw - effective_mres)` *(uses Magic Resistance `mres`; **never** touches Physical Armor `def`)*
4. **Enemy Melee Strike vs. Paladin (`RpgState.gd:333-335, 687-691`, `WorldStrip.gd:719-727`):**
   - Enemies attack every `1.45s` when within `enemy.reach` (`22–30px`); hit check `<= reach + 10px`.
   - `effective_def = hero.def + paladin_item.armor` (`+5` with Sunforged Mace).
   - `dealt = max(1, enemy.atk - effective_def)`.
   - *Note:* Enemies deal physical melee damage only; no enemy ranged attacks, magic attacks, AoEs, or status effects exist.

---

### 2.4 How Player Clicks Affect Hero Behavior — **IMPLEMENTED**
- **Source:** `WorldStrip.gd:787-843`, `HeroBrain.gd:33-65`, `PartyCoordinator.gd:133-190`
- Clicking directly on entities in the world strip (`< 5px` mouse travel, outside HUD/drawer):
  - **Click an Enemy (during RAID):** Sets `brain.set_priority("enemy", enemy)` (`TARGET!` popup). Paladin focuses that enemy until it dies. *(Note: Companions still target `_nearest_enemy(leader.position.x)`, not `priority_enemy`; `HeroBrain.gd:224`.)*
  - **Click Mine Entrance (`x = 1190`):** Starts a dungeon raid if in SAFE phase; shows `"RAID ACTIVE"` if already raiding.
  - **Click Built Smithy / Anvil:** Queues cosmetic 2-cycle anvil animation for Paladin (`FORGE!` popup).
  - **Click Approved Ready Building Site:** Calls `request_safe_priority(plot_id)` (`priority = 1000.0`), dispatching the highest-scoring unlocked hero to break ground (`BREAK GROUND` popup).
  - **Click Harvestable Oak / Stone Deposit:** Calls `request_safe_priority(node_key)` (`priority = 1000.0`), immediately dispatching an unlocked hero to harvest **1 unit** from that node (`GATHER` popup) — **even if no building project currently needs that resource**, because `priority >= 1000.0` bypasses the `missing > 0` check in `PartyCoordinator._is_task_valid()` (`PartyCoordinator.gd:263`).
  - **Click Depleted Node:** Shows `"CLEAR X RAID"` popup; does not dispatch heroes.
  - **Click Ground / Heroes Directly:** No effect (no click-to-move hero control).

---

## 3. Gameplay Loop and Economy

### 3.1 SAFE / DUNGEON Phase Transitions — **IMPLEMENTED**
- **Source:** `RpgState.gd:39-44, 519-616, 706-716`, `WorldStrip.gd:372-435, 520-535, 743-785`, `SaveRepository.gd:60-64`
- **SAFE Phase (`phase == "safe"`):**
  - **Zero enemies ever spawn** (`WorldStrip.gd:522-523`).
  - Game always boots/reloads into SAFE phase (saving mid-raid resets `phase = "safe"` and clears `raid_eligible = false` on load so reloads cannot preserve broken raid states; `SaveRepository.gd:60-64`).
  - Party runs `PartyCoordinator` (gathering/groundbreaking for approved projects, or ambient Camp behavior) and critical HP recovery.
- **Entering DUNGEON Phase (`phase == "dungeon"`):**
  - Triggered **strictly manually** by the player via: (a) collapsed bottom bar `RAID D#` button, (b) `DNG` drawer tab `RAID D#` button, (c) clicking the Mine Entrance prop (`x = 1190`), or (d) pressing keyboard **`R`**.
  - `state.start_dungeon()` (`RpgState.gd:519-536`) locks `selected_dungeon`, snapshots `raid_eligible = true` **only** on projects already `under_construction` with `cost_paid == true`, and mints an idempotent `clear_id = dungeon_clears + 1`.
  - `WorldStrip.start_dungeon_raid()` loads the stage's enemy roster into `_dungeon_queue`, spawns the first enemy at `x = 1165`, switches camera to `"combat"`, and clears all SAFE reservations.
  - `_step_spawner()` maintains up to `2` living enemies on screen at once, spawning the next queued enemy every `spawn_interval` (`2.0–2.4s`).
- **Exiting DUNGEON Phase (3 Paths):**
  1. **Victory (All queued & living enemies killed):** Calls `state.complete_dungeon(_dungeon_clear_id)` (`WorldStrip.gd:744-771`). Returns to SAFE, awards clear Gold/XP, replenishes nodes, advances `raid_eligible` construction (completing ready buildings immediately), checks stage unlocks, and restores saved camera mode/target.
  2. **Manual Abort (`DNG` tab `ABORT RAID` button):** Calls `world.abort_dungeon_raid()` → `state.abort_dungeon()` (`WorldStrip.gd:400-411`, `RpgState.gd:608-615`). Clears enemies/projectiles, resets `raid_eligible = false`, returns to SAFE, restores camera. **No clear rewards, no node replenishment, no construction progress.** (Gold/XP from enemies already killed before aborting are kept.)
  3. **Defeat (Paladin reaches `0 HP`):** Plays `0.85s` death animation → `_on_hero_death_finished()` → `state.respawn_hero()` (`WorldStrip.gd:773-785`, `RpgState.gd:706-716`). Clears enemies, resets `raid_eligible = false`, returns to SAFE, restores camera, and revives party at Medical Camp (`85%` HP) or Cottage (`65%` HP). **No clear rewards, no node replenishment, no construction progress.**

---

### 3.2 Resource Gathering, Depletion & Replenishment — **IMPLEMENTED**
- **Source:** `RpgBalance.gd:7, 53-58`, `StateFormat.gd:41-47, 250-266`, `RpgState.gd:63-84, 558-578`, `WorldProp.gd:105-134, 188-203`, `WorldStrip.gd:670-682`
- **Active Resource Nodes (4 total in Woodland & Mine Frontier):**

| Node Key | Resource | World X | Max Yield / Cycle | Hits per 1 Unit | Replenish Requirement | Replenish Rule on Successful Clear |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `oak_1` | Wood | `735.0` | `4` | `3` swings (`NODE_MAX_HITS`) | `1` clear | Any Oak with `remaining < 4` tops up to full `4/4` |
| `oak_2` | Wood | `925.0` | `4` | `3` swings | `1` clear | Any Oak with `remaining < 4` tops up to full `4/4` |
| `stone_deposit_1` | Stone | `835.0` | `3` | `3` swings | `2` clears | Advances `clears_since_depleted += 1` **only when `remaining == 0`**; refills to `3/3` at `2` |
| `stone_deposit_2` | Stone | `1015.0` | `3` | `3` swings | `2` clears | Advances `clears_since_depleted += 1` **only when `remaining == 0`**; refills to `3/3` at `2` |

- **Total Yield per Full Cycle:** `8 Wood` every `1` successful clear; `6 Stone` every `2` successful clears (i.e., `3 Stone` amortized per clear once depleted).
- **Important Nuance for Designers:** Because Stone Deposits only increment `clears_since_depleted` when `remaining == 0` (`RpgState.gd:572`), a partially harvested Stone Deposit (e.g., `1/3` remaining) will **not** top up on dungeon clears until mined down to `0/3`, whereas partially harvested Oaks (`1..3/4`) **do** top up to `4/4` on every clear (`RpgState.gd:564-569`).
- **Visual Feedback (`WorldProp.gd:115-117, 188-203`):** Depleted nodes dim to `55%` alpha/tint and draw amber/gray replenishment pips below the prop; partially harvested nodes draw a thin yield bar.
- **No Time-Based Respawning:** `NODE_RESPAWN_SECONDS := 11.0` in `RpgBalance.gd:8` is an unused legacy reference constant; `WorldProp._process()` has zero respawn timer logic.

---

### 3.3 Building Construction & Progression — **IMPLEMENTED**
- **Source:** `RpgState.gd:191-273, 528-532, 579-592`, `WorldStrip.gd:660-668, 706-717, 758-766, 980-990`
- **4-Step Lifecycle of Every Building Project:**
  1. **Player Approves (`BUILD` tab → `approve_build(plot_id, bkey)`):** Creates entry in `state.data.projects[plot_id]` with `status = "approved"`, `cost_paid = false`, `clears_done = 0`, `clears_required = 1 or 2`, `raid_eligible = false`. Building foundation sprite (`*_site`) appears on the chosen plot with a `"SITE"` badge.
  2. **Party Gathers & Breaks Ground (`PartyCoordinator` → `WorldStrip._finish_groundbreak`):** Heroes gather missing Wood/Stone. Once Wood, Stone, and Gold are sufficient, a hero walks to `plot.stand_x`, swings 3 times (`BUILD_SWINGS_REQUIRED = 3`), and calls `state.break_ground(plot_id)`. Resources are deducted, `status` becomes `"under_construction"`, `cost_paid = true`, `plots[plot_id]` locks to the building, and the world badge changes to `"0/N"`.
  3. **Qualifying Raid Clears (`start_dungeon()` → `complete_dungeon()`):**
     - `start_dungeon()` sets `raid_eligible = true` **only** if `status == "under_construction"` and `cost_paid == true` at the moment the raid begins.
     - Projects approved or broken ground *after* a raid starts cannot gain credit from that raid.
     - On successful clear, each `raid_eligible` project increments `clears_done += 1` and resets `raid_eligible = false`.
  4. **Immediate Completion on Final Clear:** When `clears_done >= clears_required`, `_apply_completed_building()` increments the building stage, applies passive bonuses, removes the project from `projects`, swaps the sprite to the completed animated building + sub-props, and plays `sparkle_burst` (or `heal_aura` for Medical Camp) + `"<BUILDING> BUILT!"` popup immediately upon returning to SAFE.

#### Complete Building Tech Tree & Total Resource Cost Table
| Building | Prerequisite | Wood | Stone | Gold | Qualifying Clears | Permanent Effect |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **Cottage Stg 1** | None | `5` | `3` | `0` | `1` | `+15 Max HP`, `+0.8 HP/s` regen, unlocks Smithy |
| **Cottage Stg 2** | Cottage 1 | `8` | `3` | `0` | `1` | `+15 Max HP`, `+0.8 HP/s` regen |
| **Cottage Stg 3** | Cottage 2 | `10` | `4` | `0` | `1` | `+15 Max HP`, `+0.8 HP/s` regen |
| **Cottage Stg 4** | Cottage 3 | `12` | `6` | `0` | `2` | `+15 Max HP`, `+0.8 HP/s` regen |
| **Blacksmith** | Cottage 1 | `8` | `4` | `0` | `1` | `+2 ATK, +1 DEF`, unlocks Gear Forge (`0..5`) & Town Hall |
| **Town Hall** | Blacksmith | `12` | `6` | `60` | `2` | `+25%` Gold mult, Forge cap `5→20`, offline Gold tax, unlocks Barracks/Med Camp |
| **Barracks** | Town Hall | `12` | `6` | `100` | `2` | `+4 ATK`, `15%` Crit (`1.6×` dmg), cosmetic training dummy |
| **Medical Camp** | Town Hall | `10` | `5` | `90` | `2` | `+30 Max HP`, `2.0×` Camp regen, `85%` HP respawn at Medical Camp |
| **Total (All Maxed)** | — | **`77 W`** | **`37 S`** | **`250 G`** | **`12` project-clears** *(parallelizable up to 2 projects)* | — |

---

### 3.4 Gold Generation & Spending — **IMPLEMENTED**
- **Sources of Gold:**
  1. **Enemy Kills (`RpgState.gd:733-746`):** `max(1, floor(enemy.gold * stage_gold_mult * gold_multiplier()))` — committed immediately per kill.
  2. **Dungeon Clear Bonus (`RpgState.gd:545, 555`):** `floor(stage.clear_gold * gold_multiplier())` — committed on full wave clear.
  3. **Offline Town Hall Tax (`RpgState.gd:754-758`):** `min(240, floor(offline_minutes * 1.25))` — only when `town_hall_stage >= 1` and `offline_seconds >= 30.0`.
- **Gold Sinks:**
  1. **Building Construction:** Town Hall (`60G`), Medical Camp (`90G`), Barracks (`100G`) = `250G` total.
  2. **Blacksmith Gear Forging:** `30 + gear_level * 20` per level (`350G` for Lv `0→5`; `4,400G` cumulative for Lv `0→20`).
  3. **Prototype Item Shop (Placeholder Prices):** `150G` each × 3 weapons = `450G` total (`RpgBalance.gd:69-119`).
- **Not Implemented:** No item selling, no resource trading/market, no recurring upkeep costs, no Gold caps below `100,000,000`.

---

### 3.5 Dungeon Stages, Unlocks & Rewards — **IMPLEMENTED**
- **Source:** `RpgBalance.gd:131-207, 230-299`, `RpgState.gd:380-432, 513-606`
- Farming (`selected_dungeon`) is decoupled from unlocking (`highest_dungeon_unlocked`): unlocking a new stage **never** forces `selected_dungeon` upward; players switch stages freely via `DNG` tab `- / +` controls while in SAFE phase (`RpgState.gd:410-431`).

#### Enemy Table (`RpgBalance.gd:131-207`)
| Enemy Kind | Label | Max HP | ATK | Phys Armor (`def`) | Magic Res (`mres`) | XP | Base Gold | Speed (`px/s`) | Reach (`px`) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `goblin` | `GOBLIN` | `72` | `6` | `0` | `0` | `12` | `5` | `40` | `22` |
| `orc` | `ORC` | `142` | `10` | `3` | `1` | `20` | `9` | `35` | `24` |
| `blood_monster` | `BLOOD` | `240` | `15` | `4` | `5` | `36` | `16` | `38` | `25` |
| `demon` | `DEMON` | `390` | `19` | `5` | `6` | `65` | `28` | `32` | `28` |
| `demon_boss` | `OVERLORD` | `1080` | `22` | `7` | `10` | `140` | `65` | `30` | `30` |

#### Dungeon Stage Roster, Rewards & Flexible OR Unlock Rules
| Stage | Tag & Label | Roster (Total Enemies) | Base Kill Gold + Clear Gold | Base Total XP | Unlock Prerequisite (`_compute_unlocked_stage`, `RpgState.gd:380-397`) |
| :--- | :--- | :--- | :---: | :---: | :--- |
| **1** | `D1 GOBLINS` | `5× goblin` (5) | `25 + 18 = 43 G` *(53G w/ Hall)* | `60 + 20 = 80 XP` | Unlocked at start |
| **2** | `D2 ORCS` | `2× goblin, 7× orc` (9) | `73 + 38 = 111 G` *(138G w/ Hall)* | `164 + 40 = 204 XP` | `cleared >= 1` **AND** (`gear >= 1` **OR** `level >= 3`) |
| **3** | `D3 BLOOD` | `2× orc, 7× blood_monster` (9) | `130 + 65 = 195 G` *(243G w/ Hall)* | `292 + 65 = 357 XP` | `cleared >= 2` **AND** (`town_hall >= 1` **OR** `gear >= 3` **OR** `level >= 6`) |
| **4** | `D4 BOSS` | `2× blood, 6× demon, 1× demon_boss` (9) | `265 + 110 = 375 G` *(468G w/ Hall)* | `602 + 120 = 722 XP` | `cleared >= 3` **AND** (`barracks >= 1` **OR** `medical_camp >= 1` **OR** `gear >= 5`) |
| **5–99** | `D4+1 .. D4+95` | Same 9-enemy boss roster, scaled by `extra = stage - 4`: `hp_mult = 1 + 0.15*extra`, `atk_mult = 1 + 0.10*extra`, `gold_mult = 1 + 0.20*extra` | `round(110 * gold_mult)` clear + scaled kills | `602 + (120 + 30*extra)` | Clearing current highest unlocked stage (`>= 4`) unlocks `cleared + 1` up to Stage 99 |

---

### 3.6 Offline Progression — **IMPLEMENTED**
- **Source:** `WorldSession.gd:6-20`, `Main.gd:43-46, 119-122`, `RpgState.gd:748-760`
- Triggered on app launch (from `last_seen_unix`) and when returning from `INACTIVE` (tray/minimized) mode, using monotonic ticks during one run to block wall-clock tampering (`WorldSession.gd:14-20`).
- **Rules (`RpgState.apply_offline(seconds)`):**
  - Capped at `MAX_CATCHUP_SECONDS = 28800.0` (`8 hours`).
  - Ignored if `< 30.0` seconds.
  - **Wood & Stone:** Strictly `0 Wood, 0 Stone` (disabled to protect dungeon-cycle economy).
  - **HP Recovery:** Sets `hero.hp = hero.max_hp` (full heal) and ensures `phase = "safe"`.
  - **Gold Income:** `0 G` if Town Hall is not built; `min(240, floor(minutes * 1.25))` if `town_hall_stage >= 1` (reaches the `240G` cap after `192` minutes / `3.2 hours`).
  - **No offline auto-raids, no offline construction ticks, no offline node refills, no offline stage unlocks.**

---

### 3.7 Summary: Systems Dependent vs. Independent of Successful Dungeon Clears
| System | Depends on Successful Clear? | Notes |
| :--- | :---: | :--- |
| Oak Wood replenishment (`4W`) | **YES** (`1` clear) | Tops up any Oak `< 4` |
| Stone Deposit replenishment (`3S`) | **YES** (`2` clears) | Counts only while `remaining == 0` |
| Construction completion (`clears_done`) | **YES** (`1` or `2` clears) | Only for projects already `under_construction` at raid start (`raid_eligible == true`) |
| Clear bonus Gold & XP | **YES** | Idempotently guarded by `last_clear_reward_id` |
| Dungeon stage unlocks (`highest_dungeon_cleared`) | **YES** | Combined with flexible OR power gates |
| Individual enemy kill Gold & XP | **NO** | Awarded immediately on each enemy death |
| Blacksmith Gear Forging & Item Shop | **NO** | Instant upon spending Gold (and Wood/Stone for Gear `>= 5`) |
| SAFE HP regeneration & Offline Gold/HP | **NO** | Real-time regen during `REST`; offline time for HP + Town Hall Gold |

---

## 4. UI and Interaction Architecture

### 4.1 HUD & 6-Tab Expandable Bottom Drawer — **IMPLEMENTED**
- **Source:** `RpgHud.gd:1-673`, `RpgView.gd:44-251`, `ui/PixelType.gd:1-66`
- All HUD chrome is custom-drawn onto the `320×144` canvas using crisp integer rectangles, 16×16 icons from `icons.png`, and the 5×7 bitmap font in `PixelType.gd` (supports `A–Z`, `0–9`, `/ + - . ! : %` and space).
- **Top Bar (`y = 0..24`, ALWAYS visible and live):**
  - Left pill (`4,3,96,20`): Heart icon, HP bar, `HP/MAX`, shared Level (`L#`).
  - Camera cluster (`102..165, y=4..22`): `[P]` Paladin Follow, `[R]` Ranger Follow, `[M]` Mage Follow, `[F]` Free Camera (displays highlighted `[C]` during RAID Combat Camera).
  - Resource pill (`167,3,133,20`): Wood, Stone, and Gold icons + live counts.
  - Exit button (`302,3,14,20`): `[X]` saves and quits immediately.
  - Empty space along `y <= 24` drags the borderless OS desktop window (`RpgView.gd:194-198`).
- **Collapsed Bottom Bar (`y = 126..144`, when drawer closed):**
  - Status pill (`4,128,150,13`): `"SAFE <MODE>"` (`PATROL`, `GATHER`, `BUILD`, `FORGE`, `TRAIN`, `REST`) or `"D#  X LEFT"` during RAID.
  - Raid button (`156,128,70,13`): `"RAID D#"` (active in SAFE) / `"IN RAID"` (disabled during RAID).
  - Menu button (`228,128,88,13`): `"MENU ▲"` opens the bottom drawer (`F1` toggles the same state).
- **Expanded Bottom Drawer (`Rect2(2, 52, 316, 90)`, leaves `y = 24..51` sky/world live behind it):**
  - **Does NOT pause the simulation** (`RpgView.gd:153-162`).
  - Strictly absorbs all clicks and mouse drags inside `DRAWER_RECT` (`RpgHud.gd:109-110, 160-178`, `RpgView.gd:188-192`) — zero click-through to world props and zero unintended camera panning.
  - **6 Tabs (`y = 54..66`) + Collapse `[v]` (`299,54,16,12`):**
    1. **`TOWN` (`RpgHud.gd:413-453`):** Current objective label, Cottage/Gear summary, live stock of all 4 resource nodes (`OAK1`, `OAK2`, `STN1`, `STN2`), and up to 2 active project rows showing plot tag, status (`GATHERING` / `READY!` / `RAID X/Y`), and clickable `CANCEL` button on unpaid projects.
    2. **`BUILD` (`RpgHud.gd:454-533`):** 5 selectable building pills (`COT`, `SMTH`, `HALL`, `BRKS`, `MED`), stage/bonus/unlock/cost/clear-cycle info, and plot placement buttons (`APPROVE P0 UPGRADE` for Cottage, or `P1..P4 BUILD` for guild buildings).
    3. **`ITEMS` (`RpgHud.gd:534-582`):** Left column shows the 3 prototype shop weapons (`SUN MACE`, `WHISP BOW`, `AZURE STF` with tinted icons, stat summary, and `150G` / `EQUIP` / `EQPD` button). Right column shows Smithy `GEAR X/Y`, forge cost, and `FORGE +1` button.
    4. **`PARTY` (`RpgHud.gd:583-611`):** 3 rows (`PAL`, `RNG`, `MAG`) displaying each hero's live task (`BUILD`, `GATHER`, `TRAIN`, `GUARD`, `SCOUT`, `SUPPORT`, `COMBAT`), effective class stats, equipped weapon short name, and quick `CAM` follow button.
    5. **`DNG` (`RpgHud.gd:612-639`):** `- / Stage Banner / +` selector (active in SAFE when `highest_dungeon_unlocked > 1`), `RAID D#` / `ABORT RAID` button, total clears & unlocked range, next unlock hint, and dungeon-cycle refill reminder.
    6. **`SET` (`RpgHud.gd:640-673`):** Integer scale buttons (`1X`, `2X`, `3X`), `PIN:ON/OFF` (always-on-top), `CALM:ON/OFF` (reduced motion), `VIEW:GROUND/SCENE/CLEAR`, two-click `RESET RUN` → `CONFIRM!`, `QUIT`, and shortcut legend (`ARROWS:PAN R:RAID B:VIEW F1:MENU`).

---

### 4.2 Input & Interaction Routing — **IMPLEMENTED**
- **Source:** `DesktopShell.gd:199-218`, `RpgView.gd:173-250`, `WorldStrip.gd:787-843`
- **Pointer Priority Chain (`RpgView.handle_pointer`):**
  1. `hud.handle_click(local)` — top bar buttons (`[P][R][M][F]`, `[X]`), open drawer tabs/buttons, or collapsed bottom bar buttons (`RAID`, `MENU`).
  2. `hud.is_in_drawer(local)` — absorbs any remaining press/drag inside the open drawer.
  3. `local.y <= 24.0` — empty top bar initiates OS window drag (`DesktopShell._drag_input`, `>= 4px` threshold).
  4. `not camp_open and local.y >= 126.0` — empty collapsed bottom bar absorbs clicks.
  5. **World Strip Region:** Press + drag `>= 5.0px` (`DRAG_THRESHOLD`) switches to Free Camera and pans (`world.pan_camera(-dx)`); press + release `< 5.0px` invokes `world.click_world(local)` (hit-testing enemies first, then props in explicit `click_order`).
- **Keyboard Bindings:**
  - `Left Arrow` / `Right Arrow`: Pan Free Camera at `190 px/s` (`RpgView.gd:15, 97-102, 228-235`).
  - `R`: Start Dungeon Raid when in SAFE phase (`RpgView.gd:240-242`).
  - `B`: Cycle view mode (`ground → scene → clear`, `RpgView.gd:237-239`).
  - `F1`: Toggle bottom drawer open/closed (`DesktopShell.gd:217-218`).
  - `Escape`: Collapse drawer if open; otherwise minimize to `INACTIVE` tray mode (`DesktopShell.gd:213-214`, `Main.gd:153`).
  - `Ctrl+Q`: Save and quit (`DesktopShell.gd:215-216`).
  - **`A` and `D`:** Strictly unbound (reserved for potential future manual hero movement).

---

### 4.3 Camera Behavior & Integer Window Scaling — **IMPLEMENTED**
- **Camera Modes (`WorldStrip.gd:34-38, 262-327, 507-514`):**
  - `"follow"`: Smoothly lerps (`delta * 6.0`, or instant snap in `CALM` reduced motion) toward `clamp(target_unit.x - 144.0, 0.0, 960.0)` for `paladin`, `ranger`, or `mage`.
  - `"free"`: Holds `camera_x` clamped to `[0.0, 960.0]`; controlled by world mouse drag or `←`/`→` arrows.
  - `"combat"`: Temporary automatic mode during RAID; frames the battle line at `clamp(paladin.x - 124.0, 0.0, 960.0)` so Paladin, backline companions, and approaching enemies stay in frame. Panning is disabled during `"combat"`. On raid clear, abort, or defeat, `restore_camera_from_raid()` restores the exact pre-raid `_saved_cam_mode` and `_saved_cam_target`.
  - Saved in `preferences.camera_mode` and `preferences.camera_target` (`Main.gd:189-194`).
- **Integer Window Scaling (`DesktopShell.gd:40-42, 117-136`):**
  - Logical canvas stays `320×144` (`CONTENT_SCALE_MODE_CANVAS_ITEMS`, `DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST`).
  - Window sizes: `1× = 320×144`, `2× = 640×288`, `3× = 960×432`.
  - Automatically steps down if `target_size` exceeds the current display's usable rect (`DesktopShell.gd:127-132`).
  - Accessible via `SET` drawer tab and system tray menu (`DesktopShell.gd:90-92`).

---

### 4.4 Prototype Item Shop, Inventory & Character Management — **PLACEHOLDER / PARTIALLY IMPLEMENTED**
- **Source:** `RpgBalance.gd:68-119`, `RpgState.gd:277-314`, `RpgHud.gd:534-611`, `RpgView.gd:278-291`
- **What Exists Today:**
  - **3 Fixed Weapons (`ITEM_CATALOG`), all marked `placeholder_price: true` at `150 Gold` each:**
    - `sunforged_mace` (Paladin): `+8 Physical ATK`, `+5 Armor` (reuses gold-tinted `sword` icon)
    - `whisperwood_bow` (Ranger): `+6 Physical ATK`, `+15% Attack Speed` (reuses green-tinted `sword` icon)
    - `azure_focus_staff` (Mage): `+10 Magic Power`, `+5% Magic Penetration` (reuses cyan-tinted `star` icon)
  - Purchasing deducts `150G`, appends the item ID to `owned_items` (no duplicates), and immediately auto-equips it to that hero's single slot (`equipped_items[hero_id]`).
  - Clicking an owned item toggles equip/unequip (`toggle_equip`).
- **What Does NOT Exist Yet (PLANNED / NOT IMPLEMENTED):**
  - No multi-slot equipment (armor, helmets, trinkets, rings).
  - No loot drops from enemies or dungeon chests.
  - No rarity tiers, random affixes, item upgrades/enchanting, or item selling.
  - No consumables (potions, food, scrolls) or bag/inventory grid.
  - No character customization, talent trees, skill loadouts, or hero swapping/recruitment.
  - No dedicated custom weapon sprites (currently tinted 16×16 icons from `icons.png`).

---

## 5. Technical Reference

### 5.1 Script Inventory & Responsibilities
| Script | Lines | Primary Responsibility |
| :--- | :---: | :--- |
| `kronos-game/Main.gd` | 230 | App bootstrap, `Mode` lifecycle (`COMPACT`, `EXPANDED`, `INACTIVE`), 30s autosave timer, profile lease, save checkpointing, tray/view action routing. |
| `kronos-game/desktop/DesktopShell.gd` | 218 | Borderless transparent child `Window`, exact `1×/2×/3×` integer sizing, monitor bounds clamping, OS window drag, Windows system tray (`StatusIndicator` + `PopupMenu`), global hotkeys (`Esc`, `F1`, `Ctrl+Q`). |
| `kronos-game/core/StateFormat.gd` | 420 | Schema `v5` factory (`fresh`, `fresh_rpg`, `fresh_nodes`, `fresh_plots`), chained migrations (`v1→v2→v3→v4→v5`), strict finite/range validators. |
| `kronos-game/core/SaveRepository.gd` | 117 | Atomic save pipeline (`state.pending.json` → validate → rotate `state.previous.json` → rename `state.json`), fallback recovery, downgrade protection (`newer_schema` read-only guard). |
| `kronos-game/core/WorldSession.gd` | 20 | Monotonic runtime clock + capped `8h` offline wall-clock delta calculation. |
| `kronos-game/core/ProfileLease.gd` | 39 | Atomic `session.lock/owner.json` PID lock preventing concurrent writers to the same profile. |
| `kronos-game/core/ContentCatalog.gd` | 40 | Bounded LRU texture cache (`CACHE_LIMIT = 8`), enforces `res://content/` root, releases all cached resources on `INACTIVE`. |
| `kronos-game/rpg/RpgBalance.gd` | 299 | Single source of truth for building costs/clears/meta, plot coordinates, node specs, 3 prototype items, enemy `def`/`mres`/stats, XP/forge formulas, dungeon stage rosters. |
| `kronos-game/rpg/RpgState.gd` | 763 | Pure data & progression authority (`RefCounted`): atomic `_commit()`, node harvesting, build approval/cancellation/groundbreaking, strict `raid_eligible` dungeon start/complete/abort/respawn, item shop, combat stat calculations, stage unlocks, offline catch-up. |
| `kronos-game/rpg/PartyCoordinator.gd` | 469 | SAFE-mode cooperative task scheduler: project-only work generation, soft role scoring, unique `node_reservations` & `build_reservations`, `pending_yield()` anti-overgather budget, committed task locks, ambient Camp fallbacks. |
| `kronos-game/rpg/HeroBrain.gd` | 258 | High-level party facade: `FALL` / `DUNGEON` combat formation (Tier 0), `REST` HP recovery (Tier 1), Paladin-only manual Anvil forge lock (Tier 2), delegates SAFE work to `PartyCoordinator` (Tier 3–5). |
| `kronos-game/rpg/HeroUnit.gd` | 175 | Individual hero entity: strict combat role gates (`melee`, `ranged_bow`, `ranged_magic`), movement, cooldown timers, `attack_speed_mult`, hit-frame signal forwarding, overhead HP bar (Paladin only). |
| `kronos-game/rpg/EnemyUnit.gd` | 128 | Dungeon enemy entity: patrol/march/melee AI toward Paladin, separated physical `def` vs. magic `mres` mitigation with penetration support, knockback, death timer. |
| `kronos-game/rpg/SpriteActor.gd` | 118 | Ground-aligned `100×100` sprite sheet animator with flip compensation, hit-frame emission, hurt flash, and recoil. |
| `kronos-game/rpg/WorldProp.gd` | 203 | Multi-frame pixel prop renderer (buildings, stations, resource nodes, mine), `sync_node_state()` visual pips/dimming, hit shake/sparks, `CALM` reduced-motion support. |
| `kronos-game/rpg/WorldStrip.gd` | 994 | Live `1280×144` world simulation: parallax/ground rendering, dynamic plot positioning, camera controller (`follow`/`free`/`combat`), combat strike/projectile/VFX/popup resolution, world click hit-testing. |
| `kronos-game/rpg/RpgHud.gd` | 673 | `320×144` custom-drawn HUD: live top bar, collapsed bottom bar, live 6-tab bottom drawer (`TOWN`, `BUILD`, `ITEMS`, `PARTY`, `DNG`, `SET`) and pointer hit/capture checks. |
| `kronos-game/rpg/RpgView.gd` | 315 | Bridges `SubViewport`, `WorldStrip`, and `RpgHud`; routes pointer clicks vs. world drag vs. window drag, arrow-key camera panning, and HUD action signals. |
| `kronos-game/ui/PixelType.gd` | 66 | Authored 5×7 native bitmap pixel font renderer (`A–Z`, `0–9`, `/ + - . ! : %`). |

---

### 5.2 Key Runtime Call Relationships
```text
DesktopShell (Window / Tray / Hotkeys)
  └─> Main.gd (Lifecycle, SaveRepository, WorldSession, ContentCatalog)
        ├─> RpgState (Authoritative progression data; persists via Main._persist_rpg)
        └─> RpgView (SubViewport host + input router)
              ├─> RpgHud (Top bar + 6-tab drawer -> emits user intent signals -> RpgView)
              └─> WorldStrip (1280×144 simulation & camera)
                    ├─> HeroBrain (Tier 0–2 + Dungeon combat formation)
                    │     └─> PartyCoordinator (Tier 3–5 SAFE task reservations & ambient AI)
                    ├─> HeroUnit[3] (Paladin, Ranger, Mage) -> SpriteActor
                    ├─> EnemyUnit[] (Spawned from dungeon roster) -> SpriteActor
                    └─> WorldProp{} (5 buildings, stations, 4 resource nodes, mine, decor)
```

---

### 5.3 State Ownership & Save Schema `v5` Fields (`StateFormat.gd:25-99`)
- **Profile Location:** `user://kronos-rpg/state.json` (with atomic `state.pending.json` and backup `state.previous.json`; locked by `session.lock/owner.json`).
- **Top-Level Fields:** `last_seen_unix`, `elapsed_world_seconds`, `preferences`, `rpg`.
- **`preferences`:** `ui_scale` (`1.0 | 2.0 | 3.0`), `pinned` (`bool`), `last_visible_mode` (`0 | 1`), `view_mode` (`"ground" | "scene" | "clear"`), `reduced_motion` (`bool`), `camera_mode` (`"follow" | "free"`), `camera_target` (`"paladin" | "ranger" | "mage"`), optional `window_position` (`[x, y]`).
- **`rpg`:**
  - Phase & Dungeon: `version` (`5`), `phase` (`"safe" | "dungeon"` — forced `"safe"` on load), `dungeon_clears`, `last_clear_reward_id`, `highest_dungeon_unlocked` (`1..99`), `selected_dungeon`, `highest_dungeon_cleared`, `stage_clears` (`{"1": int, ...}`), `wave` (mirrors `selected_dungeon`), `current_progression_objective`.
  - Shared Party Stats: `hero: {x, hp, max_hp, level, xp, atk, def}`, `gear_level` (`0..20`), `kills: {goblin, orc, blood_monster, demon}`.
  - Economy & World: `resources: {wood, stone, gold}`, `nodes: {oak_1, oak_2, stone_deposit_1, stone_deposit_2}` (each `{remaining, max_yield, clears_since_depleted, replenish_clears}`), `plots: {plot_0..plot_4}`, `projects: {plot_id -> {building, stage_target, status, cost_paid, clears_done, clears_required, raid_eligible}}`.
  - Building Stages: `cottage_stage` (`0..4`), `smithy_stage` (`0..1`), `town_hall_stage` (`0..1`), `barracks_stage` (`0..1`), `medical_camp_stage` (`0..1`).
  - Equipment: `owned_items: Array[String]`, `equipped_items: {paladin, ranger, mage}`.

---

### 5.4 Technical Constraints, Known Limitations & Audit Observations
1. **Strict 8-Atlas Texture Cache Limit (`ContentCatalog.CACHE_LIMIT = 8`):**
   - Currently using **`7 / 8` peak slots** (`heroes.png`, `mobs.png`, `vfx.png`, `props.png`, `world_layers.png`, `icons.png`, `arrow.png`; `6 / 8` in `"clear"` mode; `0 / 8` in `INACTIVE`). Only **1 free texture slot** remains unless new art is packed into existing atlases (`props.png`, `icons.png`, `heroes.png`, `mobs.png`).
2. **True `INACTIVE` Suspension (`Main.gd:94-109`):**
   - Minimizing/hiding destroys `presentation` (`RpgView`), releases all textures (`cached_count == 0`), pauses the scene tree & `PhysicsServer2D`, disables the render loop, and drops `Engine.max_fps = 4` (`250ms` sleep).
3. **320×144 Screen Budget & Bitmap Font Limit (`PixelType.gd:3-47`):**
   - Only `A–Z`, `0–9`, `/ + - . ! : %` and space exist as glyphs (characters like `( ) < > , '` are silently skipped). Every drawer panel must stay within `310×71` pixels.
4. **Known Design/Code Limitations Surfaced During Audit:**
   - **No audio/SFX system** exists anywhere in the project (**NOT IMPLEMENTED**).
   - **Medical Camp click popup text mismatch (`WorldStrip.gd:842`):** Displays `"2.5X HEAL +30HP"` while actual multiplier is `2.0×` (`RpgBalance.gd:12`).
   - **Guild plot capacity:** Exactly `4` guild plots (`plot_1..plot_4`) exist for `4` guild buildings; adding any 5th guild building (e.g., Tavern) requires expanding Camp strip width or adding plots.
   - **No building demolition/relocation:** Once `break_ground` locks a guild building to a plot, it cannot be moved or demolished.
   - **Item bonus crit asymmetry:** Paladin's weapon `+phys_atk` scales with Barracks `1.6×` crit inside `roll_hero_damage(false)`, whereas Ranger's `+phys_atk` and Mage's `+magic_power` are added *after* `roll_hero_damage(true)` (`WorldStrip.gd:633-638`).
   - **Companions ignore enemy click-targeting:** Clicking an enemy prioritizes it for Paladin (`brain.priority_enemy`), while Ranger and Mage always target `_nearest_enemy(leader.position.x)` (`HeroBrain.gd:224`).
   - **Manual node click bypasses project-need check:** Clicking a harvestable Oak/Stone directly in the world dispatches a hero to harvest 1 unit even with 0 approved projects (`PartyCoordinator.gd:263`).
   - **Partial Stone Deposit quirk:** Stone Deposits only count clear cycles once depleted to `0/3`, whereas Oaks top up from any partial value (`RpgState.gd:564-577`).
   - **Shared-stat ceiling:** Because `hp`, `max_hp`, `level`, `xp`, `atk`, and `def` live in a single `state.data.hero` dictionary, per-hero leveling, individual health bars, healer mechanics, or revives require a schema evolution (`v6`).
