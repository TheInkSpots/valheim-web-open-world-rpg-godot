Here is a detailed breakdown of why your project—even if you initially chose **Forward+** in the Godot Project Manager—can be exported to the Web and run directly on **GitHub Pages**, and what happens under the hood.

---

### 1. Renderer Choice in Godot 4 Is Just a Switchable Setting (Not Permanent)

When you pick **Forward+**, **Mobile**, or **Compatibility** at project creation, Godot does **not** lock your project format or generate different GDScript APIs. It only writes two lines into [project.godot](file:///Users/momo1971/valheim-web-open-world-rpg-godot/project.godot#L597-L598) (and the feature tag on [line 16](file:///Users/momo1971/valheim-web-open-world-rpg-godot/project.godot#L16)):

```ini
[application]
config/features=PackedStringArray("4.8", "GL Compatibility")

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
```

* You can switch between **Forward+**, **Mobile**, and **Compatibility** at any time in the top-right corner of the Godot Editor (or by editing `project.godot`).
* In your repository, `project.godot` is currently configured as **`gl_compatibility`** (it already had `"GL Compatibility"` when this session began, and we kept it that way).

---

### 2. Why Even a Forward+ Project Still Exports to Web (Automatic Fallback)

Even if you switched `project.godot` back to `forward_plus`, **Godot 4 will still let you export to Web**, because of two architectural facts:

1. **Same High-Level API Across All Renderers**
   All gameplay and scene code (`CharacterBody3D`, `MeshInstance3D`, `StandardMaterial3D`, `DirectionalLight3D`, `MultiMeshInstance3D`, `ShaderMaterial`, UI `Control`s, Jolt Physics, GDScript) talks to Godot's unified scene/server API. You don't write "Forward+ GDScript" vs. "Compatibility GDScript."
2. **Web Export Templates Only Contain `gl_compatibility` (WebGL 2.0)**
   * **Forward+** requires Godot's modern `RenderingDevice` backend (**Vulkan**, **Direct3D 12**, or **Metal**), which web browsers cannot expose directly.
   * Godot 4's HTML5/WebAssembly export template compiles **only OpenGL ES 3.0 → WebGL 2.0 (`gl_compatibility`)**.
   * If a project is set to `forward_plus` and exported to Web, the Web runtime **automatically falls back to `gl_compatibility`** at startup.

---

### 3. Why "Implemented for Compatibility" Matters Anyway

If you build a game in the editor using **Forward+** and rely on its fallback on Web, your game will **export**, *but* Forward+-only features will silently turn off, look very different, or break shaders in the browser:

| Feature | Forward+ (Desktop Vulkan/D3D12/Metal) | Compatibility / WebGL 2.0 (Browser) |
| :--- | :--- | :--- |
| Global Illumination (`SDFGI`, `VoxelGI`) | Supported | **Disabled / Unsupported** |
| Volumetric Fog, SSR, SSAO, SSIL | Supported | **Disabled / Unsupported** |
| Compute Shaders (`RenderingDevice`) | Supported | **Unsupported** |
| Dynamic Lights per Mesh | Hundreds (clustered) | Limited (8 omni/spot lights per surface) |
| Shadows & Tonemapping | High-end PCF/PCSS, ACES/AgX | Simpler shadow filtering, tighter GPU budget |

That is why the implementation here was specifically authored for **Compatibility** (and matches [project.godot](file:///Users/momo1971/valheim-web-open-world-rpg-godot/project.godot#L597-L598)) so that **what you see in the desktop editor matches what runs in Chrome/Firefox/Safari**:
* Uses a **single `DirectionalLight3D`** with 2 shadow splits (`SHADOW_PARALLEL_2_SPLITS` in [main_game.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/scenes/main_game.gd#L66-L70)) and disables shadows on campfire `OmniLight3D`s ([build_piece.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/building/build_piece.gd#L222)).
* Uses standard distance fog instead of Volumetric Fog ([main_game.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/scenes/main_game.gd#L84-L86)).
* Uses a WebGL 2.0-safe spatial ocean shader with no compute shaders or unsupported depth-buffer tricks ([ocean_plane.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/ocean_plane.gd#L14-L45)).
* Batches grass via `MultiMeshInstance3D` ([terrain_chunk.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/terrain_chunk.gd#L106-L157)) and uses 64×64 nearest-neighbor procedural textures ([pixel_material_library.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/visuals/pixel_material_library.gd#L58)) to keep WebGL VRAM and draw calls low.

---

### 4. Why This Build Runs Smoothly on GitHub Pages Specifically

GitHub Pages is a **static HTTPS host** with strict limitations that used to break Godot 4.0–4.2 Web exports. Your export config in [export_presets.cfg](file:///Users/momo1971/valheim-web-open-world-rpg-godot/export_presets.cfg) and [web/index.html](file:///Users/momo1971/valheim-web-open-world-rpg-godot/web/index.html) specifically solves every GitHub Pages constraint:

1. **No `SharedArrayBuffer` / COOP-COEP Headers Needed**
   * GitHub Pages **does not let you set custom HTTP headers** (`Cross-Origin-Opener-Policy` / `Cross-Origin-Embedder-Policy`).
   * Because [export_presets.cfg](file:///Users/momo1971/valheim-web-open-world-rpg-godot/export_presets.cfg#L26) sets `variant/thread_support=false` (and `ensure_cross_origin_isolation_headers=false` on [line 36](file:///Users/momo1971/valheim-web-open-world-rpg-godot/export_presets.cfg#L36)), Godot exports a **single-threaded WebAssembly build** that boots immediately on GitHub Pages without needing a `coi-serviceworker` hack.
2. **Subdirectory-Safe HTML Shell**
   * GitHub Pages project sites live at a subpath (`https://<username>.github.io/<repo-name>/`).
   * [web/index.html](file:///Users/momo1971/valheim-web-open-world-rpg-godot/web/index.html#L51-L54) uses Godot's relative `$GODOT_URL` and `$GODOT_CONFIG` placeholders rather than hardcoded root `/` paths, so `.wasm` and `.pck` load properly under `/<repo-name>/`.
3. **Built-in Jolt Physics (No External GDExtension Needed)**
   * In Godot 4.8, Jolt Physics is built directly into the engine (not a third-party native addon), so `3d/physics_engine="Jolt Physics"` works inside the standard WebAssembly export even with `variant/extensions_support=false`.
4. **Browser Sandbox UX & Persistence**
   * [save_manager.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/save_manager.gd#L168-L178) saves world deltas to browser `localStorage` via `JavaScriptBridge` when `OS.has_feature("web")` is true.
   * [web_platform_bridge.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/web_platform_bridge.gd) handles Pointer Lock, tab `visibilitychange` audio muting, `beforeunload` warnings, and right-click context-menu suppression.
   * [main_menu.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/ui/main_menu.gd#L158) unlocks browser audio on the user's button click.

### One GitHub Pages Reminder for Multiplayer
Because GitHub Pages always serves over **HTTPS**, browsers block insecure `ws://` connections (Mixed Content). If you connect to a WebSocket server or WebRTC Signaling Server from GitHub Pages, make sure that server URL uses **`wss://`** (TLS/HTTPS).
