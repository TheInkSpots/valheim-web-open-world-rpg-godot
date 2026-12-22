# V8 Architecture, Localization, Save Location, Browser Controls & Design-Pattern Refactor

This document summarizes the architectural refactoring and feature implementation delivered for [`doc/todo/v8.md`](../todo/v8.md), mapped against [`doc/design/multi_languages.md`](multi_languages.md) and [`doc/design/godot_game_coding_design_pattern.md`](godot_game_coding_design_pattern.md).

---

## 1. Scope Covered (`doc/todo/v8.md`)

| # | Requirement | Status | Key Entry Points |
| --- | --- | --- | --- |
| 1 | Multi-language support (starting with Traditional Chinese `zh_TW`) | Done | `LocaleManager`, `tools/i18n/build_locale.py`, `locale/*.po`, `NotoSansTC-Subset.otf` |
| 13 | Save world feature: custom save name & save file location | Done | `SaveNamePolicy`, `SaveStorageBackend`, `DiskSaveBackend`, `WebStorageSaveBackend`, `SaveManager`, `GameSession`, `PauseMenuOverlay`, `SettingsPanel`, `WorldSelectPanel` |
| 15 | Web gameplay key control (`Ctrl+W` tab close, browser shortcuts) | Done | `BrowserShortcutGuard`, `WebPlatformBridge`, `web/index.html`, `SettingsPanel` |
| 17 | Refactor codebase using Godot design patterns | Done | Strategy, Facade, Flyweight, Command, Decorator / Stat Modifier Stack, Object Pooling, Observer / Event Bus & MVP |

---

## 2. Design-Pattern Refactors (Before vs. After)

### 2.1 Strategy Pattern + Single-Responsibility Policy (Persistence)
- **Before:** `SaveManager` hardcoded desktop `user://worlds/` file I/O and browser `localStorage` calls directly alongside delta-tracking logic, and `ProfileStore` had a private ASCII-only `_sanitize_name()` duplicate.
- **After:**
  - [`common/persistence/save_storage_backend.gd`](../../common/persistence/save_storage_backend.gd) defines the `SaveStorageBackend` interface (`get_kind`, `ensure_ready`, `get_root_dir`, `get_root_display`, `describe_location`, `write_payload`, `read_payload`, `list_saves`, `has_save`, `delete_save`, `get_size_bytes`, `supports_custom_location`).
  - [`common/persistence/disk_save_backend.gd`](../../common/persistence/disk_save_backend.gd) implements atomic writes (`<name>.vweb.tmp` → rename), custom folder normalization, and non-destructive `copy_all_to()` migration.
  - [`common/persistence/web_storage_save_backend.gd`](../../common/persistence/web_storage_save_backend.gd) stores JSON payloads in `window.localStorage` (`valheim_web_save_*` + `__index`), transparently falling back to `DiskSaveBackend` if `localStorage` is unavailable.
  - [`common/persistence/save_name_policy.gd`](../../common/persistence/save_name_policy.gd) is the single source of truth for sanitizing world/save/character names (max 32 chars, strips path traversal/reserved characters, preserves printable non-ASCII Unicode such as Traditional Chinese `米德加德_基地`).
  - [`common/autoloads/save_manager.gd`](../../common/autoloads/save_manager.gd) delegates all I/O to `storage`, adds `set_storage_backend()` dependency injection (used by headless tests and ready for a future SQLite/PostgreSQL backend), `save_world_as()`, `set_save_directory()`, `reset_save_directory()`, `open_save_folder()`, and `download_save_file()`.

### 2.2 Facade Pattern (`GameSession`)
- **Before:** `main_game.gd`, `gm_test_map.gd`, `inventory_screen.gd`, and `build_piece.gd` each duplicated `SaveManager.save_world(...)`, world-meta recording, `save_last_session()`, and exit/disconnect sequences. `main_game.gd` also overwrote the human-readable seed text (`"ODIN-742"`) with the numeric hash on exit.
- **After:** [`features/core/game_session.gd`](../../features/core/game_session.gd) exposes `save_now(player, record_meta)`, `save_as(player, save_name)`, `record_world_meta(source_meta)`, and `save_and_exit_to_menu(tree, player, record_meta)`. Original `seed_text` and `modifiers` are preserved across saves and Save As renames.

