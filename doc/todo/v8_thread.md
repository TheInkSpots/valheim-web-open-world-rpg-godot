## User

implement these items : ### game development archetature:
1. multi languages support. (first try Traditional Chinese) @doc/design/multi_languages.md [@multi_languages.md](file:///Users/momo1971/valheim-web-open-world-rpg-godot/doc/design/multi_languages.md) 
13. save world feature: add save name and save file location.
15. game play key control. Windows OS open the game in browser, Crtl + W keys will close the active tab. handle these kinds of issue.
17: refector the code using design pattern : @doc/design/godot_game_coding_design_pattern.md [@godot_game_coding_design_pattern.md](file:///Users/momo1971/valheim-web-open-world-rpg-godot/doc/design/godot_game_coding_design_pattern.md)  and output document of what you refectored; and update the todo-list [@todo-list.md](file:///Users/momo1971/valheim-web-open-world-rpg-godot/doc/todo-list.md)  and [@AGENTS.md](file:///Users/momo1971/valheim-web-open-world-rpg-godot/AGENTS.md)

## Assistant

<thinking>
I'm starting with a broad look at the codebase to understand how it's structured, keeping the exploration efficient. Next I'll check the project layout.


</thinking>

I'll start by exploring the project structure and the relevant systems.

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && git status --short | head -20; git log --oneline | head -5; ls; cat project.godot; ls features/* common common/* | head -150; ls doc doc/design**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

The tool's output was truncated due to being too long. You can find the full output in a file at file:///Users/momo1971/.gemini/antigravity-cli/brain/0e8931d5-d685-422d-b761-5f536fd67901/.system_generated/steps/2/output.txt.

Here is a preview with the middle of the output truncated:
Command exited with code 0.

Command output:
 D CONTEXT.md
 M README.md
 M doc/todo/v8.md
?? doc/todo/v8.9.mdb24bc4f doc: v8.4 detaileds and classed
b7752a6 doc: v8.3
b43800e doc: models download web.
72dd8ca doc: v8.1
17df951 doc: v8 Yoda testing comments
AGENTS.md
README.md
assets
blender_scripts
common
data
doc
docs
export_presets.cfg
features
icon.svg
icon.svg.import
project.godot
scenes
server
skills-lock.json
tests
tools
web
; Engine configuration file.
; It's best edited using the editor UI and not directly,
; since the parameters that go here are not all obvious.
;
; Format:
;   [section] ; section goes between []
;   param=value ; assign values to parameters

config_version=5

[application]

config/name="Valheim Web Edition"
config/description="Third-Person Open-World Norse Survival Action-RPG for WebGL 2.0 / Godot 4"
run/main_scene="res://features/ui/main_menu.tscn"
config/features=PackedStringArray("4.8", "GL Compatibility")
config/icon="res://icon.svg"

[autoload]

EventBus="*res://common/autoloads/event_bus.gd"
GameConfig="*res://common/autoloads/game_config.gd"
WorldClock="*res://common/autoloads/world_clock.gd"
ItemDatabase="*res://common/autoloads/item_database.gd"
SaveManager="*res://common/autoloads/save_manager.gd"
NetworkManager="*res://common/autoloads/network_manager.gd"
WebPlatformBridge="*res://common/autoloads/web_platform_bridge.gd"
ProceduralAudio="*res://common/autoloads/procedural_audio.gd"

[debug]

gdscript/warnings/untyped_declaration=1

[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"

[gui]

common/auto_focus_strategy=1

[input]

move_forward={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 87,
"key_label": 0,
"unicode": 119,
"location": 0,
"echo": false,
"script": null
)]
}
move_back={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 83,
"key_label": 0,
"unicode": 115,
"location": 0,
"echo": false,
"script": null
)]
}
move_left={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 65,
"key_label": 0,
"unicode": 97,
"location": 0,
"echo": false,
"script": null
)]
}
move_right={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 68,
"key_label": 0,
"unicode": 100,
"location": 0,
"echo": false,
"script": null
)]
}
sprint={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 4194325,
"key_label": 0,
"unicode": 0,
"location": 0,
"echo": false,
"script": null
)]
}
jump={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 32,
"key_label": 0,
"unicode": 32,
"location": 0,
"echo": false,
"script": null
)]
}
sneak={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 4194326,
"key_label": 0,
"unicode": 0,
"location": 0,
"echo": false,
"script": null
)]
}
attack_primary={
"deadzone": 0.2,
"events": [Object(InputEventMouseButton,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"button_mask": 0,
"position": Vector2(0, 0),
"global_position": Vector2(0, 0),
"factor": 1.0,
"button_index": 1,
"canceled": false,
"presse
<truncated 4036 of 13926 bytes from the middle of the output>
ressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 49,
"key_label": 0,
"unicode": 49,
"location": 0,
"echo": false,
"script": null
)]
}
hotbar_2={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 50,
"key_label": 0,
"unicode": 50,
"location": 0,
"echo": false,
"script": null
)]
}
hotbar_3={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 51,
"key_label": 0,
"unicode": 51,
"location": 0,
"echo": false,
"script": null
)]
}
hotbar_4={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 52,
"key_label": 0,
"unicode": 52,
"location": 0,
"echo": false,
"script": null
)]
}
hotbar_5={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 53,
"key_label": 0,
"unicode": 53,
"location": 0,
"echo": false,
"script": null
)]
}
hotbar_6={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 54,
"key_label": 0,
"unicode": 54,
"location": 0,
"echo": false,
"script": null
)]
}
hotbar_7={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 55,
"key_label": 0,
"unicode": 55,
"location": 0,
"echo": false,
"script": null
)]
}
hotbar_8={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": -1,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 56,
"key_label": 0,
"unicode": 56,
"location": 0,
"echo": false,
"script": null
)]
}

[input_devices]

joypads/ignore_joypad_on_unfocused_application=true

[layer_names]

3d_physics/layer_1="Terrain"
3d_physics/layer_2="Building"
3d_physics/layer_3="Player"
3d_physics/layer_4="Enemy"
3d_physics/layer_5="Interactable"
3d_physics/layer_6="Projectile"
3d_physics/layer_7="Ship"
3d_physics/layer_8="Hazard"

[physics]

3d/physics_engine="Jolt Physics"

[rendering]

rendering_device/driver.windows="d3d12"
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_s3tc_bptc=true
textures/vram_compression/import_etc2_astc=true
lights_and_shadows/multi_bounce_occlusion/enabled=true
autoloads/
data/
visuals/
weapons/
event_bus.gd
event_bus.gd.uid
game_config.gd
game_config.gd.uid
item_database.gd
item_database.gd.uid
network_manager.gd
network_manager.gd.uid
procedural_audio.gd
procedural_audio.gd.uid
save_manager.gd
save_manager.gd.uid
web_platform_bridge.gd
web_platform_bridge.gd.uid
world_clock.gd
world_clock.gd.uid
boss_data.gd
boss_data.gd.uid
build_piece_data.gd
build_piece_data.gd.uid
damage_data.gd
damage_data.gd.uid
dungeon_config.gd
dungeon_config.gd.uid
food_slot_state.gd
food_slot_state.gd.uid
item_data.gd
item_data.gd.uid
loot_table.gd
loot_table.gd.uid
processor_config.gd
processor_config.gd.uid
progression_tasks.gd
progression_tasks.gd.uid
recipe_data.gd
recipe_data.gd.uid
ruin_config.gd
ruin_config.gd.uid
tameable_config.gd
tameable_config.gd.uid
item_icon_library.gd
item_icon_library.gd.uid
pixel_material_library.gd
pixel_material_library.gd.uid
beehive.gd
beehive.gd.uid
... (120 more, 16 filtered)
doc:
GLTF_RIG_GUIDE.md
MULTIPLAYER_WEBRTC_P2P.md
WebRTC.md
blender_start.md
deploy.md
design
godot_setting_forward_compatibility.md
img
models
todo
todo-list.md

doc/design:
3d_models_checklist.md
char_obj_map.md
godot_game_coding_design_pattern.md
multi_languages.md
v1.md
world_generate.md


## Assistant

<thinking>
I'm pulling up the gd files in more detail, starting with a list of them and their line counts.


</thinking>

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && find features common tests scenes -name "*.gd" | xargs wc -l | sort -n | tail -100; ls tests; ls web docs | head -30; cat doc/todo/v8.9.md | head -80**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 0.

Command output:
      11 common/data/recipe_data.gd
      17 common/data/ruin_config.gd
      18 common/data/processor_config.gd
      21 common/data/tameable_config.gd
      22 common/data/boss_data.gd
      23 common/data/dungeon_config.gd
      25 common/autoloads/event_bus.gd
      41 features/combat/damage_popup_3d.gd
      46 common/data/loot_table.gd
      47 common/data/damage_data.gd
      55 features/world/breakable_crate.gd
      56 features/world/gravestone.gd
      60 common/data/food_slot_state.gd
      60 features/building/smoke_volume.gd
      67 common/autoloads/game_config.gd
      73 features/player/interaction_component.gd
      83 features/survival/temperature_system.gd
      88 features/world/dungeon_delta_store.gd
      98 common/data/item_data.gd
      99 features/visuals/animation_driver.gd
     102 features/ui/hud_vitals_orb.gd
     108 features/enemies/boss_controller.gd
     108 features/world/forsaken_altar.gd
     109 common/data/build_piece_data.gd
     113 features/combat/weapons/dead_raiser_staff.gd
     118 features/combat/projectile.gd
     123 features/ui/hud_compass_bar.gd
     124 features/world/ocean_plane.gd
     125 features/creatures/minion_ai_controller.gd
     128 features/ui/loading_screen.gd
     130 features/player/skill_component.gd
     136 features/world/loot_pickup.gd
     140 features/world/world_streamer.gd
     141 features/ui/pause_menu_overlay.gd
     142 features/combat/health_component.gd
     146 features/world/dungeon_generator.gd
     147 features/ui/hud_circular_minimap.gd
     148 common/autoloads/procedural_audio.gd
     149 features/world/ruin_loot_chest.gd
     161 features/world/sacrificial_stones.gd
     162 common/autoloads/web_platform_bridge.gd
     182 features/world/poi_spawner.gd
     192 features/player/remote_viking_avatar.gd
     192 features/visuals/procedural_motion.gd
     193 features/creatures/tameable_component.gd
     221 features/building/beehive.gd
     221 features/creatures/summoned_skeleton.gd
     225 common/autoloads/world_clock.gd
     228 features/ui/item_slot.gd
     275 features/ui/main_menu_backdrop.gd
     276 features/ui/character_select_panel.gd
     277 features/sailing/ship_controller.gd
     280 common/visuals/pixel_material_library.gd
     315 features/ui/build_menu.gd
     326 common/autoloads/save_manager.gd
     331 features/building/processing_station.gd
     338 features/ui/settings_panel.gd
     342 features/ui/world_select_panel.gd
     348 features/world/harvestable_node.gd
     353 features/ui/world_map_overlay.gd
     369 common/data/progression_tasks.gd
     379 features/debug/gm_console.gd
     392 features/core/profile_store.gd
     394 features/enemies/enemy_spawner.gd
     417 features/ui/task_tracker.gd
     437 features/ui/multiplayer_social_panel.gd
     445 features/world/world_seed_generator.gd
     446 features/player/combat_component.gd
     468 features/building/build_system.gd
     482 features/world/terrain_chunk.gd
     508 features/building/build_piece.gd
     522 features/world/dungeon_portal.gd
     524 features/player/survival_stats_component.gd
     528 features/visuals/visual_rig_adapter.gd
     617 features/ui/main_menu.gd
     664 features/player/inventory_component.gd
     711 features/enemies/enemy_base.gd
     745 features/player/player_controller.gd
     749 scenes/main_game.gd
     767 scenes/debug/gm_test_map.gd
     841 common/visuals/item_icon_library.gd
     860 common/autoloads/item_database.gd
     941 features/ui/hud.gd
    1148 features/ui/inventory_screen.gd
    1220 common/autoloads/network_manager.gd
    1594 tests/test_runner.gd
   26053 total
run_tests.gd.uid
test_runner.gd
test_runner.gd.uid
test_runner.tscn
docs:
index.apple-touch-icon.png
index.audio.position.worklet.js
index.audio.worklet.js
index.html
index.icon.png
index.js
index.pck
index.png
index.wasm

web:
index.html
### game logic:
2. test map bug: bots can attack players in different level height. (the TP testing platform)
3. when player enter the game world. the cursor in still a windows layer. player need to open the tab manu, the close it to control the game view camera. fix it.
6. multi players issue: player 1 can leave comments in chatroom, but player 2 cannot see it.
7. bot can attack me throgh wall.
8. viking bed. multi player need to wait all players to sleep together. player character can laid on bed to wait (animation). to next day, camera will black out for a second. only can sleep when after noon.
9. building system : can remove the support calculation, i want the players can build architectures unrealistically. can add different doors and windows types. remove all these : Structural Support Graph: Every placed piece calculates its distance (in connected pieces) from a Grounded Foundation (Blue). ; Color-coded feedback on hover: Blue (Grounded) 
Material tiers determine max reach: Wood < Core Wood < Stone < Wood-Iron Beams < Black Marble / Grausten.
Smoke Simulation: Campfires and hearths emit rising 3D smoke volumes. If trapped indoors without a chimney or roof vent, smoke accumulates, suffocating players and extinguishing the fire.
11. map, mark the players last dead location.
12. world generate, the hill is too steep, hard to climb. mountain can be bigger, so players easier to walk into the mountains.
13. when players open chests, cannot see the space in chest, so cannot put items into the chest. fix it.


### 3d models and animation design:
i need to replace the player character. where to download open source 3d models for my game characters?  what type of 3d models can be used in my game without changing the animation ? how to replace it, what code need to change? @doc/models/replacement.md

4. character 3d model. use web open existing models.
5. 2d item icons. use web open existing icons images.
10. swimming animation add.
14. when players is killed. characters should be disapear immediatly.


## Assistant

<thinking>
I'm going to check doc/todo/v8.md, which probably holds the item list under the game development architecture heading, so I'll open it.


</thinking>

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && cat doc/todo/v8.md; git diff --stat; cat doc/todo-list.md**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

The tool's output was truncated due to being too long. You can find the full output in a file at file:///Users/momo1971/.gemini/antigravity-cli/brain/0e8931d5-d685-422d-b761-5f536fd67901/.system_generated/steps/6/output.txt.

Here is a preview with the middle of the output truncated:
Command exited with code 0.

Command output:
### game development archetature:
1. multi languages support. (first try Traditional Chinese) @doc/design/multi_languages.md
13. save world feature: add save name and save file location.
15. game play key control. Windows OS open the game in browser, Crtl + W keys will close the active tab. handle these kinds of issue.
17: refector the code using design pattern : @doc/design/godot_game_coding_design_pattern.md

### game logic:
2. test map bug: bots can attack players in different level height. (the TP testing platform)
3. when player enter the game world. the cursor in still a windows layer. player need to open the tab manu, the close it to control the game view camera. fix it.
6. multi players issue: player 1 can leave comments in chatroom, but player 2 cannot see it.
7. bot can attack me throgh wall.
8. viking bed. multi player need to wait all players to sleep together. player character can laid on bed to wait (animation). to next day, camera will black out for a second. only can sleep when after noon.
9. building system : can remove the support calulation, i want the players can build architectures unrealistically. can add different doors and windows types.
11. map, mark the players last dead location.
12. world generate, the hill is too steep, hard to climb. mountain can be bigger, so players easier to walk into the mountains.



### 3d models and animation design:
i need to replace the player character. where to download open source 3d models for my game characters?  what type of 3d models can be used in my game without changing the animation ? how to replace it, what code need to change? @doc/models/replacement.md

4. character 3d model. use web open existing models.
5. 2d item icons. use web open existing icons images.
10. swimming animation add.
14. when players is killed. characters should be disapear immediatly.
 CONTEXT.md     | 298 --------------------------------------------------------
 README.md      | 299 +++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 doc/todo/v8.md |   3 +-
 3 files changed, 300 insertions(+), 300 deletions(-)
# Valheim: Web Edition — Feature Status (`todo-list.md`)

Tracks implementation status against [`CONTEXT.md`](../CONTEXT.md), [`doc/todo/v2.md`](todo/v2.md), [`doc/todo/v3.md`](todo/v3.md), and [`doc/todo/V4.md`](todo/V4.md).

## Done (`[x]`)

### Core Engine, World & Biomes
- [x] Godot 4.8 Compatibility (WebGL 2.0) + Jolt Physics 60 Hz (`project.godot`, `export_presets.cfg`)
- [x] Single-threaded GitHub Pages export to `docs/` (`web/index.html`, `docs/`)
- [x] Deterministic 64m × 64m ZDO world streaming & 10 km disc with endless waterfall edge (`features/world/world_seed_generator.gd`, `features/world/world_streamer.gd`, `features/world/terrain_chunk.gd`)
- [x] All 9 biomes (Meadows, Black Forest, Swamps, Mountains, Plains, Ocean, Mistlands, Ashlands, Deep North) with radial difficulty scaling & `MultiMeshInstance3D` grass batching
- [x] 30-minute Day/Night cycle (21m day / 9m night), dynamic weather (Clear, Rain, Thunderstorm, Fog, Snowstorm, Ash Rain), wind vector, `total_world_seconds` catch-up, and bed sleep skip-to-dawn (`common/autoloads/world_clock.gd`)
- [x] Configurable gameplay defaults via `data/game_config.json` & `GameConfig` autoload (bots on/off & cap, clock, weather, base HP/stamina, damage multiplier, starter kit, GM console toggle, godmode, nocost, guided tasks)
- [x] Vegvisir Runestones revealing Forsaken Altars & all 8 Forsaken Altars placed deterministically (`features/world/forsaken_altar.gd`)
- [x] Sacrificial Stones trophy hooks + Forsaken Power equip/activation (`[F]`, 5m duration / 20m cooldown) with **10m ally power-sharing** (`features/world/sacrificial_stones.gd`, `features/player/survival_stats_component.gd`)

### Character, Survival, Nutrition & Skills
- [x] Third-person `CharacterBody3D` controller with WASD, Sprint, Jump, Sneak, Swim/Drown, Dodge Roll (Block+Space i-frames), exponential fall damage (`>4m`), Pointer Lock (`features/player/player_controller.gd`)
- [x] Base HP (25), Stamina (50), Eitr (0), 3-Slot Food System (no duplicates, decay `<50%`, `<25%` low-timer pulse on HUD), Rested/Comfort buff, Wet/Cold/Freezing/Poison/Poison Resist/Smoked/**Burning** status effects (`features/player/survival_stats_component.gd`)
- [x] Ashlands boiling-water hazard (`burning` DoT outside ships), Mistlands dense fog cleared by crafted `Wisplight`, Wishbone Mountain silver ping
- [x] Encumbrance enforcement (`BASE_CARRY_WEIGHT = 300`, Fader `+300`) + item drop-to-ground mode (`features/player/inventory_component.gd`, `features/ui/inventory_screen.gd`)
- [x] 18 learn-by-doing skills (0–100), death penalty (`-5%`), 10m *No Skill Drain* buff, Gravestone drop & retrieval (`features/player/skill_component.gd`, `features/world/gravestone.gd`)

### Interactive Crafting Stations, Durab
<truncated 11885 of 21775 bytes from the middle of the output>
o a 3-blade curved tapered `ArrayMesh` tuft
- [x] Added 3 WebGL 2.0 / GL Compatibility Godot spatial shaders (`assets/shaders/foliage_wind.gdshader`, `terrain_stylized.gdshader`, `ocean_water.gdshader`) with wind-synced sway, leaf flutter, backlit crown translucency, seamless world-space terrain grain, cliff strata, wet shoreline sheen, snow sparkle, Fresnel water ripples, and live weather/wind syncing (`common/visuals/pixel_material_library.gd`, `features/world/harvestable_node.gd`, `terrain_chunk.gd`, `ocean_plane.gd`, `scenes/main_game.gd`)
- [x] Expanded `ProgressionTasks` to **45 tasks across all 9 phases** (`I. Awakening` → `IX. Deep North & Odin's Crown`) covering all 8 Forsaken bosses, Vegvisirs, Forsaken powers, shelter/rested, station upgrades, processors, sailing, taming/Lox riding, frost gear, Eitr/Blood Magic & Crown of Valheim; wired missing task events and added the expandable **Full Saga Quest Journal** (`[All]` button, progress bar, `All`/`Active`/`Done` filters, live item counts) inside `TaskTracker` (`common/data/progression_tasks.gd`, `features/ui/task_tracker.gd`)

### Multiplayer (WebRTC P2P) & UI
- [x] Node.js WSS signaling server (`server/signaling-server.js`) with Cloudflare Quick Tunnel isolation (`server/cloudflared-quick.yml`, `pnpm run tunnel`), 30s heartbeat, `/health` Test button, `code 1006` probe diagnostics
- [x] Host-authoritative sync for players, enemies/bots, bosses, boss projectiles, harvestables, buildings, campfires, chests, processing stations, ground loot, trophies, altars, ships, clock/weather/wind, sleep, shared Forsaken powers, and PvP
- [x] Nordic HUD (compass bar, circular biome minimap, 8-slot hotbar, 3 food cards, dynamic HP/Stamina/Eitr bars, status pills, Forsaken bar), World Map (`[M]`), Online Players Board (`[O]`), compact lower-right Chatroom (`[Enter]`)

### V7 Dungeons, Realistic PBR/Shaders, Ruins, Chill, Fall Fix, Animation & Starting Menu (`doc/todo/V7.md`)
- [x] Procedural sky-pocket dungeons (`features/world/dungeon_generator.gd`, `dungeon_delta_store.gd`, `dungeon_portal.gd`, `data/dungeons/burial_chamber.tres`, `sunken_crypt.tres`, `assets/models/dungeons/*.glb`) with deterministic 200-seed verified layouts, Swamp Key gate, flooded Crypt floors, pickaxe-mineable Muddy Scrap Piles, Surtling Core pedestals, and sparse delta persistence
- [x] Upgraded WebGL 2.0 shaders & 10 seamless `256×256` terrain/ripple PBR textures (`blender_scripts/build_terrain_textures.py`, `assets/shaders/terrain_stylized.gdshader`, `ocean_water.gdshader`, `snow_prop_overlay.gdshader`, `character_pbr_rim.gdshader`, `common/visuals/pixel_material_library.gd`)
- [x] Realistic Norse-myth character/creature PBR rigs, `assets/THIRD_PARTY_LICENSES.md`, `blender_scripts/normalize_open_model.py`, `Cape` bone, directional locomotion clips (`Walk_B/L/R`, `Sneak_*`, `Swim_*`, `Dodge_Roll`, `Attack_Heavy`, `Hit_Front/Back`), `AnimationDriver` (`BlendSpace2D`, `PaceScale`, `HitstopScale`), and `ProceduralMotion` (momentum lean, clamped look-at, foot raycasts, spring cape/tail, fatigue pitch)
- [x] 9 lootable ruin archetypes (`data/ruins/*.tres`) + 11 `LootTable` resources (`data/loot_tables/*.tres`), cosine foundation apron flattening, `RuinLootChest` single-roll delta persistence, `BreakableCrate`, and 16 new loot items (`features/world/poi_spawner.gd`)
- [x] Continuous `TemperatureSystem` chill meter (`0–100`, Cold `>=40` 0 DPS, Freezing `>=80` `1.5->3.5` DPS ramp, `1.8s` exit grace, fire/frost-resist warmup, HUD frost arc & screen vignette)
- [x] Tuned Fall Damage (`safe_fall_height = 6.0m`, `max = 65 HP`, `0.22s` air-time grace, slope `×0.65`, crouch `×0.75`, water/mount/roll cancel, `0.40s` cooldown)
- [x] Advanced Starting Menu UI (`features/core/profile_store.gd`, `features/ui/main_menu_backdrop.gd`, `character_select_panel.gd`, `world_select_panel.gd`, `settings_panel.gd`, `loading_screen.gd`, upgraded `main_menu.gd`) with live 3D campfire diorama, Viking creator, tabbed world manager, settings w/ conflict detection & 10s revert, and async `ResourceLoader` loading screen
- [x] GM Test Map Zone H (dungeon portals, Swamp Key grant, ruin chest/crate, snow chill pads, `4/6/8/10/14/22m` fall-damage platforms) + fixed `iron_scrap` ID

## Not Done / Future Work (`[ ]`)
- [ ] Additional dungeon biomes (Infested Mines, Frost Caves)
- [ ] Terrain heightmap sculpting with a Hoe (flatten/raise ground) & farming/crop planting (barley, flax, carrots, turnips)
- [ ] Ogg Vorbis adaptive biome music tracks & full 3D positional SFX pack (currently synthesized `ProceduralAudio`)
- [ ] Lazy per-biome `.pck` streaming packs & dedicated server SQLite/PostgreSQL world persistence
- [ ] Remaining late-biome enemies/NPCs (Wraith, Stone Golem, Fenring, Gjall, Tick, Dvergr, Morgen, Asksvin, Valkyrie, Ice Wraith)
- [ ] Full ship cargo inventory UI (vessels track `cargo_slots` count, no UI chest binding on ships yet)


## Assistant

<thinking>
This is a big codebase, so I'm going to read the key files next: the save manager, profile store, world select panel, web platform bridge, settings panel, main menu, event bus, game config, the web index page, and the structure of the test runner.


</thinking>

**Tool Call: File common/autoloads/save_manager.gd**
Status: Completed

Showing lines 1-326 of 326
1: extends Node
2: ## SaveManager Autoload: Delta-only procedural world persistence (Seed + deltas + player state).
3: ## Uses binary FileAccess on desktop/IndexedDB (`user://`) and JavaScriptBridge localStorage
4: ## + one-click `.vweb` JSON/base64 export/import on Web builds.
5: 
6: const SAVE_VERSION: int = 1
7: const SAVE_DIR: String = "user://worlds/"
8: const WEB_STORAGE_PREFIX: String = "valheim_web_save_"
9: 
10: signal save_completed(world_name: String, success: bool)
11: 
12: var active_world_name: String = "Midgard"
13: var active_world_seed: int = 133742
14: var world_deltas: Dictionary = {
15: 	"removed_harvestables": {}, # chunk_key -> Array[String] of harvestable IDs
16: 	"placed_buildings": [], # Array[Dictionary] of build pieces
17: 	"hung_trophies": [], # Array[String] of boss IDs hung at Sacrificial Stones
18: 	"defeated_bosses": [], # Array[String] of boss IDs defeated
19: 	"discovered_zones": {}, # "cx,cz" -> true
20: 	"discovered_boss_altars": {}, # boss_id -> {"x": float, "z": float}
21: 	"gravestones": [], # Array[Dictionary]
22: 	"ships": [], # Array[Dictionary]
23: 	"dungeons": {}, # dungeon_id -> sparse delta Dictionary
24: 	"poi_chests": {}, # chest_uid -> Array[Dictionary]
25: }
26: var player_state: Dictionary = {}
27: var has_unsaved_changes: bool = false
28: 
29: 
30: func _ready() -> void:
31: 	if not OS.has_feature("web"):
32: 		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
33: 
34: 
35: func start_new_world(world_name: String, seed_input: String) -> int:
36: 	active_world_name = _sanitize_world_name(world_name)
37: 	active_world_seed = hash_seed_string(seed_input)
38: 	world_deltas = {
39: 		"removed_harvestables": {},
40: 		"placed_buildings": [],
41: 		"hung_trophies": [],
42: 		"defeated_bosses": [],
43: 		"discovered_zones": {},
44: 		"discovered_boss_altars": {},
45: 		"gravestones": [],
46: 		"ships": [],
47: 		"dungeons": {},
48: 		"poi_chests": {},
49: 	}
50: 	player_state = {}
51: 	has_unsaved_changes = true
52: 	return active_world_seed
53: 
54: 
55: static func hash_seed_string(seed_text: String) -> int:
56: 	var trimmed: String = seed_text.strip_edges()
57: 	if trimmed.is_empty():
58: 		return randi()
59: 	if trimmed.is_valid_int():
60: 		return trimmed.to_int()
61: 	# Deterministic FNV-1a 64-bit inspired hash
62: 	var h: int = 1469598103934665603
63: 	for i: int in range(trimmed.length()):
64: 		h = (h ^ trimmed.unicode_at(i)) * 1099511628211
65: 	return absi(h) & 0x7FFFFFFF
66: 
67: 
68: func record_harvestable_removed(chunk_key: String, node_uid: String) -> void:
69: 	var removed_map: Dictionary = world_deltas["removed_harvestables"]
70: 	if not removed_map.has(chunk_key):
71: 		removed_map[chunk_key] = []
72: 	var arr: Array = removed_map[chunk_key]
73: 	if not arr.has(node_uid):
74: 		arr.append(node_uid)
75: 		has_unsaved_changes = true
76: 
77: 
78: func is_harvestable_removed(chunk_key: String, node_uid: String) -> bool:
79: 	var removed_map: Dictionary = world_deltas["removed_harvestables"]
80: 	if not removed_map.has(chunk_key):
81: 		return false
82: 	return (removed_map[chunk_key] as Array).has(node_uid)
83: 
84: 
85: func record_building_placed(entry: Dictionary) -> void:
86: 	(world_deltas["placed_buildings"] as Array).append(entry)
87: 	has_unsaved_changes = true
88: 
89: 
90: func remove_building_by_uid(uid: String) -> void:
91: 	var list: Array = world_deltas["placed_buildings"]
92: 	for i: int in range(list.size() - 1, -1, -1):
93: 		if String(list[i].get("uid", "")) == uid:
94: 			list.remove_at(i)
95: 			has_unsaved_changes = true
96: 
97: 
98: func mark_zone_discovered(chunk_coords: Vector2i) -> void:
99: 	var key: String = "%d,%d" % [chunk_coords.x, chunk_coords.y]
100: 	var zones: Dictionary = world_deltas["discovered_zones"]
101: 	if not zones.has(key):
102: 		zones[key] = true
103: 		has_unsaved_changes = true
104: 
105: 
106: func is_zone_discovered(chunk_coords: Vector2i) -> bool:
107: 	var key: String = "%d,%d" % [chunk_coords.x, chunk_coords.y]
108: 	return (world_deltas["discovered_zones"] as Dictionary).has(key)
109: 
110: 
111: func mark_boss_defeated(boss_id: StringName) -> void:
112: 	var arr: Array = world_deltas["defeated_bosses"]
113: 	var s: String = String(boss_id)
114: 	if not arr.has(s):
115: 		arr.append(s)
116: 		has_unsaved_changes = true
117: 
118: 
119: func mark_trophy_hung(boss_id: StringName) -> void:
120: 	var arr: Array = world_deltas["hung_trophies"]
121: 	var s: String = String(boss_id)
122: 	if not arr.has(s):
123: 		arr.append(s)
124: 		has_unsaved_changes = true
125: 
126: 
127: func is_trophy_hung(boss_id: StringName) -> bool:
128: 	return (world_deltas["hung_trophies"] as Array).has(String(boss_id))
129: 
130: 
131: func discover_boss_altar(boss_id: StringName, world_pos: Vector3) -> void:
132: 	var map: Dictionary = world_deltas["discovered_boss_altars"]
133: 	map[String(boss_id)] = {"x": world_pos.x, "z": world_pos.z}
134: 	has_unsaved_changes = true
135: 
136: 
137: func record_ship_spawned(entry: Dictionary) -> void:
138: 	var ships: Array = world_deltas["ships"]
139: 	var uid: String = String(entry.get("uid", ""))
140: 	if uid.is_empty():
141: 		return
142: 	for i: int in range(ships.size()):
143: 		if ships[i] is Dictionary and String((ships[i] as Dictionary).get("uid", "")) == uid:
144: 			ships[i] = entry.duplicate(true)
145: 			has_unsaved_changes = true
146: 			return
147: 	ships.append(entry.duplicate(true))
148: 	has_unsaved_changes = true
149: 
150: 
151: func update_ship_transform(uid: String, pos: Vector3, rot_y: float) -> void:
152: 	var ships: Array = world_deltas["ships"]
153: 	for i: int in range(ships.size()):
154: 		if ships[i] is Dictionary and String((ships[i] as Dictionary).get("uid", "")) == uid:
155: 			var entry: Dictionary = ships[i] as Dictionary
156: 			entry["pos"] = [pos.x, pos.y, pos.z]
157: 			entry["rot_y"] = rot_y
158: 			has_unsaved_changes = true
159: 			return
160: 
161: 
162: func build_save_payload(current_player_state: Dictionary) -> Dictionary:
163: 	player_state = current_player_state.duplicate(true)
164: 	return {
165: 		"version": SAVE_VERSION,
166: 		"world_name": active_world_name,
167: 		"world_seed": active_world_seed,
168: 		"clock": WorldClock.serialize(),
169: 		"deltas": world_deltas.duplicate(true),
170: 		"player": player_state.duplicate(true),
171: 		"timestamp": Time.get_unix_time_from_system(),
172: 	}
173: 
174: 
175: func save_world(current_player_state: Dictionary) -> bool:
176: 	var payload: Dictionary = build_save_payload(current_player_state)
177: 	var success: bool = false
178: 
179: 	if OS.has_feature("web"):
180: 		success = _save_to_web_storage(active_world_name, payload)
181: 	else:
182: 		success = _save_to_disk(active_world_name, payload)
183: 
184: 	if success:
185: 		has_unsaved_changes = false
186: 	save_completed.emit(active_world_name, success)
187: 	return success
188: 
189: 
190: func load_world(world_name: String) -> bool:
191: 	var clean_name: String = _sanitize_world_name(world_name)
192: 	var payload: Dictionary = {}
193: 	if OS.has_feature("web"):
194: 		payload = _load_from_web_storage(clean_name)
195: 	else:
196: 		payload = _load_from_disk(clean_name)
197: 
198: 	if payload.is_empty():
199: 		return false
200: 	return apply_save_payload(payload)
201: 
202: 
203: func apply_save_payload(payload: Dictionary) -> bool:
204: 	if not payload.has("world_seed"):
205: 		return false
206: 	active_world_name = _sanitize_world_name(String(payload.get("world_name", "Midgard")))
207: 	active_world_seed = int(payload.get("world_seed", 133742))
208: 
209: 	var loaded_deltas: Dictionary = payload.get("deltas", {})
210: 	world_deltas = {
211: 		"removed_harvestables": loaded_deltas.get("removed_harvestables", {}),
212: 		"placed_buildings": loaded_deltas.get("placed_buildings", []),
213: 		"hung_trophies": loaded_deltas.get("hung_trophies", []),
214: 		"defeated_bosses": loaded_deltas.get("defeated_bosses", []),
215: 		"discovered_zones": loaded_deltas.get("discovered_zones", {}),
216: 		"discovered_boss_altars": loaded_deltas.get("discovered_boss_altars", {}),
217: 		"gravestones": loaded_deltas.get("gravestones", []),
218: 		"ships": loaded_deltas.get("ships", []),
219: 		"dungeons": loaded_deltas.get("dungeons", {}),
220: 		"poi_chests": loaded_deltas.get("poi_chests", {}),
221: 	}
222: 	player_state = payload.get("player", {})
223: 	if payload.has("clock"):
224: 		WorldClock.deserialize(payload["clock"])
225: 	has_unsaved_changes = false
226: 	return true
227: 
228: 
229: func list_saved_worlds() -> PackedStringArray:
230: 	var worlds: PackedStringArray = PackedStringArray()
231: 	if OS.has_feature("web"):
232: 		var storage: JavaScriptObject = JavaScriptBridge.get_interface("localStorage")
233: 		if storage:
234: 			var index_raw: Variant = storage.getItem(WEB_STORAGE_PREFIX + "__index")
235: 			if index_raw is String and not String(index_raw).is_empty():
236: 				var parsed: Variant = JSON.parse_string(String(index_raw))
237: 				if parsed is Array:
238: 					for item: Variant in parsed:
239: 						worlds.append(String(item))
240: 		return worlds
241: 
242: 	var dir: DirAccess = DirAccess.open(SAVE_DIR)
243: 	if dir == null:
244: 		return worlds
245: 	dir.list_dir_begin()
246: 	var fname: String = dir.get_next()
247: 	while not fname.is_empty():
248: 		if not dir.current_is_dir() and fname.ends_with(".vweb"):
249: 			worlds.append(fname.get_basename())
250: 		fname = dir.get_next()
251: 	dir.list_dir_end()
252: 	return worlds
253: 
254: 
255: func export_vweb_json(current_player_state: Dictionary) -> String:
256: 	var payload: Dictionary = build_save_payload(current_player_state)
257: 	return JSON.stringify(payload, "\t")
258: 
259: 
260: func import_vweb_json(json_text: String) -> bool:
261: 	var parsed: Variant = JSON.parse_string(json_text)
262: 	if not (parsed is Dictionary):
263: 		return false
264: 	return apply_save_payload(parsed as Dictionary)
265: 
266: 
267: func _save_to_disk(world_name: String, payload: Dictionary) -> bool:
268: 	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
269: 	var path: String = SAVE_DIR + world_name + ".vweb"
270: 	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
271: 	if file == null:
272: 		push_error("SaveManager: failed to open save file for writing: " + path)
273: 		return false
274: 	file.store_var(payload, false)
275: 	file.close()
276: 	return true
277: 
278: 
279: func _load_from_disk(world_name: String) -> Dictionary:
280: 	var path: String = SAVE_DIR + world_name + ".vweb"
281: 	if not FileAccess.file_exists(path):
282: 		return {}
283: 	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
284: 	if file == null:
285: 		return {}
286: 	var data: Variant = file.get_var(false)
287: 	file.close()
288: 	if data is Dictionary:
289: 		return data as Dictionary
290: 	return {}
291: 
292: 
293: func _save_to_web_storage(world_name: String, payload: Dictionary) -> bool:
294: 	var storage: JavaScriptObject = JavaScriptBridge.get_interface("localStorage")
295: 	if storage == null:
296: 		return _save_to_disk(world_name, payload)
297: 	var encoded: String = JSON.stringify(payload)
298: 	storage.setItem(WEB_STORAGE_PREFIX + world_name, encoded)
299: 	var existing: Array = Array(list_saved_worlds())
300: 	if not existing.has(world_name):
301: 		existing.append(world_name)
302: 		storage.setItem(WEB_STORAGE_PREFIX + "__index", JSON.stringify(existing))
303: 	return true
304: 
305: 
306: func _load_from_web_storage(world_name: String) -> Dictionary:
307: 	var storage: JavaScriptObject = JavaScriptBridge.get_interface("localStorage")
308: 	if storage == null:
309: 		return _load_from_disk(world_name)
310: 	var raw: Variant = storage.getItem(WEB_STORAGE_PREFIX + world_name)
311: 	if raw is String and not String(raw).is_empty():
312: 		var parsed: Variant = JSON.parse_string(String(raw))
313: 		if parsed is Dictionary:
314: 			return parsed as Dictionary
315: 	return {}
316: 
317: 
318: func _sanitize_world_name(raw: String) -> String:
319: 	var cleaned: String = raw.strip_edges()
320: 	var out: String = ""
321: 	for i: int in range(cleaned.length()):
322: 		var ch: String = cleaned.substr(i, 1)
323: 		if ch.is_valid_identifier() or ch == "-" or ch == " " or ch.is_valid_int():
324: 			out += ch
325: 	out = out.strip_edges().replace(" ", "_")
326: 	return "Midgard" if out.is_empty() else out.left(32)

**Tool Call: File features/core/profile_store.gd**
Status: Completed

Showing lines 1-392 of 392
1: class_name ProfileStore
2: extends RefCounted
3: ## Persistent profile, world metadata, last-session, and settings store for Valheim: Web Edition.
4: ## Stores characters (user://characters/<id>.json), world metadata + .bak backups (user://worlds/),
5: ## last session (user://last_session.json), and settings (user://settings.cfg via ConfigFile).
6: 
7: const CHAR_DIR: String = "user://characters/"
8: const WORLD_DIR: String = "user://worlds/"
9: const LAST_SESSION_PATH: String = "user://last_session.json"
10: const SETTINGS_PATH: String = "user://settings.cfg"
11: const SCHEMA_VERSION: int = 1
12: 
13: static var active_character_id: String = ""
14: static var active_character: Dictionary = {}
15: static var active_world_modifiers: Dictionary = {}
16: static var mouse_sensitivity: float = 1.0
17: static var invert_y: bool = false
18: static var hud_scale: float = 1.0
19: static var camera_shake_scale: float = 1.0
20: 
21: 
22: static func ensure_dirs() -> void:
23: 	DirAccess.make_dir_recursive_absolute(CHAR_DIR)
24: 	DirAccess.make_dir_recursive_absolute(WORLD_DIR)
25: 
26: 
27: static func make_default_character(char_name: String = "Bjorn") -> Dictionary:
28: 	var clean_name: String = _sanitize_name(char_name, "Bjorn")
29: 	var cid: String = "%s_%d" % [clean_name.to_lower().left(16), Time.get_ticks_usec() % 1000000]
30: 	return {
31: 		"schema_version": SCHEMA_VERSION,
32: 		"id": cid,
33: 		"name": clean_name,
34: 		"body_type": 0,
35: 		"hair_style": 0,
36: 		"beard": true,
37: 		"skin_hex": "#d9b18c",
38: 		"hair_hex": "#8c572b",
39: 		"tunic_hex": "#3b566e",
40: 		"cape_hex": "#5c3d28",
41: 		"gear_tier": "Leather",
42: 		"playtime_sec": 0,
43: 		"last_played": int(Time.get_unix_time_from_system()),
44: 	}
45: 
46: 
47: static func list_characters() -> Array[Dictionary]:
48: 	ensure_dirs()
49: 	var out: Array[Dictionary] = []
50: 	var dir: DirAccess = DirAccess.open(CHAR_DIR)
51: 	if dir != null:
52: 		dir.list_dir_begin()
53: 		var fn: String = dir.get_next()
54: 		while not fn.is_empty():
55: 			if not dir.current_is_dir() and fn.ends_with(".json"):
56: 				var data: Dictionary = _read_json(CHAR_DIR + fn)
57: 				if not data.is_empty() and data.has("id"):
58: 					out.append(data)
59: 			fn = dir.get_next()
60: 		dir.list_dir_end()
61: 	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
62: 		return int(a.get("last_played", 0)) > int(b.get("last_played", 0))
63: 	)
64: 	return out
65: 
66: 
67: static func save_character(data: Dictionary) -> String:
68: 	ensure_dirs()
69: 	var d: Dictionary = data.duplicate(true)
70: 	var cid: String = _sanitize_id(String(d.get("id", "")))
71: 	if cid.is_empty():
72: 		var base_n: String = _sanitize_name(String(d.get("name", "Bjorn")), "Bjorn")
73: 		cid = "%s_%d" % [base_n.to_lower().left(16), int(Time.get_unix_time_from_system()) % 1000000]
74: 	d["schema_version"] = SCHEMA_VERSION
75: 	d["id"] = cid
76: 	d["name"] = _sanitize_name(String(d.get("name", "Bjorn")), "Bjorn")
77: 	d["last_played"] = int(Time.get_unix_time_from_system())
78: 	if _write_json(CHAR_DIR + cid + ".json", d):
79: 		return cid
80: 	return ""
81: 
82: 
83: static func load_character(char_id: String) -> Dictionary:
84: 	var cid: String = _sanitize_id(char_id)
85: 	if cid.is_empty():
86: 		return {}
87: 	return _read_json(CHAR_DIR + cid + ".json")
88: 
89: 
90: static func delete_character(char_id: String) -> bool:
91: 	var cid: String = _sanitize_id(char_id)
92: 	if cid.is_empty():
93: 		return false
94: 	var path: String = CHAR_DIR + cid + ".json"
95: 	if not FileAccess.file_exists(path):
96: 		return false
97: 	return DirAccess.remove_absolute(path) == OK
98: 
99: 
100: static func default_world_modifiers() -> Dictionary:
101: 	return {
102: 		"combat": "Normal",
103: 		"death_penalty": "Normal",
104: 		"resource_rate": "1x",
105: 		"portal_rules": "Normal",
106: 		"raids": "Normal",
107: 	}
108: 
109: 
110: static func save_world_meta(world_name: String, seed_text: String, modifiers: Dictionary = {}, day: int = 1, bosses_hung: int = 0) -> bool:
111: 	ensure_dirs()
112: 	var clean_name: String = _sanitize_name(world_name, "Midgard")
113: 	var vweb_path: String = WORLD_DIR + clean_name + ".vweb"
114: 	if FileAccess.file_exists(vweb_path):
115: 		backup_world(clean_name)
116: 	var meta: Dictionary = {
117: 		"schema_version": SCHEMA_VERSION,
118: 		"name": clean_name,
119: 		"seed_text": seed_text.strip_edges() if not seed_text.strip_edges().is_empty() else "ODIN-742",
120: 		"day": maxi(1, day),
121: 		"bosses_hung": clampi(bosses_hung, 0, 8),
122: 		"modifiers": modifiers.duplicate(true) if not modifiers.is_empty() else default_world_modifiers(),
123: 		"last_played": int(Time.get_unix_time_from_system()),
124: 	}
125: 	return _write_json(WORLD_DIR + clean_name + ".meta.json", meta)
126: 
127: 
128: static func load_world_meta(world_name: String) -> Dictionary:
129: 	var clean_name: String = _sanitize_name(world_name, "Midgard")
130: 	return _read_json(WORLD_DIR + clean_name + ".meta.json")
131: 
132: 
133: static func backup_world(world_name: String) -> bool:
134: 	var clean_name: String = _sanitize_name(world_name, "Midgard")
135: 	var src: String = WORLD_DIR + clean_name + ".vweb"
136: 	var dst: String = WORLD_DIR + clean_name + ".vweb.bak"
137: 	if not FileAccess.file_exists(src):
138: 		var meta_src: String = WORLD_DIR + clean_name + ".meta.json"
139: 		if not FileAccess.file_exists(meta_src):
140: 			return false
141: 		src = meta_src
142: 		dst = meta_src + ".bak"
143: 	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(src)
144: 	if bytes.is_empty():
145: 		return false
146: 	var f: FileAccess = FileAccess.open(dst, FileAccess.WRITE)
147: 	if f == null:
148: 		return false
149: 	f.store_buffer(bytes)
150: 	f.close()
151: 	return true
152: 
153: 
154: static func delete_world(world_name: String) -> bool:
155: 	var clean_name: String = _sanitize_name(world_name, "Midgard")
156: 	var removed: bool = false
157: 	for suffix: String in [".vweb", ".vweb.bak", ".meta.json", ".meta.json.bak"]:
158: 		var p: String = WORLD_DIR + clean_name + suffix
159: 		if FileAccess.file_exists(p):
160: 			if DirAccess.remove_absolute(p) == OK:
161: 				removed = true
162: 	return removed
163: 
164: 
165: static func list_world_cards(saved_names: PackedStringArray) -> Array[Dictionary]:
166: 	ensure_dirs()
167: 	var seen: Dictionary = {}
168: 	for wn: String in saved_names:
169: 		seen[wn] = true
170: 	var dir: DirAccess = DirAccess.open(WORLD_DIR)
171: 	if dir != null:
172: 		dir.list_dir_begin()
173: 		var fn: String = dir.get_next()
174: 		while not fn.is_empty():
175: 			if not dir.current_is_dir() and fn.ends_with(".meta.json"):
176: 				seen[fn.trim_suffix(".meta.json")] = true
177: 			fn = dir.get_next()
178: 		dir.list_dir_end()
179: 
180: 	var cards: Array[Dictionary] = []
181: 	for wn_var: Variant in seen.keys():
182: 		var wn: String = String(wn_var)
183: 		var meta: Dictionary = load_world_meta(wn)
184: 		var vweb_path: String = WORLD_DIR + wn + ".vweb"
185: 		var sz: int = 0
186: 		if FileAccess.file_exists(vweb_path):
187: 			var rf: FileAccess = FileAccess.open(vweb_path, FileAccess.READ)
188: 			if rf != null:
189: 				sz = int(rf.get_length())
190: 				rf.close()
191: 		cards.append({
192: 			"name": wn,
193: 			"seed_text": String(meta.get("seed_text", "ODIN-742")),
194: 			"day": maxi(1, int(meta.get("day", 1))),
195: 			"bosses_hung": clampi(int(meta.get("bosses_hung", 0)), 0, 8),
196: 			"size_bytes": sz,
197: 			"modifiers": meta.get("modifiers", default_world_modifiers()),
198: 			"last_played": int(meta.get("last_played", 0)),
199: 		})
200: 	cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
201: 		return int(a.get("last_played", 0)) > int(b.get("last_played", 0))
202: 	)
203: 	return cards
204: 
205: 
206: static func save_last_session(char_id: String, world_name: String) -> bool:
207: 	return _write_json(LAST_SESSION_PATH, {
208: 		"char_id": _sanitize_id(char_id),
209: 		"world_name": _sanitize_name(world_name, "Midgard"),
210: 		"timestamp": int(Time.get_unix_time_from_system()),
211: 	})
212: 
213: 
214: static func load_last_session() -> Dictionary:
215: 	return _read_json(LAST_SESSION_PATH)
216: 
217: 
218: static func has_valid_continue(saved_worlds: PackedStringArray) -> bool:
219: 	var last: Dictionary = load_last_session()
220: 	var wn: String = String(last.get("world_name", ""))
221: 	if wn.is_empty():
222: 		return false
223: 	if saved_worlds.has(wn):
224: 		return true
225: 	return FileAccess.file_exists(WORLD_DIR + wn + ".vweb") or FileAccess.file_exists(WORLD_DIR + wn + ".meta.json")
226: 
227: 
228: static func default_settings() -> Dictionary:
229: 	return {
230: 		"graphics": {
231: 			"preset": "Medium",
232: 			"render_scale": 1.0,
233: 			"shadows": true,
234: 			"draw_distance": 1.0,
235: 			"fog_enabled": true,
236: 			"fps_cap": 60,
237: 		},
238: 		"audio": {
239: 			"master": 0.85,
240: 			"music": 0.65,
241: 			"sfx": 0.85,
242: 			"ambient": 0.70,
243: 			"muted": false,
244: 		},
245: 		"controls": {
246: 			"mouse_sens": 1.0,
247: 			"invert_y": false,
248: 			"keybinds": {},
249: 		},
250: 		"gameplay": {
251: 			"show_tasks": true,
252: 			"hud_scale": 1.0,
253: 			"cam_shake": 1.0,
254: 		},
255: 	}
256: 
257: 
258: static func load_settings() -> Dictionary:
259: 	var out: Dictionary = default_settings()
260: 	var cf: ConfigFile = ConfigFile.new()
261: 	if cf.load(SETTINGS_PATH) != OK:
262: 		return out
263: 	for section: String in ["graphics", "audio", "controls", "gameplay"]:
264: 		if not cf.has_section(section):
265: 			continue
266: 		var dst: Dictionary = out[section]
267: 		for k: String in cf.get_section_keys(section):
268: 			dst[k] = cf.get_value(section, k, dst.get(k))
269: 	return out
270: 
271: 
272: static func save_settings(cfg_data: Dictionary) -> bool:
273: 	var cf: ConfigFile = ConfigFile.new()
274: 	for section: String in ["graphics", "audio", "controls", "gameplay"]:
275: 		var src: Variant = cfg_data.get(section, {})
276: 		if not (src is Dictionary):
277: 			continue
278: 		var sec_d: Dictionary = src as Dictionary
279: 		for k_var: Variant in sec_d.keys():
280: 			cf.set_value(section, String(k_var), sec_d[k_var])
281: 	return cf.save(SETTINGS_PATH) == OK
282: 
283: 
284: static func apply_settings(cfg_data: Dictionary, tree: SceneTree = null) -> void:
285: 	var gfx: Dictionary = cfg_data.get("graphics", {})
286: 	var aud: Dictionary = cfg_data.get("audio", {})
287: 	var ctl: Dictionary = cfg_data.get("controls", {})
288: 	var gmp: Dictionary = cfg_data.get("gameplay", {})
289: 
290: 	var fps_cap: int = int(gfx.get("fps_cap", 60))
291: 	Engine.max_fps = maxi(0, fps_cap)
292: 	if tree != null and tree.root != null:
293: 		var r_scale: float = clampf(float(gfx.get("render_scale", 1.0)), 0.5, 1.0)
294: 		tree.root.scaling_3d_scale = r_scale
295: 
296: 	var master_idx: int = AudioServer.get_bus_index("Master")
297: 	if master_idx >= 0:
298: 		var muted: bool = bool(aud.get("muted", false))
299: 		AudioServer.set_bus_mute(master_idx, muted)
300: 		var lin: float = clampf(float(aud.get("master", 0.85)), 0.0, 1.0)
301: 		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(0.0001, lin)))
302: 	for bus_pair: Array in [["Music", "music"], ["SFX", "sfx"], ["Ambient", "ambient"]]:
303: 		var bidx: int = AudioServer.get_bus_index(String(bus_pair[0]))
304: 		if bidx >= 0:
305: 			var blin: float = clampf(float(aud.get(String(bus_pair[1]), 0.8)), 0.0, 1.0)
306: 			AudioServer.set_bus_volume_db(bidx, linear_to_db(maxf(0.0001, blin)))
307: 
308: 	mouse_sensitivity = clampf(float(ctl.get("mouse_sens", 1.0)), 0.2, 2.5)
309: 	invert_y = bool(ctl.get("invert_y", false))
310: 	hud_scale = clampf(float(gmp.get("hud_scale", 1.0)), 0.75, 1.25)
311: 	camera_shake_scale = clampf(float(gmp.get("cam_shake", 1.0)), 0.0, 1.5)
312: 
313: 	var binds: Variant = ctl.get("keybinds", {})
314: 	if binds is Dictionary:
315: 		for act_var: Variant in (binds as Dictionary).keys():
316: 			var act_name: StringName = StringName(String(act_var))
317: 			var keycode: int = int((binds as Dictionary)[act_var])
318: 			if keycode > 0 and InputMap.has_action(act_name):
319: 				InputMap.action_erase_events(act_name)
320: 				var ev: InputEventKey = InputEventKey.new()
321: 				ev.physical_keycode = keycode as Key
322: 				InputMap.action_add_event(act_name, ev)
323: 
324: 
325: static func save_recent_room(room_code: String, tunnel_url: String) -> void:
326: 	var cf: ConfigFile = ConfigFile.new()
327: 	cf.load(SETTINGS_PATH)
328: 	var rooms: Array = cf.get_value("multiplayer", "recent_rooms", [])
329: 	var entry: Dictionary = {"room": room_code.strip_edges().to_upper(), "url": tunnel_url.strip_edges()}
330: 	for i: int in range(rooms.size() - 1, -1, -1):
331: 		if rooms[i] is Dictionary and String((rooms[i] as Dictionary).get("room", "")) == String(entry["room"]):
332: 			rooms.remove_at(i)
333: 	rooms.push_front(entry)
334: 	while rooms.size() > 6:
335: 		rooms.pop_back()
336: 	cf.set_value("multiplayer", "recent_rooms", rooms)
337: 	cf.save(SETTINGS_PATH)
338: 
339: 
340: static func load_recent_rooms() -> Array[Dictionary]:
341: 	var out: Array[Dictionary] = []
342: 	var cf: ConfigFile = ConfigFile.new()
343: 	if cf.load(SETTINGS_PATH) != OK:
344: 		return out
345: 	var raw: Variant = cf.get_value("multiplayer", "recent_rooms", [])
346: 	if raw is Array:
347: 		for item: Variant in (raw as Array):
348: 			if item is Dictionary:
349: 				out.append(item as Dictionary)
350: 	return out
351: 
352: 
353: static func _sanitize_name(raw: String, fallback: String) -> String:
354: 	var cleaned: String = raw.strip_edges()
355: 	var out: String = ""
356: 	for i: int in range(cleaned.length()):
357: 		var ch: String = cleaned.substr(i, 1)
358: 		if ch.is_valid_identifier() or ch == "-" or ch == " " or ch.is_valid_int():
359: 			out += ch
360: 	out = out.strip_edges().replace(" ", "_")
361: 	return fallback if out.is_empty() else out.left(32)
362: 
363: 
364: static func _sanitize_id(raw: String) -> String:
365: 	var out: String = ""
366: 	for i: int in range(raw.strip_edges().length()):
367: 		var ch: String = raw.substr(i, 1)
368: 		if ch.is_valid_identifier() or ch == "_" or ch == "-" or ch.is_valid_int():
369: 			out += ch
370: 	return out.left(48)
371: 
372: 
373: static func _write_json(path: String, data: Dictionary) -> bool:
374: 	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
375: 	if f == null:
376: 		return false
377: 	f.store_string(JSON.stringify(data, "\t"))
378: 	f.close()
379: 	return true
380: 
381: 
382: static func _read_json(path: String) -> Dictionary:
383: 	if not FileAccess.file_exists(path):
384: 		return {}
385: 	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
386: 	if f == null:
387: 		return {}
388: 	var parsed: Variant = JSON.parse_string(f.get_as_text())
389: 	f.close()
390: 	if parsed is Dictionary:
391: 		return parsed as Dictionary
392: 	return {}

**Tool Call: File common/autoloads/web_platform_bridge.gd**
Status: Completed

Showing lines 1-162 of 162
1: extends Node
2: ## WebPlatformBridge Autoload: Handles HTML5 / WebGL 2.0 browser constraints safely.
3: ## - Pointer Lock management with clean release on UI open & recovery notification
4: ## - visibilitychange auto-pause for audio/clock
5: ## - beforeunload guard when unsaved changes exist
6: ## - Suppresses browser context menu and spacebar scrolling
7: ## Keeps JS callback references alive as required by Godot's JavaScriptBridge.
8: 
9: signal pointer_lock_changed(is_locked: bool)
10: signal browser_visibility_changed(is_visible: bool)
11: 
12: var is_pointer_locked: bool = false
13: var launch_query_params: Dictionary = {}
14: var _visibility_cb: JavaScriptObject
15: var _beforeunload_cb: JavaScriptObject
16: var _contextmenu_cb: JavaScriptObject
17: 
18: 
19: func _ready() -> void:
20: 	_parse_launch_args()
21: 	if OS.has_feature("web"):
22: 		_read_browser_query_params()
23: 		_setup_web_listeners()
24: 
25: 
26: func _parse_launch_args() -> void:
27: 	for arg: String in OS.get_cmdline_user_args():
28: 		if arg.begins_with("--ws="):
29: 			launch_query_params["ws"] = arg.substr(5)
30: 		elif arg.begins_with("--room="):
31: 			launch_query_params["room"] = arg.substr(7)
32: 		elif arg.begins_with("--name="):
33: 			launch_query_params["name"] = arg.substr(7)
34: 
35: 
36: func _read_browser_query_params() -> void:
37: 	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
38: 	if window != null and window.location != null:
39: 		var search_val: Variant = window.location.search
40: 		if search_val is String and not String(search_val).is_empty():
41: 			var parsed: Dictionary = parse_query_string(String(search_val))
42: 			for k: Variant in parsed.keys():
43: 				launch_query_params[String(k)] = parsed[k]
44: 
45: 
46: static func parse_query_string(query: String) -> Dictionary:
47: 	var out: Dictionary = {}
48: 	var cleaned: String = query.strip_edges()
49: 	if cleaned.begins_with("?"):
50: 		cleaned = cleaned.substr(1)
51: 	if cleaned.is_empty():
52: 		return out
53: 	var parts: PackedStringArray = cleaned.split("&", false)
54: 	for seg: String in parts:
55: 		var eq_idx: int = seg.find("=")
56: 		if eq_idx < 0:
57: 			var solo_key: String = seg.uri_decode().strip_edges()
58: 			if not solo_key.is_empty():
59: 				out[solo_key] = ""
60: 			continue
61: 		var key: String = seg.left(eq_idx).uri_decode().strip_edges()
62: 		var val: String = seg.substr(eq_idx + 1).uri_decode().strip_edges()
63: 		if not key.is_empty():
64: 			out[key] = val
65: 	return out
66: 
67: 
68: func get_query_param(key: String, default_val: String = "") -> String:
69: 	return String(launch_query_params.get(key, default_val))
70: 
71: 
72: func build_shareable_invite_url(signaling_ws_url: String, room_code: String) -> String:
73: 	var base_url: String = "https://theinkspots.github.io/valheim-web-open-world-rpg-godot/"
74: 	if OS.has_feature("web"):
75: 		var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
76: 		if window != null and window.location != null:
77: 			var origin_val: Variant = window.location.origin
78: 			var path_val: Variant = window.location.pathname
79: 			if origin_val is String and path_val is String:
80: 				base_url = String(origin_val) + String(path_val)
81: 	var clean_ws: String = signaling_ws_url.strip_edges()
82: 	if clean_ws.is_empty():
83: 		return base_url
84: 	var clean_room: String = room_code.strip_edges().to_upper()
85: 	if clean_room.is_empty():
86: 		return "%s?ws=%s" % [base_url, clean_ws.uri_encode()]
87: 	return "%s?ws=%s&room=%s" % [base_url, clean_ws.uri_encode(), clean_room.uri_encode()]
88: 
89: 
90: func copy_to_clipboard(text: String) -> void:
91: 	DisplayServer.clipboard_set(text)
92: 	if OS.has_feature("web"):
93: 		var nav: JavaScriptObject = JavaScriptBridge.get_interface("navigator")
94: 		if nav != null and nav.clipboard != null:
95: 			nav.clipboard.writeText(text)
96: 
97: 
98: func request_pointer_lock() -> void:
99: 	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
100: 	is_pointer_locked = true
101: 	pointer_lock_changed.emit(true)
102: 
103: 
104: func release_pointer_lock() -> void:
105: 	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
106: 	is_pointer_locked = false
107: 	pointer_lock_changed.emit(false)
108: 
109: 
110: func _notification(what: int) -> void:
111: 	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
112: 		if is_pointer_locked:
113: 			is_pointer_locked = false
114: 			pointer_lock_changed.emit(false)
115: 
116: 
117: func _setup_web_listeners() -> void:
118: 	var document: JavaScriptObject = JavaScriptBridge.get_interface("document")
119: 	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
120: 	if document == null or window == null:
121: 		return
122: 
123: 	_visibility_cb = JavaScriptBridge.create_callback(_on_web_visibility_change)
124: 	document.addEventListener("visibilitychange", _visibility_cb)
125: 
126: 	_beforeunload_cb = JavaScriptBridge.create_callback(_on_web_beforeunload)
127: 	window.addEventListener("beforeunload", _beforeunload_cb)
128: 
129: 	_contextmenu_cb = JavaScriptBridge.create_callback(_on_web_contextmenu)
130: 	document.addEventListener("contextmenu", _contextmenu_cb)
131: 
132: 	if JavaScriptBridge.has_signal(&"pwa_update_available"):
133: 		JavaScriptBridge.pwa_update_available.connect(_on_pwa_update_available)
134: 
135: 
136: func _on_web_visibility_change(_args: Array) -> void:
137: 	var document: JavaScriptObject = JavaScriptBridge.get_interface("document")
138: 	if document == null:
139: 		return
140: 	var hidden: bool = bool(document.hidden)
141: 	AudioServer.set_bus_mute(0, hidden)
142: 	browser_visibility_changed.emit(not hidden)
143: 
144: 
145: func _on_web_beforeunload(args: Array) -> void:
146: 	if SaveManager.has_unsaved_changes and args.size() > 0:
147: 		var ev: Variant = args[0]
148: 		if ev is JavaScriptObject:
149: 			ev.preventDefault()
150: 			ev.returnValue = ""
151: 
152: 
153: func _on_web_contextmenu(args: Array) -> void:
154: 	if args.size() > 0:
155: 		var ev: Variant = args[0]
156: 		if ev is JavaScriptObject:
157: 			ev.preventDefault()
158: 
159: 
160: func _on_pwa_update_available() -> void:
161: 	if JavaScriptBridge.pwa_needs_update():
162: 		JavaScriptBridge.pwa_update()

**Tool Call: File common/autoloads/event_bus.gd**
Status: Completed

Showing lines 1-25 of 25
1: extends Node
2: ## Global typed Signal Bus (Autoload) strictly limited to cross-system lifecycle & HUD events.
3: ## Follows "Signal Up, Call Down" — never passes freed Node references across boundaries.
4: 
5: signal game_started(world_seed: int, world_name: String)
6: signal player_vitals_changed(hp: float, max_hp: float, stamina: float, max_stamina: float, eitr: float, max_eitr: float)
7: signal player_foods_changed(food_slots: Array)
8: signal player_status_effects_changed(effects: Dictionary)
9: signal player_died(death_position: Vector3)
10: signal player_respawned(spawn_position: Vector3)
11: signal interaction_prompt_changed(prompt_text: String)
12: signal notification_posted(message: String, color: Color)
13: signal biome_changed(biome_id: int, biome_name: String)
14: signal boss_encounter_updated(boss_name: String, hp: float, max_hp: float, active: bool)
15: signal build_mode_changed(active: bool, piece_id: StringName, support_ratio: float, can_place: bool)
16: signal sailing_state_changed(active: bool, ship_name: String, throttle: int, wind_angle_deg: float, speed_knots: float)
17: signal forsaken_power_updated(power_id: StringName, active_remaining: float, cooldown_remaining: float)
18: signal pvp_toggled(enabled: bool)
19: signal crafting_station_interacted(station_id: StringName, station_name: String, station_node: Node, station_level: int)
20: signal chest_interacted(chest_piece: Node)
21: signal task_event_triggered(event_kind: StringName, target_id: StringName, amount: int)
22: signal gm_teleport_requested(target_pos: Vector3)
23: signal mount_state_changed(active: bool, mount_name: String, stamina: float, max_stamina: float)
24: signal blood_magic_xp_earned(owner_peer_id: int, xp_amount: float)
25: signal player_chill_changed(chill_value: float, stage: int)

**Tool Call: File features/ui/world_select_panel.gd**
Status: Completed

Showing lines 1-342 of 342
1: class_name WorldSelectPanel
2: extends PanelContainer
3: ## Tabbed World Manager & Launcher (Solo / Host P2P / Join P2P / Direct WS)
4: ## with seed dice, difficulty modifier chips, backup, and delete confirmation.
5: 
6: signal back_requested()
7: signal launch_solo_requested(world_name: String, seed_text: String, is_load: bool, modifiers: Dictionary)
8: signal host_p2p_requested(world_name: String, seed_text: String, tunnel_url: String, room_code: String, modifiers: Dictionary)
9: signal join_p2p_requested(tunnel_url: String, room_code: String)
10: signal host_ws_requested(world_name: String, seed_text: String, room_code: String, modifiers: Dictionary)
11: signal join_ws_requested(ws_url: String)
12: 
13: var _tabs: TabContainer = null
14: var _world_list: ItemList = null
15: var _cards: Array[Dictionary] = []
16: var _selected_world: String = ""
17: var _new_name_input: LineEdit = null
18: var _new_seed_input: LineEdit = null
19: var _mod_state: Dictionary = {}
20: var _delete_btn: Button = null
21: var _delete_confirm: bool = false
22: var _status_lbl: Label = null
23: 
24: var _host_url_input: LineEdit = null
25: var _host_room_input: LineEdit = null
26: var _join_url_input: LineEdit = null
27: var _join_room_input: LineEdit = null
28: var _ws_url_input: LineEdit = null
29: var _recent_list: ItemList = null
30: 
31: 
32: func _ready() -> void:
33: 	_mod_state = ProfileStore.default_world_modifiers()
34: 	_build_ui()
35: 	refresh_worlds()
36: 
37: 
38: func focus_default() -> void:
39: 	if _new_name_input != null:
40: 		_new_name_input.grab_focus()
41: 
42: 
43: func sync_network_defaults(tunnel_url: String, room_code: String) -> void:
44: 	if _host_url_input != null and not tunnel_url.is_empty():
45: 		_host_url_input.text = tunnel_url
46: 	if _join_url_input != null and not tunnel_url.is_empty():
47: 		_join_url_input.text = tunnel_url
48: 	if _host_room_input != null and not room_code.is_empty():
49: 		_host_room_input.text = room_code
50: 	if _join_room_input != null and not room_code.is_empty():
51: 		_join_room_input.text = room_code
52: 
53: 
54: func refresh_worlds() -> void:
55: 	_cards = ProfileStore.list_world_cards(SaveManager.list_saved_worlds())
56: 	_world_list.clear()
57: 	for card: Dictionary in _cards:
58: 		var kb: float = float(card.get("size_bytes", 0)) / 1024.0
59: 		_world_list.add_item("%s  |  Seed: %s  |  Day %d  |  Bosses %d/8  |  %.1f KB" % [
60: 			String(card.get("name", "Midgard")),
61: 			String(card.get("seed_text", "ODIN-742")),
62: 			int(card.get("day", 1)),
63: 			int(card.get("bosses_hung", 0)),
64: 			kb,
65: 		])
66: 	if not _cards.is_empty():
67: 		_world_list.select(0)
68: 		_selected_world = String(_cards[0].get("name", "Midgard"))
69: 	_refresh_recent_rooms()
70: 
71: 
72: func _refresh_recent_rooms() -> void:
73: 	if _recent_list == null:
74: 		return
75: 	_recent_list.clear()
76: 	for entry: Dictionary in ProfileStore.load_recent_rooms():
77: 		_recent_list.add_item("%s  (%s)" % [String(entry.get("room", "")), String(entry.get("url", ""))])
78: 
79: 
80: func _build_ui() -> void:
81: 	custom_minimum_size = Vector2(650, 0)
82: 	add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.90), Color(0.73, 0.55, 0.31, 0.95), 8, 16, 2))
83: 
84: 	var vb: VBoxContainer = VBoxContainer.new()
85: 	vb.add_theme_constant_override("separation", 8)
86: 	add_child(vb)
87: 
88: 	var hdr: HBoxContainer = HBoxContainer.new()
89: 	vb.add_child(hdr)
90: 	var title: Label = Label.new()
91: 	title.text = "REALMS & MULTIPLAYER"
92: 	title.add_theme_font_size_override("font_size", 20)
93: 	title.modulate = Color(0.93, 0.86, 0.72)
94: 	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
95: 	hdr.add_child(title)
96: 	var back_btn: Button = Button.new()
97: 	back_btn.text = "< Back"
98: 	back_btn.pressed.connect(func() -> void: back_requested.emit())
99: 	hdr.add_child(back_btn)
100: 
101: 	_tabs = TabContainer.new()
102: 	_tabs.custom_minimum_size = Vector2(0, 320)
103: 	vb.add_child(_tabs)
104: 
105: 	_tabs.add_child(_build_solo_tab())
106: 	_tabs.set_tab_title(0, "Solo")
107: 	_tabs.add_child(_build_host_tab())
108: 	_tabs.set_tab_title(1, "Host P2P")
109: 	_tabs.add_child(_build_join_tab())
110: 	_tabs.set_tab_title(2, "Join P2P")
111: 	_tabs.add_child(_build_ws_tab())
112: 	_tabs.set_tab_title(3, "Direct WS")
113: 
114: 	_status_lbl = Label.new()
115: 	_status_lbl.add_theme_font_size_override("font_size", 11)
116: 	_status_lbl.modulate = Color(0.84, 0.78, 0.66)
117: 	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
118: 	vb.add_child(_status_lbl)
119: 
120: 
121: func _build_solo_tab() -> VBoxContainer:
122: 	var tab: VBoxContainer = VBoxContainer.new()
123: 	tab.add_theme_constant_override("separation", 8)
124: 
125: 	var list_lbl: Label = Label.new()
126: 	list_lbl.text = "Saved Worlds (Seed + Delta Persistence)"
127: 	list_lbl.add_theme_font_size_override("font_size", 12)
128: 	list_lbl.modulate = Color(0.90, 0.82, 0.66)
129: 	tab.add_child(list_lbl)
130: 
131: 	_world_list = ItemList.new()
132: 	_world_list.custom_minimum_size = Vector2(0, 108)
133: 	_world_list.item_selected.connect(func(idx: int) -> void:
134: 		_delete_confirm = false
135: 		_delete_btn.text = "Delete"
136: 		if idx >= 0 and idx < _cards.size():
137: 			_selected_world = String(_cards[idx].get("name", ""))
138: 	)
139: 	tab.add_child(_world_list)
140: 
141: 	var w_btns: HBoxContainer = HBoxContainer.new()
142: 	w_btns.add_theme_constant_override("separation", 6)
143: 	tab.add_child(w_btns)
144: 	var load_btn: Button = Button.new()
145: 	load_btn.text = "Load Selected"
146: 	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
147: 	load_btn.pressed.connect(func() -> void:
148: 		if _selected_world.is_empty():
149: 			_status_lbl.text = "Select a saved world first."
150: 			return
151: 		var meta: Dictionary = ProfileStore.load_world_meta(_selected_world)
152: 		launch_solo_requested.emit(_selected_world, String(meta.get("seed_text", "ODIN-742")), true, meta.get("modifiers", ProfileStore.default_world_modifiers()))
153: 	)
154: 	w_btns.add_child(load_btn)
155: 	var bak_btn: Button = Button.new()
156: 	bak_btn.text = "Backup (.bak)"
157: 	bak_btn.pressed.connect(func() -> void:
158: 		if _selected_world.is_empty():
159: 			return
160: 		_status_lbl.text = "Backup saved." if ProfileStore.backup_world(_selected_world) else "No save file to back up yet."
161: 	)
162: 	w_btns.add_child(bak_btn)
163: 	_delete_btn = Button.new()
164: 	_delete_btn.text = "Delete"
165: 	_delete_btn.pressed.connect(_on_delete_world)
166: 	w_btns.add_child(_delete_btn)
167: 
168: 	tab.add_child(HSeparator.new())
169: 	var create_row: HBoxContainer = HBoxContainer.new()
170: 	create_row.add_theme_constant_override("separation", 8)
171: 	tab.add_child(create_row)
172: 	_new_name_input = LineEdit.new()
173: 	_new_name_input.text = "Midgard"
174: 	_new_name_input.placeholder_text = "New World Name"
175: 	_new_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
176: 	create_row.add_child(_new_name_input)
177: 	_new_seed_input = LineEdit.new()
178: 	_new_seed_input.text = "ODIN-742"
179: 	_new_seed_input.placeholder_text = "World Seed"
180: 	_new_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
181: 	create_row.add_child(_new_seed_input)
182: 	var dice_btn: Button = Button.new()
183: 	dice_btn.text = "Random Seed"
184: 	dice_btn.pressed.connect(func() -> void:
185: 		var pref: PackedStringArray = PackedStringArray(["ODIN", "FREYA", "THOR", "SKADI", "TYR", "VALK"])
186: 		_new_seed_input.text = "%s-%03d" % [pref[randi() % pref.size()], randi_range(100, 999)]
187: 	)
188: 	create_row.add_child(dice_btn)
189: 
190: 	# Difficulty modifier chips
191: 	var mods_row: HBoxContainer = HBoxContainer.new()
192: 	mods_row.add_theme_constant_override("separation", 6)
193: 	tab.add_child(mods_row)
194: 	_add_mod_chip(mods_row, "combat", "Combat", ["Casual", "Normal", "Hard"])
195: 	_add_mod_chip(mods_row, "death_penalty", "Death", ["Soft", "Normal", "Hardcore"])
196: 	_add_mod_chip(mods_row, "resource_rate", "Drops", ["1x", "1.5x", "2x"])
197: 	_add_mod_chip(mods_row, "portal_rules", "Portals", ["Normal", "All"])
198: 	_add_mod_chip(mods_row, "raids", "Raids", ["None", "Normal", "Frequent"])
199: 
200: 	var start_new_btn: Button = Button.new()
201: 	start_new_btn.text = "+ Create & Enter World"
202: 	start_new_btn.custom_minimum_size = Vector2(0, 34)
203: 	start_new_btn.modulate = Color(0.84, 0.96, 0.78)
204: 	start_new_btn.pressed.connect(func() -> void:
205: 		launch_solo_requested.emit(_new_name_input.text, _new_seed_input.text, false, _mod_state)
206: 	)
207: 	tab.add_child(start_new_btn)
208: 	return tab
209: 
210: 
211: func _add_mod_chip(row: HBoxContainer, key: String, label_prefix: String, values: Array) -> void:
212: 	var btn: Button = Button.new()
213: 	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
214: 	btn.add_theme_font_size_override("font_size", 11)
215: 	btn.text = "%s: %s" % [label_prefix, String(_mod_state.get(key, values[0]))]
216: 	btn.pressed.connect(func() -> void:
217: 		var cur: String = String(_mod_state.get(key, values[0]))
218: 		var next_i: int = (values.find(cur) + 1) % values.size()
219: 		_mod_state[key] = values[next_i]
220: 		btn.text = "%s: %s" % [label_prefix, String(values[next_i])]
221: 	)
222: 	row.add_child(btn)
223: 
224: 
225: func _build_host_tab() -> VBoxContainer:
226: 	var tab: VBoxContainer = VBoxContainer.new()
227: 	tab.add_theme_constant_override("separation", 8)
228: 	_host_url_input = LineEdit.new()
229: 	_host_url_input.placeholder_text = "https://your-tunnel.trycloudflare.com or wss://..."
230: 	tab.add_child(_labeled("Signaling Server URL", _host_url_input))
231: 	_host_room_input = LineEdit.new()
232: 	_host_room_input.text = NetworkManager.DEFAULT_ROOM_CODE
233: 	tab.add_child(_labeled("Room Code (1-10 Players)", _host_room_input))
234: 	var host_btn: Button = Button.new()
235: 	host_btn.text = "Host P2P Room"
236: 	host_btn.custom_minimum_size = Vector2(0, 36)
237: 	host_btn.modulate = Color(0.84, 0.96, 0.78)
238: 	host_btn.pressed.connect(func() -> void:
239: 		ProfileStore.save_recent_room(_host_room_input.text, _host_url_input.text)
240: 		host_p2p_requested.emit(_new_name_input.text, _new_seed_input.text, _host_url_input.text, _host_room_input.text, _mod_state)
241: 	)
242: 	tab.add_child(host_btn)
243: 	return tab
244: 
245: 
246: func _build_join_tab() -> VBoxContainer:
247: 	var tab: VBoxContainer = VBoxContainer.new()
248: 	tab.add_theme_constant_override("separation", 8)
249: 	_join_url_input = LineEdit.new()
250: 	_join_url_input.placeholder_text = "https://your-tunnel.trycloudflare.com or wss://..."
251: 	tab.add_child(_labeled("Signaling Server URL", _join_url_input))
252: 	_join_room_input = LineEdit.new()
253: 	_join_room_input.text = NetworkManager.DEFAULT_ROOM_CODE
254: 	tab.add_child(_labeled("Room Code", _join_room_input))
255: 	var join_btn: Button = Button.new()
256: 	join_btn.text = "Join P2P Room"
257: 	join_btn.custom_minimum_size = Vector2(0, 36)
258: 	join_btn.pressed.connect(func() -> void:
259: 		var code: String = _join_room_input.text.strip_edges().to_upper()
260: 		if code.length() < 2:
261: 			_status_lbl.text = "Enter a valid room code first."
262: 			return
263: 		ProfileStore.save_recent_room(code, _join_url_input.text)
264: 		join_p2p_requested.emit(_join_url_input.text, code)
265: 	)
266: 	tab.add_child(join_btn)
267: 	var rec_lbl: Label = Label.new()
268: 	rec_lbl.text = "Recent Rooms"
269: 	rec_lbl.add_theme_font_size_override("font_size", 11)
270: 	rec_lbl.modulate = Color(0.88, 0.80, 0.64)
271: 	tab.add_child(rec_lbl)
272: 	_recent_list = ItemList.new()
273: 	_recent_list.custom_minimum_size = Vector2(0, 96)
274: 	_recent_list.item_selected.connect(func(idx: int) -> void:
275: 		var recs: Array[Dictionary] = ProfileStore.load_recent_rooms()
276: 		if idx >= 0 and idx < recs.size():
277: 			_join_room_input.text = String(recs[idx].get("room", ""))
278: 			_join_url_input.text = String(recs[idx].get("url", ""))
279: 	)
280: 	tab.add_child(_recent_list)
281: 	return tab
282: 
283: 
284: func _build_ws_tab() -> VBoxContainer:
285: 	var tab: VBoxContainer = VBoxContainer.new()
286: 	tab.add_theme_constant_override("separation", 8)
287: 	_ws_url_input = LineEdit.new()
288: 	_ws_url_input.text = "ws://127.0.0.1:8765"
289: 	tab.add_child(_labeled("Direct WebSocket Server (LAN / Dedicated)", _ws_url_input))
290: 	var row: HBoxContainer = HBoxContainer.new()
291: 	row.add_theme_constant_override("separation", 8)
292: 	tab.add_child(row)
293: 	var jbtn: Button = Button.new()
294: 	jbtn.text = "Join WS"
295: 	jbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
296: 	jbtn.pressed.connect(func() -> void: join_ws_requested.emit(_ws_url_input.text))
297: 	row.add_child(jbtn)
298: 	var hbtn: Button = Button.new()
299: 	hbtn.text = "Host WS"
300: 	hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
301: 	hbtn.pressed.connect(func() -> void:
302: 		host_ws_requested.emit(_new_name_input.text, _new_seed_input.text, _host_room_input.text, _mod_state)
303: 	)
304: 	row.add_child(hbtn)
305: 	return tab
306: 
307: 
308: func _labeled(txt: String, ctrl: Control) -> VBoxContainer:
309: 	var box: VBoxContainer = VBoxContainer.new()
310: 	box.add_theme_constant_override("separation", 2)
311: 	var lbl: Label = Label.new()
312: 	lbl.text = txt
313: 	lbl.add_theme_font_size_override("font_size", 11)
314: 	lbl.modulate = Color(0.88, 0.80, 0.64)
315: 	box.add_child(lbl)
316: 	box.add_child(ctrl)
317: 	return box
318: 
319: 
320: func _on_delete_world() -> void:
321: 	if _selected_world.is_empty():
322: 		return
323: 	if not _delete_confirm:
324: 		_delete_confirm = true
325: 		_delete_btn.text = "Confirm?"
326: 		_status_lbl.text = "Click Confirm? to permanently delete '%s'." % _selected_world
327: 		return
328: 	ProfileStore.delete_world(_selected_world)
329: 	_delete_confirm = false
330: 	_delete_btn.text = "Delete"
331: 	_status_lbl.text = "Deleted '%s'." % _selected_world
332: 	refresh_worlds()
333: 
334: 
335: func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
336: 	var sb: StyleBoxFlat = StyleBoxFlat.new()
337: 	sb.bg_color = bg_col
338: 	sb.border_color = border_col
339: 	sb.set_border_width_all(border_w)
340: 	sb.set_corner_radius_all(radius)
341: 	sb.set_content_margin_all(pad)
342: 	return sb

**Tool Call: File features/ui/settings_panel.gd**
Status: Completed

Showing lines 1-338 of 338
1: class_name SettingsPanel
2: extends PanelContainer
3: ## Tabbed Settings Drawer (Graphics / Audio / Controls / Gameplay) persisted via ConfigFile.
4: ## Includes duplicate-key conflict detection and Apply / Revert (10 s) guard on display changes.
5: 
6: signal back_requested()
7: signal settings_applied(cfg_data: Dictionary)
8: 
9: const REBIND_ACTIONS: Array[Array] = [
10: 	["move_forward", "Move Forward"],
11: 	["move_back", "Move Back"],
12: 	["move_left", "Move Left"],
13: 	["move_right", "Move Right"],
14: 	["jump", "Jump"],
15: 	["sprint", "Sprint"],
16: 	["sneak", "Sneak / Crouch"],
17: 	["interact", "Interact"],
18: 	["forsaken_power", "Forsaken Power"],
19: 	["toggle_map", "World Map"],
20: 	["toggle_inventory", "Inventory"],
21: ]
22: 
23: var _draft: Dictionary = {}
24: var _snapshot: Dictionary = {}
25: var _capturing_action: String = ""
26: var _bind_buttons: Dictionary = {}
27: var _status_lbl: Label = null
28: var _revert_btn: Button = null
29: var _apply_btn: Button = null
30: var _revert_timer: float = 0.0
31: var _revert_active: bool = false
32: 
33: 
34: func _ready() -> void:
35: 	_snapshot = ProfileStore.load_settings()
36: 	_draft = _snapshot.duplicate(true)
37: 	_build_ui()
38: 
39: 
40: func _process(delta: float) -> void:
41: 	if not _revert_active:
42: 		return
43: 	_revert_timer -= delta
44: 	if _revert_timer <= 0.0:
45: 		_on_revert()
46: 	elif _revert_btn != null:
47: 		_revert_btn.text = "Revert (%ds)" % ceili(_revert_timer)
48: 
49: 
50: func _input(event: InputEvent) -> void:
51: 	if _capturing_action.is_empty():
52: 		return
53: 	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
54: 		var kc: Key = (event as InputEventKey).physical_keycode
55: 		if kc == KEY_ESCAPE:
56: 			_capturing_action = ""
57: 			_refresh_bind_labels()
58: 			_status_lbl.text = "Rebind cancelled."
59: 			get_viewport().set_input_as_handled()
60: 			return
61: 		var conflict: String = _find_key_conflict(_capturing_action, int(kc))
62: 		if not conflict.is_empty():
63: 			_status_lbl.text = "Conflict: key %s is already bound to %s." % [OS.get_keycode_string(kc), conflict]
64: 			_capturing_action = ""
65: 			_refresh_bind_labels()
66: 			get_viewport().set_input_as_handled()
67: 			return
68: 		var binds: Dictionary = _draft["controls"]["keybinds"]
69: 		binds[_capturing_action] = int(kc)
70: 		_status_lbl.text = "Bound %s to %s." % [_capturing_action, OS.get_keycode_string(kc)]
71: 		_capturing_action = ""
72: 		_refresh_bind_labels()
73: 		get_viewport().set_input_as_handled()
74: 
75: 
76: func focus_default() -> void:
77: 	if _apply_btn != null:
78: 		_apply_btn.grab_focus()
79: 
80: 
81: func _build_ui() -> void:
82: 	custom_minimum_size = Vector2(560, 0)
83: 	add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.90), Color(0.73, 0.55, 0.31, 0.95), 8, 16, 2))
84: 
85: 	var vb: VBoxContainer = VBoxContainer.new()
86: 	vb.add_theme_constant_override("separation", 8)
87: 	add_child(vb)
88: 
89: 	var hdr: HBoxContainer = HBoxContainer.new()
90: 	vb.add_child(hdr)
91: 	var title: Label = Label.new()
92: 	title.text = "SETTINGS"
93: 	title.add_theme_font_size_override("font_size", 20)
94: 	title.modulate = Color(0.93, 0.86, 0.72)
95: 	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
96: 	hdr.add_child(title)
97: 	var back_btn: Button = Button.new()
98: 	back_btn.text = "< Back"
99: 	back_btn.pressed.connect(func() -> void: back_requested.emit())
100: 	hdr.add_child(back_btn)
101: 
102: 	var tabs: TabContainer = TabContainer.new()
103: 	tabs.custom_minimum_size = Vector2(0, 290)
104: 	vb.add_child(tabs)
105: 
106: 	tabs.add_child(_build_graphics_tab())
107: 	tabs.set_tab_title(0, "Graphics")
108: 	tabs.add_child(_build_audio_tab())
109: 	tabs.set_tab_title(1, "Audio")
110: 	tabs.add_child(_build_controls_tab())
111: 	tabs.set_tab_title(2, "Controls")
112: 	tabs.add_child(_build_gameplay_tab())
113: 	tabs.set_tab_title(3, "Gameplay")
114: 
115: 	var foot: HBoxContainer = HBoxContainer.new()
116: 	foot.add_theme_constant_override("separation", 8)
117: 	vb.add_child(foot)
118: 	_revert_btn = Button.new()
119: 	_revert_btn.text = "Revert"
120: 	_revert_btn.pressed.connect(_on_revert)
121: 	foot.add_child(_revert_btn)
122: 	_apply_btn = Button.new()
123: 	_apply_btn.text = "Apply & Save"
124: 	_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
125: 	_apply_btn.modulate = Color(0.84, 0.96, 0.78)
126: 	_apply_btn.pressed.connect(_on_apply)
127: 	foot.add_child(_apply_btn)
128: 
129: 	_status_lbl = Label.new()
130: 	_status_lbl.add_theme_font_size_override("font_size", 11)
131: 	_status_lbl.modulate = Color(0.86, 0.80, 0.68)
132: 	vb.add_child(_status_lbl)
133: 
134: 
135: func _build_graphics_tab() -> VBoxContainer:
136: 	var t: VBoxContainer = VBoxContainer.new()
137: 	t.add_theme_constant_override("separation", 10)
138: 	var gfx: Dictionary = _draft["graphics"]
139: 	var preset_btn: Button = Button.new()
140: 	preset_btn.text = "Preset: %s" % String(gfx.get("preset", "Medium"))
141: 	preset_btn.pressed.connect(func() -> void:
142: 		var opts: PackedStringArray = PackedStringArray(["Low", "Medium", "High"])
143: 		var ni: int = (opts.find(String(gfx.get("preset", "Medium"))) + 1) % opts.size()
144: 		gfx["preset"] = opts[ni]
145: 		preset_btn.text = "Preset: %s" % opts[ni]
146: 	)
147: 	t.add_child(preset_btn)
148: 	t.add_child(_make_slider_row("Render Scale", 0.5, 1.0, 0.05, float(gfx.get("render_scale", 1.0)), func(v: float) -> void: gfx["render_scale"] = v))
149: 	t.add_child(_make_slider_row("Draw Distance", 0.6, 1.4, 0.1, float(gfx.get("draw_distance", 1.0)), func(v: float) -> void: gfx["draw_distance"] = v))
150: 	var sh_chk: CheckButton = CheckButton.new()
151: 	sh_chk.text = "Sun Shadows (2-split WebGL)"
152: 	sh_chk.button_pressed = bool(gfx.get("shadows", true))
153: 	sh_chk.toggled.connect(func(on: bool) -> void: gfx["shadows"] = on)
154: 	t.add_child(sh_chk)
155: 	var fog_chk: CheckButton = CheckButton.new()
156: 	fog_chk.text = "Atmospheric Fog"
157: 	fog_chk.button_pressed = bool(gfx.get("fog_enabled", true))
158: 	fog_chk.toggled.connect(func(on: bool) -> void: gfx["fog_enabled"] = on)
159: 	t.add_child(fog_chk)
160: 	var fps_btn: Button = Button.new()
161: 	fps_btn.text = "FPS Cap: %s" % ("Unlimited" if int(gfx.get("fps_cap", 60)) == 0 else str(int(gfx.get("fps_cap", 60))))
162: 	fps_btn.pressed.connect(func() -> void:
163: 		var caps: Array[int] = [30, 60, 0]
164: 		var ni: int = (caps.find(int(gfx.get("fps_cap", 60))) + 1) % caps.size()
165: 		gfx["fps_cap"] = caps[ni]
166: 		fps_btn.text = "FPS Cap: %s" % ("Unlimited" if caps[ni] == 0 else str(caps[ni]))
167: 	)
168: 	t.add_child(fps_btn)
169: 	return t
170: 
171: 
172: func _build_audio_tab() -> VBoxContainer:
173: 	var t: VBoxContainer = VBoxContainer.new()
174: 	t.add_theme_constant_override("separation", 10)
175: 	var aud: Dictionary = _draft["audio"]
176: 	t.add_child(_make_slider_row("Master", 0.0, 1.0, 0.05, float(aud.get("master", 0.85)), func(v: float) -> void: aud["master"] = v))
177: 	t.add_child(_make_slider_row("Music", 0.0, 1.0, 0.05, float(aud.get("music", 0.65)), func(v: float) -> void: aud["music"] = v))
178: 	t.add_child(_make_slider_row("SFX", 0.0, 1.0, 0.05, float(aud.get("sfx", 0.85)), func(v: float) -> void: aud["sfx"] = v))
179: 	t.add_child(_make_slider_row("Ambient", 0.0, 1.0, 0.05, float(aud.get("ambient", 0.70)), func(v: float) -> void: aud["ambient"] = v))
180: 	return t
181: 
182: 
183: func _build_controls_tab() -> ScrollContainer:
184: 	var sc: ScrollContainer = ScrollContainer.new()
185: 	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
186: 	var t: VBoxContainer = VBoxContainer.new()
187: 	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
188: 	t.add_theme_constant_override("separation", 6)
189: 	sc.add_child(t)
190: 	var ctl: Dictionary = _draft["controls"]
191: 	t.add_child(_make_slider_row("Mouse Sens", 0.2, 2.5, 0.1, float(ctl.get("mouse_sens", 1.0)), func(v: float) -> void: ctl["mouse_sens"] = v))
192: 	var inv_chk: CheckButton = CheckButton.new()
193: 	inv_chk.text = "Invert Y Axis"
194: 	inv_chk.button_pressed = bool(ctl.get("invert_y", false))
195: 	inv_chk.toggled.connect(func(on: bool) -> void: ctl["invert_y"] = on)
196: 	t.add_child(inv_chk)
197: 	for pair: Array in REBIND_ACTIONS:
198: 		var act_id: String = String(pair[0])
199: 		var row: HBoxContainer = HBoxContainer.new()
200: 		var lbl: Label = Label.new()
201: 		lbl.text = String(pair[1])
202: 		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
203: 		row.add_child(lbl)
204: 		var btn: Button = Button.new()
205: 		btn.custom_minimum_size = Vector2(120, 26)
206: 		btn.pressed.connect(func() -> void:
207: 			_capturing_action = act_id
208: 			btn.text = "Press key..."
209: 			_status_lbl.text = "Press a key for %s (Esc cancels)." % String(pair[1])
210: 		)
211: 		row.add_child(btn)
212: 		_bind_buttons[act_id] = btn
213: 		t.add_child(row)
214: 	_refresh_bind_labels()
215: 	return sc
216: 
217: 
218: func _build_gameplay_tab() -> VBoxContainer:
219: 	var t: VBoxContainer = VBoxContainer.new()
220: 	t.add_theme_constant_override("separation", 10)
221: 	var gmp: Dictionary = _draft["gameplay"]
222: 	var task_chk: CheckButton = CheckButton.new()
223: 	task_chk.text = "Show Guided Task List"
224: 	task_chk.button_pressed = bool(gmp.get("show_tasks", true))
225: 	task_chk.toggled.connect(func(on: bool) -> void: gmp["show_tasks"] = on)
226: 	t.add_child(task_chk)
227: 	t.add_child(_make_slider_row("HUD Scale", 0.75, 1.25, 0.05, float(gmp.get("hud_scale", 1.0)), func(v: float) -> void: gmp["hud_scale"] = v))
228: 	t.add_child(_make_slider_row("Camera Shake", 0.0, 1.5, 0.1, float(gmp.get("cam_shake", 1.0)), func(v: float) -> void: gmp["cam_shake"] = v))
229: 	return t
230: 
231: 
232: func _make_slider_row(lbl_txt: String, min_v: float, max_v: float, step_v: float, cur_v: float, on_change: Callable) -> HBoxContainer:
233: 	var row: HBoxContainer = HBoxContainer.new()
234: 	row.add_theme_constant_override("separation", 10)
235: 	var lbl: Label = Label.new()
236: 	lbl.text = lbl_txt
237: 	lbl.custom_minimum_size = Vector2(124, 0)
238: 	row.add_child(lbl)
239: 	var sl: HSlider = HSlider.new()
240: 	sl.min_value = min_v
241: 	sl.max_value = max_v
242: 	sl.step = step_v
243: 	sl.value = cur_v
244: 	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
245: 	var val_lbl: Label = Label.new()
246: 	val_lbl.custom_minimum_size = Vector2(46, 0)
247: 	val_lbl.text = "%.2f" % cur_v
248: 	sl.value_changed.connect(func(v: float) -> void:
249: 		val_lbl.text = "%.2f" % v
250: 		on_change.call(v)
251: 	)
252: 	row.add_child(sl)
253: 	row.add_child(val_lbl)
254: 	return row
255: 
256: 
257: func _refresh_bind_labels() -> void:
258: 	var binds: Dictionary = _draft["controls"]["keybinds"]
259: 	for pair: Array in REBIND_ACTIONS:
260: 		var act_id: String = String(pair[0])
261: 		var btn: Button = _bind_buttons.get(act_id, null) as Button
262: 		if btn == null:
263: 			continue
264: 		var kc: int = int(binds.get(act_id, 0))
265: 		if kc > 0:
266: 			btn.text = OS.get_keycode_string(kc as Key)
267: 		elif InputMap.has_action(StringName(act_id)):
268: 			var evs: Array[InputEvent] = InputMap.action_get_events(StringName(act_id))
269: 			if not evs.is_empty() and evs[0] is InputEventKey:
270: 				btn.text = OS.get_keycode_string((evs[0] as InputEventKey).physical_keycode)
271: 			else:
272: 				btn.text = "Unbound"
273: 		else:
274: 			btn.text = "Unbound"
275: 
276: 
277: func _find_key_conflict(target_act: String, keycode: int) -> String:
278: 	var binds: Dictionary = _draft["controls"]["keybinds"]
279: 	for pair: Array in REBIND_ACTIONS:
280: 		var act_id: String = String(pair[0])
281: 		if act_id == target_act:
282: 			continue
283: 		var kc: int = int(binds.get(act_id, 0))
284: 		if kc == 0 and InputMap.has_action(StringName(act_id)):
285: 			var evs: Array[InputEvent] = InputMap.action_get_events(StringName(act_id))
286: 			if not evs.is_empty() and evs[0] is InputEventKey:
287: 				kc = int((evs[0] as InputEventKey).physical_keycode)
288: 		if kc == keycode:
289: 			return String(pair[1])
290: 	return ""
291: 
292: 
293: func _on_apply() -> void:
294: 	if _revert_active:
295: 		_snapshot = _draft.duplicate(true)
296: 		_revert_active = false
297: 		_apply_btn.text = "Apply & Save"
298: 		_revert_btn.text = "Revert"
299: 		_status_lbl.text = "Display settings confirmed."
300: 		return
301: 	var prev_gfx: Dictionary = _snapshot.get("graphics", {})
302: 	var new_gfx: Dictionary = _draft.get("graphics", {})
303: 	var gfx_changed: bool = prev_gfx != new_gfx
304: 	ProfileStore.save_settings(_draft)
305: 	ProfileStore.apply_settings(_draft, get_tree())
306: 	settings_applied.emit(_draft)
307: 	if gfx_changed:
308: 		_revert_active = true
309: 		_revert_timer = 10.0
310: 		_apply_btn.text = "Keep Changes"
311: 		_status_lbl.text = "Applied! Click Keep Changes or wait 10s to revert display changes."
312: 	else:
313: 		_snapshot = _draft.duplicate(true)
314: 		_revert_active = false
315: 		_apply_btn.text = "Apply & Save"
316: 		_revert_btn.text = "Revert"
317: 		_status_lbl.text = "Settings saved."
318: 
319: 
320: func _on_revert() -> void:
321: 	_draft = _snapshot.duplicate(true)
322: 	ProfileStore.save_settings(_draft)
323: 	ProfileStore.apply_settings(_draft, get_tree())
324: 	_revert_active = false
325: 	_apply_btn.text = "Apply & Save"
326: 	_revert_btn.text = "Revert"
327: 	_refresh_bind_labels()
328: 	_status_lbl.text = "Reverted to previous settings."
329: 
330: 
331: func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
332: 	var sb: StyleBoxFlat = StyleBoxFlat.new()
333: 	sb.bg_color = bg_col
334: 	sb.border_color = border_col
335: 	sb.set_border_width_all(border_w)
336: 	sb.set_corner_radius_all(radius)
337: 	sb.set_content_margin_all(pad)
338: 	return sb

**Tool Call: File web/index.html**
Status: Completed

Showing lines 1-79 of 79
1: <!DOCTYPE html>
2: <html lang="en">
3: <head>
4: 	<meta charset="utf-8">
5: 	<meta name="viewport" content="width=device-width, initial-scale=1.0">
6: 	<title>Valheim: Web Edition</title>
7: 	<style>
8: 		html, body, #canvas {
9: 			margin: 0;
10: 			padding: 0;
11: 			width: 100%;
12: 			height: 100%;
13: 			overflow: hidden;
14: 			background: #0f151b;
15: 			font-family: system-ui, -apple-system, sans-serif;
16: 			color: #f0e6d2;
17: 		}
18: 		#canvas { display: block; }
19: 		#loading-screen {
20: 			position: fixed;
21: 			inset: 0;
22: 			display: flex;
23: 			flex-direction: column;
24: 			align-items: center;
25: 			justify-content: center;
26: 			background: radial-gradient(circle at center, #1c2833 0%, #0b1015 100%);
27: 			z-index: 10;
28: 		}
29: 		h1 { letter-spacing: 0.14em; color: #f5cc6b; margin-bottom: 12px; }
30: 		.progress-bar {
31: 			width: 340px;
32: 			height: 14px;
33: 			background: #1c242d;
34: 			border: 1px solid #4a5562;
35: 			border-radius: 4px;
36: 			overflow: hidden;
37: 		}
38: 		#progress {
39: 			width: 0%;
40: 			height: 100%;
41: 			background: linear-gradient(90deg, #b86e28, #f5cc6b);
42: 			transition: width 0.12s linear;
43: 		}
44: 		#status-text { margin-top: 10px; font-size: 13px; color: #b5c3d1; }
45: 	</style>
46: 	$GODOT_HEAD_INCLUDE
47: </head>
48: <body>
49: 	<canvas id="canvas"></canvas>
50: 	<div id="loading-screen">
51: 		<h1>VALHEIM: WEB EDITION</h1>
52: 		<div class="progress-bar"><div id="progress"></div></div>
53: 		<p id="status-text">Forging the Tenth World...</p>
54: 	</div>
55: 	<script src="$GODOT_URL"></script>
56: 	<script>
57: 		if ('serviceWorker' in navigator) {
58: 			navigator.serviceWorker.getRegistrations().then((regs) => {
59: 				for (const reg of regs) reg.unregister();
60: 			}).catch(() => {});
61: 		}
62: 		const GODOT_CONFIG = $GODOT_CONFIG;
63: 		const engine = new Engine(GODOT_CONFIG);
64: 		engine.startGame({
65: 			onProgress: function (current, total) {
66: 				if (total > 0) {
67: 					const pct = Math.floor((current / total) * 100);
68: 					document.getElementById('progress').style.width = pct + '%';
69: 					document.getElementById('status-text').innerText = `Loading Valheim WebGL 2.0 (${pct}%)`;
70: 				}
71: 			}
72: 		}).then(() => {
73: 			document.getElementById('loading-screen').style.display = 'none';
74: 		}).catch((err) => {
75: 			document.getElementById('status-text').innerText = 'Error: ' + err.message;
76: 		});
77: 	</script>
78: </body>
79: </html>

## Assistant

<thinking>
I'm moving on to the main menu script, the pause menu overlay, and the save flow in main game, checking how save_world is called and how Ctrl key input is handled. I'll also look at how the test runner is structured.


</thinking>

**Tool Call: File features/ui/main_menu.gd**
Status: Completed

Showing lines 1-617 of 617
1: extends Control
2: ## Upgraded V7 Starting Menu for Valheim: Web Edition.
3: ## - Live 3D Nordic shoreline campfire diorama (SubViewport w/ terrain & ocean shaders)
4: ## - Landing Overlay: Continue, Play Worlds, Characters, Settings, GM Test Map, Quit (hidden on web)
5: ## - Compact Quick Co-op WebRTC P2P panel kept visible on Landing (_tunnel_url_input, _room_code_input, _status_label)
6: ## - CharacterSelectPanel, WorldSelectPanel, SettingsPanel, and Web-safe async LoadingScreen.
7: 
8: var _backdrop_vp: SubViewport = null
9: var _backdrop: MainMenuBackdrop = null
10: var _landing_root: Control = null
11: var _char_panel: CharacterSelectPanel = null
12: var _world_panel: WorldSelectPanel = null
13: var _settings_panel: SettingsPanel = null
14: var _loading_screen: LoadingScreen = null
15: var _fade_rect: ColorRect = null
16: 
17: var _continue_btn: Button = null
18: var _play_btn: Button = null
19: var _chars_btn: Button = null
20: var _settings_btn: Button = null
21: var _gm_btn: Button = null
22: var _quit_btn: Button = null
23: var _mute_btn: Button = null
24: 
25: var _tunnel_url_input: LineEdit = null
26: var _room_code_input: LineEdit = null
27: var _status_label: Label = null
28: var _quick_p2p_btn: Button = null
29: var _host_p2p_btn: Button = null
30: var _join_p2p_btn: Button = null
31: var _cancel_p2p_btn: Button = null
32: var _test_tunnel_btn: Button = null
33: 
34: var _active_drawer: Control = null
35: var _active_world_name: String = "Midgard"
36: var _active_seed_text: String = "ODIN-742"
37: var _audio_unlocked: bool = false
38: var _is_muted: bool = false
39: var _is_transitioning: bool = false
40: var _settings_cache: Dictionary = {}
41: 
42: 
43: func _ready() -> void:
44: 	WebPlatformBridge.release_pointer_lock()
45: 	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
46: 	_settings_cache = ProfileStore.load_settings()
47: 	ProfileStore.apply_settings(_settings_cache, get_tree())
48: 	_is_muted = bool((_settings_cache.get("audio", {}) as Dictionary).get("muted", false))
49: 	_init_active_character()
50: 
51: 	_build_backdrop()
52: 	_build_ui_overlay()
53: 	_apply_launch_query_params()
54: 	_refresh_continue_state()
55: 	_wire_network_signals()
56: 	_show_drawer(null)
57: 	_fade_from_black(0.55)
58: 
59: 
60: func _exit_tree() -> void:
61: 	if NetworkManager.connection_status_changed.is_connected(_on_net_status):
62: 		NetworkManager.connection_status_changed.disconnect(_on_net_status)
63: 	if NetworkManager.signaling_room_ready.is_connected(_on_signaling_room_ready):
64: 		NetworkManager.signaling_room_ready.disconnect(_on_signaling_room_ready)
65: 	if NetworkManager.signaling_failed.is_connected(_on_signaling_failed):
66: 		NetworkManager.signaling_failed.disconnect(_on_signaling_failed)
67: 	if NetworkManager.tunnel_test_completed.is_connected(_on_tunnel_test_completed):
68: 		NetworkManager.tunnel_test_completed.disconnect(_on_tunnel_test_completed)
69: 
70: 
71: func _input(event: InputEvent) -> void:
72: 	if not _audio_unlocked and (event is InputEventMouseButton or event is InputEventKey):
73: 		_audio_unlocked = true
74: 		ProceduralAudio.unlock_audio()
75: 	if event is InputEventMouseMotion and _backdrop != null:
76: 		var vp_sz: Vector2 = get_viewport_rect().size
77: 		if vp_sz.x > 0.0 and vp_sz.y > 0.0:
78: 			_backdrop.set_mouse_offset(((event as InputEventMouseMotion).position / vp_sz - Vector2(0.5, 0.5)) * 2.0)
79: 	elif event.is_action_pressed(&"ui_cancel") and _active_drawer != null and not _is_transitioning:
80: 		_show_drawer(null)
81: 		get_viewport().set_input_as_handled()
82: 
83: 
84: func _init_active_character() -> void:
85: 	var chars: Array[Dictionary] = ProfileStore.list_characters()
86: 	var def_c: Dictionary = ProfileStore.make_default_character("Bjorn")
87: 	if chars.is_empty():
88: 		ProfileStore.save_character(def_c)
89: 		chars = ProfileStore.list_characters()
90: 	var last: Dictionary = ProfileStore.load_last_session()
91: 	var want_id: String = String(last.get("char_id", ""))
92: 	var picked: Dictionary = def_c if chars.is_empty() else chars[0]
93: 	for c: Dictionary in chars:
94: 		if not want_id.is_empty() and String(c.get("id", "")) == want_id:
95: 			picked = c
96: 			break
97: 	ProfileStore.active_character_id = String(picked.get("id", ""))
98: 	ProfileStore.active_character = picked
99: 	NetworkManager.local_player_name = String(picked.get("name", "Bjorn"))
100: 
101: 
102: func _build_backdrop() -> void:
103: 	var vpc: SubViewportContainer = SubViewportContainer.new()
104: 	vpc.name = "BackdropContainer"
105: 	vpc.set_anchors_preset(Control.PRESET_FULL_RECT)
106: 	vpc.stretch = true
107: 	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
108: 	add_child(vpc)
109: 
110: 	_backdrop_vp = SubViewport.new()
111: 	_backdrop_vp.name = "BackdropViewport"
112: 	_backdrop_vp.own_world_3d = true
113: 	_backdrop_vp.handle_input_locally = false
114: 	_backdrop_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
115: 	_backdrop_vp.size = Vector2i(1280, 720)
116: 	vpc.add_child(_backdrop_vp)
117: 
118: 	_backdrop = MainMenuBackdrop.new()
119: 	_backdrop.name = "MainMenuBackdrop"
120: 	_backdrop_vp.add_child(_backdrop)
121: 	_backdrop.call_deferred(&"apply_character_appearance", ProfileStore.active_character)
122: 
123: 
124: func _build_ui_overlay() -> void:
125: 	var overlay: Control = Control.new()
126: 	overlay.name = "MenuOverlay"
127: 	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
128: 	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
129: 	add_child(overlay)
130: 
131: 	# Soft atmospheric vignette for readability
132: 	var tint: ColorRect = ColorRect.new()
133: 	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
134: 	tint.color = Color(0.03, 0.05, 0.08, 0.24)
135: 	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
136: 	overlay.add_child(tint)
137: 
138: 	# Top-right Mute & Version bar
139: 	var top_bar: HBoxContainer = HBoxContainer.new()
140: 	top_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
141: 	top_bar.offset_left = -220
142: 	top_bar.offset_top = 14
143: 	top_bar.offset_right = -16
144: 	top_bar.offset_bottom = 44
145: 	top_bar.alignment = BoxContainer.ALIGNMENT_END
146: 	top_bar.add_theme_constant_override("separation", 8)
147: 	overlay.add_child(top_bar)
148: 
149: 	var ver_lbl: Label = Label.new()
150: 	ver_lbl.text = "v7.0 WebGL2"
151: 	ver_lbl.add_theme_font_size_override("font_size", 11)
152: 	ver_lbl.modulate = Color(0.82, 0.78, 0.68, 0.85)
153: 	top_bar.add_child(ver_lbl)
154: 
155: 	_mute_btn = Button.new()
156: 	_mute_btn.custom_minimum_size = Vector2(78, 28)
157: 	_mute_btn.text = "Audio: OFF" if _is_muted else "Audio: ON"
158: 	_mute_btn.pressed.connect(_on_toggle_mute)
159: 	top_bar.add_child(_mute_btn)
160: 
161: 	# Landing Overlay (Left-aligned compact stack + Bottom-right Quick Co-op P2P card)
162: 	_landing_root = Control.new()
163: 	_landing_root.set_anchors_preset(Control.PRESET_FULL_RECT)
164: 	_landing_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
165: 	overlay.add_child(_landing_root)
166: 
167: 	var left_panel: PanelContainer = PanelContainer.new()
168: 	left_panel.position = Vector2(36, 48)
169: 	left_panel.custom_minimum_size = Vector2(320, 0)
170: 	left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.10, 0.82), Color(0.73, 0.55, 0.31, 0.92), 8, 18, 2))
171: 	_landing_root.add_child(left_panel)
172: 
173: 	var lbox: VBoxContainer = VBoxContainer.new()
174: 	lbox.add_theme_constant_override("separation", 9)
175: 	left_panel.add_child(lbox)
176: 
177: 	var title: Label = Label.new()
178: 	title.text = "VALHEIM"
179: 	title.add_theme_font_size_override("font_size", 32)
180: 	title.modulate = Color(0.96, 0.81, 0.46)
181: 	lbox.add_child(title)
182: 
183: 	var subtitle: Label = Label.new()
184: 	subtitle.text = "WEB EDITION  |  NORSE SURVIVAL RPG"
185: 	subtitle.add_theme_font_size_override("font_size", 11)
186: 	subtitle.modulate = Color(0.84, 0.82, 0.75)
187: 	lbox.add_child(subtitle)
188: 
189: 	lbox.add_child(HSeparator.new())
190: 
191: 	_continue_btn = _make_nav_button("CONTINUE", Color(0.88, 0.96, 0.80))
192: 	_continue_btn.pressed.connect(_on_continue_pressed)
193: 	lbox.add_child(_continue_btn)
194: 
195: 	_play_btn = _make_nav_button("PLAY WORLDS", Color(0.95, 0.88, 0.72))
196: 	_play_btn.pressed.connect(func() -> void: _show_drawer(_world_panel))
197: 	lbox.add_child(_play_btn)
198: 
199: 	_chars_btn = _make_nav_button("CHARACTERS", Color(0.90, 0.88, 0.82))
200: 	_chars_btn.pressed.connect(func() -> void: _show_drawer(_char_panel))
201: 	lbox.add_child(_chars_btn)
202: 
203: 	_settings_btn = _make_nav_button("SETTINGS", Color(0.88, 0.88, 0.86))
204: 	_settings_btn.pressed.connect(func() -> void: _show_drawer(_settings_panel))
205: 	lbox.add_child(_settings_btn)
206: 
207: 	if OS.is_debug_build() or GameConfig.gm_console_enabled:
208: 		_gm_btn = _make_nav_button("GM TEST MAP", Color(0.98, 0.82, 0.46))
209: 		_gm_btn.pressed.connect(func() -> void:
210: 			ProceduralAudio.unlock_audio()
211: 			get_tree().change_scene_to_file("res://scenes/debug/gm_test_map.tscn")
212: 		)
213: 		lbox.add_child(_gm_btn)
214: 
215: 	_quit_btn = _make_nav_button("QUIT", Color(0.94, 0.72, 0.68))
216: 	_quit_btn.visible = not OS.has_feature("web")
217: 	_quit_btn.pressed.connect(func() -> void: get_tree().quit())
218: 	lbox.add_child(_quit_btn)
219: 
220: 	# Wire vertical keyboard/gamepad focus chain
221: 	var nav_list: Array[Button] = [_continue_btn, _play_btn, _chars_btn, _settings_btn]
222: 	if _gm_btn != null:
223: 		nav_list.append(_gm_btn)
224: 	if _quit_btn.visible:
225: 		nav_list.append(_quit_btn)
226: 	for i: int in range(nav_list.size()):
227: 		var b: Button = nav_list[i]
228: 		b.focus_neighbor_top = nav_list[(i - 1 + nav_list.size()) % nav_list.size()].get_path()
229: 		b.focus_neighbor_bottom = nav_list[(i + 1) % nav_list.size()].get_path()
230: 
231: 	# Quick Co-op WebRTC P2P Card (ALWAYS visible on Landing for direct URL/room joins)
232: 	var coop_card: PanelContainer = PanelContainer.new()
233: 	coop_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
234: 	coop_card.offset_left = -456
235: 	coop_card.offset_top = -198
236: 	coop_card.offset_right = -24
237: 	coop_card.offset_bottom = -20
238: 	coop_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.86), Color(0.73, 0.55, 0.31, 0.90), 8, 12, 2))
239: 	_landing_root.add_child(coop_card)
240: 
241: 	var cvb: VBoxContainer = VBoxContainer.new()
242: 	cvb.add_theme_constant_override("separation", 6)
243: 	coop_card.add_child(cvb)
244: 
245: 	var chdr: Label = Label.new()
246: 	chdr.text = "QUICK CO-OP  (WebRTC P2P / Tunnel)"
247: 	chdr.add_theme_font_size_override("font_size", 12)
248: 	chdr.modulate = Color(0.95, 0.82, 0.46)
249: 	cvb.add_child(chdr)
250: 
251: 	var url_row: HBoxContainer = HBoxContainer.new()
252: 	url_row.add_theme_constant_override("separation", 6)
253: 	cvb.add_child(url_row)
254: 	_tunnel_url_input = LineEdit.new()
255: 	_tunnel_url_input.placeholder_text = "https://tunnel.trycloudflare.com or wss://..."
256: 	_tunnel_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
257: 	url_row.add_child(_tunnel_url_input)
258: 	_test_tunnel_btn = Button.new()
259: 	_test_tunnel_btn.text = "Test"
260: 	_test_tunnel_btn.custom_minimum_size = Vector2(54, 0)
261: 	_test_tunnel_btn.pressed.connect(_on_test_tunnel)
262: 	url_row.add_child(_test_tunnel_btn)
263: 
264: 	var room_row: HBoxContainer = HBoxContainer.new()
265: 	room_row.add_theme_constant_override("separation", 6)
266: 	cvb.add_child(room_row)
267: 	_room_code_input = LineEdit.new()
268: 	_room_code_input.text = NetworkManager.DEFAULT_ROOM_CODE
269: 	_room_code_input.placeholder_text = "Room Code"
270: 	_room_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
271: 	room_row.add_child(_room_code_input)
272: 	var rnd_btn: Button = Button.new()
273: 	rnd_btn.text = "Rnd"
274: 	rnd_btn.custom_minimum_size = Vector2(48, 0)
275: 	rnd_btn.pressed.connect(func() -> void:
276: 		var pref: PackedStringArray = PackedStringArray(["ODIN", "THOR", "FREYA", "VALK", "TYR"])
277: 		_room_code_input.text = "%s-%03d" % [pref[randi() % pref.size()], randi_range(100, 999)]
278: 	)
279: 	room_row.add_child(rnd_btn)
280: 
281: 	var act_row: HBoxContainer = HBoxContainer.new()
282: 	act_row.add_theme_constant_override("separation", 6)
283: 	cvb.add_child(act_row)
284: 	_quick_p2p_btn = Button.new()
285: 	_quick_p2p_btn.text = "Quick Co-op"
286: 	_quick_p2p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
287: 	_quick_p2p_btn.pressed.connect(_on_quick_coop_webrtc)
288: 	act_row.add_child(_quick_p2p_btn)
289: 	_host_p2p_btn = Button.new()
290: 	_host_p2p_btn.text = "Host"
291: 	_host_p2p_btn.pressed.connect(_on_host_quick)
292: 	act_row.add_child(_host_p2p_btn)
293: 	_join_p2p_btn = Button.new()
294: 	_join_p2p_btn.text = "Join"
295: 	_join_p2p_btn.pressed.connect(_on_join_quick)
296: 	act_row.add_child(_join_p2p_btn)
297: 	_cancel_p2p_btn = Button.new()
298: 	_cancel_p2p_btn.text = "Cancel"
299: 	_cancel_p2p_btn.visible = false
300: 	_cancel_p2p_btn.pressed.connect(_on_cancel_p2p)
301: 	act_row.add_child(_cancel_p2p_btn)
302: 
303: 	_status_label = Label.new()
304: 	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
305: 	_status_label.add_theme_font_size_override("font_size", 11)
306: 	_status_label.modulate = Color(0.76, 0.90, 0.78)
307: 	_status_label.text = "Ready. Choose a Viking, Realm, or WebRTC co-op room."
308: 	cvb.add_child(_status_label)
309: 
310: 	# Sub-panel Drawers (positioned cleanly inside 1280x720)
311: 	_char_panel = CharacterSelectPanel.new()
312: 	_char_panel.position = Vector2(36, 48)
313: 	_char_panel.visible = false
314: 	_char_panel.back_requested.connect(func() -> void: _show_drawer(null))
315: 	_char_panel.character_preview_changed.connect(func(cd: Dictionary) -> void:
316: 		if _backdrop != null:
317: 			_backdrop.apply_character_appearance(cd)
318: 	)
319: 	_char_panel.character_selected.connect(func(cd: Dictionary) -> void:
320: 		NetworkManager.local_player_name = String(cd.get("name", "Bjorn"))
321: 		_refresh_continue_state()
322: 		_status_label.text = "Active Viking: %s" % NetworkManager.local_player_name
323: 	)
324: 	overlay.add_child(_char_panel)
325: 
326: 	_world_panel = WorldSelectPanel.new()
327: 	_world_panel.position = Vector2(36, 48)
328: 	_world_panel.visible = false
329: 	_world_panel.back_requested.connect(func() -> void: _show_drawer(null))
330: 	_world_panel.launch_solo_requested.connect(_on_launch_solo)
331: 	_world_panel.host_p2p_requested.connect(_on_host_p2p_panel)
332: 	_world_panel.join_p2p_requested.connect(_on_join_p2p_panel)
333: 	_world_panel.host_ws_requested.connect(_on_host_ws_panel)
334: 	_world_panel.join_ws_requested.connect(_on_join_ws_panel)
335: 	overlay.add_child(_world_panel)
336: 
337: 	_settings_panel = SettingsPanel.new()
338: 	_settings_panel.position = Vector2(36, 48)
339: 	_settings_panel.visible = false
340: 	_settings_panel.back_requested.connect(func() -> void: _show_drawer(null))
341: 	_settings_panel.settings_applied.connect(func(cfg: Dictionary) -> void:
342: 		_settings_cache = cfg
343: 		_is_muted = bool((cfg.get("audio", {}) as Dictionary).get("muted", false))
344: 		_mute_btn.text = "Audio: OFF" if _is_muted else "Audio: ON"
345: 	)
346: 	overlay.add_child(_settings_panel)
347: 
348: 	_loading_screen = LoadingScreen.new()
349: 	_loading_screen.load_failed.connect(func(reason: String) -> void:
350: 		_is_transitioning = false
351: 		_fade_rect.visible = false
352: 		_status_label.modulate = Color(1.0, 0.44, 0.36)
353: 		_status_label.text = reason
354: 	)
355: 	overlay.add_child(_loading_screen)
356: 
357: 	_fade_rect = ColorRect.new()
358: 	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
359: 	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
360: 	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
361: 	_fade_rect.visible = false
362: 	overlay.add_child(_fade_rect)
363: 
364: 
365: func _show_drawer(target: Control) -> void:
366: 	_active_drawer = target
367: 	_landing_root.visible = (target == null)
368: 	for p: Control in [_char_panel, _world_panel, _settings_panel]:
369: 		if p == null:
370: 			continue
371: 		var is_target: bool = (p == target)
372: 		p.visible = is_target
373: 		if is_target:
374: 			p.modulate.a = 0.0
375: 			var tw: Tween = create_tween()
376: 			tw.tween_property(p, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
377: 			if p == _world_panel:
378: 				_world_panel.sync_network_defaults(_tunnel_url_input.text, _room_code_input.text)
379: 				_world_panel.refresh_worlds()
380: 				_world_panel.focus_default()
381: 			elif p == _char_panel:
382: 				_char_panel.refresh_list()
383: 				_char_panel.focus_default()
384: 			elif p == _settings_panel:
385: 				_settings_panel.focus_default()
386: 	if _backdrop != null:
387: 		_backdrop.set_focus_character(target == _char_panel)
388: 	if target == null:
389: 		if _continue_btn != null and not _continue_btn.disabled:
390: 			_continue_btn.grab_focus()
391: 		elif _play_btn != null:
392: 			_play_btn.grab_focus()
393: 
394: 
395: func _refresh_continue_state() -> void:
396: 	if _continue_btn == null:
397: 		return
398: 	var saved: PackedStringArray = SaveManager.list_saved_worlds()
399: 	var can_cont: bool = ProfileStore.has_valid_continue(saved)
400: 	_continue_btn.disabled = not can_cont
401: 	if can_cont:
402: 		var last: Dictionary = ProfileStore.load_last_session()
403: 		var wn: String = String(last.get("world_name", "Midgard"))
404: 		var meta: Dictionary = ProfileStore.load_world_meta(wn)
405: 		_continue_btn.text = "CONTINUE  (%s | D%d)" % [wn.left(12), int(meta.get("day", 1))]
406: 	else:
407: 		_continue_btn.text = "CONTINUE  (No Save)"
408: 
409: 
410: func _apply_launch_query_params() -> void:
411: 	var url_ws: String = WebPlatformBridge.get_query_param("ws", WebPlatformBridge.get_query_param("signal", ""))
412: 	var url_room: String = WebPlatformBridge.get_query_param("room", "")
413: 	var url_name: String = WebPlatformBridge.get_query_param("name", "")
414: 	if not url_name.is_empty():
415: 		NetworkManager.local_player_name = url_name.strip_edges().left(20)
416: 	if not url_room.is_empty():
417: 		_room_code_input.text = url_room.strip_edges().to_upper()
418: 	if not url_ws.is_empty():
419: 		_tunnel_url_input.text = url_ws
420: 		_status_label.text = "Tunnel URL loaded from ?ws= parameter. Ready to connect."
421: 	elif not NetworkManager.signaling_url.is_empty():
422: 		_tunnel_url_input.text = NetworkManager.signaling_url
423: 
424: 
425: func _wire_network_signals() -> void:
426: 	NetworkManager.connection_status_changed.connect(_on_net_status)
427: 	NetworkManager.signaling_room_ready.connect(_on_signaling_room_ready)
428: 	NetworkManager.signaling_failed.connect(_on_signaling_failed)
429: 	NetworkManager.tunnel_test_completed.connect(_on_tunnel_test_completed)
430: 
431: 
432: func _on_toggle_mute() -> void:
433: 	_is_muted = not _is_muted
434: 	var aud: Dictionary = _settings_cache.get("audio", {})
435: 	aud["muted"] = _is_muted
436: 	_settings_cache["audio"] = aud
437: 	ProfileStore.save_settings(_settings_cache)
438: 	ProfileStore.apply_settings(_settings_cache, get_tree())
439: 	_mute_btn.text = "Audio: OFF" if _is_muted else "Audio: ON"
440: 
441: 
442: func _on_continue_pressed() -> void:
443: 	var last: Dictionary = ProfileStore.load_last_session()
444: 	var wn: String = String(last.get("world_name", ""))
445: 	if wn.is_empty():
446: 		return
447: 	var meta: Dictionary = ProfileStore.load_world_meta(wn)
448: 	_on_launch_solo(wn, String(meta.get("seed_text", "ODIN-742")), true, meta.get("modifiers", ProfileStore.default_world_modifiers()))
449: 
450: 
451: func _on_launch_solo(wname: String, seed_txt: String, is_load: bool, modifiers: Dictionary) -> void:
452: 	ProceduralAudio.unlock_audio()
453: 	ProfileStore.active_world_modifiers = modifiers.duplicate(true)
454: 	NetworkManager.local_player_name = String(ProfileStore.active_character.get("name", "Bjorn"))
455: 	var w_seed: int = 0
456: 	if is_load and SaveManager.load_world(wname):
457: 		w_seed = SaveManager.active_world_seed
458: 	else:
459: 		w_seed = SaveManager.start_new_world(wname, seed_txt)
460: 		WorldClock.reset_clock(w_seed)
461: 		ProfileStore.save_world_meta(SaveManager.active_world_name, seed_txt, modifiers, WorldClock.day_number, 0)
462: 	ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
463: 	NetworkManager.start_single_player()
464: 	EventBus.game_started.emit(w_seed, SaveManager.active_world_name)
465: 	_begin_world_transition("res://scenes/main_game.tscn")
466: 
467: 
468: func _on_test_tunnel() -> void:
469: 	ProceduralAudio.unlock_audio()
470: 	_test_tunnel_btn.disabled = true
471: 	_status_label.modulate = Color(0.98, 0.84, 0.45)
472: 	_status_label.text = "Testing signaling tunnel /health..."
473: 	NetworkManager.test_signaling_tunnel(_tunnel_url_input.text)
474: 
475: 
476: func _on_tunnel_test_completed(ok: bool, message: String) -> void:
477: 	if _test_tunnel_btn != null:
478: 		_test_tunnel_btn.disabled = false
479: 	if _status_label != null:
480: 		_status_label.modulate = Color(0.60, 0.96, 0.68) if ok else Color(1.0, 0.45, 0.38)
481: 		_status_label.text = message
482: 
483: 
484: func _set_connecting_state(connecting: bool, status_text: String) -> void:
485: 	for b: Button in [_quick_p2p_btn, _host_p2p_btn, _join_p2p_btn]:
486: 		if b != null:
487: 			b.disabled = connecting
488: 	if _cancel_p2p_btn != null:
489: 		_cancel_p2p_btn.visible = connecting
490: 	if not status_text.is_empty() and _status_label != null:
491: 		_status_label.modulate = Color(0.98, 0.84, 0.45) if connecting else Color(0.76, 0.90, 0.78)
492: 		_status_label.text = status_text
493: 
494: 
495: func _on_cancel_p2p() -> void:
496: 	NetworkManager.disconnect_session()
497: 	_set_connecting_state(false, "Cancelled.")
498: 
499: 
500: func _on_quick_coop_webrtc() -> void:
501: 	ProceduralAudio.unlock_audio()
502: 	NetworkManager.local_player_name = String(ProfileStore.active_character.get("name", "Bjorn"))
503: 	if NetworkManager.quick_play_webrtc_room(_tunnel_url_input.text, _room_code_input.text) == OK:
504: 		_set_connecting_state(true, "Connecting to signaling (%s)..." % NetworkManager.signaling_url)
505: 
506: 
507: func _on_host_quick() -> void:
508: 	_on_host_p2p_panel(_active_world_name, _active_seed_text, _tunnel_url_input.text, _room_code_input.text, ProfileStore.default_world_modifiers())
509: 
510: 
511: func _on_join_quick() -> void:
512: 	_on_join_p2p_panel(_tunnel_url_input.text, _room_code_input.text)
513: 
514: 
515: func _on_host_p2p_panel(wname: String, seed_txt: String, tunnel_url: String, room_code: String, modifiers: Dictionary) -> void:
516: 	ProceduralAudio.unlock_audio()
517: 	_active_world_name = wname
518: 	_active_seed_text = seed_txt
519: 	_tunnel_url_input.text = tunnel_url
520: 	_room_code_input.text = room_code
521: 	ProfileStore.active_world_modifiers = modifiers.duplicate(true)
522: 	NetworkManager.local_player_name = String(ProfileStore.active_character.get("name", "Bjorn"))
523: 	if NetworkManager.host_webrtc_room(tunnel_url, room_code) == OK:
524: 		_set_connecting_state(true, "Hosting room '%s'..." % room_code)
525: 
526: 
527: func _on_join_p2p_panel(tunnel_url: String, room_code: String) -> void:
528: 	ProceduralAudio.unlock_audio()
529: 	_tunnel_url_input.text = tunnel_url
530: 	_room_code_input.text = room_code
531: 	NetworkManager.local_player_name = String(ProfileStore.active_character.get("name", "Bjorn"))
532: 	if NetworkManager.join_webrtc_room(tunnel_url, room_code) == OK:
533: 		_set_connecting_state(true, "Joining room '%s'..." % room_code)
534: 
535: 
536: func _on_signaling_room_ready(is_host: bool, _r_code: String, _r_id: String) -> void:
537: 	if is_host:
538: 		var w_seed: int = SaveManager.start_new_world(_active_world_name, _active_seed_text)
539: 		WorldClock.reset_clock(w_seed)
540: 		ProfileStore.save_world_meta(SaveManager.active_world_name, _active_seed_text, ProfileStore.active_world_modifiers, 1, 0)
541: 		ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
542: 	_begin_world_transition("res://scenes/main_game.tscn")
543: 
544: 
545: func _on_signaling_failed(reason: String) -> void:
546: 	_set_connecting_state(false, "")
547: 	_status_label.modulate = Color(1.0, 0.45, 0.38)
548: 	_status_label.text = reason
549: 
550: 
551: func _on_host_ws_panel(wname: String, seed_txt: String, room_code: String, modifiers: Dictionary) -> void:
552: 	ProceduralAudio.unlock_audio()
553: 	ProfileStore.active_world_modifiers = modifiers.duplicate(true)
554: 	NetworkManager.local_player_name = String(ProfileStore.active_character.get("name", "Bjorn"))
555: 	var w_seed: int = SaveManager.start_new_world(wname, seed_txt)
556: 	WorldClock.reset_clock(w_seed)
557: 	ProfileStore.save_world_meta(SaveManager.active_world_name, seed_txt, modifiers, 1, 0)
558: 	if NetworkManager.host_websocket_server(NetworkManager.DEFAULT_WS_PORT, room_code) == OK:
559: 		EventBus.game_started.emit(w_seed, SaveManager.active_world_name)
560: 		_begin_world_transition("res://scenes/main_game.tscn")
561: 
562: 
563: func _on_join_ws_panel(ws_url: String) -> void:
564: 	ProceduralAudio.unlock_audio()
565: 	NetworkManager.local_player_name = String(ProfileStore.active_character.get("name", "Bjorn"))
566: 	if NetworkManager.join_websocket_server(ws_url) == OK:
567: 		_begin_world_transition("res://scenes/main_game.tscn")
568: 
569: 
570: func _on_net_status(status_text: String, _connected: bool) -> void:
571: 	if _status_label != null:
572: 		_status_label.text = status_text
573: 
574: 
575: func _begin_world_transition(scene_path: String) -> void:
576: 	if _is_transitioning:
577: 		return
578: 	_is_transitioning = true
579: 	if _backdrop != null:
580: 		_backdrop.begin_push_in()
581: 	_fade_rect.visible = true
582: 	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
583: 	var tw: Tween = create_tween()
584: 	tw.tween_property(_fade_rect, "color:a", 1.0, 0.50).set_trans(Tween.TRANS_SINE)
585: 	tw.finished.connect(func() -> void:
586: 		_loading_screen.begin_async_load(scene_path)
587: 	)
588: 
589: 
590: func _fade_from_black(duration: float) -> void:
591: 	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
592: 	_fade_rect.visible = true
593: 	var tw: Tween = create_tween()
594: 	tw.tween_property(_fade_rect, "color:a", 0.0, duration)
595: 	tw.finished.connect(func() -> void:
596: 		_fade_rect.visible = false
597: 	)
598: 
599: 
600: func _make_nav_button(label_txt: String, col: Color) -> Button:
601: 	var b: Button = Button.new()
602: 	b.text = label_txt
603: 	b.custom_minimum_size = Vector2(0, 38)
604: 	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
605: 	b.add_theme_font_size_override("font_size", 14)
606: 	b.modulate = col
607: 	return b
608: 
609: 
610: func _make_panel_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
611: 	var sb: StyleBoxFlat = StyleBoxFlat.new()
612: 	sb.bg_color = bg_col
613: 	sb.border_color = border_col
614: 	sb.set_border_width_all(border_w)
615: 	sb.set_corner_radius_all(radius)
616: 	sb.set_content_margin_all(pad)
617: 	return sb

**Tool Call: File features/ui/pause_menu_overlay.gd**
Status: Completed

Showing lines 1-141 of 141
1: class_name PauseMenuOverlay
2: extends CanvasLayer
3: ## In-game Pause / Exit menu with embedded V7 SettingsPanel (shared by MainGame & GM Test Map).
4: 
5: signal resume_requested()
6: signal social_requested()
7: signal tasks_toggled()
8: signal save_requested()
9: signal exit_to_menu_requested()
10: signal quit_requested()
11: signal settings_changed(cfg_data: Dictionary)
12: 
13: var _main_card: PanelContainer = null
14: var _settings_panel: SettingsPanel = null
15: var _resume_btn: Button = null
16: 
17: 
18: func _ready() -> void:
19: 	layer = 20
20: 	visible = false
21: 	_build_ui()
22: 
23: 
24: func is_open() -> bool:
25: 	return visible
26: 
27: 
28: func is_settings_open() -> bool:
29: 	return visible and _settings_panel != null and _settings_panel.visible
30: 
31: 
32: func open_menu() -> void:
33: 	visible = true
34: 	if _main_card != null:
35: 		_main_card.visible = true
36: 	if _settings_panel != null:
37: 		_settings_panel.visible = false
38: 	if _resume_btn != null:
39: 		_resume_btn.grab_focus()
40: 
41: 
42: func close_menu() -> void:
43: 	if _settings_panel != null:
44: 		_settings_panel.visible = false
45: 	if _main_card != null:
46: 		_main_card.visible = true
47: 	visible = false
48: 
49: 
50: func open_settings() -> void:
51: 	visible = true
52: 	if _main_card != null:
53: 		_main_card.visible = false
54: 	if _settings_panel != null:
55: 		_settings_panel.visible = true
56: 		_settings_panel.focus_default()
57: 
58: 
59: func handle_escape() -> bool:
60: 	if is_settings_open():
61: 		if _settings_panel != null:
62: 			_settings_panel.visible = false
63: 		if _main_card != null:
64: 			_main_card.visible = true
65: 		if _resume_btn != null:
66: 			_resume_btn.grab_focus()
67: 		return true
68: 	close_menu()
69: 	return false
70: 
71: 
72: func _build_ui() -> void:
73: 	var bg: ColorRect = ColorRect.new()
74: 	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
75: 	bg.color = Color(0.03, 0.04, 0.06, 0.66)
76: 	bg.mouse_filter = Control.MOUSE_FILTER_STOP
77: 	add_child(bg)
78: 
79: 	var center: CenterContainer = CenterContainer.new()
80: 	center.set_anchors_preset(Control.PRESET_FULL_RECT)
81: 	bg.add_child(center)
82: 
83: 	_main_card = PanelContainer.new()
84: 	_main_card.custom_minimum_size = Vector2(360, 0)
85: 	_main_card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.94), Color(0.73, 0.55, 0.31, 0.95), 8, 18, 2))
86: 	center.add_child(_main_card)
87: 
88: 	var vbox: VBoxContainer = VBoxContainer.new()
89: 	vbox.add_theme_constant_override("separation", 9)
90: 	_main_card.add_child(vbox)
91: 
92: 	var title: Label = Label.new()
93: 	title.text = "PAUSED — MENU"
94: 	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
95: 	title.add_theme_font_size_override("font_size", 20)
96: 	title.modulate = Color(0.96, 0.81, 0.46)
97: 	vbox.add_child(title)
98: 
99: 	vbox.add_child(HSeparator.new())
100: 
101: 	_resume_btn = _make_btn("Resume Game", Color(0.86, 0.96, 0.80), func() -> void: resume_requested.emit())
102: 	vbox.add_child(_resume_btn)
103: 	vbox.add_child(_make_btn("Settings", Color(0.94, 0.88, 0.72), open_settings))
104: 	vbox.add_child(_make_btn("Online Players & Chat [O]", Color(0.88, 0.90, 0.94), func() -> void: social_requested.emit()))
105: 	vbox.add_child(_make_btn("Toggle Guided Tasks [J]", Color(0.88, 0.90, 0.94), func() -> void: tasks_toggled.emit()))
106: 	vbox.add_child(_make_btn("Save World Now", Color(0.84, 0.92, 0.82), func() -> void: save_requested.emit()))
107: 	vbox.add_child(_make_btn("Save & Exit to Main Menu", Color(0.96, 0.80, 0.58), func() -> void: exit_to_menu_requested.emit()))
108: 	var quit_btn: Button = _make_btn("Quit Game", Color(0.94, 0.70, 0.66), func() -> void: quit_requested.emit())
109: 	quit_btn.visible = not OS.has_feature("web")
110: 	vbox.add_child(quit_btn)
111: 
112: 	_settings_panel = SettingsPanel.new()
113: 	_settings_panel.visible = false
114: 	_settings_panel.back_requested.connect(func() -> void:
115: 		_settings_panel.visible = false
116: 		_main_card.visible = true
117: 		_resume_btn.grab_focus()
118: 	)
119: 	_settings_panel.settings_applied.connect(func(cfg: Dictionary) -> void:
120: 		settings_changed.emit(cfg)
121: 	)
122: 	center.add_child(_settings_panel)
123: 
124: 
125: func _make_btn(txt: String, col: Color, cb: Callable) -> Button:
126: 	var b: Button = Button.new()
127: 	b.text = txt
128: 	b.custom_minimum_size = Vector2(0, 36)
129: 	b.modulate = col
130: 	b.pressed.connect(cb)
131: 	return b
132: 
133: 
134: func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
135: 	var sb: StyleBoxFlat = StyleBoxFlat.new()
136: 	sb.bg_color = bg_col
137: 	sb.border_color = border_col
138: 	sb.set_border_width_all(border_w)
139: 	sb.set_corner_radius_all(radius)
140: 	sb.set_content_margin_all(pad)
141: 	return sb

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && grep -rn "save_world\|ctrl_pressed\|KEY_CTRL\|is_command_or_control\|export_vweb\|import_vweb\|save_world_meta\|KEY_W\b" --include=*.gd . | grep -v "^./tests" | head -50; sed -n 1,80p tests/test_runner.gd; grep -n "^func test_\|func _run\|_tests\b" tests/test_runner.gd | head -30; grep -n "^func test_" tests/test_runner.gd | wc -l**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 0.

Command output:
zsh:1: no matches found: --include=*.gd
extends Node
## Headless integration & unit test runner scene for Valheim Web Edition.
## Run with: Godot --headless --path . res://tests/test_runner.tscn

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	print("=== Valheim Web Edition — Automated Verification Suite ===")
	call_deferred(&"_run_all_tests")


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)
		print("[FAIL] %s" % label)


func _run_all_tests() -> void:
	_test_item_database()
	_test_world_generation_and_biomes()
	_test_survival_food_and_skills()
	_test_combat_weakness_and_parry()
	_test_building_structural_integrity()
	_test_sailing_wind_physics()
	_test_save_manager_delta_persistence()
	_test_webrtc_url_and_query_params()
	await _test_scene_instantiation()
	await _test_v2_features_and_gm_map()
	await _test_v3_ranch_blood_magic_and_rigs()
	await _test_v4_fixes()
	await _test_v5_features()
	await _test_v6_flora_shaders_and_tasks()
	await _test_v7_features()

	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_item_database() -> void:
	_assert(ItemDatabase != null, "Autoload ItemDatabase is loaded")
	_assert(SaveManager != null, "Autoload SaveManager is loaded")
	_assert(ItemDatabase.boss_order.size() == 8, "All 8 Forsaken Bosses are registered")
	_assert(ItemDatabase.get_item(&"stone_axe") != null, "Stone Axe item exists")
	_assert(ItemDatabase.get_item(&"seeker_aspic").food_eitr > 0.0, "Mistlands Eitr food grants Eitr")
	_assert(ItemDatabase.get_item(&"copper_ore").is_metal_ore, "Copper Ore flagged non-teleportable")
	_assert(ItemDatabase.get_build_piece(&"ship_drakkar") != null, "Drakkar build piece registered")


func _test_world_generation_and_biomes() -> void:
	var seed_a: int = SaveManager.hash_seed_string("ODIN-742")
	var gen_a: WorldSeedGenerator = WorldSeedGenerator.new(seed_a)
	var gen_b: WorldSeedGenerator = WorldSeedGenerator.new(seed_a)
	_assert(is_equal_approx(gen_a.get_height(128.0, -64.0), gen_b.get_height(128.0, -64.0)), "Deterministic FastNoiseLite terrain height")
	_assert(gen_a.get_biome(0.0, 0.0) == WorldSeedGenerator.Biome.MEADOWS, "World origin (0,0) always spawns Meadows")
	_assert(gen_a.get_height(9900.0, 0.0) < -30.0, "10km disc outer rim drops into endless waterfall edge")
	_assert(gen_a.get_biome(0.0, -6000.0) == WorldSeedGenerator.Biome.DEEP_NORTH or gen_a.get_biome(0.0, -6000.0) == WorldSeedGenerator.Biome.OCEAN, "Northern polar cap generates Deep North / Ocean")
	_assert(gen_a.get_biome(0.0, 6000.0) == WorldSeedGenerator.Biome.ASHLANDS or gen_a.get_biome(0.0, 6000.0) == WorldSeedGenerator.Biome.OCEAN, "Southern polar cap generates Ashlands / Ocean")
	_assert(gen_a.get_all_altar_positions().size() == 8, "All 8 Forsaken Boss Altars deterministically placed")


func _test_survival_food_and_skills() -> void:
	var hc: HealthComponent = HealthComponent.new()
	var stats: SurvivalStatsComponent = SurvivalStatsComponent.new()
	var skills: SkillComponent = SkillComponent.new()
	add_child(hc)
	add_child(stats)
	add_child(skills)
	stats.initialize(hc)

	_assert(is_equal_approx(hc.max_hp, 25.0), "Base HP starts at 25")
	_assert(is_equal_approx(stats.max_stamina, 100.0), "Base Stamina starts at 100")
	_assert(is_equal_approx(stats.max_eitr, 0.0), "Base Eitr starts at 0")

	var meat: ItemData = ItemDatabase.get_item(&"cooked_boar_meat")
11:	call_deferred(&"_run_all_tests")
24:func _run_all_tests() -> void:
602:	# 2. GMConsole.run_smoke_tests() validates recipes, repair stations, tasks & all 5 processors
603:	var smoke_errs: Array[String] = GMConsole.run_smoke_tests()
604:	_assert(smoke_errs.is_empty(), "GMConsole.run_smoke_tests() passes with 0 errors (%s)" % ("" if smoke_errs.is_empty() else ", ".join(smoke_errs)))
1364:	var smoke_errs: Array[String] = GMConsole.run_smoke_tests()
1365:	_assert(smoke_errs.is_empty(), "GMConsole.run_smoke_tests passes with V7 dungeons/ruins/loot (errs=%s)" % ", ".join(smoke_errs))
       0


**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && grep -rn -e "save_world" -e "ctrl_pressed" -e "KEY_CTRL" -e "is_command_or_control" -e "export_vweb" -e "import_vweb" -e "save_world_meta" -e "KEY_ESCAPE" -e "ui_cancel" features common scenes | head -60**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 0.

Command output:
features/ui/settings_panel.gd:55:		if kc == KEY_ESCAPE:
features/ui/inventory_screen.gd:1130:	var ok: bool = SaveManager.save_world(_player.serialize_player())
features/ui/main_menu.gd:79:	elif event.is_action_pressed(&"ui_cancel") and _active_drawer != null and not _is_transitioning:
features/ui/main_menu.gd:461:		ProfileStore.save_world_meta(SaveManager.active_world_name, seed_txt, modifiers, WorldClock.day_number, 0)
features/ui/main_menu.gd:540:		ProfileStore.save_world_meta(SaveManager.active_world_name, _active_seed_text, ProfileStore.active_world_modifiers, 1, 0)
features/ui/main_menu.gd:557:	ProfileStore.save_world_meta(SaveManager.active_world_name, seed_txt, modifiers, 1, 0)
features/ui/item_slot.gd:213:		if mb.ctrl_pressed:
features/core/profile_store.gd:110:static func save_world_meta(world_name: String, seed_text: String, modifiers: Dictionary = {}, day: int = 1, bosses_hung: int = 0) -> bool:
features/building/build_piece.gd:265:				SaveManager.save_world(player.call(&"serialize_player"))
common/autoloads/save_manager.gd:175:func save_world(current_player_state: Dictionary) -> bool:
common/autoloads/save_manager.gd:255:func export_vweb_json(current_player_state: Dictionary) -> String:
common/autoloads/save_manager.gd:260:func import_vweb_json(json_text: String) -> bool:
scenes/main_game.gd:83:		SaveManager.save_world(player.serialize_player())
scenes/main_game.gd:114:	var is_esc: bool = event.is_action_pressed(&"pause_menu") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ESCAPE or (event as InputEventKey).physical_keycode == KEY_ESCAPE))
scenes/main_game.gd:282:		if SaveManager.save_world(player.serialize_player()):
scenes/main_game.gd:286:		SaveManager.save_world(player.serialize_player())
scenes/main_game.gd:288:		ProfileStore.save_world_meta(SaveManager.active_world_name, str(SaveManager.active_world_seed), ProfileStore.active_world_modifiers, WorldClock.day_number, hung)
scenes/main_game.gd:294:		SaveManager.save_world(player.serialize_player())
scenes/debug/gm_test_map.gd:89:	var is_esc: bool = event.is_action_pressed(&"pause_menu") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ESCAPE or (event as InputEventKey).physical_keycode == KEY_ESCAPE))
scenes/debug/gm_test_map.gd:232:		if SaveManager.save_world(player.serialize_player()):
scenes/debug/gm_test_map.gd:236:		SaveManager.save_world(player.serialize_player())


**Tool Call: File scenes/main_game.gd**
Status: Completed

Showing lines 1-330 of 749
1: extends Node3D
2: ## Main playable Valheim Web Edition world scene orchestrating:
3: ## - Single shadow-casting Sun/Moon DirectionalLight (2-split CSM for WebGL 2.0) + Dynamic Atmosphere/Fog
4: ## - Deterministic WorldStreamer (64m x 64m ZDO zones), SacrificialStones, OceanPlane
5: ## - PlayerController, BuildSystem, EnemySpawner, Remote Multiplayer Viking Avatars
6: ## - HUD, Inventory/Crafting/Skills/PvP, World Map, Build Menu, and Browser Pointer-Lock Overlay.
7: 
8: const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
9: 
10: var world_streamer: WorldStreamer
11: var sacrificial_stones: SacrificialStones
12: var ocean_plane: OceanPlane
13: var player: PlayerController
14: var enemy_spawner: EnemySpawner
15: var build_system: BuildSystem
16: var sun_light: DirectionalLight3D
17: var world_env: WorldEnvironment
18: 
19: var hud: GameHUD
20: var inventory_screen: InventoryScreen
21: var world_map: WorldMapOverlay
22: var build_menu: BuildMenu
23: var social_panel: MultiplayerSocialPanel
24: var task_tracker: TaskTracker
25: var gm_console: GMConsole
26: var _pause_layer: PauseMenuOverlay
27: var _remote_avatars: Dictionary = {} # peer_id (int) -> RemoteVikingAvatar
28: var _active_loot: Dictionary = {} # loot_uid (String) -> LootPickup
29: var _active_ships: Dictionary = {} # ship_uid (String) -> ShipController
30: var _ship_sync_timer: float = 0.0
31: var _autosave_timer: float = 0.0
32: 
33: 
34: func _ready() -> void:
35: 	add_to_group(&"loot_manager")
36: 	add_to_group(&"ship_manager")
37: 	_setup_lighting_and_atmosphere()
38: 	_setup_world_and_systems()
39: 	_setup_ui()
40: 
41: 	WorldClock.time_updated.connect(_on_time_updated)
42: 	WorldClock.weather_changed.connect(_on_weather_changed)
43: 	WorldClock.wind_changed.connect(func(w_dir: Vector2, w_str: float) -> void:
44: 		var wet: float = 1.0 if WorldClock.is_raining_or_storm() else 0.0
45: 		PixelMaterialLibrary.sync_environment_shaders(w_dir, w_str, wet)
46: 	)
47: 	PixelMaterialLibrary.sync_environment_shaders(WorldClock.wind_direction, WorldClock.wind_strength, 1.0 if WorldClock.is_raining_or_storm() else 0.0)
48: 	EventBus.game_started.connect(_on_world_synced)
49: 	EventBus.biome_changed.connect(_on_biome_changed)
50: 	EventBus.crafting_station_interacted.connect(_on_crafting_station_interacted)
51: 	EventBus.chest_interacted.connect(_on_chest_interacted)
52: 	EventBus.gm_teleport_requested.connect(func(pos: Vector3) -> void:
53: 		if player != null:
54: 			player.snap_to_ground(pos.y)
55: 			player.global_position = pos
56: 	)
57: 	NetworkManager.remote_player_state_received.connect(_on_remote_player_state)
58: 	NetworkManager.peer_list_changed.connect(_on_peer_list_changed)
59: 	NetworkManager.remote_world_delta_received.connect(_on_remote_world_delta)
60: 	NetworkManager.loot_grant_received.connect(_on_loot_grant_received)
61: 	NetworkManager.enemy_attack_player_received.connect(_on_enemy_attack_player_received)
62: 	NetworkManager.pvp_damage_received.connect(_on_pvp_damage_received)
63: 	NetworkManager.ship_snapshot_received.connect(_on_ship_snapshot_received)
64: 	NetworkManager.ship_control_requested.connect(_on_ship_control_requested)
65: 	NetworkManager.full_world_state_requested.connect(_on_full_world_state_requested)
66: 	WebPlatformBridge.pointer_lock_changed.connect(_on_pointer_lock_changed)
67: 
68: 	_on_peer_list_changed(NetworkManager.connected_peers)
69: 
70: 	if DisplayServer.get_name() != "headless":
71: 		WebPlatformBridge.request_pointer_lock()
72: 
73: 	EventBus.notification_posted.emit(
74: 		"Welcome to Valheim (%s, Seed %d)! Press [O] for Players, [Enter] for Chat." % [SaveManager.active_world_name, SaveManager.active_world_seed],
75: 		Color(0.96, 0.86, 0.52)
76: 	)
77: 
78: 
79: func _process(delta: float) -> void:
80: 	_autosave_timer += delta
81: 	if _autosave_timer >= 180.0 and player != null:
82: 		_autosave_timer = 0.0
83: 		SaveManager.save_world(player.serialize_player())
84: 
85: 	if NetworkManager.is_world_authority() and NetworkManager.is_multiplayer_active and not _active_ships.is_empty() and NetworkManager.connected_peers.size() > 1:
86: 		_ship_sync_timer += delta
87: 		if _ship_sync_timer >= 0.1:
88: 			_ship_sync_timer = 0.0
89: 			_broadcast_ship_snapshot()
90: 
91: 
92: func _unhandled_input(event: InputEvent) -> void:
93: 	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
94: 		var top_kc: Key = (event as InputEventKey).physical_keycode
95: 		if (top_kc == KEY_QUOTELEFT or top_kc == KEY_F5) and gm_console != null and gm_console.is_allowed():
96: 			gm_console.toggle_console()
97: 			_set_ui_mode(gm_console.is_open())
98: 			get_viewport().set_input_as_handled()
99: 			return
100: 
101: 	if gm_console != null and gm_console.is_open():
102: 		if event.is_action_pressed(&"pause_menu"):
103: 			gm_console.close_console()
104: 			_resume_gameplay()
105: 			get_viewport().set_input_as_handled()
106: 		return
107: 
108: 	if social_panel != null and social_panel.is_open():
109: 		if event.is_action_pressed(&"pause_menu"):
110: 			social_panel.close_panel()
111: 			get_viewport().set_input_as_handled()
112: 		return
113: 
114: 	var is_esc: bool = event.is_action_pressed(&"pause_menu") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ESCAPE or (event as InputEventKey).physical_keycode == KEY_ESCAPE))
115: 	if is_esc:
116: 		_handle_escape()
117: 		get_viewport().set_input_as_handled()
118: 		return
119: 
120: 	if event.is_action_pressed(&"toggle_inventory"):
121: 		_toggle_inventory()
122: 		get_viewport().set_input_as_handled()
123: 	elif event.is_action_pressed(&"toggle_map"):
124: 		_toggle_map()
125: 		get_viewport().set_input_as_handled()
126: 	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
127: 		var kc: Key = (event as InputEventKey).physical_keycode
128: 		var raw_kc: Key = (event as InputEventKey).keycode
129: 		if kc == KEY_B:
130: 			_toggle_build_menu()
131: 			get_viewport().set_input_as_handled()
132: 		elif kc == KEY_J and task_tracker != null:
133: 			task_tracker.toggle_tracker()
134: 			get_viewport().set_input_as_handled()
135: 		elif kc == KEY_O:
136: 			_toggle_social_panel(false)
137: 			get_viewport().set_input_as_handled()
138: 		elif raw_kc == KEY_ENTER or raw_kc == KEY_KP_ENTER or kc == KEY_ENTER or kc == KEY_KP_ENTER:
139: 			_toggle_social_panel(true)
140: 			get_viewport().set_input_as_handled()
141: 
142: 
143: func _setup_lighting_and_atmosphere() -> void:
144: 	sun_light = DirectionalLight3D.new()
145: 	sun_light.name = "SunLight"
146: 	sun_light.shadow_enabled = true
147: 	# WebGL 2.0 optimization: limit cascaded shadow splits to 2
148: 	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
149: 	sun_light.directional_shadow_max_distance = 110.0
150: 	sun_light.light_energy = 1.25
151: 	sun_light.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
152: 	add_child(sun_light)
153: 
154: 	world_env = WorldEnvironment.new()
155: 	world_env.name = "WorldEnvironment"
156: 	var env: Environment = Environment.new()
157: 	var sky: Sky = Sky.new()
158: 	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
159: 	sky_mat.sky_top_color = Color(0.24, 0.44, 0.72)
160: 	sky_mat.sky_horizon_color = Color(0.68, 0.76, 0.84)
161: 	sky_mat.ground_horizon_color = Color(0.45, 0.52, 0.46)
162: 	sky.sky_material = sky_mat
163: 	env.background_mode = Environment.BG_SKY
164: 	env.sky = sky
165: 	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
166: 	env.ambient_light_energy = 0.65
167: 	env.fog_enabled = true
168: 	env.fog_light_color = Color(0.66, 0.75, 0.82)
169: 	env.fog_density = 0.0045
170: 	world_env.environment = env
171: 	add_child(world_env)
172: 
173: 
174: func _setup_world_and_systems() -> void:
175: 	world_streamer = WorldStreamer.new()
176: 	world_streamer.name = "WorldStreamer"
177: 	add_child(world_streamer)
178: 
179: 	sacrificial_stones = SacrificialStones.new()
180: 	sacrificial_stones.name = "SacrificialStones"
181: 	add_child(sacrificial_stones)
182: 
183: 	ocean_plane = OceanPlane.new()
184: 	ocean_plane.name = "OceanPlane"
185: 	add_child(ocean_plane)
186: 
187: 	player = PLAYER_SCENE.instantiate() as PlayerController
188: 	player.name = "Player"
189: 	add_child(player)
190: 
191: 	world_streamer.initialize(SaveManager.active_world_seed, player)
192: 	var origin_y: float = world_streamer.get_height_at(0.0, 0.0)
193: 	sacrificial_stones.global_position = Vector3(0.0, origin_y, 0.0)
194: 	player.respawn_position = _compute_spawn_position(origin_y)
195: 
196: 	if not SaveManager.player_state.is_empty():
197: 		player.deserialize_player(SaveManager.player_state)
198: 	else:
199: 		player.global_position = player.respawn_position
200: 		world_streamer.update_around_position(player.global_position)
201: 
202: 	ocean_plane.follow_target = player
203: 
204: 	build_system = BuildSystem.new()
205: 	build_system.name = "BuildSystem"
206: 	add_child(build_system)
207: 	build_system.initialize(player, world_streamer)
208: 
209: 	enemy_spawner = EnemySpawner.new()
210: 	enemy_spawner.name = "EnemySpawner"
211: 	add_child(enemy_spawner)
212: 	enemy_spawner.initialize(world_streamer, player)
213: 
214: 	reload_saved_ships()
215: 
216: 
217: func _setup_ui() -> void:
218: 	hud = GameHUD.new()
219: 	hud.name = "GameHUD"
220: 	add_child(hud)
221: 	hud.bind_player(player)
222: 	hud.bind_world(world_streamer, _remote_avatars)
223: 
224: 	inventory_screen = InventoryScreen.new()
225: 	inventory_screen.name = "InventoryScreen"
226: 	add_child(inventory_screen)
227: 	inventory_screen.bind_player(player)
228: 	inventory_screen.closed.connect(_resume_gameplay)
229: 
230: 	world_map = WorldMapOverlay.new()
231: 	world_map.name = "WorldMapOverlay"
232: 	add_child(world_map)
233: 	world_map.bind_world(world_streamer, player)
234: 	world_map.closed.connect(_resume_gameplay)
235: 
236: 	build_menu = BuildMenu.new()
237: 	build_menu.name = "BuildMenu"
238: 	add_child(build_menu)
239: 	build_menu.bind_player(player)
240: 	build_menu.piece_selected.connect(func(pid: StringName) -> void: build_system.select_piece(pid))
241: 	build_menu.closed.connect(_resume_gameplay)
242: 
243: 	social_panel = MultiplayerSocialPanel.new()
244: 	social_panel.name = "MultiplayerSocialPanel"
245: 	add_child(social_panel)
246: 	social_panel.closed.connect(_resume_gameplay)
247: 
248: 	task_tracker = TaskTracker.new()
249: 	task_tracker.name = "TaskTracker"
250: 	add_child(task_tracker)
251: 	task_tracker.bind_player(player)
252: 	task_tracker.journal_toggled.connect(func(is_open: bool) -> void:
253: 		if is_open:
254: 			_close_all_modals(false)
255: 		_set_ui_mode(is_open)
256: 	)
257: 
258: 	gm_console = GMConsole.new()
259: 	gm_console.name = "GMConsole"
260: 	add_child(gm_console)
261: 	gm_console.bind_context(player, enemy_spawner, task_tracker)
262: 	gm_console.closed.connect(_resume_gameplay)
263: 
264: 	_build_pause_overlay()
265: 
266: 
267: func _build_pause_overlay() -> void:
268: 	_pause_layer = PauseMenuOverlay.new()
269: 	_pause_layer.name = "PauseOverlay"
270: 	add_child(_pause_layer)
271: 	_pause_layer.resume_requested.connect(_resume_gameplay)
272: 	_pause_layer.social_requested.connect(func() -> void:
273: 		_close_all_modals()
274: 		social_panel.open_panel(false)
275: 		_set_ui_mode(true)
276: 	)
277: 	_pause_layer.tasks_toggled.connect(func() -> void:
278: 		if task_tracker != null:
279: 			task_tracker.toggle_tracker()
280: 	)
281: 	_pause_layer.save_requested.connect(func() -> void:
282: 		if SaveManager.save_world(player.serialize_player()):
283: 			EventBus.notification_posted.emit("World saved!", Color(0.6, 0.95, 0.65))
284: 	)
285: 	_pause_layer.exit_to_menu_requested.connect(func() -> void:
286: 		SaveManager.save_world(player.serialize_player())
287: 		var hung: int = (SaveManager.world_deltas.get("hung_trophies", []) as Array).size()
288: 		ProfileStore.save_world_meta(SaveManager.active_world_name, str(SaveManager.active_world_seed), ProfileStore.active_world_modifiers, WorldClock.day_number, hung)
289: 		ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
290: 		NetworkManager.disconnect_session()
291: 		get_tree().change_scene_to_file("res://features/ui/main_menu.tscn")
292: 	)
293: 	_pause_layer.quit_requested.connect(func() -> void:
294: 		SaveManager.save_world(player.serialize_player())
295: 		get_tree().quit()
296: 	)
297: 	_pause_layer.settings_changed.connect(func(cfg: Dictionary) -> void:
298: 		var gmp: Dictionary = cfg.get("gameplay", {})
299: 		if task_tracker != null and gmp.has("show_tasks"):
300: 			task_tracker.visible = bool(gmp["show_tasks"])
301: 	)
302: 
303: 
304: func _toggle_inventory() -> void:
305: 	if inventory_screen.visible:
306: 		inventory_screen.close_screen()
307: 	else:
308: 		_close_all_modals()
309: 		inventory_screen.open_screen()
310: 		_set_ui_mode(true)
311: 
312: 
313: func _toggle_map() -> void:
314: 	if world_map.visible:
315: 		world_map.toggle_map()
316: 	else:
317: 		_close_all_modals()
318: 		world_map.toggle_map()
319: 		_set_ui_mode(true)
320: 
321: 
322: func _toggle_build_menu() -> void:
323: 	if build_menu.visible:
324: 		build_menu.close_menu()
325: 	else:
326: 		_close_all_modals()
327: 		if build_system != null:
328: 			build_menu.set_selected_piece(build_system.selected_piece_id)
329: 		build_menu.open_menu()
330: 		_set_ui_mode(true)

**Tool Call: File features/ui/inventory_screen.gd**
Status: Completed

Showing lines 1100-1148 of 1148
1100: 		lines.append("Armor: %.0f%s" % [it.armor_value + float(q - 1) * 2.0, "  |  Frost Resist" if it.frost_resist else ""])
1101: 	if it.category == ItemData.Category.FOOD:
1102: 		lines.append("HP +%.0f  Stam +%.0f  Eitr +%.0f  (%ds)" % [it.food_health, it.food_stamina, it.food_eitr, int(it.food_duration)])
1103: 	if it.max_durability > 0.0:
1104: 		var max_d: float = it.max_durability * (1.0 + float(q - 1) * 0.25)
1105: 		var cur_d: float = float(sd.get("durability", max_d))
1106: 		_tooltip_dur_bar.visible = true
1107: 		_tooltip_dur_bar.value = clampf(cur_d / max_d, 0.0, 1.0)
1108: 		lines.append("Durability: %.0f / %.0f  |  Repairs at: %s" % [cur_d, max_d, String(it.repair_station).capitalize()])
1109: 	else:
1110: 		_tooltip_dur_bar.visible = false
1111: 	lines.append("[RMB] Use/Equip · [Shift] Split/Move · [Ctrl] Drop")
1112: 	_tooltip_lbl.text = "\n".join(lines)
1113: 	_tooltip.visible = true
1114: 
1115: 
1116: func _on_slot_unhovered() -> void:
1117: 	if _tooltip != null:
1118: 		_tooltip.visible = false
1119: 
1120: 
1121: func _on_pvp_pressed() -> void:
1122: 	if _player != null:
1123: 		_player.survival_stats.toggle_pvp()
1124: 		refresh()
1125: 
1126: 
1127: func _on_save_pressed() -> void:
1128: 	if _player == null:
1129: 		return
1130: 	var ok: bool = SaveManager.save_world(_player.serialize_player())
1131: 	_save_status_label.text = "Saved world '%s' (Seed %d)!" % [SaveManager.active_world_name, SaveManager.active_world_seed] if ok else "Save failed!"
1132: 
1133: 
1134: func _flat_mat(col: Color) -> StandardMaterial3D:
1135: 	var m: StandardMaterial3D = StandardMaterial3D.new()
1136: 	m.albedo_color = col
1137: 	m.roughness = 0.85
1138: 	return m
1139: 
1140: 
1141: func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
1142: 	var sb: StyleBoxFlat = StyleBoxFlat.new()
1143: 	sb.bg_color = bg_col
1144: 	sb.border_color = border_col
1145: 	sb.set_border_width_all(border_w)
1146: 	sb.set_corner_radius_all(radius)
1147: 	sb.set_content_margin_all(pad)
1148: 	return sb

## Assistant

<thinking>
I'm going to read the rest of main_game.gd to look at _handle_escape and _set_ui_mode, and check whether gm_test_map.gd duplicates much of it, since that could be a refactoring target. I also want to see how player_controller handles input, because the sneak action seems to be bound to Ctrl.

Ctrl is the sneak key, and that means Ctrl+W, which moves forward while sneaking, would close the browser tab, along with other Ctrl combos like Ctrl+S, Ctrl+D, and Ctrl+R. Browsers reserve some of these shortcuts so `preventDefault` can't stop them in a normal tab, and only fullscreen with the Keyboard Lock API reliably works. My plan is to make the web default for sneak a different key like C, and to add a capture-phase keydown listener that blocks Ctrl/Meta game combos while the game has focus, though I still need to check whether C is already bound to something.

Next I'm planning a few more web-specific mitigations: keeping the beforeunload guard on throughout gameplay so Ctrl+W prompts a confirmation, using the Keyboard Lock API in fullscreen to capture Ctrl+W and similar shortcuts, and suppressing keys like F1, F3, F5, and F6 that would otherwise trigger browser actions.

I'm checking whether Godot's web export already calls preventDefault on key events when the canvas has focus, since that would cover some of the browser shortcuts I'm worried about.

Godot already calls preventDefault on keys pressed while the canvas has focus, so Ctrl+S, Ctrl+D and F5 are covered, but no page can stop Ctrl+W, Ctrl+T or Ctrl+N in a normal tab. That leaves the beforeunload confirmation during gameplay, a different default sneak key on web, and keyboard lock in fullscreen as the real fixes. Ctrl+click for dropping items is fine, apart from the Mac right-click menu, which is already suppressed.

I'm going to put the JS guard into index.html, a capture-phase keydown listener that blocks Ctrl and Meta combos and most F-keys except F11 and F12, plus a beforeunload flag that Godot can toggle through JavaScriptBridge. I need to check whether web/index.html is actually the custom shell in export_presets.cfg, and I'm a bit uneasy about splitting the logic between GDScript and HTML.

I'm settling on a small static helper, a guard that flags reserved browser combos like Ctrl+W, and having the settings rebind reject them on web. The current rebind only captures the physical key and ignores modifiers, so holding Ctrl while binding is the main risk to cover.

Ctrl+1 through 8 for the hotbar look like they might be reserved in Chrome too, since Ctrl+Tab and the other tab-switching shortcuts are, but I think Ctrl+digit can be prevented, so the real concern is the ones that close or open tabs, like Ctrl+W, Ctrl+T, Ctrl+N, and Ctrl+Shift+W, and the rebind check should block those combos on web.

I'm checking whether Alt is bound to anything, since Alt alone can open the browser menu bar and Alt+F4 closes the window, which a page can't block. Then I want to work through the localization side: the HUD and inventory scripts hold a lot of hardcoded strings, so I'm considering a `LocaleManager` autoload that wraps TranslationServer, detects the system language, saves the player's choice in settings, and emits a signal when the language changes.

Now I'm weighing how to handle translation files: Godot reads .po directly through its loader, so no import step is needed, and I'll still add a .pot template for the source strings. For the keys, I'm leaning toward semantic IDs on the screens I'm touching, like the main menu, settings, pause, and world select, and leaving the rest of the hardcoded text for later.

I'm settling on semantic keys for the screens I'm touching, like the main menu, settings, pause, and world select, with the English text as the base in en.po and zh_TW.po alongside a messages.pot template. Item names would follow an ITEM_<ID> key pattern, though translating them all is a large job.

Next I'm checking the item database layout and how many entries there are, since translating every item name is the biggest part of this. I also need to see how the CJK fallback font is set up, because Godot's default font has no Chinese glyphs.

I'm working out how to get CJK text to render on web, since Godot's default font has no Chinese glyphs and the browser has no system fonts to fall back on. A bundled font like Noto Sans TC would fix that, but at several megabytes it's heavy, so I'm considering subsetting it to just the characters the translations use, and I still need to check whether fonttools is available and whether I can fetch the font at all.

Next I'm deciding how to get the Chinese glyphs onto the page, since the browser has no system fonts to fall back on. I'm keeping the default font for Latin text and adding a subset of Noto Sans TC as a fallback for the CJK characters, which keeps the file small.

I'm going to look at the font fallback route next: the default font has no CJK glyphs, so I'm considering appending a subset CJK font to the runtime fallback chain instead of swapping the whole theme font.

I'm weighing whether to use a bundled CJK font as a runtime fallback on the default font instead of swapping the whole theme, since that keeps Latin text unchanged. Then I'll check how Godot's built-in font fallbacks behave on web.

Checking whether Godot's fallback font lookup covers CJK glyphs, since the default font has none and the browser offers no system font to fall back on. I'll test the CJK font directly against a sample character and see if the fallback chain picks it up.

Now I'm wrapping up the localization scope: the main menus, pause and settings screens, save dialogs, key HUD labels, inventory text, and item names through an `ITEM_<ID>` lookup that falls back to the original name. Then I'll add a pseudolocalization option for debug builds and check how many items I'd need to translate.

I'm planning a "Save As" option in the pause menu so players can name a save and see where the save file lives. I'll have SaveManager read a configurable save folder from settings, defaulting to the user data path, and show its absolute location.

I'm sketching the save UI now: a "Save As" panel where the name defaults to the active world and the location shows the save folder, with a browser download option on web. The world select panel would also show each world's file location and maybe an open-folder button, though I want to keep that scoped down. I'm also considering letting the save directory point outside the user data path on desktop.

I'm weighing whether ProfileStore should route its world metadata and backups through SaveManager's directory, either by calling into the autoload or by introducing a small repository object for save locations. Since the web build can download a .vweb file directly, the export side looks manageable, but importing there would need a JavaScript file picker, which is more involved.

Now I'm settling the save feature: I'll add download for web export and an open-folder action on desktop, keep import out of scope for now, and treat the save location as the browser storage on web. Next I'll pick a few targeted, test-safe refactors to cover the open-ended item 17, starting from the current 239-test baseline.

I'm going through the refactoring candidates in item 17: the event bus already has the signals I need, and the pause, save, and exit logic is duplicated between main_game.gd and gm_test_map.gd, so I'd pull that into a shared session controller. I'm also checking whether survival_stats_component computes max stats inline enough to justify a modifier stack.

Next I'm looking at the gm console, which looks like one large match statement, so I'll swap it for a command registry dictionary. I'm also considering object pooling for the damage popups, and a strategy pattern for weapon attacks.

I'm going to look at how gm_test_map.gd and main_game.gd overlap, along with the GM console's command dispatch, the survival stats recompute, how damage popups get spawned, and input handling. Since the work touches shared files like project.godot and the test runner, I'll keep it on my end rather than splitting it across helpers, and read more before deciding on any changes.


</thinking>

**Tool Call: File scenes/main_game.gd**
Status: Completed

Showing lines 330-480 of 749
330: 		_set_ui_mode(true)
331: 
332: 
333: func _toggle_social_panel(focus_chat: bool) -> void:
334: 	if social_panel.is_open():
335: 		social_panel.close_panel()
336: 	else:
337: 		_close_all_modals()
338: 		social_panel.open_panel(focus_chat)
339: 		_set_ui_mode(true)
340: 
341: 
342: func _handle_escape() -> void:
343: 	if _pause_layer != null and _pause_layer.is_open():
344: 		if not _pause_layer.handle_escape():
345: 			_resume_gameplay()
346: 	elif inventory_screen.visible or world_map.visible or build_menu.visible or (social_panel != null and social_panel.is_open()) or (gm_console != null and gm_console.is_open()) or (task_tracker != null and task_tracker.is_journal_open()):
347: 		_close_all_modals()
348: 		_resume_gameplay()
349: 	else:
350: 		if _pause_layer != null:
351: 			_pause_layer.open_menu()
352: 		_set_ui_mode(true)
353: 
354: 
355: func _close_all_modals(close_journal: bool = true) -> void:
356: 	inventory_screen.visible = false
357: 	world_map.visible = false
358: 	build_menu.visible = false
359: 	if close_journal and task_tracker != null:
360: 		task_tracker.close_journal()
361: 	if gm_console != null:
362: 		gm_console.visible = false
363: 	if social_panel != null and social_panel.is_open():
364: 		social_panel.close_panel()
365: 	if _pause_layer != null:
366: 		_pause_layer.close_menu()
367: 
368: 
369: func _set_ui_mode(open: bool) -> void:
370: 	player.ui_blocking_input = open
371: 	if open:
372: 		WebPlatformBridge.release_pointer_lock()
373: 	else:
374: 		WebPlatformBridge.request_pointer_lock()
375: 
376: 
377: func _resume_gameplay() -> void:
378: 	inventory_screen.visible = false
379: 	world_map.visible = false
380: 	build_menu.visible = false
381: 	if task_tracker != null and task_tracker.is_journal_open():
382: 		task_tracker.close_journal()
383: 		return
384: 	if gm_console != null:
385: 		gm_console.visible = false
386: 	if social_panel != null and social_panel.is_open():
387: 		social_panel.visible = true
388: 		social_panel.close_panel()
389: 		return
390: 	if _pause_layer != null:
391: 		_pause_layer.close_menu()
392: 	_set_ui_mode(false)
393: 
394: 
395: func _on_pointer_lock_changed(locked: bool) -> void:
396: 	var social_open: bool = social_panel != null and social_panel.is_open()
397: 	var gm_open: bool = gm_console != null and gm_console.is_open()
398: 	var journal_open: bool = task_tracker != null and task_tracker.is_journal_open()
399: 	if not locked and not inventory_screen.visible and not world_map.visible and not build_menu.visible and not social_open and not gm_open and not journal_open:
400: 		if _pause_layer != null and not _pause_layer.is_open():
401: 			_pause_layer.open_menu()
402: 		player.ui_blocking_input = true
403: 
404: 
405: func _on_time_updated(_day: int, norm_time: float, is_night: bool) -> void:
406: 	if sun_light == null or world_env == null:
407: 		return
408: 	var elev: float = WorldClock.get_sun_elevation_rad()
409: 	sun_light.rotation.x = -maxf(0.18, absf(elev))
410: 	sun_light.rotation.y = norm_time * TAU
411: 	sun_light.light_energy = 0.35 if is_night else lerpf(0.7, 1.35, clampf(sin(elev), 0.0, 1.0))
412: 	sun_light.light_color = Color(0.55, 0.68, 0.96) if is_night else Color(1.0, 0.94, 0.82)
413: 	world_env.environment.ambient_light_energy = 0.28 if is_night else 0.68
414: 
415: 
416: func _on_weather_changed(new_weather: WorldClock.WeatherState) -> void:
417: 	if world_env == null:
418: 		return
419: 	var base_density: float = 0.0042
420: 	match new_weather:
421: 		WorldClock.WeatherState.FOG:
422: 			base_density = 0.018
423: 		WorldClock.WeatherState.THUNDERSTORM:
424: 			base_density = 0.011
425: 		WorldClock.WeatherState.RAIN, WorldClock.WeatherState.SNOWSTORM:
426: 			base_density = 0.0085
427: 	if world_streamer != null and player != null:
428: 		if world_streamer.get_biome_at(player.global_position.x, player.global_position.z) == WorldSeedGenerator.Biome.MISTLANDS:
429: 			base_density = 0.008 if player.inventory_component.has_item(&"wisplight", 1) else 0.045
430: 	world_env.environment.fog_density = base_density
431: 	var wet: float = 1.0 if new_weather in [WorldClock.WeatherState.RAIN, WorldClock.WeatherState.THUNDERSTORM] else 0.0
432: 	PixelMaterialLibrary.sync_environment_shaders(WorldClock.wind_direction, WorldClock.wind_strength, wet)
433: 
434: 
435: func _on_biome_changed(_biome_id: int, _biome_name: String) -> void:
436: 	_on_weather_changed(WorldClock.current_weather)
437: 
438: 
439: func _on_crafting_station_interacted(station_id: StringName, station_name: String, station_node: Node, station_level: int) -> void:
440: 	if inventory_screen == null:
441: 		return
442: 	_close_all_modals()
443: 	inventory_screen.open_for_station(station_id, station_name, station_node as BuildPiece, station_level)
444: 	_set_ui_mode(true)
445: 
446: 
447: func _on_chest_interacted(chest_piece: Node) -> void:
448: 	if inventory_screen == null or chest_piece == null or not chest_piece.has_method(&"withdraw_from_chest"):
449: 		return
450: 	_close_all_modals()
451: 	inventory_screen.open_chest(chest_piece)
452: 	_set_ui_mode(true)
453: 
454: 
455: func _compute_spawn_position(origin_y: float) -> Vector3:
456: 	var peer_idx: int = 0
457: 	if NetworkManager.is_multiplayer_active and multiplayer.multiplayer_peer != null:
458: 		peer_idx = absi(multiplayer.get_unique_id()) % NetworkManager.MAX_PLAYERS
459: 	if peer_idx == 0:
460: 		return Vector3(0.0, origin_y + 1.2, 4.5)
461: 	var angle: float = (float(peer_idx) / float(NetworkManager.MAX_PLAYERS)) * TAU
462: 	return Vector3(cos(angle) * 4.5, origin_y + 1.2, sin(angle) * 4.5)
463: 
464: 
465: func _on_world_synced(world_seed: int, _world_name: String) -> void:
466: 	if world_streamer == null or player == null:
467: 		return
468: 	if not NetworkManager.is_world_authority():
469: 		if enemy_spawner != null:
470: 			enemy_spawner.clear_all_enemies()
471: 		_clear_all_loot()
472: 	world_streamer.initialize(world_seed, player)
473: 	var origin_y: float = world_streamer.get_height_at(0.0, 0.0)
474: 	if sacrificial_stones != null:
475: 		sacrificial_stones.global_position = Vector3(0.0, origin_y, 0.0)
476: 		sacrificial_stones.refresh_hung_trophies()
477: 	if build_system != null:
478: 		build_system.reload_saved_buildings()
479: 	reload_saved_ships()
480: 	player.respawn_position = _compute_spawn_position(origin_y)

**Tool Call: File scenes/debug/gm_test_map.gd**
Status: Completed

Showing lines 1-330 of 767
1: extends Node3D
2: ## Game Master (GM) Testing & Debug Arena (120m x 120m flat grid):
3: ## - Zone A (0,0,0): Infinite Supply Chests + Zone Teleporters
4: ## - Zone B (+20,0,-15): All 6 Crafting Stations + Roof / Fire / Upgrade Levers
5: ## - Zone C (-20,0,-15): All 5 Processing Stations + Wind & Time-Skip Levers
6: ## - Zone D (+25,0,+20): Structural Integrity Towers + Sealed & Chimney Smoke Cabins
7: ## - Zone E (-25,0,+20): DPS Dummy + Damage/Durability Pad + Enemy/Boss Spawner Pedestals
8: ## - Zone F (0,0,+45): Water Pool + Boat Spawners + 5 Biome Climate Pads.
9: 
10: const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
11: 
12: class GMInteractProp extends StaticBody3D:
13: 	var prompt_text: String = "[E] Activate"
14: 	var action: Callable = Callable()
15: 
16: 	func get_interact_prompt() -> String:
17: 		return prompt_text
18: 
19: 	func interact(_player: Node) -> void:
20: 		if action.is_valid():
21: 			action.call()
22: 
23: 
24: var player: PlayerController
25: var build_system: BuildSystem
26: var enemy_spawner: EnemySpawner
27: var hud: GameHUD
28: var inventory_screen: InventoryScreen
29: var build_menu: BuildMenu
30: var social_panel: MultiplayerSocialPanel
31: var task_tracker: TaskTracker
32: var gm_console: GMConsole
33: var _pause_layer: PauseMenuOverlay
34: 
35: var _zone_b_roof: Node3D = null
36: var _zone_b_upgrades: Node3D = null
37: var _zone_b_cauldron_fire: BuildPiece = null
38: var _wind_idx: int = 2
39: var _prev_bots_enabled: bool = true
40: var _dps_label: Label3D = null
41: var _dummy_hp_comp: HealthComponent = null
42: var _water_ships: Array[ShipController] = []
43: var _zone_g_rigs: Array[VisualRigAdapter] = []
44: var _zone_g_anim_idx: int = 0
45: var _zone_g_use_gltf: bool = true
46: 
47: 
48: func _ready() -> void:
49: 	_prev_bots_enabled = GameConfig.bots_enabled
50: 	GameConfig.bots_enabled = false # Keep test arena quiet unless spawned explicitly
51: 	NetworkManager.start_single_player()
52: 	SaveManager.start_new_world("GM_Test_Arena", "GM-DEBUG")
53: 	WorldClock.reset_clock(4242, 1, 0.25)
54: 
55: 	_setup_env_and_floor()
56: 	_setup_core_systems()
57: 	_setup_ui()
58: 
59: 	_build_zone_a_supply_hub()
60: 	_build_zone_b_stations()
61: 	_build_zone_c_processors()
62: 	_build_zone_d_structure_smoke_lab()
63: 	_build_zone_e_combat_arena()
64: 	_build_zone_f_water_and_biomes()
65: 	_build_zone_g_ranch_blood_and_rigs()
66: 	_build_zone_h_v7_wing()
67: 
68: 	EventBus.crafting_station_interacted.connect(func(sid: StringName, sname: String, snode: Node, slv: int) -> void:
69: 		inventory_screen.open_for_station(sid, sname, snode as BuildPiece, slv)
70: 		_set_ui_mode(true)
71: 	)
72: 	EventBus.chest_interacted.connect(func(chest: Node) -> void:
73: 		if chest != null and chest.has_method(&"withdraw_from_chest"):
74: 			inventory_screen.open_chest(chest)
75: 			_set_ui_mode(true)
76: 	)
77: 	EventBus.gm_teleport_requested.connect(func(pos: Vector3) -> void:
78: 		player.snap_to_ground(pos.y)
79: 		player.global_position = pos
80: 	)
81: 	EventBus.notification_posted.emit("GM Test Map loaded! Press [~] or [F5] for GM Console, [Tab] Inventory, [J] Tasks.", Color(0.98, 0.86, 0.44))
82: 
83: 
84: func _exit_tree() -> void:
85: 	GameConfig.bots_enabled = _prev_bots_enabled
86: 
87: 
88: func _unhandled_input(event: InputEvent) -> void:
89: 	var is_esc: bool = event.is_action_pressed(&"pause_menu") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ESCAPE or (event as InputEventKey).physical_keycode == KEY_ESCAPE))
90: 	if is_esc:
91: 		if _pause_layer != null and _pause_layer.is_open():
92: 			if not _pause_layer.handle_escape():
93: 				_set_ui_mode(false)
94: 		elif inventory_screen.visible or build_menu.visible or gm_console.is_open() or (task_tracker != null and task_tracker.is_journal_open()):
95: 			inventory_screen.visible = false
96: 			build_menu.visible = false
97: 			gm_console.visible = false
98: 			if task_tracker != null:
99: 				task_tracker.close_journal()
100: 			_set_ui_mode(false)
101: 		elif _pause_layer != null:
102: 			_pause_layer.open_menu()
103: 			_set_ui_mode(true)
104: 		get_viewport().set_input_as_handled()
105: 		return
106: 	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
107: 		var kc: Key = (event as InputEventKey).physical_keycode
108: 		if kc == KEY_QUOTELEFT or kc == KEY_F5:
109: 			gm_console.toggle_console()
110: 			_set_ui_mode(gm_console.is_open())
111: 			get_viewport().set_input_as_handled()
112: 			return
113: 		if gm_console.is_open():
114: 			return
115: 		if kc == KEY_J:
116: 			task_tracker.toggle_tracker()
117: 			get_viewport().set_input_as_handled()
118: 		elif kc == KEY_B:
119: 			if not build_menu.visible:
120: 				if build_system != null:
121: 					build_menu.set_selected_piece(build_system.selected_piece_id)
122: 				build_menu.open_menu()
123: 			else:
124: 				build_menu.close_menu()
125: 			_set_ui_mode(build_menu.visible)
126: 			get_viewport().set_input_as_handled()
127: 	if event.is_action_pressed(&"toggle_inventory"):
128: 		if inventory_screen.visible:
129: 			inventory_screen.close_screen()
130: 		else:
131: 			inventory_screen.open_screen()
132: 			_set_ui_mode(true)
133: 		get_viewport().set_input_as_handled()
134: 
135: 
136: func _setup_env_and_floor() -> void:
137: 	var sun: DirectionalLight3D = DirectionalLight3D.new()
138: 	sun.shadow_enabled = true
139: 	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
140: 	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
141: 	sun.light_energy = 1.3
142: 	add_child(sun)
143: 
144: 	var we: WorldEnvironment = WorldEnvironment.new()
145: 	var env: Environment = Environment.new()
146: 	env.background_mode = Environment.BG_COLOR
147: 	env.background_color = Color(0.55, 0.68, 0.80)
148: 	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
149: 	env.ambient_light_color = Color(0.85, 0.88, 0.92)
150: 	env.ambient_light_energy = 0.72
151: 	we.environment = env
152: 	add_child(we)
153: 
154: 	# 120m x 120m high-contrast flat grid ground
155: 	var floor_body: StaticBody3D = StaticBody3D.new()
156: 	floor_body.name = "ArenaFloor"
157: 	floor_body.collision_layer = 1
158: 	var col: CollisionShape3D = CollisionShape3D.new()
159: 	var bs: BoxShape3D = BoxShape3D.new()
160: 	bs.size = Vector3(120.0, 1.0, 120.0)
161: 	col.shape = bs
162: 	col.position.y = -0.5
163: 	floor_body.add_child(col)
164: 	var mi: MeshInstance3D = MeshInstance3D.new()
165: 	var bm: BoxMesh = BoxMesh.new()
166: 	bm.size = Vector3(120.0, 1.0, 120.0)
167: 	mi.mesh = bm
168: 	mi.position.y = -0.5
169: 	mi.material_override = PixelMaterialLibrary.get_material(&"gm_grid", Color(0.32, 0.36, 0.38), 0.95)
170: 	floor_body.add_child(mi)
171: 	add_child(floor_body)
172: 
173: 
174: func _setup_core_systems() -> void:
175: 	player = PLAYER_SCENE.instantiate() as PlayerController
176: 	player.name = "Player"
177: 	add_child(player)
178: 	player.global_position = Vector3(0.0, 1.2, 4.0)
179: 	player.respawn_position = Vector3(0.0, 1.2, 4.0)
180: 
181: 	build_system = BuildSystem.new()
182: 	build_system.name = "BuildSystem"
183: 	add_child(build_system)
184: 	build_system.initialize(player, null)
185: 
186: 	enemy_spawner = EnemySpawner.new()
187: 	enemy_spawner.name = "EnemySpawner"
188: 	add_child(enemy_spawner)
189: 	enemy_spawner.initialize(null, player)
190: 
191: 
192: func _setup_ui() -> void:
193: 	hud = GameHUD.new()
194: 	add_child(hud)
195: 	hud.bind_player(player)
196: 
197: 	inventory_screen = InventoryScreen.new()
198: 	add_child(inventory_screen)
199: 	inventory_screen.bind_player(player)
200: 	inventory_screen.closed.connect(func() -> void: _set_ui_mode(false))
201: 
202: 	build_menu = BuildMenu.new()
203: 	add_child(build_menu)
204: 	build_menu.bind_player(player)
205: 	build_menu.piece_selected.connect(func(pid: StringName) -> void: build_system.select_piece(pid))
206: 	build_menu.closed.connect(func() -> void: _set_ui_mode(false))
207: 
208: 	social_panel = MultiplayerSocialPanel.new()
209: 	add_child(social_panel)
210: 
211: 	task_tracker = TaskTracker.new()
212: 	add_child(task_tracker)
213: 	task_tracker.bind_player(player)
214: 	task_tracker.journal_toggled.connect(func(is_open: bool) -> void: _set_ui_mode(is_open))
215: 
216: 	gm_console = GMConsole.new()
217: 	add_child(gm_console)
218: 	gm_console.bind_context(player, enemy_spawner, task_tracker)
219: 	gm_console.closed.connect(func() -> void: _set_ui_mode(false))
220: 
221: 	_pause_layer = PauseMenuOverlay.new()
222: 	add_child(_pause_layer)
223: 	_pause_layer.resume_requested.connect(func() -> void:
224: 		_pause_layer.close_menu()
225: 		_set_ui_mode(false)
226: 	)
227: 	_pause_layer.tasks_toggled.connect(func() -> void:
228: 		if task_tracker != null:
229: 			task_tracker.toggle_tracker()
230: 	)
231: 	_pause_layer.save_requested.connect(func() -> void:
232: 		if SaveManager.save_world(player.serialize_player()):
233: 			EventBus.notification_posted.emit("World saved!", Color(0.6, 0.95, 0.65))
234: 	)
235: 	_pause_layer.exit_to_menu_requested.connect(func() -> void:
236: 		SaveManager.save_world(player.serialize_player())
237: 		get_tree().change_scene_to_file("res://features/ui/main_menu.tscn")
238: 	)
239: 	_pause_layer.quit_requested.connect(func() -> void:
240: 		get_tree().quit()
241: 	)
242: 	_pause_layer.settings_changed.connect(func(cfg: Dictionary) -> void:
243: 		var gmp: Dictionary = cfg.get("gameplay", {})
244: 		if task_tracker != null and gmp.has("show_tasks"):
245: 			task_tracker.visible = bool(gmp["show_tasks"])
246: 	)
247: 
248: 
249: func _set_ui_mode(open: bool) -> void:
250: 	player.ui_blocking_input = open
251: 	if open:
252: 		WebPlatformBridge.release_pointer_lock()
253: 	elif DisplayServer.get_name() != "headless":
254: 		WebPlatformBridge.request_pointer_lock()
255: 
256: 
257: func _build_zone_a_supply_hub() -> void:
258: 	_make_sign(Vector3(0.0, 3.6, -5.0), "ZONE A — SPAWN & SUPPLY HUB")
259: 	var chests: Array[Dictionary] = [
260: 		{"title": "Wood / Stone / Cores", "col": Color(0.58, 0.42, 0.24), "items": [&"wood", &"core_wood", &"fine_wood", &"stone", &"flint", &"coal", &"surtling_core", &"resin"]},
261: 		{"title": "Bronze & Iron", "col": Color(0.76, 0.56, 0.26), "items": [&"copper_ore", &"tin_ore", &"copper", &"tin", &"bronze", &"iron_scrap", &"iron", &"iron_mace", &"bronze_atgeir"]},
262: 		{"title": "Silver / Black Metal", "col": Color(0.58, 0.66, 0.72), "items": [&"silver_ore", &"silver", &"black_metal_scrap", &"black_metal", &"flametal_ore", &"flax", &"linen_thread", &"barley", &"barley_flour"]},
263: 		{"title": "Mistlands / Eitr", "col": Color(0.46, 0.34, 0.72), "items": [&"sap", &"refined_eitr", &"black_marble", &"wisplight", &"staff_embers", &"seeker_aspic", &"lox_pie"]},
264: 		{"title": "Foods & Meads", "col": Color(0.72, 0.30, 0.26), "items": [&"raspberry", &"cooked_boar_meat", &"honey", &"poison_resist_mead", &"seeker_aspic", &"lox_pie"]},
265: 		{"title": "Boss Trophies & Keys", "col": Color(0.88, 0.74, 0.24), "items": [&"deer_trophy", &"hard_antler", &"ancient_seed", &"swamp_key", &"withered_bone", &"wishbone", &"dragon_tear", &"torn_spirit"]},
266: 	]
267: 	for i: int in range(chests.size()):
268: 		var c: Dictionary = chests[i]
269: 		var pos: Vector3 = Vector3(-7.5 + float(i) * 3.0, 0.5, -3.5)
270: 		var arr: Array[StringName] = []
271: 		for it_var: Variant in c["items"]:
272: 			arr.append(it_var as StringName)
273: 		_make_prop(pos, Vector3(1.2, 0.9, 0.9), c["col"], "[E] Supply: %s" % String(c["title"]), func() -> void:
274: 			inventory_screen.open_infinite_supply_chest(String(c["title"]), arr)
275: 			_set_ui_mode(true)
276: 		)
277: 
278: 	# Zone Teleport Pads
279: 	var tps: Array[Dictionary] = [
280: 		{"lbl": "Zone B (Stations)", "pos": Vector3(20.0, 1.2, -10.0)},
281: 		{"lbl": "Zone C (Processors)", "pos": Vector3(-20.0, 1.2, -10.0)},
282: 		{"lbl": "Zone D (Structure/Smoke)", "pos": Vector3(25.0, 1.2, 16.0)},
283: 		{"lbl": "Zone E (Combat/Dummy)", "pos": Vector3(-25.0, 1.2, 16.0)},
284: 		{"lbl": "Zone F (Water/Biomes)", "pos": Vector3(0.0, 1.2, 38.0)},
285: 		{"lbl": "Zone G (Ranch/Blood/Rigs)", "pos": Vector3(0.0, 1.2, -38.0)},
286: 		{"lbl": "Zone H (Dungeons/Ruins/Fall)", "pos": Vector3(44.0, 1.2, -22.0)},
287: 	]
288: 	for i: int in range(tps.size()):
289: 		var tp: Dictionary = tps[i]
290: 		var target_pos: Vector3 = tp["pos"]
291: 		_make_prop(Vector3(-6.0 + float(i) * 3.0, 0.35, -7.0), Vector3(1.5, 0.5, 1.5), Color(0.24, 0.58, 0.92), "[E] TP -> %s" % String(tp["lbl"]), func() -> void:
292: 			player.global_position = target_pos
293: 		)
294: 
295: 
296: func _build_zone_b_stations() -> void:
297: 	var base: Vector3 = Vector3(20.0, 0.0, -15.0)
298: 	_make_sign(base + Vector3(0.0, 4.4, -3.5), "ZONE B — CRAFTING STATIONS & LEVERS")
299: 
300: 	var station_ids: Array[StringName] = [&"workbench", &"forge", &"stonecutter", &"black_forge", &"cauldron", &"artisan_table"]
301: 	for i: int in range(station_ids.size()):
302: 		var sid: StringName = station_ids[i]
303: 		var data: BuildPieceData = ItemDatabase.get_build_piece(sid)
304: 		if data == null:
305: 			continue
306: 		var spos: Vector3 = base + Vector3(-7.5 + float(i) * 3.0, 0.0, 0.0)
307: 		if sid == &"cauldron":
308: 			_zone_b_cauldron_fire = build_system.spawn_piece("gm_caul_fire", ItemDatabase.get_build_piece(&"campfire"), spos, 0.0)
309: 			build_system.spawn_piece("gm_st_%s" % String(sid), data, spos + Vector3(0.0, 0.9, 0.0), 0.0)
310: 		else:
311: 			build_system.spawn_piece("gm_st_%s" % String(sid), data, spos, 0.0)
312: 
313: 	# Roof toggle group
314: 	_zone_b_roof = Node3D.new()
315: 	_zone_b_roof.name = "ZoneBRoof"
316: 	for x_off: float in [-7.5, -4.5, -1.5, 1.5, 4.5, 7.5]:
317: 		var rb: StaticBody3D = StaticBody3D.new()
318: 		rb.collision_layer = 2
319: 		rb.position = base + Vector3(x_off, 3.4, 0.0)
320: 		var col: CollisionShape3D = CollisionShape3D.new()
321: 		var box: BoxShape3D = BoxShape3D.new()
322: 		box.size = Vector3(3.2, 0.35, 6.0)
323: 		col.shape = box
324: 		rb.add_child(col)
325: 		var mi: MeshInstance3D = MeshInstance3D.new()
326: 		var bm: BoxMesh = BoxMesh.new()
327: 		bm.size = box.size
328: 		mi.mesh = bm
329: 		mi.material_override = PixelMaterialLibrary.get_material(&"gm_roof", Color(0.55, 0.38, 0.22))
330: 		rb.add_child(mi)

## Assistant

<thinking>
I'm weighing three refactor candidates: a repository-style save backend abstraction with disk and web storage implementations that would also support custom save directories and named saves, a command-pattern structure for the GM console that still needs checking, and a session facade that would bundle save, meta, and last-session handling into one static service.

I'm going through the rest of the candidates: a modal coordinator to fold the duplicated escape and close-all logic, event bus signals for language and save completion, a shared style helper since the panel style code is repeated across about ten files, and a stat modifier stack. Then I'll check the GM console and survival stats and count the style duplicates.


</thinking>

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && grep -rln "func _make_style" features scenes common; echo ---; grep -n "func \|match \|\"/\|\t\t\"" features/debug/gm_console.gd | head -80; echo ---; grep -n "func recompute\|max_stamina =\|max_hp =\|func _recompute\|max_eitr =" features/player/survival_stats_component.gd | head; echo ---; grep -rn "KEY_C\b\|KEY_ALT\|KEY_TAB\|KEY_CTRL\|KEY_META\|KEY_F[0-9]" features scenes common | head -20; grep -n "custom_html\|html/" export_presets.cfg**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 0.

Command output:
features/ui/ (9 files)
build_menu.gd
settings_panel.gd
inventory_screen.gd
task_tracker.gd
world_select_panel.gd
pause_menu_overlay.gd
multiplayer_social_panel.gd
item_slot.gd
character_select_panel.gd
---
40 matches in 1 files:

19:func _ready() -> void:
25:func bind_context(player: PlayerController, enemy_spawner: EnemySpawner = nul...
31:func is_allowed() -> bool:
35:func is_open() -> bool:
39:func toggle_console() -> void:
50:func close_console() -> void:
57:func execute_command(raw_line: String) -> String:
65:match cmd:
66:"help":
68:"give":
76:"repair_all":
82:"spawn":
101:"set_skill":
110:"godmode":
113:"nocost":
116:"bots":
119:"set_wind":
127:"weather":
133:"time":
140:"skip_queues":
160:"task_reset":
166:"task_done":
172:"run_smoke_tests":
186:static func run_smoke_tests() -> Array[String]:
254:"res://assets/models/characters/viking.glb",
  +15 more in features/debug/gm_console.gd
---
65:	health_component.max_hp = bh
67:	max_stamina = bs
456:func _recompute_max_pools() -> void:
467:	max_stamina = _get_base_stamina() + stam_bonus
469:	max_eitr = BASE_EITR + eitr_bonus
---
scenes/main_game.gd:95:		if (top_kc == KEY_QUOTELEFT or top_kc == KEY_F5) and gm_console != null and gm_console.is_allowed():
scenes/debug/gm_test_map.gd:108:		if kc == KEY_QUOTELEFT or kc == KEY_F5:
29:html/export_icon=true
30:html/custom_html_shell="res://web/index.html"
31:html/head_include=""
32:html/canvas_resize_policy=2
33:html/focus_canvas_on_start=true
34:html/experimental_virtual_keyboard=false


**Tool Call: File features/debug/gm_console.gd**
Status: Completed

Showing lines 1-186 of 379
1: class_name GMConsole
2: extends CanvasLayer
3: ## Game Master (GM) Debug Console overlay toggled by '~' or 'F5'.
4: ## Gated by OS.is_debug_build() or GameConfig.gm_console_enabled.
5: 
6: signal closed()
7: 
8: const VALID_STATIONS: Array[StringName] = [&"", &"workbench", &"forge", &"stonecutter", &"black_forge", &"cauldron", &"artisan_table"]
9: 
10: var _player: PlayerController = null
11: var _enemy_spawner: EnemySpawner = null
12: var _task_tracker: TaskTracker = null
13: var _root: Control = null
14: var _panel: PanelContainer = null
15: var _log_rtl: RichTextLabel = null
16: var _input: LineEdit = null
17: 
18: 
19: func _ready() -> void:
20: 	layer = 30
21: 	visible = false
22: 	_build_ui()
23: 
24: 
25: func bind_context(player: PlayerController, enemy_spawner: EnemySpawner = null, task_tracker: TaskTracker = null) -> void:
26: 	_player = player
27: 	_enemy_spawner = enemy_spawner
28: 	_task_tracker = task_tracker
29: 
30: 
31: func is_allowed() -> bool:
32: 	return OS.is_debug_build() or GameConfig.gm_console_enabled
33: 
34: 
35: func is_open() -> bool:
36: 	return visible
37: 
38: 
39: func toggle_console() -> void:
40: 	if not is_allowed():
41: 		return
42: 	if visible:
43: 		close_console()
44: 	else:
45: 		visible = true
46: 		if _input != null:
47: 			_input.grab_focus()
48: 
49: 
50: func close_console() -> void:
51: 	if _input != null:
52: 		_input.release_focus()
53: 	visible = false
54: 	closed.emit()
55: 
56: 
57: func execute_command(raw_line: String) -> String:
58: 	var line: String = raw_line.strip_edges()
59: 	if line.is_empty():
60: 		return ""
61: 	var parts: PackedStringArray = line.split(" ", false)
62: 	var cmd: String = parts[0].to_lower()
63: 	var out: String = ""
64: 
65: 	match cmd:
66: 		"help":
67: 			out = "Commands: give <id> [n], repair_all, spawn <enemy> [stars], set_skill <name> <0-100>, godmode [on|off], nocost [on|off], set_wind <0..1>, skip_queues <sec>, bots [on|off], weather <name>, time <0..1>, task_reset, task_done <id>, run_smoke_tests"
68: 		"give":
69: 			if parts.size() < 2 or _player == null:
70: 				out = "Usage: give <item_id> [count]"
71: 			else:
72: 				var iid: StringName = StringName(parts[1])
73: 				var cnt: int = int(parts[2]) if parts.size() >= 3 else 1
74: 				var ok: bool = _player.give_item(iid, maxi(1, cnt))
75: 				out = "Gave %s x%d" % [String(iid), cnt] if ok else "Failed to give '%s' (unknown ID or bag full)." % String(iid)
76: 		"repair_all":
77: 			if _player == null:
78: 				out = "No player bound."
79: 			else:
80: 				var n: int = _player.inventory_component.repair_all_slots()
81: 				out = "Repaired %d item(s)." % n
82: 		"spawn":
83: 			if parts.size() < 2 or _player == null:
84: 				out = "Usage: spawn <enemy_id|boss_id> [stars]"
85: 			else:
86: 				var eid: StringName = StringName(parts[1])
87: 				var stars: int = clampi(int(parts[2]) if parts.size() >= 3 else 0, 0, 2)
88: 				var fwd: Vector3 = -_player.camera.global_transform.basis.z
89: 				var spos: Vector3 = _player.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * 6.0
90: 				spos.y = _player.global_position.y + 0.5
91: 				if ItemDatabase.boss_order.has(eid) and _enemy_spawner != null:
92: 					_enemy_spawner.spawn_forsaken_boss(eid, spos)
93: 					out = "Spawned boss %s" % String(eid)
94: 				else:
95: 					var e: EnemyBase = EnemyBase.new()
96: 					e.configure_archetype(eid, stars)
97: 					var parent_node: Node = _enemy_spawner if _enemy_spawner != null else get_tree().current_scene
98: 					parent_node.add_child(e)
99: 					e.global_position = spos
100: 					out = "Spawned %s (%d★)" % [String(eid), stars]
101: 		"set_skill":
102: 			if parts.size() < 3 or _player == null:
103: 				out = "Usage: set_skill <skill_name> <0-100>"
104: 			else:
105: 				var sname: StringName = StringName(parts[1])
106: 				var lv: int = clampi(int(parts[2]), 0, 100)
107: 				_player.skill_component.levels[sname] = lv
108: 				_player.skill_component.skills_changed.emit()
109: 				out = "Skill '%s' set to %d" % [String(sname), lv]
110: 		"godmode":
111: 			GameConfig.godmode = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.godmode)
112: 			out = "godmode = %s" % str(GameConfig.godmode)
113: 		"nocost":
114: 			GameConfig.nocost = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.nocost)
115: 			out = "nocost = %s" % str(GameConfig.nocost)
116: 		"bots":
117: 			GameConfig.bots_enabled = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.bots_enabled)
118: 			out = "bots_enabled = %s" % str(GameConfig.bots_enabled)
119: 		"set_wind":
120: 			var w: float = clampf(float(parts[1]) if parts.size() >= 2 else 1.0, 0.0, 1.0)
121: 			var dir: Vector2 = Vector2(0.0, -1.0)
122: 			if _player != null:
123: 				var f: Vector3 = -_player.camera.global_transform.basis.z
124: 				dir = Vector2(f.x, f.z)
125: 			WorldClock.set_wind_override(dir, w)
126: 			out = "Wind set to %d%%" % int(round(w * 100.0))
127: 		"weather":
128: 			if parts.size() >= 2:
129: 				WorldClock.set_weather(WorldClock._weather_from_name(parts[1]))
130: 				out = "Weather -> %s" % WorldClock.get_weather_name()
131: 			else:
132: 				out = "Current weather: %s" % WorldClock.get_weather_name()
133: 		"time":
134: 			if parts.size() >= 2:
135: 				WorldClock.time_of_day = clampf(float(parts[1]), 0.0, 0.999)
136: 				WorldClock.time_updated.emit(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
137: 				out = "Time set to %.2f (Day %d)" % [WorldClock.time_of_day, WorldClock.day_number]
138: 			else:
139: 				out = "Time: %.2f (Day %d)" % [WorldClock.time_of_day, WorldClock.day_number]
140: 		"skip_queues":
141: 			var sec: float = float(parts[1]) if parts.size() >= 2 else 60.0
142: 			WorldClock.skip_seconds(sec)
143: 			var count: int = 0
144: 			for node: Node in get_tree().get_nodes_in_group(&"processing_stations"):
145: 				if node is ProcessingStation:
146: 					var ps: ProcessingStation = node as ProcessingStation
147: 					ps.simulate_to_time(WorldClock.get_total_world_seconds(), ps.get_effective_wind_efficiency())
148: 					count += 1
149: 			var hive_count: int = 0
150: 			for node: Node in get_tree().get_nodes_in_group(&"beehives"):
151: 				if node is Beehive:
152: 					var bh: Beehive = node as Beehive
153: 					bh.simulate_to_time(WorldClock.get_total_world_seconds(), sec)
154: 					hive_count += 1
155: 			for node: Node in get_tree().get_nodes_in_group(&"tameable_creatures"):
156: 				var tc: TameableComponent = node.get_node_or_null("TameableComponent") as TameableComponent
157: 				if tc != null:
158: 					tc.tick_simulation(sec, WorldClock.get_total_world_seconds(), false, false)
159: 			out = "Skipped +%.0fs across %d processor(s) and %d beehive(s)." % [sec, count, hive_count]
160: 		"task_reset":
161: 			if _task_tracker != null:
162: 				_task_tracker.reset_tasks()
163: 				out = "Task tracker reset."
164: 			else:
165: 				out = "No TaskTracker bound."
166: 		"task_done":
167: 			if parts.size() >= 2 and _task_tracker != null:
168: 				_task_tracker.complete_task(parts[1])
169: 				out = "Completed task '%s'." % parts[1]
170: 			else:
171: 				out = "Usage: task_done <task_id>"
172: 		"run_smoke_tests":
173: 			var errs: Array[String] = run_smoke_tests()
174: 			if errs.is_empty():
175: 				out = "SMOKE TESTS PASSED (0 errors)!"
176: 			else:
177: 				out = "SMOKE TESTS FAILED (%d errors):\n• %s" % [errs.size(), "\n• ".join(errs)]
178: 		_:
179: 			out = "Unknown command '%s'. Type 'help'." % cmd
180: 
181: 	_append_log("> %s" % line)
182: 	_append_log(out)
183: 	return out
184: 
185: 
186: static func run_smoke_tests() -> Array[String]:

**Tool Call: File features/player/survival_stats_component.gd**
Status: Completed

Showing lines 440-500 of 524
440: 	for slot: FoodSlotState in food_slots:
441: 		food_hp_regen += slot.regen_per_sec
442: 	health_component.heal(food_hp_regen * hp_regen_mult * delta)
443: 
444: 	if _stamina_pause_timer > 0.0:
445: 		_stamina_pause_timer -= delta
446: 	else:
447: 		stamina = minf(max_stamina, stamina + 18.0 * stam_regen_mult * delta)
448: 
449: 	if max_eitr > 0.0:
450: 		if _eitr_pause_timer > 0.0:
451: 			_eitr_pause_timer -= delta
452: 		else:
453: 			eitr = minf(max_eitr, eitr + 9.0 * eitr_regen_mult * delta)
454: 
455: 
456: func _recompute_max_pools() -> void:
457: 	var hp_bonus: float = 0.0
458: 	var stam_bonus: float = 0.0
459: 	var eitr_bonus: float = 0.0
460: 	for slot: FoodSlotState in food_slots:
461: 		hp_bonus += slot.get_effective_health()
462: 		stam_bonus += slot.get_effective_stamina()
463: 		eitr_bonus += slot.get_effective_eitr()
464: 
465: 	if health_component != null:
466: 		health_component.set_max_hp(_get_base_health() + hp_bonus, false)
467: 	max_stamina = _get_base_stamina() + stam_bonus
468: 	stamina = minf(stamina, max_stamina)
469: 	max_eitr = BASE_EITR + eitr_bonus
470: 	eitr = minf(eitr, max_eitr)
471: 
472: 
473: func _emit_hud_update() -> void:
474: 	if health_component == null:
475: 		return
476: 	EventBus.player_vitals_changed.emit(health_component.hp, health_component.max_hp, stamina, max_stamina, eitr, max_eitr)
477: 	var food_payload: Array = []
478: 	for slot: FoodSlotState in food_slots:
479: 		food_payload.append({
480: 			"id": slot.item_id,
481: 			"name": slot.display_name,
482: 			"remaining": slot.remaining_time,
483: 			"total": slot.total_duration,
484: 			"color": slot.icon_color,
485: 			"blinking": slot.can_refresh(),
486: 		})
487: 	EventBus.player_foods_changed.emit(food_payload)
488: 	EventBus.player_status_effects_changed.emit(active_effects.duplicate())
489: 	EventBus.forsaken_power_updated.emit(equipped_forsaken_power, forsaken_active_remaining, forsaken_cooldown_remaining)
490: 	if temperature_system != null:
491: 		EventBus.player_chill_changed.emit(temperature_system.chill_meter, temperature_system.current_stage)
492: 
493: 
494: func serialize() -> Dictionary:
495: 	var foods_arr: Array = []
496: 	for slot: FoodSlotState in food_slots:
497: 		foods_arr.append(slot.serialize())
498: 	return {
499: 		"hp": health_component.hp if health_component != null else _get_base_health(),
500: 		"stamina": stamina,

## Assistant

<thinking>
I'm settling on the refactor scope for item 17 and have picked two patterns. The first is a Command pattern for the GM console, replacing the 110-line match with a registry of string names mapped to callables plus help metadata, so the existing output strings and tests stay intact and help can be generated from the registry. The second is a Strategy pattern for save storage backends, built around a `SaveStorageBackend` interface.

I'm laying out the rest of the plan: a save-backend strategy with disk and web-storage implementations so the save manager can delegate and support custom save locations. I'm also adding a game-session facade with save helpers that removes the duplicated save sequences across screens, and a stat modifier stack for food-based pool recalculation. Last, I'm considering a shared style factory to replace the repeated style functions, keeping an eye on any code that mutates a returned style later.

I'm going to check the style usages for any code that changes a returned style after creation, since sharing a cached instance would break that. If something does mutate it, those callers get a unique copy instead. I'm also planning event bus signals for language and world-save changes, and a policy class to guard browser keys.

I'm planning the language setup for item 1: a language selector in Settings, with the choice saved to a new "general" section in the settings file. I'll also need to update the load and save loops in the profile store, which currently only read four sections. I'm also checking how Godot's auto-translate handles live switching for Labels and Buttons.

Godot's Labels and Buttons should auto-translate their text and refresh on a locale change, so plain translation keys will update live without extra work. Formatted strings still need explicit `tr()` calls and a refresh when the language changes, and I'm checking whether TabContainer titles and LineEdit placeholders behave the same way.

I'm checking whether Godot's locale standardization uses "zh_TW" or "zh_Hant" for Traditional Chinese, since that affects how the language selector maps its codes.

I'm checking how Godot handles the `zh` locale variants, and I'm deciding to map any Chinese locale to `zh_TW` since that's the only Chinese translation we have for now.

I'm checking whether `.po` files need an import step in Godot 4. My understanding is that they're read directly by the translation loader with no `.import` file, and that the export picks them up as ordinary resources, so the web build should bundle them.

I'm checking whether Godot 4.6+ still loads `.po` files directly, and plan to confirm with a headless load of the zh_TW translation. For the Traditional Chinese font, I'm looking for a local Noto CJK copy and whether fontTools is available to build a subset covering the translated characters plus ASCII and fullwidth punctuation, via a regeneration script.

I'm checking how item display names are stored, since I want a localized name getter that pulls from the translation keys. The item database is large, so I'll look at the `ItemData` structure first before deciding how to wire it in.

I'm going to count the item entries to see how big the localization job is, and I'm considering a separate items translation file so the item names stay apart from the UI strings. Godot merges several translation resources per locale, so that works.

Now I'm checking how the item display names are used across the UI, so I can see which places need the localized name getter. I'll search for every `.display_name` reference to get a count before deciding where to wire it in.


</thinking>

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && ls tools; python3 -c "import fontTools; print('fonttools', fontTools.version)"; python3 -c "import brotli; print('brotli ok')"; mdfind -name "NotoSansTC" 2>/dev/null | head; mdfind -name "NotoSansCJK" 2>/dev/null | head; ls /Library/Fonts | head -30; grep -rn "display_name" features scenes common | grep -v "^common/autoloads/item_database.gd" | wc -l; grep -c "_reg\|register" common/autoloads/item_database.gd; sed -n 1,60p common/autoloads/item_database.gd**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 0.

Command output:
rebuild_anim_libraries.gd
rebuild_anim_libraries.gd.uid
Traceback (most recent call last):
  File "<string>", line 1, in <module>
ModuleNotFoundError: No module named 'fontTools'
Traceback (most recent call last):
  File "<string>", line 1, in <module>
ModuleNotFoundError: No module named 'brotli'
Arial Unicode.ttf
     123
1
extends Node
## ItemDatabase Autoload: O(1) StringName-keyed registry of all Valheim Web Edition items,
## crafting/cooking recipes, building pieces, ships, and the 8 Forsaken Bosses.

var items: Dictionary = {} # StringName -> ItemData
var recipes: Array[RecipeData] = []
var build_pieces: Dictionary = {} # StringName -> BuildPieceData
var build_piece_order: Array[StringName] = []
var bosses: Dictionary = {} # StringName -> BossData
var boss_order: Array[StringName] = []


func _ready() -> void:
	_populate_items()
	_assign_item_metadata()
	_populate_recipes()
	_populate_build_pieces()
	_populate_bosses()


func _assign_item_metadata() -> void:
	var emoji_map: Dictionary = {
		&"wood": "🪵", &"stone": "🪨", &"flint": "🔺", &"leather_scraps": "🟫", &"deer_hide": "🦌",
		&"resin": "💧", &"deer_trophy": "🏆", &"core_wood": "🌲", &"copper_ore": "🥉", &"tin_ore": "⬜",
		&"copper": "🟧", &"tin": "🔩", &"bronze": "🟡", &"ancient_seed": "🌱", &"iron_scrap": "⛓️",
		&"iron": "🧱", &"ancient_bark": "🌿", &"withered_bone": "🦴", &"silver_ore": "🪨", &"silver": "⚪",
		&"wolf_pelt": "🐺", &"dragon_egg": "🥚", &"black_metal_scrap": "🟩", &"black_metal": "💎",
		&"fuling_totem": "🗿", &"chitin": "🐚", &"black_marble": "⬛", &"yggdrasil_wood": "🌳",
		&"refined_eitr": "🔮", &"sealbreaker": "🗝️", &"flametal_ore": "🌋", &"flametal": "🔥",
		&"ashwood": "🪵", &"faders_bell": "🔔", &"frost_alloy": "❄️", &"jotunn_heart": "💙",
		&"coal": "🔥", &"surtling_core": "☄️", &"flax": "🌾", &"linen_thread": "🧵",
		&"barley": "🌾", &"barley_flour": "🥖", &"wood_arrow": "🏹", &"bone_bolt": "➹",
		&"raw_meat": "🥩", &"raspberry": "🍓", &"honey": "🍯", &"cooked_boar_meat": "🍖",
		&"cooked_deer_meat": "🥩", &"queens_jam": "🫙", &"sausages": "🌭", &"lox_meat_pie": "🥧",
		&"cloudberry": "🫐", &"seeker_aspic": "🍮", &"stuffed_mushroom": "🍄", &"poison_resist_mead": "🧪",
		&"hammer": "🔨", &"stone_axe": "🪓", &"club": "🏏", &"flint_spear": "🔱", &"flint_knife": "🗡️",
		&"antler_pickaxe": "⛏️", &"bronze_sword": "⚔️", &"bronze_axe": "🪓", &"bronze_atgeir": "🔱",
		&"iron_mace": "🔨", &"silver_sword": "⚔️", &"blackmetal_sword": "⚔️", &"crude_bow": "🏹",
		&"finewood_bow": "🏹", &"arbalest": "🏹", &"staff_of_embers": "🔥", &"staff_of_frost": "❄️",
		&"staff_of_protection": "🛡️", &"wood_shield": "🛡️", &"bronze_buckler": "🛡️",
		&"iron_buckler": "🛡️", &"silver_shield": "🛡️", &"rag_tunic": "👕", &"leather_tunic": "🧥",
		&"leather_helm": "🪖", &"bronze_cuirass": "🦺", &"wolf_fur_cape": "🧣",
		&"hard_antler": "🦌", &"swamp_key": "🗝️", &"wishbone": "🦴", &"dragon_tear": "💧",
		&"torn_spirit": "👻", &"queen_drop": "👑", &"ashlands_relic": "🏺", &"crown_of_valheim": "👑",
		&"wisplight": "✨",
		&"queen_bee": "🐝", &"red_mushroom": "🍄", &"blueberry": "🫐", &"carrot": "🥕",
		&"turnip": "🥔", &"onion": "🧅", &"neck_tail": "🦎",
		&"butcher_knife": "🔪", &"lox_saddle": "🐴", &"dead_raiser": "💀",
		&"coins": "🪙", &"amber": "🟠", &"amber_pearl": "🟡", &"ruby": "♦️",
		&"feathers": "🪶", &"fine_wood": "🪵", &"chain": "⛓️", &"entrails": "🥩",
		&"obsidian": "⬛", &"yellow_mushroom": "🍄", &"bronze_nails": "🔩",
		&"flint_arrow": "🏹", &"frost_arrow": "🏹", &"needle": "📌",
		&"turnip_seeds": "🌱", &"onion_seeds": "🌱",
	}
	for id_var: Variant in items.keys():
		var id: StringName = id_var as StringName
		var it: ItemData = items[id]
		if emoji_map.has(id):
			it.emoji_icon = String(emoji_map[id])
		elif it.category == ItemData.Category.TROPHY:


## Assistant

<thinking>
I'm checking whether fonttools is installed, and it isn't. Getting it and the Noto Sans TC font needs network access, which the sandbox blocks, so I'd have to use BypassSandbox. Godot can't subset fonts on its own, so that network step is unavoidable.

I'm going to grab a font file from Google Fonts or the notofonts GitHub, then subset it to the characters the game uses. Both downloads need network access, so they'll have to go through BypassSandbox. Before that, I'll set up the plan: save backend first, then the session facade and pause UI, the browser key guard, localization with the font, and finally the refactors, tests, and docs.


</thinking>

**Tool Call: Run update_steps**
Status: Completed

**Tool Call: pip3 install --user fonttools brotli 2>&1 | tail -3**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 0.

Command output:
error: pip's `--user` is unsupported (use a virtual environment instead)


**Tool Call: python3 -m venv /tmp/fontenv && /tmp/fontenv/bin/pip install fonttools brotli 2>&1 | tail -2**
Status: Completed

Duration: 11s
Command exited with code 0.

Command output:
ERROR: Could not find a version that satisfies the requirement fonttools (from versions: none)
ERROR: No matching distribution found for fonttools


## Assistant

<thinking>
I'm going to start writing code now and lay out the save backend first. For item 13 I'm planning a `SaveStorageBackend` base class in `common/persistence/save_storage_backend.gd`, extending RefCounted, with virtual methods for write, read, listing, delete, and existence checks.

Now I'm sketching out the disk and web backends, with atomic writes for the disk side, and then planning how SaveManager picks a backend, sets the save directory, and opens the save folder.

Now I'm working out how the save name and display name should be handled, since the sanitizer may be stripping Chinese characters.

Now I'm working out a shared name sanitizer, since Chinese save names would be stripped by the current identifier check. I'll allow Unicode characters while blocking path-unsafe ones, and put that rule in one `SaveNames.sanitize` function so SaveManager and ProfileStore stay consistent.

Now I'm checking whether the existing tests cover the sanitizer, since I want to merge the duplicate name logic. I also want Save As: a separate save name, a new save from the current world state, and later autosaves going to that name. The world list would then show saves by name.

Now I'm looking at where ProfileStore keeps its world metadata, since it currently uses a fixed path and would need to follow the save directory SaveManager is configured to use.

Now I'm checking whether the save-name sanitizer and the save-directory references in the tests rely on the old fixed paths, before I move the world metadata over to the configurable save location.


</thinking>

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && grep -n "SaveManager\.\|ProfileStore\.\|SAVE_DIR\|WORLD_DIR\|_sanitize" tests/test_runner.gd | head -60; grep -rn "SAVE_DIR\|WORLD_DIR\|WEB_STORAGE_PREFIX" features scenes common | grep -v "save_manager.gd\|profile_store.gd"**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 1.

There were sandbox errors that may or may not be related to the failure. If you think the failure is because of running in the sandbox, you can run the command again with `BypassSandbox` set to true to request explicit user permission.

Command output:
56:	var seed_a: int = SaveManager.hash_seed_string("ODIN-742")
155:	var seed_val: int = SaveManager.start_new_world("TestWorld_Auto", "VALHALLA-99")
156:	SaveManager.record_harvestable_removed("0,0", "0,0_p1")
157:	SaveManager.mark_boss_defeated(&"eikthyr")
158:	SaveManager.mark_trophy_hung(&"eikthyr")
159:	var json_export: String = SaveManager.export_vweb_json({"hp": 77.0})
160:	SaveManager.start_new_world("Blank", "0")
161:	_assert(SaveManager.import_vweb_json(json_export), "Export/import .vweb JSON delta save succeeds")
162:	_assert(SaveManager.active_world_seed == seed_val, "Restored world seed matches")
163:	_assert(SaveManager.is_harvestable_removed("0,0", "0,0_p1"), "Removed harvestable delta persisted")
164:	_assert(SaveManager.is_trophy_hung(&"eikthyr"), "Hung boss trophy delta persisted")
294:	SaveManager.start_new_world("HeadlessSmoke", "ODIN-742")
393:		_assert(SaveManager.is_harvestable_removed(target_chunk.chunk_key, h_uid), "remove_harvestable delta records & removes node")
398:	_assert(SaveManager.is_trophy_hung(&"eikthyr") and trophy_vis != null and trophy_vis.visible, "hang_trophy delta reveals boss trophy on Sacrificial Stones")
1292:	SaveManager.start_new_world("V7DungeonTest", "CRYPT-7")
1439:	var cdata: Dictionary = ProfileStore.make_default_character("TestV7")
1440:	var cid: String = ProfileStore.save_character(cdata)
1441:	var loaded_c: Dictionary = ProfileStore.load_character(cid)
1443:	ProfileStore.delete_character(cid)
1444:	var cfg: Dictionary = ProfileStore.default_settings()
1446:	var prev_cfg: Dictionary = ProfileStore.load_settings()
1447:	ProfileStore.save_settings(cfg)
1448:	var loaded_cfg: Dictionary = ProfileStore.load_settings()
1450:	ProfileStore.save_settings(prev_cfg)


## Assistant



Network is blocked in the sandbox; installing the font-subsetting tools needs network access.

**Tool Call: /tmp/fontenv/bin/pip install fonttools brotli 2>&1 | tail -2**
Status: Completed

Command exited with code 0.

Command output:
WARNING: You are using pip version 21.2.4; however, version 26.0.1 is available.
You should consider upgrading via the '/private/tmp/fontenv/bin/python3 -m pip install --upgrade pip' command.


**Tool Call: mkdir -p /tmp/cjkfont && cd /tmp/cjkfont && curl -sSL -o NotoSansTC-Regular.otf https://github.com/notofonts/noto-cjk/raw/main/Sans/SubsetOTF/TC/NotoSansTC-Regular.otf && curl -sSL -o LICENSE https://raw.githubusercontent.com/notofonts/noto-cjk/main/Sans/LICENSE && ls -la**
Status: Completed

A pre-tool hook changed the arguments of this tool call before it ran. Changed: CommandLine.

Command exited with code 0.

Command output:
644  LICENSE  4.2K
644  NotoSansTC-Regular.otf  5.4M


## Assistant

<thinking>
I'm starting on the persistence layer now, with a save name policy class that sanitizes names in a unicode-safe way and a set of storage backends for disk and web.

Sanitize, I'm thinking: keep each character only if its code is at least 32 and it isn't one of the path or filesystem-reserved symbols, and treat "." as unsafe too since meta-file suffixes depend on it. ASCII letters, digits, underscore, hyphen and space stay, with spaces becoming underscores, and any non-ASCII character that isn't whitespace or a control character gets through as well. That keeps ASCII behavior identical while allowing unicode names. I'll keep the left-32 truncation.

Writing the disk save backend now, with a root directory that gets normalized and a path builder for each save name.

Still working through the rest of the disk write: if the rename doesn't succeed, I'll remove the target and try again, and then the save path and root display get resolved to global paths.

Next I'm wiring up SaveManager: it picks a storage backend on startup, using localStorage on web and the disk backend elsewhere, and the backend can be swapped out for tests.

Still wiring up the SaveManager API, adding a save-directory setter and a few display helpers alongside the world save calls.

Now I'm making the persistence code pull its save location from the active backend instead of a fixed constant. The world-list size lookup will go through the backend too, so web and desktop both get correct sizes.

I'm settling the migration behavior first: changing the location copies the existing save and meta files over to the new folder instead of moving them. Then I'm laying out the in-game Save As dialog, with a name field prefilled from the active world and a location row that offers Change and Open Folder on desktop, or Download on web.

Next I'm adding the Save As dialog's buttons for saving and cancelling, with a status line that shows where the file ended up, and having it emit a signal with the chosen name. Then I'm adding a location row to the world select panel in the Solo tab, with Change and Open Folder buttons, and having the selected world's status show its full path. Last, I'm sketching a GameSession facade whose save_now wraps the player's serialized state and records the world meta when asked to.

Next I'm writing the save_now and save_as facade methods, plus a record step that stores world meta and session info. I'm also noting that exit should keep the original seed text rather than overwriting it with the numeric seed.

Next I'm looking at the bed save call in build_piece.gd, which goes straight to SaveManager with the serialized player state. I'm weighing whether to leave it as is or route it through GameSession.save_now, since that function expects a PlayerController and build_piece is a generic node.

Now I'm settling the save-location wiring and the GameSession facade, which will pass the player node and serialize it. I'll keep the bed save path in mind too, then move on to writing the persistence code.


</thinking>



Now let me write the persistence layer (Strategy pattern backends + unicode-safe save-name policy).

**Tool Call: File common/persistence/save\_name\_policy.gd**
Status: Completed

Diff: /Users/momo1971/valheim-web-open-world-rpg-godot/common/persistence/save_name_policy.gd
```
class_name SaveNamePolicy
extends RefCounted
## Single source of truth for turning user-typed save / world / character names into
## file-system- and localStorage-safe keys (shared by SaveManager & ProfileStore).
## ASCII behaviour is unchanged from V7 (letters, digits, `_`, `-`, spaces -> `_`), and
## non-ASCII letters (e.g. Traditional Chinese 「米德加德」) are now preserved so localized
## players can name their worlds in their own language.

const MAX_LENGTH: int = 32
const FORBIDDEN: String = "/\\:*?\"<>|.%#&'`~^{}[];,=+!@$()"


static func sanitize(raw: String, fallback: String = "Midgard") -> String:
	var cleaned: String = raw.strip_edges()
	var out: String = ""
	for i: int in range(cleaned.length()):
		var code: int = cleaned.unicode_at(i)
		var ch: String = cleaned.substr(i, 1)
		if _is_allowed(code, ch):
			out += ch
	out = out.strip_edges().replace(" ", "_")
	return fallback if out.is_empty() else out.left(MAX_LENGTH)


static func _is_allowed(code: int, ch: String) -> bool:
	if code < 32 or code == 127:
		return false
	if code > 127:
		# Keep any printable non-ASCII glyph (CJK, accented Latin, Cyrillic...), drop
		# full-width / ideographic spaces and invisible format characters.
		return code != 0x3000 and code != 0x00A0 and not (code >= 0x2000 and code <= 0x200F) and code != 0xFEFF
	if FORBIDDEN.contains(ch):
		return false
	return ch == "_" or ch == "-" or ch == " " or (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)

```


**Tool Call: File common/persistence/save\_storage\_backend.gd**
Status: Completed

Diff: /Users/momo1971/valheim-web-open-world-rpg-godot/common/persistence/save_storage_backend.gd
```
class_name SaveStorageBackend
extends RefCounted
## Strategy interface for where world saves physically live.
## SaveManager talks only to this API, so desktop disk folders, browser localStorage,
## a temp folder in tests, or a future dedicated-server DB are all swappable without
## touching gameplay code (Strategy + Repository pattern, see doc/design/refactor_v8.md).

const FILE_EXT: String = ".vweb"


## Short machine id of the backend (`&"disk"`, `&"web_local_storage"`).
func get_kind() -> StringName:
	return &"abstract"


## Create folders / probe storage. Returns false if the location is unusable.
func ensure_ready() -> bool:
	return false


## Directory that also hosts `<name>.meta.json` cards and `.bak` backups.
func get_root_dir() -> String:
	return "user://worlds/"


## Human-readable location shown in the UI (absolute OS path or browser storage key).
func get_root_display() -> String:
	return get_root_dir()


func describe_location(_save_name: String) -> String:
	return ""


func write_payload(_save_name: String, _payload: Dictionary) -> bool:
	return false


func read_payload(_save_name: String) -> Dictionary:
	return {}


func list_saves() -> PackedStringArray:
	return PackedStringArray()


func has_save(save_name: String) -> bool:
	return list_saves().has(save_name)


func delete_save(_save_name: String) -> bool:
	return false


func get_size_bytes(_save_name: String) -> int:
	return 0


## Whether the player may pick a different folder for this backend.
func supports_custom_location() -> bool:
	return false

```


**Tool Call: File common/persistence/disk\_save\_backend.gd**
Status: Completed

Diff: /Users/momo1971/valheim-web-open-world-rpg-godot/common/persistence/disk_save_backend.gd
```
class_name DiskSaveBackend
extends SaveStorageBackend
## Desktop / headless save strategy: binary `store_var` files in a configurable folder
## (default `user://worlds/`, or any absolute folder the player picks in Save As).
## Writes are atomic (`<name>.vweb.tmp` -> rename) so a crash mid-save never corrupts
## the previous good save.

var root_dir: String = "user://worlds/"


func _init(dir: String = "user://worlds/") -> void:
	root_dir = normalize_dir(dir)


static func normalize_dir(dir: String) -> String:
	var d: String = dir.strip_edges().replace("\\", "/")
	if d.is_empty():
		d = "user://worlds/"
	if not d.ends_with("/"):
		d += "/"
	return d


func get_kind() -> StringName:
	return &"disk"


func ensure_ready() -> bool:
	if DirAccess.dir_exists_absolute(root_dir):
		return true
	return DirAccess.make_dir_recursive_absolute(root_dir) == OK


func get_root_dir() -> String:
	return root_dir


func get_root_display() -> String:
	return ProjectSettings.globalize_path(root_dir)


func path_for(save_name: String) -> String:
	return root_dir + save_name + FILE_EXT


func describe_location(save_name: String) -> String:
	return ProjectSettings.globalize_path(path_for(save_name))


func supports_custom_location() -> bool:
	return true


func write_payload(save_name: String, payload: Dictionary) -> bool:
	if not ensure_ready():
		push_error("DiskSaveBackend: save folder is not writable: " + root_dir)
		return false
	var final_path: String = path_for(save_name)
	var tmp_path: String = final_path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("DiskSaveBackend: failed to open save file for writing: " + tmp_path)
		return false
	file.store_var(payload, false)
	file.close()
	if FileAccess.file_exists(final_path):
		DirAccess.remove_absolute(final_path)
	if DirAccess.rename_absolute(tmp_path, final_path) != OK:
		push_error("DiskSaveBackend: failed to finalize save: " + final_path)
		return false
	return true


func read_payload(save_name: String) -> Dictionary:
	var path: String = path_for(save_name)
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data: Variant = file.get_var(false)
	file.close()
	if data is Dictionary:
		return data as Dictionary
	return {}


func list_saves() -> PackedStringArray:
	var worlds: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(root_dir)
	if dir == null:
		return worlds
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(FILE_EXT):
			worlds.append(fname.trim_suffix(FILE_EXT))
		fname = dir.get_next()
	dir.list_dir_end()
	return worlds


func has_save(save_name: String) -> bool:
	return FileAccess.file_exists(path_for(save_name))


func delete_save(save_name: String) -> bool:
	var path: String = path_for(save_name)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


func get_size_bytes(save_name: String) -> int:
	var path: String = path_for(save_name)
	if not FileAccess.file_exists(path):
		return 0
	var rf: FileAccess = FileAccess.open(path, FileAccess.READ)
	if rf == null:
		return 0
	var sz: int = int(rf.get_length())
	rf.close()
	return sz


## Copies every save, meta card and backup into `target_dir` (non-destructive migration
## used when the player moves their save location). Returns the number of files copied.
func copy_all_to(target_dir: String) -> int:
	var dst_root: String = normalize_dir(target_dir)
	if DirAccess.make_dir_recursive_absolute(dst_root) != OK and not DirAccess.dir_exists_absolute(dst_root):
		return 0
	var dir: DirAccess = DirAccess.open(root_dir)
	if dir == null:
		return 0
	var copied: int = 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		var is_save_file: bool = fname.ends_with(FILE_EXT) or fname.ends_with(".meta.json") or fname.ends_with(".bak")
		if not dir.current_is_dir() and is_save_file and not FileAccess.file_exists(dst_root + fname):
			if DirAccess.copy_absolute(root_dir + fname, dst_root + fname) == OK:
				copied += 1
		fname = dir.get_next()
	dir.list_dir_end()
	return copied

```


**Tool Call: File common/persistence/web\_storage\_save\_backend.gd**
Status: Completed

Diff: /Users/momo1971/valheim-web-open-world-rpg-godot/common/persistence/web_storage_save_backend.gd
```
class_name WebStorageSaveBackend
extends SaveStorageBackend
## Browser save strategy: JSON payloads in `window.localStorage` under
## `valheim_web_save_<name>` plus a `__index` key. World meta cards stay in the
## IndexedDB-backed `user://worlds/` folder. If localStorage is unavailable (privacy
## mode), it transparently falls back to a DiskSaveBackend on `user://`.

const STORAGE_PREFIX: String = "valheim_web_save_"
const INDEX_KEY: String = "__index"

var _fallback: DiskSaveBackend = null


func _init(meta_dir: String = "user://worlds/") -> void:
	_fallback = DiskSaveBackend.new(meta_dir)


func get_kind() -> StringName:
	return &"web_local_storage"


func _storage() -> JavaScriptObject:
	if not OS.has_feature("web"):
		return null
	return JavaScriptBridge.get_interface("localStorage")


func ensure_ready() -> bool:
	_fallback.ensure_ready()
	return true


func get_root_dir() -> String:
	return _fallback.get_root_dir()


func get_root_display() -> String:
	if _storage() == null:
		return _fallback.get_root_display()
	return "Browser localStorage (%s*)" % STORAGE_PREFIX


func describe_location(save_name: String) -> String:
	if _storage() == null:
		return _fallback.describe_location(save_name)
	return "Browser localStorage > %s%s" % [STORAGE_PREFIX, save_name]


func write_payload(save_name: String, payload: Dictionary) -> bool:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.write_payload(save_name, payload)
	storage.setItem(STORAGE_PREFIX + save_name, JSON.stringify(payload))
	var existing: PackedStringArray = list_saves()
	if not existing.has(save_name):
		existing.append(save_name)
		storage.setItem(STORAGE_PREFIX + INDEX_KEY, JSON.stringify(Array(existing)))
	return true


func read_payload(save_name: String) -> Dictionary:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.read_payload(save_name)
	var raw: Variant = storage.getItem(STORAGE_PREFIX + save_name)
	if raw is String and not String(raw).is_empty():
		var parsed: Variant = JSON.parse_string(String(raw))
		if parsed is Dictionary:
			return parsed as Dictionary
	return {}


func list_saves() -> PackedStringArray:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.list_saves()
	var worlds: PackedStringArray = PackedStringArray()
	var index_raw: Variant = storage.getItem(STORAGE_PREFIX + INDEX_KEY)
	if index_raw is String and not String(index_raw).is_empty():
		var parsed: Variant = JSON.parse_string(String(index_raw))
		if parsed is Array:
			for item: Variant in parsed:
				worlds.append(String(item))
	return worlds


func delete_save(save_name: String) -> bool:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.delete_save(save_name)
	storage.removeItem(STORAGE_PREFIX + save_name)
	var existing: PackedStringArray = list_saves()
	var idx: int = existing.find(save_name)
	if idx < 0:
		return false
	existing.remove_at(idx)
	storage.setItem(STORAGE_PREFIX + INDEX_KEY, JSON.stringify(Array(existing)))
	return true


func get_size_bytes(save_name: String) -> int:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.get_size_bytes(save_name)
	var raw: Variant = storage.getItem(STORAGE_PREFIX + save_name)
	if raw is String:
		return String(raw).to_utf8_buffer().size()
	return 0

```


## Assistant

<thinking>
I'm going to rewrite SaveManager so it runs on the backend, keeping its existing SAVE_DIR and WEB_STORAGE_PREFIX constants and its public interface the same, and then lay out the updated sections of the file.


</thinking>



Now update `SaveManager` to delegate to the backend and add Save As / location features.

**Tool Call: File common/autoloads/save\_manager.gd**
Status: Completed

Diff: /Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/save_manager.gd
```
extends Node
## SaveManager Autoload: Delta-only procedural world persistence (Seed + deltas + player state).
## Storage is delegated to a pluggable `SaveStorageBackend` strategy:
## - Desktop: `DiskSaveBackend` (atomic binary `.vweb` files in a player-chosen folder,
##   default `user://worlds/`, persisted in `user://settings.cfg [saves] directory`).
## - Web: `WebStorageSaveBackend` (localStorage JSON) + `.vweb` JSON download/export.
## V8 adds named saves (`save_world_as`) and save-location management.

const SAVE_VERSION: int = 1
const SAVE_DIR: String = "user://worlds/"
const WEB_STORAGE_PREFIX: String = WebStorageSaveBackend.STORAGE_PREFIX
const SETTINGS_PATH: String = "user://settings.cfg"

signal save_completed(world_name: String, success: bool)
signal save_location_changed(display_path: String)

var storage: SaveStorageBackend = null
var last_save_location: String = ""

var active_world_name: String = "Midgard"
var active_world_seed: int = 133742
var world_deltas: Dictionary = {
	"removed_harvestables": {}, # chunk_key -> Array[String] of harvestable IDs
	"placed_buildings": [], # Array[Dictionary] of build pieces
	"hung_trophies": [], # Array[String] of boss IDs hung at Sacrificial Stones
	"defeated_bosses": [], # Array[String] of boss IDs defeated
	"discovered_zones": {}, # "cx,cz" -> true
	"discovered_boss_altars": {}, # boss_id -> {"x": float, "z": float}
	"gravestones": [], # Array[Dictionary]
	"ships": [], # Array[Dictionary]
	"dungeons": {}, # dungeon_id -> sparse delta Dictionary
	"poi_chests": {}, # chest_uid -> Array[Dictionary]
}
var player_state: Dictionary = {}
var has_unsaved_changes: bool = false


func _ready() -> void:
	if storage == null:
		storage = _create_default_backend()
	if not storage.ensure_ready() and storage.get_kind() == &"disk":
		push_warning("SaveManager: configured save folder unusable, falling back to %s" % SAVE_DIR)
		storage = DiskSaveBackend.new(SAVE_DIR)
		storage.ensure_ready()


func _create_default_backend() -> SaveStorageBackend:
	if OS.has_feature("web"):
		return WebStorageSaveBackend.new(SAVE_DIR)
	return DiskSaveBackend.new(_load_configured_directory())


## Dependency injection hook (tests, future dedicated-server DB backend).
func set_storage_backend(backend: SaveStorageBackend) -> void:
	if backend == null:
		return
	storage = backend
	storage.ensure_ready()
	save_location_changed.emit(storage.get_root_display())


# --- Save location -------------------------------------------------------------------

func supports_custom_location() -> bool:
	return storage != null and storage.supports_custom_location() and not OS.has_feature("web")


## Folder (Godot path) where `.vweb`, `.meta.json` and `.bak` files live.
func get_save_directory() -> String:
	return storage.get_root_dir() if storage != null else SAVE_DIR


## Absolute OS folder (desktop) or browser storage description (web) for the UI.
func get_save_directory_display() -> String:
	return storage.get_root_display() if storage != null else ProjectSettings.globalize_path(SAVE_DIR)


## Where the given (or active) world is / will be written.
func get_save_path_display(world_name: String = "") -> String:
	var wn: String = active_world_name if world_name.is_empty() else _sanitize_world_name(world_name)
	return storage.describe_location(wn) if storage != null else ""


func get_save_size_bytes(world_name: String) -> int:
	return storage.get_size_bytes(_sanitize_world_name(world_name)) if storage != null else 0


## Moves future saves to `new_dir` (desktop only). Existing saves are copied, never deleted.
## Returns "" on success or a translation key describing the error.
func set_save_directory(new_dir: String, migrate_existing: bool = true, persist: bool = true) -> String:
	if not supports_custom_location():
		return "SAVE_ERR_LOCATION_UNSUPPORTED"
	var target: String = DiskSaveBackend.normalize_dir(new_dir)
	if target == get_save_directory():
		return ""
	var candidate: DiskSaveBackend = DiskSaveBackend.new(target)
	if not candidate.ensure_ready() or not _probe_writable(target):
		return "SAVE_ERR_LOCATION_NOT_WRITABLE"
	if migrate_existing and storage is DiskSaveBackend:
		(storage as DiskSaveBackend).copy_all_to(target)
	storage = candidate
	if persist:
		_persist_configured_directory(target)
	save_location_changed.emit(storage.get_root_display())
	return ""


func reset_save_directory() -> String:
	return set_save_directory(SAVE_DIR, true, true)


func open_save_folder() -> bool:
	if OS.has_feature("web") or storage == null:
		return false
	return OS.shell_open(ProjectSettings.globalize_path(storage.get_root_dir())) == OK


## Web: triggers a browser download of the active world as `<name>.vweb` JSON.
func download_save_file(current_player_state: Dictionary) -> bool:
	if not OS.has_feature("web"):
		return false
	var json_text: String = export_vweb_json(current_player_state)
	JavaScriptBridge.download_buffer(json_text.to_utf8_buffer(), active_world_name + ".vweb", "application/json")
	return true


func _probe_writable(dir: String) -> bool:
	var probe: String = dir + ".write_probe"
	var f: FileAccess = FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("ok")
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _load_configured_directory() -> String:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return SAVE_DIR
	var d: String = String(cf.get_value("saves", "directory", SAVE_DIR))
	return SAVE_DIR if d.strip_edges().is_empty() else d


func _persist_configured_directory(dir: String) -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("saves", "directory", dir)
	cf.save(SETTINGS_PATH)


# --- World lifecycle -----------------------------------------------------------------

func start_new_world(world_name: String, seed_input: String) -> int:
	active_world_name = _sanitize_world_name(world_name)
	active_world_seed = hash_seed_string(seed_input)
	world_deltas = {
		"removed_harvestables": {},
		"placed_buildings": [],
		"hung_trophies": [],
		"defeated_bosses": [],
		"discovered_zones": {},
		"discovered_boss_altars": {},
		"gravestones": [],
		"ships": [],
		"dungeons": {},
		"poi_chests": {},
	}
	player_state = {}
	has_unsaved_changes = true
	return active_world_seed


static func hash_seed_string(seed_text: String) -> int:
	var trimmed: String = seed_text.strip_edges()
	if trimmed.is_empty():
		return randi()
	if trimmed.is_valid_int():
		return trimmed.to_int()
	# Deterministic FNV-1a 64-bit inspired hash
	var h: int = 1469598103934665603
	for i: int in range(trimmed.length()):
		h = (h ^ trimmed.unicode_at(i)) * 1099511628211
	return absi(h) & 0x7FFFFFFF


func record_harvestable_removed(chunk_key: String, node_uid: String) -> void:
	var removed_map: Dictionary = world_deltas["removed_harvestables"]
	if not removed_map.has(chunk_key):
		removed_map[chunk_key] = []
	var arr: Array = removed_map[chunk_key]
	if not arr.has(node_uid):
		arr.append(node_uid)
		has_unsaved_changes = true


func is_harvestable_removed(chunk_key: String, node_uid: String) -> bool:
	var removed_map: Dictionary = world_deltas["removed_harvestables"]
	if not removed_map.has(chunk_key):
		return false
	return (removed_map[chunk_key] as Array).has(node_uid)


func record_building_placed(entry: Dictionary) -> void:
	(world_deltas["placed_buildings"] as Array).append(entry)
	has_unsaved_changes = true


func remove_building_by_uid(uid: String) -> void:
	var list: Array = world_deltas["placed_buildings"]
	for i: int in range(list.size() - 1, -1, -1):
		if String(list[i].get("uid", "")) == uid:
			list.remove_at(i)
			has_unsaved_changes = true


func mark_zone_discovered(chunk_coords: Vector2i) -> void:
	var key: String = "%d,%d" % [chunk_coords.x, chunk_coords.y]
	var zones: Dictionary = world_deltas["discovered_zones"]
	if not zones.has(key):
		zones[key] = true
		has_unsaved_changes = true


func is_zone_discovered(chunk_coords: Vector2i) -> bool:
	var key: String = "%d,%d" % [chunk_coords.x, chunk_coords.y]
	return (world_deltas["discovered_zones"] as Dictionary).has(key)


func mark_boss_defeated(boss_id: StringName) -> void:
	var arr: Array = world_deltas["defeated_bosses"]
	var s: String = String(boss_id)
	if not arr.has(s):
		arr.append(s)
		has_unsaved_changes = true


func mark_trophy_hung(boss_id: StringName) -> void:
	var arr: Array = world_deltas["hung_trophies"]
	var s: String = String(boss_id)
	if not arr.has(s):
		arr.append(s)
		has_unsaved_changes = true


func is_trophy_hung(boss_id: StringName) -> bool:
	return (world_deltas["hung_trophies"] as Array).has(String(boss_id))


func discover_boss_altar(boss_id: StringName, world_pos: Vector3) -> void:
	var map: Dictionary = world_deltas["discovered_boss_altars"]
	map[String(boss_id)] = {"x": world_pos.x, "z": world_pos.z}
	has_unsaved_changes = true


func record_ship_spawned(entry: Dictionary) -> void:
	var ships: Array = world_deltas["ships"]
	var uid: String = String(entry.get("uid", ""))
	if uid.is_empty():
		return
	for i: int in range(ships.size()):
		if ships[i] is Dictionary and String((ships[i] as Dictionary).get("uid", "")) == uid:
			ships[i] = entry.duplicate(true)
			has_unsaved_changes = true
			return
	ships.append(entry.duplicate(true))
	has_unsaved_changes = true


func update_ship_transform(uid: String, pos: Vector3, rot_y: float) -> void:
	var ships: Array = world_deltas["ships"]
	for i: int in range(ships.size()):
		if ships[i] is Dictionary and String((ships[i] as Dictionary).get("uid", "")) == uid:
			var entry: Dictionary = ships[i] as Dictionary
			entry["pos"] = [pos.x, pos.y, pos.z]
			entry["rot_y"] = rot_y
			has_unsaved_changes = true
			return


func build_save_payload(current_player_state: Dictionary) -> Dictionary:
	player_state = current_player_state.duplicate(true)
	return {
		"version": SAVE_VERSION,
		"world_name": active_world_name,
		"world_seed": active_world_seed,
		"clock": WorldClock.serialize(),
		"deltas": world_deltas.duplicate(true),
		"player": player_state.duplicate(true),
		"timestamp": Time.get_unix_time_from_system(),
	}


func save_world(current_player_state: Dictionary) -> bool:
	var payload: Dictionary = build_save_payload(current_player_state)
	var success: bool = storage != null and storage.write_payload(active_world_name, payload)
	if success:
		has_unsaved_changes = false
		last_save_location = storage.describe_location(active_world_name)
	save_completed.emit(active_world_name, success)
	EventBus.world_saved.emit(active_world_name, last_save_location, success)
	return success


## "Save As": re-labels the active world under `save_name` and writes it there.
## Future autosaves continue into the new name. Returns false on empty/failed writes.
func save_world_as(save_name: String, current_player_state: Dictionary) -> bool:
	var clean: String = _sanitize_world_name(save_name)
	var previous: String = active_world_name
	active_world_name = clean
	var ok: bool = save_world(current_player_state)
	if not ok:
		active_world_name = previous
	return ok


func has_saved_world(world_name: String) -> bool:
	return storage != null and storage.has_save(_sanitize_world_name(world_name))


func delete_saved_world(world_name: String) -> bool:
	return storage != null and storage.delete_save(_sanitize_world_name(world_name))


func load_world(world_name: String) -> bool:
	var clean_name: String = _sanitize_world_name(world_name)
	var payload: Dictionary = storage.read_payload(clean_name) if storage != null else {}
	if payload.is_empty():
		return false
	return apply_save_payload(payload)


func apply_save_payload(payload: Dictionary) -> bool:
	if not payload.has("world_seed"):
		return false
	active_world_name = _sanitize_world_name(String(payload.get("world_name", "Midgard")))
	active_world_seed = int(payload.get("world_seed", 133742))

	var loaded_deltas: Dictionary = payload.get("deltas", {})
	world_deltas = {
		"removed_harvestables": loaded_deltas.get("removed_harvestables", {}),
		"placed_buildings": loaded_deltas.get("placed_buildings", []),
		"hung_trophies": loaded_deltas.get("hung_trophies", []),
		"defeated_bosses": loaded_deltas.get("defeated_bosses", []),
		"discovered_zones": loaded_deltas.get("discovered_zones", {}),
		"discovered_boss_altars": loaded_deltas.get("discovered_boss_altars", {}),
		"gravestones": loaded_deltas.get("gravestones", []),
		"ships": loaded_deltas.get("ships", []),
		"dungeons": loaded_deltas.get("dungeons", {}),
		"poi_chests": loaded_deltas.get("poi_chests", {}),
	}
	player_state = payload.get("player", {})
	if payload.has("clock"):
		WorldClock.deserialize(payload["clock"])
	has_unsaved_changes = false
	return true


func list_saved_worlds() -> PackedStringArray:
	return storage.list_saves() if storage != null else PackedStringArray()


func export_vweb_json(current_player_state: Dictionary) -> String:
	var payload: Dictionary = build_save_payload(current_player_state)
	return JSON.stringify(payload, "\t")


func import_vweb_json(json_text: String) -> bool:
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return false
	return apply_save_payload(parsed as Dictionary)


func _sanitize_world_name(raw: String) -> String:
	return SaveNamePolicy.sanitize(raw, "Midgard")

```


## Assistant

<thinking>
I'm checking the autoload order: EventBus loads first, with SaveManager after it. SaveManager uses EventBus.world_saved, so that signal and `language_changed` need to go into EventBus. The `hash_seed_string` function stays the same, and the single-character "_" case in `_sanitize_world_name` still behaves as before.


</thinking>

**Tool Call: File common/autoloads/event\_bus.gd**
Status: Completed

Diff: /Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/event_bus.gd
```
extends Node
## Global typed Signal Bus (Autoload) strictly limited to cross-system lifecycle & HUD events.
## Follows "Signal Up, Call Down" — never passes freed Node references across boundaries.

signal game_started(world_seed: int, world_name: String)
signal player_vitals_changed(hp: float, max_hp: float, stamina: float, max_stamina: float, eitr: float, max_eitr: float)
signal player_foods_changed(food_slots: Array)
signal player_status_effects_changed(effects: Dictionary)
signal player_died(death_position: Vector3)
signal player_respawned(spawn_position: Vector3)
signal interaction_prompt_changed(prompt_text: String)
signal notification_posted(message: String, color: Color)
signal biome_changed(biome_id: int, biome_name: String)
signal boss_encounter_updated(boss_name: String, hp: float, max_hp: float, active: bool)
signal build_mode_changed(active: bool, piece_id: StringName, support_ratio: float, can_place: bool)
signal sailing_state_changed(active: bool, ship_name: String, throttle: int, wind_angle_deg: float, speed_knots: float)
signal forsaken_power_updated(power_id: StringName, active_remaining: float, cooldown_remaining: float)
signal pvp_toggled(enabled: bool)
signal crafting_station_interacted(station_id: StringName, station_name: String, station_node: Node, station_level: int)
signal chest_interacted(chest_piece: Node)
signal task_event_triggered(event_kind: StringName, target_id: StringName, amount: int)
signal gm_teleport_requested(target_pos: Vector3)
signal mount_state_changed(active: bool, mount_name: String, stamina: float, max_stamina: float)
signal blood_magic_xp_earned(owner_peer_id: int, xp_amount: float)
signal player_chill_changed(chill_value: float, stage: int)
# V8 architecture events (Observer pattern) — UI/HUD subscribe, emitters never hold UI refs.
signal world_saved(world_name: String, location: String, success: bool)
signal language_changed(locale: String)
signal browser_shortcut_blocked(combo_text: String)

```


**Tool Call: File common/autoloads/game_config.gd**
Status: Completed

Showing lines 1-67 of 67
1: extends Node
2: ## GameConfig Autoload: Loads configurable default gameplay, bot, clock, survival,
3: ## and GM/debug parameters from res://data/game_config.json.
4: 
5: const CONFIG_PATH: String = "res://data/game_config.json"
6: 
7: var bots_enabled: bool = true
8: var max_active_bots: int = 16
9: var bot_spawn_interval_sec: float = 6.5
10: var start_day: int = 1
11: var start_time_of_day: float = 0.25
12: var default_weather: String = "CLEAR"
13: var time_scale: float = 1.0
14: var base_health: float = 25.0
15: var base_stamina: float = 100.0
16: var player_damage_multiplier: float = 1.0
17: var starter_items: Dictionary = {
18: 	"stone_axe": 1,
19: 	"hammer": 1,
20: 	"club": 1,
21: 	"wood_shield": 1,
22: 	"crude_bow": 1,
23: 	"wood_arrow": 25,
24: 	"raspberry": 5,
25: 	"cooked_boar_meat": 3,
26: 	"rag_tunic": 1,
27: 	"wood": 16,
28: 	"stone": 6,
29: }
30: var gm_console_enabled: bool = true
31: var godmode: bool = false
32: var nocost: bool = false
33: var show_guided_tasks: bool = true
34: 
35: 
36: func _ready() -> void:
37: 	reload_config()
38: 
39: 
40: func reload_config() -> bool:
41: 	if not FileAccess.file_exists(CONFIG_PATH):
42: 		return false
43: 	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
44: 	if f == null:
45: 		return false
46: 	var parsed: Variant = JSON.parse_string(f.get_as_text())
47: 	f.close()
48: 	if not (parsed is Dictionary):
49: 		return false
50: 	var d: Dictionary = parsed as Dictionary
51: 	bots_enabled = bool(d.get("bots_enabled", bots_enabled))
52: 	max_active_bots = maxi(0, int(d.get("max_active_bots", max_active_bots)))
53: 	bot_spawn_interval_sec = maxf(0.5, float(d.get("bot_spawn_interval_sec", bot_spawn_interval_sec)))
54: 	start_day = maxi(1, int(d.get("start_day", start_day)))
55: 	start_time_of_day = clampf(float(d.get("start_time_of_day", start_time_of_day)), 0.0, 0.999)
56: 	default_weather = String(d.get("default_weather", default_weather)).to_upper()
57: 	time_scale = maxf(0.0, float(d.get("time_scale", time_scale)))
58: 	base_health = maxf(1.0, float(d.get("base_health", base_health)))
59: 	base_stamina = maxf(1.0, float(d.get("base_stamina", base_stamina)))
60: 	player_damage_multiplier = maxf(0.05, float(d.get("player_damage_multiplier", player_damage_multiplier)))
61: 	if d.get("starter_items", null) is Dictionary:
62: 		starter_items = (d["starter_items"] as Dictionary).duplicate(true)
63: 	gm_console_enabled = bool(d.get("gm_console_enabled", gm_console_enabled))
64: 	godmode = bool(d.get("godmode", godmode))
65: 	nocost = bool(d.get("nocost", nocost))
66: 	show_guided_tasks = bool(d.get("show_guided_tasks", show_guided_tasks))
67: 	return true

## Assistant

<thinking>
I'm updating ProfileStore's world-directory functions to go through SaveManager, starting with `ensure_dirs` and the rest of the list I was about to work through.

I'm also making world deletion go through SaveManager's localStorage path, switching name sanitizing to SaveNamePolicy, and adding a "general" settings section. I've spotted a real problem in save_settings: it builds a fresh ConfigFile, so saving wipes the "saves" and "multiplayer" sections, including the recent rooms. I'll load the existing config first and then set the values.


</thinking>

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && python3 - <<'EOF'
import re
p='features/core/profile_store.gd'
s=open(p).read()
s=s.replace('''static func ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(CHAR_DIR)
	DirAccess.make_dir_recursive_absolute(WORLD_DIR)
''','''static func ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(CHAR_DIR)
	DirAccess.make_dir_recursive_absolute(world_dir())


## Folder holding world meta cards / backups — follows the player-chosen save location
## owned by SaveManager's storage backend (default `user://worlds/`).
static func world_dir() -> String:
	return SaveManager.get_save_directory()
''')
# replace WORLD_DIR usages after the const definition
head, sep, tail = s.partition('const WORLD_DIR: String = "user://worlds/"')
tail = tail.replace('WORLD_DIR + ', 'world_dir() + ').replace('DirAccess.open(WORLD_DIR)', 'DirAccess.open(world_dir())')
s = head+sep+tail
s=s.replace('''		var meta: Dictionary = load_world_meta(wn)
		var vweb_path: String = world_dir() + wn + ".vweb"
		var sz: int = 0
		if FileAccess.file_exists(vweb_path):
			var rf: FileAccess = FileAccess.open(vweb_path, FileAccess.READ)
			if rf != null:
				sz = int(rf.get_length())
				rf.close()
		cards.append({''','''		var meta: Dictionary = load_world_meta(wn)
		var sz: int = SaveManager.get_save_size_bytes(wn)
		cards.append({''')
s=s.replace('''			"size_bytes": sz,''','''			"size_bytes": sz,
			"location": SaveManager.get_save_path_display(wn),''')
s=s.replace('''	var removed: bool = false
	for suffix''','''	var removed: bool = SaveManager.delete_saved_world(clean_name)
	for suffix''')
s=s.replace('''	return FileAccess.file_exists(world_dir() + wn + ".vweb") or''','''	return SaveManager.has_saved_world(wn) or''')
s=s.replace('''static func default_settings() -> Dictionary:
	return {
''','''static func default_settings() -> Dictionary:
	return {
		"general": {
			"language": "", # "" = auto-detect from OS locale (LocaleManager)
		},
''')
s=s.replace('''	for section: String in ["graphics", "audio", "controls", "gameplay"]:
		if not cf.has_section(section):''','''	for section: String in SETTINGS_SECTIONS:
		if not cf.has_section(section):''')
s=s.replace('''static func save_settings(cfg_data: Dictionary) -> bool:
	var cf: ConfigFile = ConfigFile.new()
	for section: String in ["graphics", "audio", "controls", "gameplay"]:''','''static func save_settings(cfg_data: Dictionary) -> bool:
	var cf: ConfigFile = ConfigFile.new()
	# Load first so unrelated sections ([saves], [multiplayer]) survive a settings save.
	cf.load(SETTINGS_PATH)
	for section: String in SETTINGS_SECTIONS:''')
s=s.replace('''const SCHEMA_VERSION: int = 1
''','''const SCHEMA_VERSION: int = 1
const SETTINGS_SECTIONS: Array[String] = ["general", "graphics", "audio", "controls", "gameplay"]
''',1)
s=re.sub(r'static func _sanitize_name\(raw: String, fallback: String\) -> String:\n(?:\t.*\n)+?\treturn fallback if out.is_empty\(\) else out.left\(32\)\n','''static func _sanitize_name(raw: String, fallback: String) -> String:
	return SaveNamePolicy.sanitize(raw, fallback)
''',s)
open(p,'w').write(s)
EOF
grep -n "WORLD_DIR\|world_dir()\|SaveManager\|SETTINGS_SECTIONS\|_sanitize_name(raw" features/core/profile_store.gd**
Status: Completed

Command exited with code 0.

Command output:
8:const WORLD_DIR: String = "user://worlds/"
12:const SETTINGS_SECTIONS: Array[String] = ["general", "graphics", "audio", "controls", "gameplay"]
25:	DirAccess.make_dir_recursive_absolute(world_dir())
29:## owned by SaveManager's storage backend (default `user://worlds/`).
30:static func world_dir() -> String:
31:	return SaveManager.get_save_directory()
120:	var vweb_path: String = world_dir() + clean_name + ".vweb"
132:	return _write_json(world_dir() + clean_name + ".meta.json", meta)
137:	return _read_json(world_dir() + clean_name + ".meta.json")
142:	var src: String = world_dir() + clean_name + ".vweb"
143:	var dst: String = world_dir() + clean_name + ".vweb.bak"
145:		var meta_src: String = world_dir() + clean_name + ".meta.json"
163:	var removed: bool = SaveManager.delete_saved_world(clean_name)
165:		var p: String = world_dir() + clean_name + suffix
177:	var dir: DirAccess = DirAccess.open(world_dir())
191:		var sz: int = SaveManager.get_save_size_bytes(wn)
198:			"location": SaveManager.get_save_path_display(wn),
227:	return SaveManager.has_saved_world(wn) or FileAccess.file_exists(world_dir() + wn + ".meta.json")
268:	for section: String in SETTINGS_SECTIONS:
281:	for section: String in SETTINGS_SECTIONS:
360:static func _sanitize_name(raw: String, fallback: String) -> String:


## Assistant

<thinking>
I'm checking the delete_world logic: once SaveManager has removed the .vweb file, the remaining suffix loop just skips it, and the removed flag still comes out right. Next I'll turn to the GameSession facade in features/core/game_session.gd.


</thinking>



Now the `GameSession` facade that de-duplicates the save/exit flows:

**Tool Call: File features/core/game\_session.gd**
Status: Completed

Diff: /Users/momo1971/valheim-web-open-world-rpg-godot/features/core/game_session.gd
```
class_name GameSession
extends RefCounted
## Facade over SaveManager + ProfileStore + NetworkManager for session-level flows that
## were previously copy-pasted across MainGame, GM Test Map, InventoryScreen and beds:
## "save now", "save as <name>", and "save & exit to menu". Callers stay one-liners and
## world meta cards (day, bosses hung, seed text, modifiers) are always kept in sync.

const MAIN_MENU_SCENE: String = "res://features/ui/main_menu.tscn"


## Saves the active world. `record_meta` also refreshes the world card + last session.
static func save_now(player: Node, record_meta: bool = true) -> bool:
	if player == null or not player.has_method(&"serialize_player"):
		return false
	var ok: bool = SaveManager.save_world(player.call(&"serialize_player"))
	if ok and record_meta:
		record_world_meta()
	return ok


## Saves the active world under a new player-chosen name (Save As).
static func save_as(player: Node, save_name: String) -> bool:
	if player == null or not player.has_method(&"serialize_player"):
		return false
	var prev_meta: Dictionary = ProfileStore.load_world_meta(SaveManager.active_world_name)
	var ok: bool = SaveManager.save_world_as(save_name, player.call(&"serialize_player"))
	if ok:
		record_world_meta(prev_meta)
	return ok


## Writes `<world>.meta.json` (keeps the original seed text & modifiers) + last session.
static func record_world_meta(source_meta: Dictionary = {}) -> void:
	var wn: String = SaveManager.active_world_name
	var meta: Dictionary = source_meta if not source_meta.is_empty() else ProfileStore.load_world_meta(wn)
	var seed_text: String = String(meta.get("seed_text", str(SaveManager.active_world_seed)))
	var mods: Dictionary = ProfileStore.active_world_modifiers
	if mods.is_empty():
		var meta_mods: Variant = meta.get("modifiers", {})
		mods = meta_mods if meta_mods is Dictionary else {}
	var hung: int = (SaveManager.world_deltas.get("hung_trophies", []) as Array).size()
	ProfileStore.save_world_meta(wn, seed_text, mods, WorldClock.day_number, hung)
	ProfileStore.save_last_session(ProfileStore.active_character_id, wn)


## Saves, disconnects multiplayer and returns to the main menu.
static func save_and_exit_to_menu(tree: SceneTree, player: Node, record_meta: bool = true) -> void:
	save_now(player, record_meta)
	NetworkManager.disconnect_session()
	if tree != null:
		tree.change_scene_to_file(MAIN_MENU_SCENE)

```


## Assistant

<thinking>
I'm noting that exiting to the menu in gm_test_map didn't disconnect the network, since start_single_player was called, so disconnect_session should be harmless in single-player, though I want to confirm it doesn't break without a session. Next I'm turning to the Save-As dialog in features/ui/save_world_dialog.gd, a PanelContainer used by PauseMenuOverlay, and I'm starting to plan the locale key naming for its strings.

The locale system comes next: a `LocaleManager` autoload that supports English and Traditional Chinese, handles persisting the chosen language, and has a pseudolocalization toggle. I'll write the dialog's strings as translation keys right away, so I don't have to revisit them.

I'm looking at the font fallback for the CJK text, and I'm checking whether changing the fallbacks on ThemeDB will also reach Controls that have no font set on their theme.

I'm checking how ThemeDB's default theme gets its font, and I think its default font is the same object as the fallback font. So adding the CJK font to the fallbacks of ThemeDB.fallback_font should cover it, and I'll add it to the default theme's font too to be safe. A project setting for the theme font is another option I'm weighing.

Now I'm settling on how the translation files will be organized: `locale/en.po`, `locale/zh_TW.po`, and a `messages.pot` template, with item names in their own `locale/items/zh_TW.po`.

I'm planning the translation file layout now: separate UI and item `.po` files for English and Traditional Chinese, with a `.pot` template for each, and I'm thinking about a Python check script that validates the key parity across languages.

I'm settling on the i18n tooling: a Python helper to build the CJK font subset from the zh_TW files, and I'm weighing whether to generate the .po files from a one-time table or to treat the .po files themselves as the source of truth.

I'm going through the remaining UI screens that need localizing: the main menu, world select, character select, settings with a new Language tab, the pause menu with Save As, and the loading screen, so I can see which strings still need keys.

I'm going to cover the HUD notification strings and the inventory screen's headers, tabs, and buttons as well. I'm leaving the task titles and descriptions out of this pass to keep scope manageable, and I'll note that as remaining work.

I'm checking how many hardcoded `.text = "` strings the character select, loading screen, HUD, inventory, and build menu files contain, so I know how much of each still needs keys.


</thinking>

**Tool Call: cd /Users/momo1971/valheim-web-open-world-rpg-godot && for f in features/ui/character_select_panel.gd features/ui/loading_screen.gd features/ui/hud.gd features/ui/inventory_screen.gd features/ui/build_menu.gd features/ui/world_map_overlay.gd features/ui/task_tracker.gd features/ui/multiplayer_social_panel.gd; do echo "== $f $(grep -c '"[A-Z][a-z]' $f)"; done; grep -n 'text = "\|text = tr\|"%s' features/ui/character_select_panel.gd features/ui/loading_screen.gd | head -60**
Status: Completed

Command exited with code 0.

Command output:
== features/ui/character_select_panel.gd 27
== features/ui/loading_screen.gd 13
== features/ui/hud.gd 9
== features/ui/inventory_screen.gd 34
== features/ui/build_menu.gd 12
== features/ui/world_map_overlay.gd 4
== features/ui/task_tracker.gd 7
== features/ui/multiplayer_social_panel.gd 8
features/ui/character_select_panel.gd:46:		_list.add_item("%s  [%s | %dm]" % [String(c.get("name", "Bjorn")), String(c.get("gear_tier", "Leather")), mins])
features/ui/character_select_panel.gd:74:	title.text = "VIKING ROSTER"
features/ui/character_select_panel.gd:80:	back_btn.text = "< Back"
features/ui/character_select_panel.gd:93:	new_btn.text = "+ New Viking"
features/ui/character_select_panel.gd:98:	_delete_btn.text = "Delete"
features/ui/character_select_panel.gd:109:	nl.text = "Name:"
features/ui/character_select_panel.gd:125:	_body_btn.text = "Build: Broad"
features/ui/character_select_panel.gd:133:	_hair_btn.text = "Hair: Braid"
features/ui/character_select_panel.gd:141:	_beard_check.text = "Beard"
features/ui/character_select_panel.gd:157:	rnd_btn.text = "Randomize"
features/ui/character_select_panel.gd:161:	save_btn.text = "Save & Select"
features/ui/character_select_panel.gd:197:	_delete_btn.text = "Delete"
features/ui/character_select_panel.gd:210:		_body_btn.text = "Build: %s" % ("Broad" if int(_editing.get("body_type", 0)) == 0 else "Lithe")
features/ui/character_select_panel.gd:213:		_hair_btn.text = "Hair: %s" % styles[clampi(int(_editing.get("hair_style", 0)), 0, styles.size() - 1)]
features/ui/character_select_panel.gd:224:	_status.text = "Drafting new Viking. Click Save & Select."
features/ui/character_select_panel.gd:242:		_status.text = "Failed to save character."
features/ui/character_select_panel.gd:247:	_status.text = "Selected %s." % String(ProfileStore.active_character.get("name", "Bjorn"))
features/ui/character_select_panel.gd:255:		_status.text = "Keep at least one Viking in your roster."
features/ui/character_select_panel.gd:259:		_delete_btn.text = "Confirm?"
features/ui/character_select_panel.gd:260:		_status.text = "Click Confirm? to delete this Viking."
features/ui/character_select_panel.gd:265:	_delete_btn.text = "Delete"
features/ui/loading_screen.gd:43:	_tip_lbl.text = "Tip: %s" % TIPS[randi() % TIPS.size()]
features/ui/loading_screen.gd:100:	title.text = "ENTERING MIDGARD"


## Assistant


⚠ 5-hour third-party usage limit reached. Switch to Gemini models or wait for your limit to reset. Resets in 4h53m13s.
