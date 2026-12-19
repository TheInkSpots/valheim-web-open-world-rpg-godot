Because Blender MCP and `uv` are already set up—and you want **Godot Editor closed** while Zed's Antigravity agent works—you can skip Godot MCP entirely and run a **Live Blender MCP + Headless Godot CLI** workflow.

### What Changes in Your Setup

* **Skip Godot MCP:** Your agent edits `.gd`, `.tscn`, and `.tres` files directly as text, then validates imports, syntax, and scene loads using Godot's headless command line.
* **Configure MCP in Antigravity's own config (not only Zed's):** Antigravity runs inside Zed as an External Agent via ACP (`agy acp`). While Zed can forward `context_servers` to External Agents over ACP, putting Blender in Antigravity's native `mcp_config.json` keeps it working reliably across both Zed and the Antigravity CLI.
* **Keep `blender` + `godot` on `PATH` (and use the full `uvx` path):** GUI apps on macOS launched from Dock or Spotlight frequently miss shell `PATH` entries, so absolute paths prevent silent spawn errors.

---

### Step 1: Verify Your Mac Paths & Add Shell Aliases

Open Terminal and grab the exact locations of `uvx`, Blender, and Godot:

```bash
which uvx
ls "/Applications/Blender.app/Contents/MacOS/Blender"
ls "/Applications/Godot.app/Contents/MacOS/Godot"

```

*(Adjust `Godot.app` if your bundle is named something like `Godot_v4.x.app`.)*

Add aliases to `~/.zshrc` so Antigravity's terminal commands can invoke Blender and Godot cleanly without typing full `.app` paths:

```bash
alias blender="/Applications/Blender.app/Contents/MacOS/Blender"
alias godot="/Applications/Godot.app/Contents/MacOS/Godot"

```

Reload with `source ~/.zshrc` and verify:

```bash
blender --version && godot --version

```

*(Optional, even cleaner for non-interactive shells used by agents: symlink `godot` and `blender` into `/usr/local/bin` or `~/.local/bin` instead of relying on interactive `.zshrc` aliases, because non-interactive shells typically skip aliases.)*

---

### Step 2: Connect Blender MCP to Zed's Antigravity Agent

Check which Blender MCP add-on you enabled in Blender's N-panel:

* If it says **MCP for Blender** (the community add-on, formerly `blender-mcp`), the PyPI package is **`mcp-for-blender`** (old `blender-mcp` configs also still work as a compatibility wrapper).
* If you installed the **official Blender Lab MCP** (for Blender 5.1+), check its README for its exact launch command instead of mixing it with `mcp-for-blender`.

