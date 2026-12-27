To get high-end visuals out of an AI coding agent in Godot 4.x, prompt the LLM to generate specific, modular GDScript setup scripts, .gdshader files, and node property configurations using Godot's exact class names (WorldEnvironment, DirectionalLight3D, PhysicalSkyMaterial, MultiMeshInstance3D).
Here are copy-pasteable prompts structured for an AI coding assistant (like Zed or an agentic CLI) to build out each visual layer.

1. Sun, Sky, & Atmospheric Lighting

Godot’s default scene looks flat because it lacks physically based sky scattering, volumetric fog, and ACES tone mapping.
Prompt:
"Write a @tool GDScript for Godot 4 that creates and configures a realistic outdoor lighting setup in the current scene. It must create or update a DirectionalLight3D (Sun) and a WorldEnvironment.
• Configure DirectionalLight3D with realistic shadow bias, directional shadow splits (4 splits), and soft shadow blur.
• Configure WorldEnvironment with a Sky using PhysicalSkyMaterial (adjusting Rayleigh and Mie scattering for warm golden-hour sunlight).
• Enable ACES Filmic tone mapping, SDFGI (or VoxelGI fallback), SSAO, SSIL, Glow/Bloom (subtle, soft light blend mode), and Volumetric Fog with aerial perspective.
• Expose @export variables in the inspector for sun_elevation, sun_azimuth, and fog_density that update the PhysicalSkyMaterial and light rotation in real time inside the editor."

2. Procedural Terrain & Triplanar Shaders (No UV Stretching)

When generating 3D terrain procedurally, standard textures stretch on steep cliffs. Triplanar mapping combined with slope/height blending fixes this.
Prompt:
"Write a Godot 4 spatial .gdshader for 3D terrain that uses world-space triplanar mapping to prevent texture stretching on steep slopes.
• Include sampler2D uniforms for Albedo, Normal Map, and Roughness for three layers: Grass/Forest Floor, Steep Rock/Cliff, and Snow/Sand.
• Automatically blend between Grass and Rock based on the world-space normal's Y-axis (slope angle) with a configurable slope_sharpness and slope_threshold uniform.
• Add a macro-variation noise texture uniform to break up tiling repetition across large distances.
• Ensure normal maps are properly unpacked and blended in world space."

3. Stylized or Realistic Water Shader

Water instantly elevates a 3D environment when it combines depth-based color absorption, refraction, and shore foam.
Prompt:
"Write a Godot 4 spatial .gdshader for realistic water using hint_depth_texture and hint_screen_texture.
• Calculate water depth by comparing DEPTH_TEXTURE with FRAGCOORD.z in view space.
• Lerp between a shallow turquoise color and a deep navy color using Beer's Law exponential absorption.
• Add animated dual-scrolling normal maps for surface ripples and subtle screen-space refraction distortion.
• Generate animated white shore foam where the water depth falls below a foam_distance uniform, modulated by a noise texture."

4. Interactive Wind & Foliage Shader (Vegetation)

Static trees and grass make a scene feel dead. Vertex displacement shaders move thousands of blades of grass at almost zero CPU cost.
Prompt:
"Write a Godot 4 spatial .gdshader for vegetation (grass and tree leaves) with cull_disabled and depth_draw_opaque (using ALPHA_SCISSOR_THRESHOLD).
• In the vertex() function, apply multi-layered sine-wave wind sway based on world position (NODE_POSITION_WORLD) so nearby plants move asynchronously.
• Mask the wind movement using UV.y (or vertex color red channel) so the roots stay planted on the ground while the tips sway.
• Add a player_position global shader uniform (global uniform vec3) that bends vertices radially away when the player walks through the grass.
• Include subtle subsurface scattering (BACKLIGHT) so sunlight glows through leaves."

5. High-Density Vegetation Scatterer (MultiMeshInstance3D)

Placing individual tree or grass nodes kills frame rates. You need an editor tool that scatters instances via MultiMesh and aligns them to terrain normals.
Prompt:
"Write a @tool GDScript for Godot 4 that populates a MultiMeshInstance3D across a terrain mesh using physics raycasting (PhysicsDirectSpaceState3D).
• Export parameters for instance_count, spawn_radius, min_scale, max_scale, max_slope_angle, and a generate_now boolean button.
• Cast rays downward from random XZ coordinates; only place an instance if the hit normal's angle is flatter than max_slope_angle.
• Align instances partially to the terrain surface normal, apply random Y-axis rotation, and store a random value in INSTANCE_CUSTOM so shaders can vary foliage tint per instance."

6. Post-Processing & Atmospheric Polish (Shaders & Compositor)

If you want a specific aesthetic (such as gritty dark fantasy, warm anime, or retro WebGL), drive it through screen-space shaders or environment color grading.
Prompt:
"Create a full-screen post-processing .gdshader in Godot 4 applied to a MeshInstance3D quad (extra_cull_margin = 16384.0) parented to the Camera3D.
• Read hint_depth_texture and hint_screen_texture to apply custom height-based atmospheric distance haze that shifts toward cool blue in shadows and warm gold toward the sun direction.
• Add subtle film grain, chromatic aberration at screen edges, and a vignette effect controlled by shader uniforms."