### 2.3 Flyweight Pattern (`UiStyle`)
- **Before:** 12 UI scripts carried copy-pasted `_make_style()` / `_make_panel_style()` / inline `StyleBoxFlat.new()` builders allocating duplicate `StyleBoxFlat` resources per control.
- **After:** [`features/ui/ui_style.gd`](../../features/ui/ui_style.gd) caches immutable shared `StyleBoxFlat` instances keyed by `(bg_col, border_col, radius, pad, border_w)` (plus `panel_unique()` if mutation is ever needed). Migrated: `build_menu.gd`, `character_select_panel.gd`, `gm_console.gd`, `hud.gd` (including `_make_vital_bar()`), `inventory_screen.gd`, `item_slot.gd`, `main_menu.gd`, `multiplayer_social_panel.gd`, `pause_menu_overlay.gd`, `settings_panel.gd`, `task_tracker.gd`, `world_map_overlay.gd`, and `world_select_panel.gd`.

### 2.4 Command Pattern (`GMConsole`)
- **Before:** [`features/debug/gm_console.gd`](../../features/debug/gm_console.gd) routed all commands through a monolithic ~125-line `match cmd:` block and a hardcoded `help` string.
- **After:**
  - Replaced with a typed command registry dictionary (`_commands`: `command_name -> {handler, usage, desc}`) initialized in `_init()` so commands work even before `_ready()`.
  - Added `register_command(cmd_name, handler, usage, desc)` and `get_registered_commands()`.
  - Extracted 15 focused handler methods (`_cmd_help` .. `_cmd_run_smoke_tests`) plus 2 new V8 commands: `lang [en|zh_TW]` and `save_as <name>`.
  - `_cmd_help()` dynamically generates usage text from `_commands`, keeping documentation and dispatch in sync.

### 2.5 Decorator / Stat Modifier Stack Pattern (`StatModifier`, `StatModifierStack`)
- **Before:** [`features/player/survival_stats_component.gd`](../../features/player/survival_stats_component.gd) computed max pools, regen multipliers, damage bonuses, sprint/jump stamina multipliers, carry weight, and move speed with scattered `if/elif` chains inside 5 separate methods.
- **After:**
  - Added [`common/core/stat_modifier.gd`](../../common/core/stat_modifier.gd) (`Resource` carrying `stat_id`, `source_id`, `flat_add`, `percent_add`, `multiplier`).
  - Added [`common/core/stat_modifier_stack.gd`](../../common/core/stat_modifier_stack.gd) evaluating `(base + sum(flat_add)) * (1.0 + sum(percent_add)) * prod(multiplier)` with optional `min_result` clamping and clean `remove_by_source(source_id)` removal without mutating base stats.
  - `SurvivalStatsComponent` owns `stat_stack: StatModifierStack`, rebuilds only its managed sources (`&"food"`, `&"status"`, `&"forsaken"`) so external modifiers pushed onto `stat_stack` survive intact, and routes `_recompute_max_pools()`, `_tick_regeneration()`, `get_damage_bonus_multiplier()`, `get_sprint_jump_stamina_multiplier()`, `get_extra_carry_weight()`, and `get_move_speed_multiplier()` through `stat_stack.compute()`. Numerical outputs match V7 identically.

### 2.6 Object Pooling Pattern (`ProjectilePool`)
- **Before:** Every bow arrow, crossbow bolt, thrown spear, staff spell, skeleton arrow, and boss orb called `Projectile.new()` + `add_child()` + `queue_free()` on every shot, and constructed fresh `BoxMesh` / `SphereMesh` resources per instance.
- **After:**
  - [`features/combat/projectile.gd`](../../features/combat/projectile.gd) caches `_col_shape`, `_sphere_shape`, and `_mesh_inst`, shares static Flyweight `_arrow_mesh` / `_orb_mesh`, and adds `activate(...)` / `reset()` / `_release()` (while preserving standalone `Projectile.new()` + `setup()` backwards compatibility).
  - [`features/combat/projectile_pool.gd`](../../features/combat/projectile_pool.gd) manages up to `MAX_POOL_SIZE = 48` idle projectiles per scene parent with `get_or_create()`, `spawn()`, `acquire()`, `recycle()`, and `total_spawned` / `total_reused` telemetry.
  - Updated all 7 projectile spawn sites: `combat_component.gd` (bow, spear throw, crossbow, staff), `summoned_skeleton.gd` (archer), `boss_controller.gd` (special), and `enemy_spawner.gd` (replicated boss special).