For **`mcp-for-blender`**, create a **workspace-scoped** config inside your Godot repo at `.agents/mcp_config.json` (this scopes Blender tools to your game project so they don't bloat context in unrelated repos):

```json
{
  "mcpServers": {
    "blender": {
      "command": "/opt/homebrew/bin/uvx",
      "args": ["mcp-for-blender"]
    }
  }
}

```

Replace `/opt/homebrew/bin/uvx` with the exact path `which uvx` printed in Step 1.

* **Workspace trust note:** Antigravity blocks repository-level `.agents/mcp_config.json` in Restricted Mode until you trust the workspace. If you'd rather register Blender globally instead, run:
```bash
agy mcp add --type stdio blender -- /opt/homebrew/bin/uvx mcp-for-blender
agy mcp list

```


*(That writes to `~/.gemini/config/mcp_config.json`.)*
* **If you also use Zed's built-in Agent Panel** (separate from Antigravity), add it to `~/.config/zed/settings.json`—note that Zed uses `"context_servers"` instead of `"mcpServers"`:
```json
{
  "context_servers": {
    "blender": {
      "command": "/opt/homebrew/bin/uvx",
      "args": ["mcp-for-blender"],
      "env": {}
    }
  }
}

```


* **Restart Zed (`Cmd + Q` and reopen)** so the updated MCP config is picked up cleanly.

---

### Step 3: Verify the Connection from Zed

1. Keep Blender open with the **MCP for Blender** server started (`N` sidebar in 3D Viewport → **MCP for Blender** tab).
2. Open your Godot project in Zed, open the **Agent Panel → Antigravity**, and run a read-only smoke test prompt:
> *"Use the Blender MCP server to list the objects in the currently open Blender scene without modifying anything."*


3. Confirm it calls the Blender tool and matches your Outliner. Keep tool approval enabled for `execute_blender_code` (or review prompts before approving) since Blender MCP executes Python with your user account's permissions.

---

### Step 4: Add `AGENTS.md` Rules for Headless Godot + Blender

Antigravity automatically discovers `AGENTS.md` (or `GEMINI.md`) at your workspace root with no frontmatter required—it stays active on every turn. Keep it short (well under the 24,000-byte per-file cap and 20,000-token combined budget for always-on/global rules).

Create `AGENTS.md` at the root of your Godot project covering:

* **Godot Editor stays closed:** All verification runs via headless CLI (`--headless`), never by instructing the user to click inside the editor unless checking rendered visuals.
* **Blender export standards:** `1 Blender Unit = 1 m`, `+Y Up` / `-Z` forward on glTF `.glb` export, origin at feet `(0, 0, 0)`, max 4 bone weights/vertex, `128x128`–`256x256` `NearestFilter` albedo textures.
* **Scripts as source of truth:** After prototyping interactively via Blender MCP, save a deterministic Python generator in `blender_scripts/build_*.py` (avoiding selection-dependent UI ops) and export directly into `assets/models/*.glb`.
* **Required verification gate before finishing any task:**
1. Reimport assets (`--headless --import --quit`).
2. Syntax-check changed GDScript files (`--headless --check-only -s <file>`).
3. Smoke-test target scenes (`--headless --quit-after 300 --rendering-method gl_compatibility <scene.tscn>`).



*(Tip: Once `AGENTS.md` grows past ~12 KB, split asset-specific rules into `.agents/rules/blender.md` with YAML frontmatter `trigger: glob` and `globs: ["blender_scripts/**"]` so they load only when touching 3D assets.)*

---

### Step 5: The Day-to-Day Implementation Loop (Godot Editor OFF)

1. **Prototype & Inspect in Blender (via MCP):** Ask Antigravity to block out or adjust a rig/mesh (e.g., `sk_skeleton.glb` with `Socket_Hand_R`, `Socket_Hand_L`, `Socket_FX_Chest`), take a viewport screenshot, and tweak proportions while Blender is open.
2. **Bake & Export Headlessly:** Have the agent save the reproducible script to `blender_scripts/build_skeleton.py` and run:
```bash
/Applications/Blender.app/Contents/MacOS/Blender \
  --factory-startup -b -P blender_scripts/build_skeleton.py \
  --python-exit-code 1 -- --out assets/models/sk_skeleton.glb

```


You can close Blender afterward while the agent implements gameplay code.
3. **Implement in Zed:** Antigravity writes/updates `.gd`, `.tscn`, and `.tres` files directly (like `visual_rig_adapter.gd`, `build_piece.gd`, or `gm_test_map.tscn`).
4. **Validate via Godot Headless CLI (no Editor UI):** Run in sequence after asset or code edits:
```bash
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"

# 1. Reimport newly added/updated .glb meshes and generate .import metadata
"$GODOT" --headless --path . --import --quit

# 2. Parse-check each modified GDScript file
"$GODOT" --headless --path . --check-only -s features/visuals/visual_rig_adapter.gd

# 3. Smoke-test scene boot & exit code (WebGL 2 / Compatibility renderer mode)
"$GODOT" --headless --path . --quit-after 300 \
  --rendering-method gl_compatibility res://scenes/debug/gm_test_map.tscn

```


*A non-zero exit code or error/warning line tells Antigravity to fix the issue before handing it back to you.*
5. **Run Visual Checks Only at Milestones:** Because headless runs do not evaluate lighting, shaders, or visual clipping, launch just the test scene from Terminal when you're ready to eyeball it (still without opening the full Editor):
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . res://scenes/debug/gm_test_map.tscn

```



---

### Quick Troubleshooting Checklist

* **Agent doesn't see Blender tools:** Confirm Zed workspace trust is enabled (for `.agents/mcp_config.json`), double-check that `command` uses the full path to `uvx`, and fully restart Zed (`Cmd + Q`).
* **Wrong Blender connection / timeout:** Verify the MCP tab inside Blender is actively running and matches `mcp-for-blender` rather than another Blender MCP server.
* **`.tscn` fails to load a new `.glb`:** Almost always means step 4.1 (`--headless --import --quit`) was skipped, so Godot has no `.import` metadata yet.
* **Headless scene test hangs:** Make sure `--quit-after <frames>` is included (without it, Godot loops indefinitely waiting for someone to close the game).
