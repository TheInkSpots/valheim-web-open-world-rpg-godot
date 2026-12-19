# Blender → Godot 4.8 glTF Rig & Asset Guide

Checklist matching `doc/todo/v3.md` §3 for swapping procedural meshes with custom `.glb` assets via `VisualRigAdapter`.

## 1. Export Checklist
- **Format:** Binary glTF 2.0 (`.glb`), `+Y Up`, forward facing **`-Z`**.
- **Scale & Origin:** `1 unit = 1 meter`; feet/ground contact strictly at `(0, 0, 0)`.
- **Skinning:** Max **4 bone influences per vertex** (WebGL 2.0 Compatibility safe); sample animations at 24–30 fps.
- **Textures:** `128×128` to `256×256` albedo atlases imported with `TEXTURE_FILTER_NEAREST` (`VisualRigAdapter` also enforces `TEXTURE_FILTER_NEAREST` at runtime).

## 2. Web Triangle & Bone Budgets
| Asset Class | Triangle Budget | Bones | Textures |
|---|---|---|---|
| Viking Player (`assets/models/characters/viking.glb`) | 1,500–3,500 | 20–30 | 128–256 px atlas |
| Humanoid Mobs / Skeleton (`assets/models/creatures/skeleton_minion.glb`) | 800–2,000 | 20–28 | 128–256 px |
| Quadrupeds (`boar.glb`, `wolf.glb`) | 600–1,800 | 18–24 | 128–256 px |
| Large Beasts (`lox.glb`) | 3,000–6,000 | 20–40 | 256–512 px |
| Weapons / Shields / Helms (`assets/models/weapons/*.glb`) | 150–600 | Static | Shared trim |

## 3. Canonical Bones & `BoneAttachment3D` Sockets
- **Humanoid Bones:** `Root`, `Hips`, `Spine`, `Chest`, `Neck`, `Head`, `Shoulder.L/R`, `UpperArm.L/R`, `LowerArm.L/R`, `Hand.L/R`, `UpperLeg.L/R`, `LowerLeg.L/R`, `Foot.L/R`.
- **Quadruped Bones:** `Root`, `Pelvis`, `Spine`, `Chest`, `Neck`, `Head`, `Jaw`, `Tail`, plus 4× 3-segment leg chains (`FL/FR/BL/BR`).
- **Auto-Bound Sockets (`VisualRigAdapter`):**
  - `Socket_Hand_R` (`Hand.R`), `Socket_Hand_L` (`Hand.L`)
  - `Socket_Back` (`Chest`), `Socket_Head` (`Head`), `Socket_FX_Chest` (`Chest`)
  - `Socket_Saddle` (`Spine`, quadrupeds only — Lox mount seat anchor)

## 4. Shared `AnimationLibrary` `.res` Files (`assets/animations/`)
- `humanoid_locomotion.res`: `Idle`, `Walk`, `Run`, `Sprint`, `Jump_Start`
- `humanoid_combat.res`: `Attack_1`, `Attack_2`, `Attack_3`, `Bow_Draw`, `Cast_Magic`, `Block_Hold`, `Hit_Stagger`, `Death` (with Call Method tracks invoking `emit_anim_event` for `hit_start`, `hit_end`, `spawn_projectile`, `footstep`)
- `quadruped_boar.res`, `quadruped_wolf.res`, `quadruped_lox.res`

## 5. Drop-In Replacement
Swap any `.glb` at its path under `assets/models/` or toggle `VisualRigAdapter.set_use_gltf(false)` (or press the GM Zone G comparison lever) to fall back to the original procedural meshes without touching gameplay colliders, AI, or networking.
