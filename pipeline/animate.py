import bpy, math, os
from mathutils import Vector, Quaternion

bpy.ops.wm.open_mainfile(filepath='/tmp/scene.blend')
sc = bpy.context.scene
arm = bpy.data.objects['rig']
bat_obj = bpy.data.objects['bat']
eb_names = [b.name for b in arm.data.bones]

# ---- reparent bat mesh into bat bone space (origin at grip, blade +Y) ----
bat_obj.parent = None
bat_obj.matrix_world.identity()
# rebuild bat geometry in bone space: grip at origin, blade along +Y (bone head->tail)
bpy.ops.object.select_all(action='DESELECT')
bat_obj.select_set(True)
bpy.context.view_layer.objects.active = bat_obj
bpy.ops.object.delete()
def add_box2(loc, scale, bevel=0.008, coll=None):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.modifier_add(type='BEVEL')
    o.modifiers['Bevel'].width = bevel; o.modifiers['Bevel'].segments=3
    bpy.ops.object.modifier_apply(modifier='Bevel')
    return o
blade = add_box2((0,0.30,0),(0.055,0.25,0.018))
# blade taper: skip (box ok at sprite size)
bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.018, depth=0.24, location=(0,-0.06,0), rotation=(math.radians(90),0,0))
handle = bpy.context.active_object
bpy.ops.object.select_all(action='DESELECT')
blade.select_set(True); handle.select_set(True)
bpy.context.view_layer.objects.active = blade
bpy.ops.object.join()
bat_obj = blade
bat_obj.name='bat'
bat_obj.data.materials.append(bpy.data.materials['batmat'])
bat_obj.parent = arm
bat_obj.parent_type='BONE'
bat_obj.parent_bone='bat'
bat_obj.matrix_basis.identity()


# ---- pose helpers ----
def set_euler(bone, x=0,y=0,z=0):
    pb = arm.pose.bones[bone]
    pb.rotation_mode='XYZ'
    pb.rotation_euler = (math.radians(x),math.radians(y),math.radians(z))
def set_loc(bone, x,y,z):
    arm.pose.bones[bone].location = Vector((x,y,z))
def world_to_pose(bone, loc, direction=None):
    pb = arm.pose.bones[bone]
    M = pb.bone.matrix_local  # rest matrix in armature space
    R = M.to_3x3()
    rest_head = M.to_translation()
    pb.location = R.inverted() @ (Vector(loc) - rest_head)
    if direction is not None:
        rest_y = R @ Vector((0,1,0))
        q_delta = rest_y.rotation_difference(Vector(direction).normalized())
        pb.rotation_mode='QUATERNION'
        pb.rotation_quaternion = (R.inverted() @ q_delta.to_matrix() @ R).to_quaternion()

def set_bat(loc, direction):
    world_to_pose('bat', loc, direction)
    d = Vector(direction).normalized()
    g = Vector(loc)
    world_to_pose('hand_ik.L', g + d*(-0.035))
    world_to_pose('hand_ik.R', g + d*(0.025))
def key(bones, frame):
    for b in bones:
        pb = arm.pose.bones[b]
        pb.keyframe_insert('location', frame=frame)
        pb.keyframe_insert('rotation_euler', frame=frame)
        pb.keyframe_insert('rotation_quaternion', frame=frame)

ALL = ['hips','spine','chest','neck','head','bat',
       'thigh.L','thigh.R','shin.L','shin.R','foot.L','foot.R',
       'clavicle.L','clavicle.R','hand_ik.L','hand_ik.R','elbow_pole.L','elbow_pole.R']

# ---- straight drive keyframes ----
# convention: character front -Y; hips yaw +90 = side-on (chest +X), bowler at -Y
def pose_stance():
    set_euler('hips', 0, 85, 0); set_loc('hips', 0, 0.02, -0.04)
    set_euler('spine', 0, 6, 0); set_euler('chest', 0, 8, 0)
    set_euler('head', 0, -78, 0)
    set_euler('thigh.L', -12, 0, -4); set_euler('shin.L', 18, 0, 0)
    set_euler('thigh.R', 8, 0, 6);  set_euler('shin.R', 14, 0, 0)
    set_euler('foot.L', -6,0,0); set_euler('foot.R', -6,0,0)
    set_bat((0.05,0.28,0.95),(0.05,0.55,0.83))
