**Only config is needed to export and run a macOS desktop build with Forward+ (Metal).** Code is only needed if you want to *turn on extra desktop-only visual features* (volumetric fog, SSR, SDFGI, more shadow splits, etc.).

### What's Already Ready (No Code Changes Needed)
Your codebase already gates browser-only behavior behind `OS.has_feature("web")`:
- `JavaScriptBridge` calls in [web_platform_bridge.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/web_platform_bridge.gd) and [save_manager.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/save_manager.gd) are already guarded.
- Save storage automatically falls back to local filesystem on desktop ([save_manager.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/save_manager.gd#L48-L65)).
- Quit buttons in [main_menu.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/ui/main_menu.gd#L228) and [pause_menu_overlay.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/ui/pause_menu_overlay.gd#L152) automatically show on desktop.
- Existing `gl_compatibility` shaders in `assets/shaders/` run on Forward+ as well (worth smoke-testing after switching).

### 1. Config-Only Changes (Minimum to Ship macOS Forward+)
1. **[project.godot](file:///Users/momo1971/valheim-web-open-world-rpg-godot/project.godot#L618-L625):** Switch the default renderer to `forward_plus` (web exports still force `gl_compatibility` automatically). Optionally pin macOS to native Metal:
   ```ini
   [rendering]
   rendering_device/driver.macos="metal"
   rendering_device/driver.windows="d3d12"
   renderer/rendering_method="forward_plus"
   renderer/rendering_method.mobile="gl_compatibility"
   ```
   *(If you'd rather keep `project.godot` on `gl_compatibility` for editor/headless parity with web, you can instead pass `--rendering-method forward_plus` or put those lines in an `override.cfg` beside the macOS `.app`.)*
2. **[export_presets.cfg](file:///Users/momo1971/valheim-web-open-world-rpg-godot/export_presets.cfg):** Add a `[preset.1]` for `platform="macOS"` (e.g., `export_path="build/macos/ValheimWeb.dmg"` or `.zip`, universal `arm64`/`x86_64`, bundle identifier).
3. **Export templates:** Make sure the Godot `4.8.stable` macOS export template is installed.

### 2. Optional Code Changes (To Actually *Use* Higher-End Visuals)
Switching to Forward+ alone won't automatically enable desktop-only effects since your scenes currently stick to WebGL 2.0 limits (e.g., 2 shadow splits, no volumetric fog/SSR/SDFGI). If you want those on macOS **without breaking web**, gate them at runtime:
```gdscript
if not OS.has_feature("web"):
    # Enable Forward+-only Environment features (volumetric fog, SSR, SDFGI)
    # Increase DirectionalLight3D shadow splits / shadow resolution
    # Increase draw distance / grass density
```

### Caveat to Keep in Mind
Because the project's verification rule in [AGENTS.md](file:///Users/momo1971/valheim-web-open-world-rpg-godot/AGENTS.md) keeps all shaders working under `--rendering-method gl_compatibility`, **don't** add Forward+-only shader code unconditionally—any Forward+-only visual upgrades should be runtime-toggled via `OS.has_feature("web")` (or `RenderingServer.get_current_rendering_method() != "gl_compatibility"`).

If you'd like, I can add the macOS preset to `export_presets.cfg` and update `project.godot` (keeping web export working).