### 2.7 Observer / Event Bus & MVP View Separation
- Added 3 typed cross-system signals to [`common/autoloads/event_bus.gd`](../../common/autoloads/event_bus.gd):
  - `world_saved(world_name: String, location: String, success: bool)`
  - `language_changed(locale: String)`
  - `browser_shortcut_blocked(combo_text: String)`
- [`features/ui/pause_menu_overlay.gd`](../../features/ui/pause_menu_overlay.gd) acts strictly as an MVP view emitting intent signals (`save_requested`, `save_as_requested`, `download_requested`, `exit_to_menu_requested`, `quit_requested`); owning scenes (`main_game.gd`, `gm_test_map.gd`) execute persistence through `GameSession`.
- [`features/ui/hud.gd`](../../features/ui/hud.gd) observes `EventBus.world_saved` (replacing ad-hoc `"World saved!"` emits) and `EventBus.browser_shortcut_blocked` to display localized toast notifications.
- All UI panels connect Autoload signals (`EventBus.language_changed`, `SaveManager.save_location_changed`) via named methods and disconnect them cleanly in `_exit_tree()`.

---

## 3. Multi-Language (i18n) Architecture

Follows [`doc/design/multi_languages.md`](multi_languages.md):

- **Single Source of Truth:** Godot `TranslationServer` wrapped by [`common/autoloads/locale_manager.gd`](../../common/autoloads/locale_manager.gd) (autoload in `project.godot`).
- **Locale Detection & Persistence:** Maps OS/browser variants (`zh-Hant-HK`, `zh_Hant_TW`, `zh_TW`) to `zh_TW`; Simplified Chinese falls back to `en` until `zh_CN` ships. Saves player choice to `user://settings.cfg [general] language`.
- **Gettext Pipeline:** [`tools/i18n/build_locale.py`](../../tools/i18n/build_locale.py) validates key uniqueness and `%s`/`%d`/`%.1f` placeholder parity, emitting:
  - [`locale/messages.pot`](../../locale/messages.pot) (translator template, 199 keys)
  - [`locale/en.po`](../../locale/en.po) (source/fallback English)
  - [`locale/zh_TW.po`](../../locale/zh_TW.po) (Traditional Chinese)
- **CJK Font Subset (Web-Safe):** `assets/fonts/NotoSansTC-Subset.otf` (~1.4 MB, license in `assets/fonts/NotoSansTC-LICENSE.txt`) configured as `gui/theme/custom_font` in `project.godot`. Contains ASCII, Latin-1, punctuation, every glyph in `zh_TW.po`, plus 5,401 Big5 Level-1 common Traditional Chinese characters so players can name worlds/characters in Chinese without tofu boxes.
- **Live Switching & Pseudolocalization:**
  - Static UI labels/buttons/placeholders use semantic keys (`MENU_PLAY_WORLDS`, `SETTINGS_TITLE`, etc.) for automatic Godot translation.
  - Dynamic/formatted labels (`tr("KEY") % args`), `TabContainer` titles, modifier chips, and `ItemList` rows refresh on `EventBus.language_changed`.
  - Localized screens: `MainMenu` (includes top-right quick Language toggle button), `WorldSelectPanel`, `CharacterSelectPanel`, `SettingsPanel` (new **General** tab + dev **Pseudolocalization** toggle), `PauseMenuOverlay` (+ Save As card), `LoadingScreen`, `GameHUD` save/shortcut toasts, and `InventoryScreen` save status.
  - **Adding a new locale:** Append a column to `STRINGS` and emit `<locale>.po` in `tools/i18n/build_locale.py`, register it in `project.godot` `[internationalization]`, add its native display name to `LocaleManager.SUPPORTED_LOCALES`, and reimport via `godot --headless --path . --import --quit`.

---

## 4. Save Name & Save File Location Architecture