Pro-Tips for Prompting AI Agents for Godot

• Specify Godot 4.3+ Syntax: Always state "Use Godot 4.3+ syntax" in your system prompt. Otherwise, LLMs frequently hallucinate Godot 3 syntax (like Spatial instead of Node3D, hint_albedo instead of source_color, or DEPTH_TEXTURE without uniform sampler2D depth_texture : hint_depth_texture).
• Ask for @tool Scripts: When an LLM writes a scene setup script, asking it to add @tool and an @export var run_setup : bool toggle lets you click a checkbox in the Godot Inspector to build the lighting/environment immediately without running the game.
• Use Global Shader Uniforms: Prompt the LLM to use global uniform for wind_direction, wind_strength, and player_pos so your grass, trees, water, and cloth shaders all react to the exact same weather system automatically.


1. Sun, Sky & Atmosphere

Instead of asking for a "nice sky," ask the LLM to configure physically based sky models, scattering, and directional light angles.
Prompt Template:
"Act as a Technical Artist for [Engine, e.g., Godot 4.3 / Three.js WebGL2]. Write a [GDScript / GLSL shader / setup guide] to create a realistic outdoor sky and sun system.
• Sky Model: Use a procedural physical sky (Rayleigh and Mie scattering) for a [time of day, e.g., golden hour] atmosphere.
• Sun Light: Configure a directional light with soft shadows, a color temperature of [e.g., 3500K], and an elevation angle of [e.g., 15 degrees].
• Fog: Add exponential height fog that matches the horizon scattering color to blend distant terrain."

2. Lighting & Post-Processing

Good lighting relies on indirect bounce light, tone mapping, and contrast. Use this prompt to fix flat-looking scenes.
Prompt Template:
"I am building a [genre, e.g., dark fantasy forest] scene in [Engine/Renderer] and my lighting looks flat. Provide exact settings and code for:
• Global Illumination: Best configuration for [SDFGI / VoxelGI / Lightmaps / HemisphereLight] to simulate natural bounce light.
• Tone Mapping: Recommend a tone mapper (e.g., ACES Filmic or AgX) with exposure and white-point values to prevent blown-out highlights.
• Post-Processing: Settings for Screen Space Ambient Occlusion (SSAO), subtle bloom, and color grading (LUT) to create [mood, e.g., high-contrast cinematic] visuals."

3. Custom Shaders (Water, Foliage, Terrain)

LLMs write much better shader code when you specify the shader language, vertex vs. fragment operations, and input uniforms.
Prompt Template:
"Write a [GLSL / Godot Shading Language / HLSL] shader for [object, e.g., stylized forest terrain / realistic water].
• Vertex Shader: Add subtle wind sway / vertex displacement based on world position and time.
• Fragment Shader: Implement triplanar mapping to prevent texture stretching on steep slopes, and blend textures based on world normal Y-axis (e.g., grass on flat surfaces, rock on cliffs).
• Performance: Keep instructions lightweight enough to run smoothly on [target platform, e.g., WebGL2 / mid-range PC]."

4. Textures & PBR Materials

When asking an LLM to help with textures (either generating procedural noise textures or setting up material channels), focus on Physically Based Rendering (PBR) maps.
Prompt Template:
"Give me a complete PBR material setup for [surface, e.g., wet cobblestone / mossy bark] in [Engine].
• Explain how to configure the Albedo, Normal, Roughness, and Ambient Occlusion maps so the surface reacts realistically to specular highlights.
• Include a procedural noise formula or shader snippet to add macro-variation across large surfaces so texture tiling is not noticeable."

5. "Juice" & Environmental Polish ("Others")

Visual realism often comes from subtle motion, particles, and camera effects rather than static graphics.
Prompt Template:
"Suggest 5 high-impact environmental polish effects for a [scene type, e.g., 3D forest] in [Engine]. Provide implementation steps for:
• Volumetric light shafts (god rays) or dust motes using GPU particles.
• Rim lighting / Fresnel effect on characters or key objects to separate them from the background.
• Subtle camera post-effects like chromatic aberration, vignette, or depth of field."

Pro-Tips for Better Results

• Constrain the Version: Always state your exact engine and renderer (e.g., "Godot 4.3 Forward+ vs. Compatibility/WebGL2" or "Three.js r170"), as lighting and shader syntax differ drastically between render pipelines.
• Iterate with Parameters: Ask the LLM to expose key variables as uniform or @export parameters so you can tweak colors, roughness, and wind speed directly in the editor without regenerating code.
If you tell me:
• Your game engine and target platform (e.g., Godot 4 WebGL2, Three.js, Unreal)
• Your art style (e.g., photorealistic, stylized PBR, low-poly)
I can generate a complete, ready-to-use lighting and shader setup for your scene.
