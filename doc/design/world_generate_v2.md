# Technical Manual: Procedural World Generation in Godot 4

**Scope:** Realistic Terrain, Rivers, Sea, PBR Shaders, Forests, and Environmental Props

**Target Engine:** Godot 4.x (`gl_compatibility` / WebGL 2.0 safe, with notes for `Forward+` desktop upgrades)

---

## 1. System Architecture & Streaming Pipeline

A realistic open world cannot be generated in one blocking `_ready()` call—generating anything beyond a small grid on the main thread freezes the frame for hundreds of milliseconds. Build the world around a **deterministic, chunk-streamed, off-thread pipeline**.

### 1.1 Coordinate & Chunk Model

* **Chunk Size:** `64 m × 64 m` per chunk (`65 × 65` vertices at `1.0 m` spacing). Sharing edge vertices between neighboring chunks eliminates seams.
* **Concentric Streaming Rings:**
* **Physics Ring (`3 × 3` chunks = `192 m`):** Full `HeightMapShape3D` terrain colliders, river flow triggers, and proximity tree/rock colliders.
* **Detail Ring (`7 × 7` chunks = `448 m`):** Full `65 × 65` terrain meshes, `MultiMeshInstance3D` forests, grass, reeds, and river ribbons.
* **Horizon LOD Ring (Clipmap or coarse `17 × 17` chunks out to `2–8 km`):** Downsampled terrain geometry with simplified biome shading and zero physics or grass.


* **Off-Thread Execution:** Dispatch chunk heightfield, normal, splatmap, and prop-transform arrays onto Godot 4's `WorkerThreadPool.add_task()`, then commit `ArrayMesh`, `HeightMapShape3D`, and `MultiMesh` buffers on the main thread (budgeting max 1–2 chunk commits per frame to prevent stutter).

### 1.2 Pipeline Execution Order (Per Chunk)

1. **Macro Geography & Biomes:** Sample multi-layer `FastNoiseLite` (continentalness, ridge/peaks, moisture, temperature).
2. **River Carving & Bank Shaping:** Query precomputed regional river splines, carve riverbeds below terrain height, flatten banks, and write riverbank wetness/pebble weights.
3. **Mesh & Collision Baking:** Build `ArrayMesh` (positions, central-difference normals, splat weights in `COLOR`) and `HeightMapShape3D` (for chunks in the Physics Ring).
4. **Water Meshes:** Mount river ribbon meshes along carved splines and update the camera-following sea plane's vertex-baked seabed depth.
5. **Ecological Prop Scattering:** Populate `MultiMeshInstance3D` batches (trees, rocks, bushes, grass, reeds, driftwood) using deterministic chunk seeds filtered by altitude, slope, moisture, and river/sea distance.

---

## 2. Realistic Terrain Generation (Multi-Noise + Spline Curves)

Using a single heightmap for everything creates artificial islands where mountains only sit in the center, coastal cliffs never form, and forests hug mountains in uniform rings. Separate your world into **four independent `FastNoiseLite` layers** remapped through Godot `Curve` resources.

### 2.1 The 4-Layer Noise Stack

| Layer | Noise Config (`FastNoiseLite`) | Role in World Shaping |
| --- | --- | --- |
| **1. Continentalness** | Simplex Smooth, `frequency = 0.0004`, 4 octaves + domain warp (`amplitude = 140 m`) | Defines oceans, bays, peninsulas, lowlands, and inland shelves. Remapped via `Curve` to create sudden **coastal cliffs** in some regions and gentle beaches in others. |
| **2. Peaks & Ridges** | `FRACTAL_RIDGED`, `frequency = 0.0018`, 5 octaves | Creates sharp alpine mountain chains, foothills, and rocky outcrops independent of island center. |
| **3. Erosion / Flatness** | Simplex Smooth, `frequency = 0.0009`, 3 octaves | High values flatten terrain into buildable meadows and floodplains; low values amplify rugged ridges and crags. |
| **4. Climate (Temp + Moisture)** | Two low-frequency Simplex maps (`frequency = 0.0003`) | Drives realistic biome placement (lush forest vs. dry highland vs. marshland vs. snowline) independently of raw elevation. |

