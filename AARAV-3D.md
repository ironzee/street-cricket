# Aarav 3D rebuild (branch: aarav-3d)

Pipeline for rebuilding Aarav (trackboy) as a rigged 3D cricket batter from the pose sheet art.

## Files
- `pipeline/build_scene.py` - voxel chibi mannequin + humanoid rig (2-bone IK arms, elbow poles, clavicles, bat bone) + flat cricket bat
- `pipeline/animate.py` - straight-drive swing keyframes (stance/backlift/stride/contact/follow)
- `pipeline/polish_contact.py` - contact-pose arm extension + back-foot pivot
- `pipeline/morning_pipeline.py` - import Hunyuan GLB, normalize to rig, auto-skin, project texture atlas (front/side/back per face normal), render turntable + swing + sprite strip
- `pipeline/gen3d.py` - Hunyuan3D-2 (free ZeroGPU) mesh generation from A-pose art
- `assets/` - A-pose reference + texture atlas (front/side/back crops from pose sheet)
- `renders/` - clay mannequin swing test frames + sprite strip
- `scene.blend` / `scene_anim.blend` - Blender 4.2 scene + animated scene

## Source art
pose-trackboy-sun.webp from the "399 upgrades for street cricket" File (gen 5).

## Run order
1. `blender -b --python pipeline/build_scene.py`
2. `blender -b --python pipeline/animate.py`
3. `python3 pipeline/gen3d.py` (needs free Hunyuan ZeroGPU quota)
4. `blender -b --python pipeline/morning_pipeline.py -- /tmp/aarav-shape.glb`