- **Desktop:**
  - Default folder: `user://worlds/` (resolved via `ProjectSettings.globalize_path()` in UI previews).
  - Players can rename/Save As (`Pause > Save World As...`) with Unicode-safe sanitization, live resolved-path preview, and two-step overwrite confirmation.
  - Players can **Open Folder**, **Change Folder...** (lazy `FileDialog` in `FILE_MODE_OPEN_DIR` / `ACCESS_FILESYSTEM`), or **Reset Default** in `Settings > General`, `World Select > Solo`, and `Pause > Save World As...`. Changing folders probes writability, copies existing `.vweb` / `.meta.json` / `.bak` files non-destructively, persists `[saves] directory` in `user://settings.cfg`, and emits `SaveManager.save_location_changed`.
- **Web (HTML5):**
  - Stores world payloads in `window.localStorage` (`valheim_web_save_*`) with meta cards in IndexedDB `user://worlds/`.
  - Custom folder buttons are hidden; players get a `Download .vweb` JSON export button and clear storage hint.
- **Settings Safety:** `ProfileStore.save_settings()` loads `user://settings.cfg` before writing so unrelated sections (`[saves]`, `[multiplayer]`) are preserved. `ProfileStore.apply_settings()` applies saved `[general] language` overrides.

---

## 5. Web Browser Shortcut Guard Architecture

Protects browser players from `Ctrl+W` (tab close), `Ctrl+T/N/R`, `F5`, `Alt+Left`, `Cmd+W/Q`, etc. in three layers:

1. **Web-Safe Input Defaults & Rebind Validation ([`common/platform/browser_shortcut_guard.gd`](../../common/platform/browser_shortcut_guard.gd)):**
   - `project.godot` binds `KEY_C` alongside `KEY_CTRL` for `sneak`.
   - `BrowserShortcutGuard.sanitize_input_map_for_web()` strips `KEY_CTRL`/`KEY_META`/`KEY_ALT` from gameplay actions on web builds so holding Sneak + Forward never sends `Ctrl+W`.
   - `SettingsPanel` and `ProfileStore.apply_settings()` block binding browser-reserved keys (`Ctrl`/`Cmd`/`Alt`/`F5`/`F11`/`F12`) on web builds with a localized warning (`SETTINGS_REBIND_BROWSER_RESERVED`).
2. **Capture-Phase HTML Shell Shield ([`web/index.html`](../../web/index.html)):**
   - Intercepts cancellable browser shortcuts (`Ctrl+S/P/F/D/R/H/J/L/U/O/G/E/K/B/A/Z/Y/W/T/N`, bare `F1/F3/F5/F6/F7/F12/Backspace/Tab/Space/ArrowUp/ArrowDown/PageUp/PageDown/Home/End`, `Alt+ArrowLeft/ArrowRight/Home`) via `ev.preventDefault()` while preserving `Ctrl+C`/`Ctrl+V`/`Ctrl+X` clipboard shortcuts for `LineEdit`.
3. **Un-cancellable Combo Protection (`beforeunload` + Keyboard Lock API):**
   - `main_game.gd` and `gm_test_map.gd` enable `WebPlatformBridge.set_leave_guard(true)` while in-world (disabled on `MainMenu` and `_exit_tree()`), prompting `"Leave site?"` on `Ctrl+W` / tab close.
   - Pressing **`[F11]`** or clicking **Pause > Fullscreen + Key Lock** toggles fullscreen and engages Chromium's `navigator.keyboard.lock()` so `Ctrl+W` / `Ctrl+T` / `Ctrl+N` reach the game canvas.
   - Swallowed browser combos emit `EventBus.browser_shortcut_blocked` (throttled every 4 s) and display a localized HUD reminder.

---

## 6. Files Added & Modified