### 2.2 Deterministic Terrain Sampler (`world_sampler.gd`)

```gdscript
class_name WorldSampler
extends RefCounted

var continent_noise := FastNoiseLite.new()
var ridge_noise := FastNoiseLite.new()
var erosion_noise := FastNoiseLite.new()
var moisture_noise := FastNoiseLite.new()
var temperature_noise := FastNoiseLite.new()

var continent_curve: Curve # Map [-1..1] -> [-28m ocean .. +45m highlands]
var ridge_curve: Curve     # Map [0..1]  -> [0m .. +130m alpine peaks]
var sea_level: float = 0.0

func _init(world_seed: int, c_curve: Curve, r_curve: Curve) -> void:
	continent_curve = c_curve
	ridge_curve = r_curve

	continent_noise.seed = world_seed
	continent_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	continent_noise.frequency = 0.00045
	continent_noise.fractal_octaves = 4
	continent_noise.domain_warp_enabled = true
	continent_noise.domain_warp_amplitude = 140.0
	continent_noise.domain_warp_frequency = 0.0008

	ridge_noise.seed = world_seed ^ 0x9E3779B9
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge_noise.frequency = 0.0016
	ridge_noise.fractal_octaves = 5

	erosion_noise.seed = world_seed ^ 0x85EBCA6B
	erosion_noise.frequency = 0.0009
	erosion_noise.fractal_octaves = 3

	moisture_noise.seed = world_seed ^ 0xC2B2AE35
	moisture_noise.frequency = 0.00035

	temperature_noise.seed = world_seed ^ 0x27D4EB2F
	temperature_noise.frequency = 0.0003

func sample_point(wx: float, wz: float) -> Dictionary:
	var c_raw := (continent_noise.get_noise_2d(wx, wz) + 1.0) * 0.5
	var base_h := continent_curve.sample_baked(c_raw)

	var erosion := (erosion_noise.get_noise_2d(wx, wz) + 1.0) * 0.5 # 0 = rugged, 1 = flat valley
	var ridge_raw := clampf((ridge_noise.get_noise_2d(wx, wz) + 1.0) * 0.5, 0.0, 1.0)
	var mountain_mask := smoothstep(0.45, 0.72, c_raw) * (1.0 - erosion * 0.75)
	var peak_h := ridge_curve.sample_baked(ridge_raw) * mountain_mask

	var height := base_h + peak_h
	var moisture := clampf((moisture_noise.get_noise_2d(wx, wz) + 1.0) * 0.5, 0.0, 1.0)
	# Lapse rate: temperature drops with altitude
	var temp := clampf(((temperature_noise.get_noise_2d(wx, wz) + 1.0) * 0.5) - maxf(0.0, height - 25.0) * 0.007, 0.0, 1.0)

	return {
		"height": height,
		"moisture": moisture,
		"temperature": temp,
		"erosion": erosion,
	}

```

* **Physics Alignment:** When building `HeightMapShape3D` for a `64 m` chunk (`65 × 65` vertices), assign `shape.map_width = 65`, `shape.map_depth = 65`, fill `shape.map_data` in row-major order (`z * 65 + x`), and offset the `CollisionShape3D` by `(+32.0, 0.0, +32.0)` because Godot centers `HeightMapShape3D` around local `(0, 0, 0)`.

---

## 3. Procedural Rivers & Valley Carving

Real rivers do not sit on top of untouched noise—they **sculpt the terrain** and flow strictly downhill to the sea or a basin lake.

### 3.1 River Network Generation (Upstream-from-Coast Branching)

Instead of A* (which creates unnaturally straight paths), trace rivers **uphill from coastal mouths** or **downhill along local gradients**:

1. **Pick River Mouths:** Scan coastline points (`height` between `-0.5 m` and `+1.0 m`) spaced at least `350 m` apart.
2. **Recursive Uphill Trace:** Step inland (`step_len = 16 m`) following the steepest uphill gradient blended with a low-frequency meandering flow-field noise.
3. **Tributary Splitting:** Every `8–14` steps, split into two narrower branches (`width *= 0.65`) at a `25°–45°` fork angle, stopping when reaching alpine headwaters or flat basins.
4. **Monotonic Height Enforcement:** Walk each completed spline from source to mouth and enforce `water_y[i] = min(water_y[i], water_y[i - 1] - min_drop)` so water never flows uphill.
5. **Spatial Indexing:** Store river segments inside a coarse `128 m` spatial hash grid so any chunk vertex can query its nearest river distance in $O(1)$ time.

### 3.2 Terrain Carving Pass

During chunk generation, for each terrain vertex `(wx, wz)`, query `(dist_to_river, river_width, river_water_y)`:

* **Channel Floor (`dist < river_width * 0.6`):** Lower terrain to `river_water_y - depth` (`1.5 m` for streams, `3.5 m` for wide rivers).
* **Riverbanks & Floodplain (`dist` up to `river_width * 2.5`):** Smoothly blend terrain height toward `river_water_y + 0.6 m` using `smoothstep`, carving believable V-shaped valleys through hills.
* **Vertex Splat Paint:** Write riverbed pebble/mud weight into vertex `COLOR.a` and boost local `moisture` near the bank so ferns, reeds, and lush trees cluster organically along the water.

### 3.3 River Ribbon Mesh & Flow Shader (`shaders/river.gdshader`)

Generate a subdivided ribbon `ArrayMesh` along each river's `Curve3D` (`width = river_width * 1.15`, tucked slightly into the carved banks so no edges float):

* **UV Mapping:** `UV.x` runs `0.0 → 1.0` across the river width (bank to bank); `UV.y` accumulates real world meters downstream.
* **Flow Shader:** Scrolls dual normal maps along `-UV.y * flow_speed` (faster on steeper slopes where `abs(tangent.y)` is larger), fades alpha/foam cleanly near `UV.x < 0.12` and `UV.x > 0.88`, and adds white rapids foam wherever slope exceeds `~8°`.
* **Physics Coupling:** Expose `get_river_flow_at(world_pos) -> {in_river, water_y, flow_vec}` using the river segment hash so swimming players, boats, and floating logs drift downstream.

---

## 4. Realistic Sea & Coastal Integration

### 4.1 Sea Geometry

Do not build a giant static 10 km subdivided plane (wastes millions of vertices). Use either:

* **Per-Chunk Ocean Tiles** (only spawned for chunks containing vertices below `sea_level + 2.0 m`), **or**
* A **Camera-Snapped Radial Clipmap Mesh** centered on the player (snapped in `2 m` world increments so vertices don't swim), with high triangle density near the player (`1 m` quads) stepping down to `16 m` quads toward the horizon.

### 4.2 WebGL 2.0-Safe Realistic Sea Shader (`shaders/sea.gdshader`)

To achieve realistic shallow turquoise bays, deep slate-blue oceans, and animated shore foam **without** fragile full-screen depth copies on `gl_compatibility` (WebGL 2.0), bake `seabed_depth = max(0.0, sea_level - terrain_height)` into vertex `COLOR.r` (normalized over `0..18 m`):

```glsl
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform float world_time = 0.0;
uniform float storm_intensity : hint_range(0.1, 1.0) = 0.35;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_col : source_color = vec3(0.10, 0.42, 0.46);
uniform vec3 deep_col    : source_color = vec3(0.02, 0.09, 0.17);
uniform vec3 sky_col     : source_color = vec3(0.45, 0.65, 0.80);
uniform vec3 foam_col    : source_color = vec3(0.90, 0.95, 0.98);

varying vec3 v_world_pos;
varying float v_crest;
varying float v_depth_m;

vec3 gerstner(vec2 xz, vec2 dir, float wl, float steep, float spd, inout vec3 t, inout vec3 b) {
	float k = 6.2831853 / wl;
	float c = sqrt(9.81 / k) * spd;
	vec2 d = normalize(dir);
	// Dampen wave amplitude in very shallow water near beaches
	float shallow_damp = smoothstep(0.0, 4.0, v_depth_m);
	float q = steep * storm_intensity * shallow_damp;
	float a = q / k;
	float f = k * (dot(d, xz) - c * world_time);
	float cp = cos(f);
	float sp = sin(f);
	t += vec3(-d.x * d.x * q * sp, d.x * q * cp, -d.x * d.y * q * sp);
	b += vec3(-d.x * d.y * q * sp, d.y * q * cp, -d.y * d.y * q * sp);
	return vec3(d.x * a * cp, a * sp, d.y * a * cp);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth_m = COLOR.r * 18.0;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);
	disp += gerstner(wp.xz, vec2(0.85, 0.52), 40.0, 0.28, 1.00, t, b);
	disp += gerstner(wp.xz, vec2(-0.45, 0.89), 23.0, 0.22, 1.15, t, b);
	disp += gerstner(wp.xz, vec2(0.20, -0.98), 11.5, 0.14, 1.35, t, b);
	VERTEX += disp;
	v_crest = disp.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(cross(b, t));
}

void fragment() {
	vec2 uv1 = v_world_pos.xz * 0.08 + vec2(world_time * 0.022, world_time * 0.015);
	vec2 uv2 = v_world_pos.xz * 0.13 + vec2(-world_time * 0.018, world_time * 0.028);
	vec3 n_micro = normalize(mix(texture(normal_a, uv1).rgb, texture(normal_b, uv2).rgb, 0.5));

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
	float depth_t = smoothstep(0.2, 10.0, v_depth_m);
	vec3 water = mix(shallow_col, deep_col, depth_t);
	water = mix(water, sky_col, fresnel * 0.68);

	float shore_pulse = 1.2 + 0.35 * sin(world_time * 2.4 + v_world_pos.x * 0.35 + v_world_pos.z * 0.25);
	float shore_foam = 1.0 - smoothstep(0.0, shore_pulse, v_depth_m);
	float crest_foam = smoothstep(0.9 * storm_intensity, 2.1 * storm_intensity, v_crest);
	float foam = clamp(max(shore_foam * 0.9, crest_foam * 0.75), 0.0, 1.0);

	ALBEDO = mix(water, foam_col, foam);
	NORMAL_MAP = n_micro;
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = mix(0.12, 0.65, foam);
	SPECULAR = 0.65;
	ALPHA = mix(0.72, 0.98, clamp(depth_t + foam, 0.0, 1.0));
}

```

*(On `Forward+` desktop builds, you can optionally replace `COLOR.r` with `hint_depth_texture` + `hint_screen_texture` for true underwater refraction.)*

---

## 5. Realistic Terrain Texturing & PBR Shader

Flat vertex colors look plastic. Realistic terrain requires **seamless PBR texture sets** (512×512 or 1024×1024 Albedo + Normal + Roughness from CC0 libraries like Poly Haven or ambientCG) combined with three shader techniques:

1. **Height/Splat Blending:** Store weights in vertex `COLOR` (`R = Forest Floor/Moss`, `G = Sand/Gravel`, `B = Snow`, `A = Riverbed/Mud`, remainder = Base Grass).
2. **Triplanar Cliff Projection:** When `world_normal.y < 0.78`, sample stratified rock across `XY`, `ZY`, and `XZ` world planes so steep cliffs and canyons never stretch pixels vertically.
3. **Dual-Scale Anti-Tiling + Wetness:** Blend each texture at two scales (`uv * 0.2` near + `uv * 0.04` far) or apply macro noise modulation to break up grid patterns, and darken albedo (`×0.58`) while dropping roughness (`0.22`) within `1.5 m` above `sea_level` or carved river water levels.

```glsl
// shaders/realistic_terrain.gdshader (gl_compatibility safe)
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform float sea_level = 0.0;
uniform float detail_scale = 0.20;
uniform float macro_scale = 0.045;

uniform sampler2D grass_alb  : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_nrm  : hint_normal,  filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_alb   : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_alb   : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_alb   : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm   : hint_normal,  filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar_rgb(sampler2D tex, vec3 wp, vec3 wn, float s) {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	return texture(tex, wp.zy * s).rgb * w.x
		 + texture(tex, wp.xz * s).rgb * w.y
		 + texture(tex, wp.xy * s).rgb * w.z;
}

void fragment() {
	vec2 uv_near = v_world_pos.xz * detail_scale;
	vec2 uv_far  = v_world_pos.xz * macro_scale;

	float w_forest = COLOR.r;
	float w_sand   = COLOR.g;
	float w_snow   = COLOR.b;
	float w_mud    = COLOR.a;
	float w_grass  = max(0.0, 1.0 - (w_forest + w_sand + w_snow + w_mud));

	// Dual-scale blend breaks up tiling on open plains
	vec3 c_grass  = mix(texture(grass_alb, uv_near).rgb, texture(grass_alb, uv_far).rgb, 0.35);
	vec3 c_forest = texture(forest_alb, uv_near).rgb;
	vec3 c_sand   = texture(sand_alb, uv_near).rgb;
	vec3 c_snow   = texture(snow_alb, uv_near).rgb;
	vec3 c_mud    = c_forest * vec3(0.48, 0.42, 0.34);

	vec3 albedo = c_grass * w_grass + c_forest * w_forest + c_sand * w_sand + c_snow * w_snow + c_mud * w_mud;

	// Triplanar rock on steep cliffs
	float cliff_mask = 1.0 - smoothstep(0.55, 0.80, v_world_nrm.y);
	vec3 c_rock = triplanar_rgb(rock_alb, v_world_pos, v_world_nrm, detail_scale * 0.85);
	albedo = mix(albedo, c_rock, cliff_mask);

	// Shoreline & riverbed wetness darkening
	float wet_band = max(1.0 - smoothstep(sea_level - 0.3, sea_level + 1.5, v_world_pos.y), w_mud * 0.85);
	albedo *= mix(1.0, 0.58, wet_band);

	ALBEDO = albedo;
	NORMAL_MAP = mix(texture(grass_nrm, uv_near).rgb, texture(rock_nrm, uv_near).rgb, cliff_mask);
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = mix(mix(0.90, 0.72, w_snow), 0.22, wet_band);
}

```

---

## 6. Forests, Foliage & Ecological Object Scattering

Rendering thousands of trees, bushes, rocks, and grass tufts as individual `MeshInstance3D` nodes will cripple CPU draw calls. Batch every species/prop per chunk into a **`MultiMeshInstance3D`**.

### 6.1 Ecological Placement Rules Matrix

Evaluate every candidate point `(wx, wz)` using a deterministic chunk PRNG (`RandomNumberGenerator` seeded by `hash(world_seed, cx, cz)`) + a clumping `FastNoiseLite` forest density mask (creating realistic glades and dense groves):

| Object Layer | Elevation (`y`) | Max Slope | Moisture / Distance Rule | Placement Pattern |
| --- | --- | --- | --- | --- |
| **Pine / Spruce Trees** | `+8 m` to `+55 m` | `< 28°` | Cool temp, `river_dist > 3 m` | Jittered grid (`5.5 m` cell), random scale `0.85–1.35`, random Y-rot, slight tilt `±4°` |
| **Oak / Birch / Deciduous** | `+2 m` to `+25 m` | `< 22°` | High moisture, `sea_dist > 8 m` | Jittered grid (`6.5 m` cell), clustered via forest noise `> 0.35` |
| **Forest Understory** (Ferns, Bushes, Fallen Logs, Mushrooms) | `+2 m` to `+35 m` | `< 26°` | **Secondary scatter** `1.5–4.0 m` around spawned tree trunks | Gives forests authentic layered depth instead of bare ground under trunks |
| **River & Shore Props** (Smooth Boulders, Reeds, Cattails, Driftwood) | `sea_level - 0.3 m` to `river_y + 1.2 m` | `< 35°` | `river_dist` in `0.5–3.5 m` or `height` near `sea_level` | Aligns driftwood parallel to shoreline normal; embeds rocks `-0.35 m` into ground |
| **Cliff Boulders & Scree** | Any above sea | `22°–45°` | Base of steep slopes | Large scale variance (`0.6–2.4`), seated deep (`-0.5 m`) to avoid floating |
| **Grass Tufts** | `+1.5 m` to `+32 m` | `< 25°` | Grass splat weight `> 0.4`, not underwater | Dense `MultiMesh` only within `1–2` chunks of player (`~45 m` fade-out) |

### 6.2 `MultiMeshInstance3D` Wind & Distance-Fade Shader (`shaders/foliage_wind.gdshader`)

* Use **`ALPHA_SCISSOR_THRESHOLD = 0.5`** (alpha-tested cutout) instead of alpha transparency so overlapping leaves render cleanly with zero depth-sorting glitches and minimal overdraw.
* Pass random per-instance phase/tint in `MultiMesh.set_instance_custom_data(i, Color(phase, color_tint, 0, 0))`.
* Bend vertices proportionally to `VERTEX.y` (root stays locked to ground, canopy sways smoothly):

```glsl
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float wind_strength = 0.35;
uniform float fade_start = 40.0;
uniform float fade_end = 55.0;

void vertex() {
	float phase = INSTANCE_CUSTOM.r * 6.2831;
	float h_mask = clamp(VERTEX.y * 0.25, 0.0, 1.0); // Lock base, sway canopy
	float sway = sin(TIME * 1.8 + phase + (MODEL_MATRIX[3].x + MODEL_MATRIX[3].z) * 0.15);
	float flutter = sin(TIME * 5.2 + VERTEX.x * 4.0 + phase) * 0.06;
	VERTEX.xz += normalize(wind_dir) * (sway * wind_strength + flutter) * h_mask * h_mask;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	// Distance dither fade for grass/bushes without alpha blending cost
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);
	if (tex.a * fade < 0.5) discard;

	ALBEDO = tex.rgb * mix(0.85, 1.12, INSTANCE_CUSTOM.g);
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.22, 0.28, 0.12); // Subtle sunlit leaf translucency
}

```

### 6.3 Proximity Physics Swapping (Interactive Forests)

Never attach `StaticBody3D` colliders to 3,000 trees in loaded chunks:

1. Store each chunk's tree metadata in a lightweight array: `[{pos, rot_y, scale, species_id, is_chopped}]`.
2. Render **all** unchopped trees in `MultiMeshInstance3D` (1 draw call per species).
3. Maintain a small **Proximity Collider Pool** (~32 reusable `StaticBody3D` trunk capsules) that dynamically snaps onto the closest trees within `24 m` of the player.
4. When a player chops a tree down:
* Mark `is_chopped = true` in the chunk delta store.
* Zero out that tree's `MultiMesh` transform (`Transform3D(Basis.ZERO, Vector3.ZERO)`).
* Spawn a temporary `RigidBody3D` falling trunk mesh that topples with physics and splits into pickable wood logs.



---

## 7. Performance Targets & Verification Checklist

| Metric | WebGL 2.0 (`gl_compatibility`) Target | Desktop (`Forward+`) Target |
| --- | --- | --- |
| **Draw Calls / Frame** | `< 180` | `< 600` |
| **Triangles / Frame** | `< 350k` | `< 1.5M` |
| **Shadow-Casting Lights** | `1` (`DirectionalLight3D`, 2 shadow splits) | `1` Sun (4 splits) + local point lights |
| **Chunk Gen Time (Worker)** | `< 4 ms` off-thread (`0 ms` main-thread stall) | `< 2 ms` off-thread |
| **Grass Render Distance** | `35–50 m` (dither-faded `MultiMesh`) | `80–120 m` |

### Verification Steps (Headless + Visual)

1. **Determinism Test:** Sample 1,000 random `(wx, wz)` coordinates twice with the same seed and assert bit-identical heights, river distances, and tree transforms.
2. **Seam & Collision Audit:** Verify chunk border vertices at `x = 64` match neighbor `x = 0` (`abs(h1 - h2) < 0.0001`) and `HeightMapShape3D` aligns flush with the rendered `ArrayMesh` (no floating feet or sinking).
3. **River Monotonicity Test:** Assert every generated river spline flows strictly downhill (`y[i] <= y[i-1]`) and carves cleanly into the sea without floating ribbon edges.
4. **WebGL 2.0 Shader Compile Check:** Boot a test scene with `--rendering-method gl_compatibility` and confirm zero shader compilation warnings or missing texture-unit bindings.
