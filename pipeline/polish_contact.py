import bpy, math, os, sys
from mathutils import Vector

bpy.ops.wm.open_mainfile(filepath='/tmp/scene_anim.blend')
sc = bpy.context.scene
arm = bpy.data.objects['rig']

def set_euler(bone, x=0,y=0,z=0):
    pb = arm.pose.bones[bone]
    pb.rotation_mode='XYZ'
    pb.rotation_euler = (math.radians(x),math.radians(y),math.radians(z))
def set_loc(bone, x,y,z):
    arm.pose.bones[bone].location = Vector((x,y,z))
def world_to_pose(bone, loc, direction=None):
    pb = arm.pose.bones[bone]
    M = pb.bone.matrix_local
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

# --- improved contact (frame 20): arms extended through the line, back foot pivoted on toe ---
set_euler('hips', 0, 30, 0); set_loc('hips', 0, -0.20, -0.04)
set_euler('spine', 0, 5, 0); set_euler('chest', 0, 3, 0)
set_euler('head', 0, -40, 0)
set_euler('thigh.L', -48, 0, 0); set_euler('shin.L', 10, 0, 0)
set_euler('thigh.R', 28, 0, 10); set_euler('shin.R', 40, 0, 0)
set_euler('foot.L', -12,0,0)
set_euler('foot.R', -45,0,8)   # back foot up on toe, pivoted
set_loc('foot.R', 0, 0, 0.03)
set_bat((0.0,-0.48,0.62),(0.0,-0.78,-0.63))  # grip further from body, full extension
set_loc('elbow_pole.L', *Vector((0.35,0.45,0.80))-arm.pose.bones['elbow_pole.L'].bone.head_local)
set_loc('elbow_pole.R', *Vector((-0.05,0.50,0.65))-arm.pose.bones['elbow_pole.R'].bone.head_local)
key(ALL, 20)

# --- stride (frame 14): front foot lands pointing down the pitch ---
set_euler('foot.L', -14,0,-12)
set_loc('foot.L', 0, 0, 0)
key(['foot.L'], 14)

# --- follow (frame 30): back foot fully on toe ---
set_euler('foot.R', -50,0,10)
set_loc('foot.R', 0, 0, 0.04)
key(['foot.R'], 30)

os.makedirs('/tmp/anim_test2', exist_ok=True)
sc.render.engine='BLENDER_WORKBENCH'
sc.render.resolution_x=380; sc.render.resolution_y=380
for f in (14,20,30):
    sc.frame_set(f)
    sc.render.filepath=f'/tmp/anim_test2/f{f:02d}.png'
    bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath='/tmp/scene_anim.blend')
print('POLISH OK')