| Category | Files |
| --- | --- |
| **Persistence (Strategy & Policy)** | `common/persistence/save_name_policy.gd`, `common/persistence/save_storage_backend.gd`, `common/persistence/disk_save_backend.gd`, `common/persistence/web_storage_save_backend.gd`, `common/autoloads/save_manager.gd`, `features/core/profile_store.gd`, `features/core/game_session.gd` |
| **Localization (i18n)** | `common/autoloads/locale_manager.gd`, `tools/i18n/build_locale.py`, `locale/messages.pot`, `locale/en.po`, `locale/zh_TW.po`, `assets/fonts/NotoSansTC-Subset.otf`, `assets/fonts/NotoSansTC-LICENSE.txt`, `project.godot` |
| **Browser Key Controls** | `common/platform/browser_shortcut_guard.gd`, `common/autoloads/web_platform_bridge.gd`, `web/index.html` |
| **Events & Design Patterns** | `common/autoloads/event_bus.gd`, `common/core/stat_modifier.gd`, `common/core/stat_modifier_stack.gd`, `features/combat/projectile.gd`, `features/combat/projectile_pool.gd`, `features/debug/gm_console.gd`, `features/player/survival_stats_component.gd`, `features/player/combat_component.gd`, `features/creatures/summoned_skeleton.gd`, `features/enemies/boss_controller.gd`, `features/enemies/enemy_spawner.gd`, `features/building/build_piece.gd` |
| **UI (Flyweight + MVP + i18n)** | `features/ui/ui_style.gd`, `features/ui/main_menu.gd`, `features/ui/world_select_panel.gd`, `features/ui/character_select_panel.gd`, `features/ui/settings_panel.gd`, `features/ui/pause_menu_overlay.gd`, `features/ui/loading_screen.gd`, `features/ui/hud.gd`, `features/ui/inventory_screen.gd`, `features/ui/world_map_overlay.gd`, `features/ui/build_menu.gd`, `features/ui/item_slot.gd`, `features/ui/multiplayer_social_panel.gd`, `features/ui/task_tracker.gd` |
| **Scenes & Tests** | `scenes/main_game.gd`, `scenes/debug/gm_test_map.gd`, `tests/test_runner.gd` |

---

## 7. Verification Summary & Unrelated Fix

- `godot --headless --path . --import --quit`: succeeded cleanly (registered `StatModifier`, `StatModifierStack`, `ProjectilePool`, and all UI/persistence classes with zero font or import errors).
- `python tools/i18n/build_locale.py`: validated and wrote **199 keys** with 0 duplicate/placeholder mismatches and 0 git diff in `locale/`.
- `godot --headless --path . res://tests/test_runner.tscn`: **258 passed, 0 failed** (including 14 new V8 assertions covering `zh_TW` live switching & `1280×720` drawer bounds, Unicode Save As & non-destructive folder migration, `BrowserShortcutGuard` & web InputMap sanitization, `UiStyle` flyweight identity, `GMConsole` Command registry + `lang` command, `StatModifierStack` evaluation & Forsaken powers, `ProjectilePool` reuse, and `PauseMenuOverlay` Save As preview/Escape).
- Pre-existing test bug fixed in `tests/test_runner.gd`: `far_bot.set_physics_process(false)` was called *before* `mg.add_child(far_bot)`, which allowed Godot to re-enable `_physics_process` on tree entry so the Greydwarf fell out of the sky during the 45m bow test. Moving `set_physics_process(false)` after `add_child()` fixed the test (`50.0 -> 16.2`) without changing combat code or weakening the assertion.
- `gl_compatibility` smoke tests (`--quit-after 300`): zero `SHADER ERROR` / `SCRIPT ERROR` / `ERROR` in `res://scenes/main_game.tscn`, `res://scenes/debug/gm_test_map.tscn`, and `res://features/ui/main_menu.tscn`.

---

## 8. Future Refactoring Candidates

1. **Node-Based Player FSM:** Extract movement/combat/dodge/swim/stagger/dead branches from `player_controller.gd` into dedicated child state nodes under a `StateMachine`.
2. **Weapon Attack Strategies:** Split `CombatComponent` melee/spear-throw/bow/crossbow/staff flows into pluggable `RefCounted` / `Resource` strategy classes.
3. **Full Content Localization:** Extend gettext catalogs beyond menus/HUD/settings to cover item names, build piece names, recipes, status effect pills, biome banners, and the 45-task Viking Saga journal.
4. **Regenerate Web Export (`docs/`):** Re-export `docs/index.html` / `docs/index.pck` with the updated `web/index.html` shell, `locale/*.po`, and `NotoSansTC-Subset.otf` once Godot Web export templates are installed on the build machine.