def pose_backlift():
    set_euler('hips', 0, 92, 0); set_loc('hips', 0, 0.06, -0.02)
    set_euler('spine', 0, 10, 0); set_euler('chest', 0, 10, 0)
    set_euler('head', 0, -85, 0)
    set_euler('thigh.L', -10, 0, -4); set_euler('shin.L', 16, 0, 0)
    set_euler('thigh.R', 12, 0, 8);  set_euler('shin.R', 20, 0, 0)
    set_euler('foot.L', -6,0,0); set_euler('foot.R', -8,0,0)
    set_bat((0.02,0.30,1.15),(0.0,0.35,0.94))
def pose_stride():
    set_euler('hips', 0, 60, 0); set_loc('hips', 0, -0.08, -0.05)
    set_euler('spine', 0, 8, 0); set_euler('chest', 0, 6, 0)
    set_euler('head', 0, -60, 0)
    set_euler('thigh.L', -35, 0, -2); set_euler('shin.L', 30, 0, 0)
    set_euler('thigh.R', 18, 0, 8);  set_euler('shin.R', 26, 0, 0)
    set_euler('foot.L', -10,0,0); set_euler('foot.R', -10,0,0)
    set_bat((0.05,0.32,1.05),(0.1,0.6,0.79))
def pose_contact():
    set_euler('hips', 0, 25, 0); set_loc('hips', 0, -0.18, -0.03)
    set_euler('spine', 0, 4, 0); set_euler('chest', 0, 2, 0)
    set_euler('head', 0, -35, 0)
    set_euler('thigh.L', -45, 0, 0); set_euler('shin.L', 8, 0, 0)
    set_euler('thigh.R', 25, 0, 8);  set_euler('shin.R', 35, 0, 0)
    set_euler('foot.L', -12,0,0); set_euler('foot.R', -15,0,0)
    set_bat((0.02,-0.30,0.72),(0.0,-0.72,-0.69))
def pose_follow():
    set_euler('hips', 0, -5, 0); set_loc('hips', 0, -0.22, 0.02)
    set_euler('spine', 0, -2, 0); set_euler('chest', 0, -4, 0)
    set_euler('head', 0, -10, 0)
    set_euler('thigh.L', -50, 0, 0); set_euler('shin.L', 6, 0, 0)
    set_euler('thigh.R', 30, 0, 10); set_euler('shin.R', 40, 0, 0)
    set_euler('foot.L', -10,0,0); set_euler('foot.R', -20,0,0)
    set_bat((-0.05,-0.15,1.25),(-0.25,-0.35,0.90))

poses = [(1,pose_stance),(8,pose_backlift),(14,pose_stride),(20,pose_contact),(30,pose_follow),(44,pose_stance)]
sc.frame_start=1; sc.frame_end=48
for f,fn in poses:
    fn(); key(ALL,f)
# smooth interpolation (bezier default) - set all to ease
for fc in (arm.animation_data.action.fcurves if arm.animation_data else []):
    for kp in fc.keyframe_points:
        kp.interpolation='BEZIER'

# elbow poles follow body: rough per-key positions (world)
pole_poses = {1:((0.5,0.30,0.95),(-0.3,0.45,0.80)), 20:((0.3,0.10,0.95),(-0.1,0.30,0.75)), 30:((0.2,-0.1,1.0),(0.0,0.15,0.9))}
for f,(pl,pr) in pole_poses.items():
    set_loc('elbow_pole.L', *Vector(pl)-arm.pose.bones['elbow_pole.L'].bone.head_local)
    set_loc('elbow_pole.R', *Vector(pr)-arm.pose.bones['elbow_pole.R'].bone.head_local)
    key(['elbow_pole.L','elbow_pole.R'], f)

# side camera for swing: character chest +X at stance, so camera at +X
cam = bpy.data.objects['Camera']
cam.location = (3.6,-0.6,1.0)
look = Vector((0,0,0.75))-Vector(cam.location)
cam.rotation_euler = Vector((0,0,1)).rotation_difference(look.normalized()).to_track_quat('-Z','Y').to_euler() if False else look.to_track_quat('-Z','Y').to_euler()

import sys
os.makedirs('/tmp/anim_test', exist_ok=True)
sc.render.engine='BLENDER_WORKBENCH'
sc.render.resolution_x=380; sc.render.resolution_y=380
only = [int(x) for x in sys.argv[sys.argv.index('--')+1:]] if '--' in sys.argv else [f for f,_ in poses]
framedict = dict(poses)
for f in only:
    sc.frame_set(f)
    sc.render.filepath=f'/tmp/anim_test/f{f:02d}.png'
    bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath='/tmp/scene_anim.blend')
print('ANIM OK')
