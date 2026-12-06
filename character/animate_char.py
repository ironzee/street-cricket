# Named actions for the Rooftop XI rig: idle, swing, run, bowl, catch.
# Deform bones keyed via rotation_euler/location; control bones (hand_ik, elbow_pole, bat) via pb.matrix.
import bpy, math
from mathutils import Vector, Matrix
bpy.ops.wm.open_mainfile(filepath='/tmp/rooftop-char.blend')
sc=bpy.context.scene
arm=bpy.data.objects['rig']; pb=arm.pose.bones
arm.animation_data_create()
rad=math.radians
for b in pb: b.rotation_mode='XYZ'

def T(v): return Matrix.Translation(Vector(v))

def K(frame, eulers=None, locs=None, mats=None):
    eulers=eulers or {}; locs=locs or {}; mats=mats or {}
    for b,e in eulers.items(): pb[b].rotation_euler=e
    for b,l in locs.items(): pb[b].location=l
    for b,m in mats.items(): pb[b].matrix=m
    bpy.context.view_layer.update()
    for b in list(eulers)+list(locs)+list(mats):
        pb[b].keyframe_insert('rotation_euler',frame=frame)
        pb[b].keyframe_insert('location',frame=frame)

def make_action(name, keys):
    a=bpy.data.actions.new(name)
    arm.animation_data.action=a
    for f,kw in keys: K(f,**kw)
    tr=arm.animation_data.nla_tracks.new(); tr.name=name
    tr.strips.new(name, 1, a)
    tr.mute=True
    arm.animation_data.action=None

def bat_mat(Gb, D):
    q=D.to_track_quat('Y','Z')
    return T(Vector(Gb)-0.1*Vector(D)) @ q.to_matrix().to_4x4()

def grip_ctrls(G, D):
    G=Vector(G); D=Vector(D).normalized()
    G2=G-0.075*D
    Gb=(G+G2)/2+0.04*D
    return {'hand_ik.L':T(G), 'hand_ik.R':T(G2), 'bat':bat_mat(Gb,D)}

POLE_L=(0.50,0.10,0.30); POLE_R=(-0.40,0.15,0.30)
POLE_L_R=(0.40,0.20,0.30); POLE_R_R=(-0.40,0.20,0.30)

# ---------------- swing (36f) ----------------
def swing_key(G,D,hips,head,thL,shL,thR,shR):
    m=grip_ctrls(G,D)
    m['elbow_pole.L']=T(POLE_L); m['elbow_pole.R']=T(POLE_R)
    return dict(
        eulers={'hips':(0,rad(hips),0),'chest':(0,rad(-12),0),'head':(0,rad(head),0),
                'thigh.L':(rad(thL),0,0),'shin.L':(rad(shL),0,0),
                'thigh.R':(rad(thR),0,0),'shin.R':(rad(shR),0,0)},
        mats=m)
mk=[]
mk.append((1,  swing_key((0.11,-0.135,0.40),(0.15,0.75,0.64), -55, 62, -8,10,-8,10)))
mk.append((10, swing_key((0.13,-0.09,0.47),(0.10,0.85,0.52),  -55, 62, -8,10,-8,10)))
mk.append((16, swing_key((0.13,-0.10,0.44),(0.70,0.45,0.55),  -50, 58,-12,14,-8,10)))
mk.append((22, swing_key((0.05,-0.20,0.30),(0.05,-0.30,-0.95),-20, 45,-25,30,-8,12)))
mk.append((30, swing_key((-0.05,-0.05,0.55),(-0.55,-0.35,0.75),-5, 25,-15,20,-10,14)))
mk.append((36, swing_key((-0.05,-0.05,0.55),(-0.55,-0.35,0.75),-5, 25,-15,20,-10,14)))
make_action('swing', mk)

# ---------------- run (24f loop) ----------------
def run_key(thL,shL,thR,shR,hL,hR,bob):
    return dict(
        eulers={'hips':(rad(8),0,0),'chest':(rad(10),0,0),'head':(rad(-8),0,0),
                'thigh.L':(rad(thL),0,0),'shin.L':(rad(shL),0,0),'foot.L':(rad(-10),0,0),
                'thigh.R':(rad(thR),0,0),'shin.R':(rad(shR),0,0),'foot.R':(rad(-10),0,0)},
        locs={'hips':(0,bob,0)},
        mats={'hand_ik.L':T(hL),'hand_ik.R':T(hR),
              'elbow_pole.L':T(POLE_L_R),'elbow_pole.R':T(POLE_R_R)})
mk=[]
mk.append((1,  run_key(-40,55, 25,20, (0.30,0.16,0.40),(-0.28,-0.24,0.36), -0.01)))
mk.append((7,  run_key(-5,25, -5,40,  (0.30,-0.05,0.38),(-0.30,-0.02,0.38), 0.01)))
mk.append((13, run_key(25,20, -40,55,  (0.30,-0.24,0.36),(-0.28,0.16,0.40), -0.01)))
mk.append((19, run_key(-5,40, -5,25,  (0.30,-0.02,0.38),(-0.30,-0.05,0.38), 0.01)))
mk.append((24, run_key(-40,55, 25,20,  (0.30,-0.22,0.33),(-0.30,0.18,0.42), -0.01)))
make_action('run', mk)

# ---------------- bowl (36f loop) ----------------
def bowl_key(handR,hips,thL,thR):
    return dict(
        eulers={'hips':(rad(hips),0,0),'chest':(rad(hips*0.6),0,0),'head':(0,0,0),
                'thigh.L':(rad(thL),0,0),'shin.L':(rad(max(10,-thL*0.7)),0,0),
                'thigh.R':(rad(thR),0,0),'shin.R':(rad(12),0,0)},
        mats={'hand_ik.L':T((0.30,-0.10,0.40)),'hand_ik.R':T(handR),
              'elbow_pole.L':T(POLE_L_R),'elbow_pole.R':T((-0.45,0.10,0.55))})
S=(-0.22,0,0.50)
mk=[]
mk.append((1,  bowl_key((S[0],S[1]+0.20,S[2]-0.20), 10,-20,10)))
mk.append((9,  bowl_key((S[0],S[1]+0.10,S[2]+0.30),  0,-30,12)))
mk.append((15, bowl_key((S[0],S[1]-0.12,S[2]+0.34), -12,-38,15)))
mk.append((22, bowl_key((S[0],S[1]-0.26,S[2]+0.02), -18,-30,12)))
mk.append((36, bowl_key((S[0],S[1]+0.20,S[2]-0.20), 10,-20,10)))
make_action('bowl', mk)

# ---------------- catch (24f loop) ----------------
def catch_key(hL,hR,hipsY,th,sh,ft,head):
    return dict(
        eulers={'hips':(rad(15 if hipsY<0 else 0),0,0),'chest':(0,0,0),'head':(rad(head),0,0),
                'thigh.L':(rad(th),0,0),'shin.L':(rad(sh),0,0),'foot.L':(rad(ft),0,0),
                'thigh.R':(rad(th),0,0),'shin.R':(rad(sh),0,0),'foot.R':(rad(ft),0,0)},
        locs={'hips':(0,hipsY,0)},
        mats={'hand_ik.L':T(hL),'hand_ik.R':T(hR),
              'elbow_pole.L':T((0.55,0.15,0.50)),'elbow_pole.R':T((-0.55,0.15,0.50))})
c1=(dict(),)*0
mk=[]
mk.append((1,  catch_key((0.24,-0.28,0.33),(-0.24,-0.28,0.33), -0.10,-45,58,-13,-12)))
mk.append((8,  catch_key((0.10,-0.18,0.72),(-0.10,-0.18,0.72),  0.03,-5,8,0,-25)))
mk.append((13, catch_key((0.04,-0.15,0.92),(-0.04,-0.15,0.92),  0.02,-5,8,0,-30)))
mk.append((24, catch_key((0.24,-0.28,0.33),(-0.24,-0.28,0.33), -0.10,-45,58,-13,-12)))
make_action('catch', mk)


# ---------------- keeper_ready (32f loop) ----------------
def kr_key(hY,hipsY,sway):
    return dict(
        eulers={'hips':(rad(12),0,rad(sway)),'chest':(rad(8),0,0),'head':(rad(-14),0,0),
                'thigh.L':(rad(-38),0,0),'shin.L':(rad(48),0,0),'foot.L':(rad(-10),0,0),
                'thigh.R':(rad(-38),0,0),'shin.R':(rad(48),0,0),'foot.R':(rad(-10),0,0)},
        locs={'hips':(0,hipsY,0)},
        mats={'hand_ik.L':T((0.26,-0.26,hY)),'hand_ik.R':T((-0.26,-0.26,hY)),
              'elbow_pole.L':T((0.58,0.15,0.35)),'elbow_pole.R':T((-0.58,0.15,0.35))})
mk=[]
mk.append((1,  kr_key(0.36,-0.08,-3)))
mk.append((16, kr_key(0.38,-0.09,3)))
mk.append((32, kr_key(0.36,-0.08,-3)))
make_action('keeper_ready', mk)

# ---------------- idle (48f loop) ----------------
def idle_key(chest,head,bob,hY):
    return dict(
        eulers={'hips':(0,0,0),'chest':(rad(chest),0,0),'head':(0,rad(head),0)},
        locs={'hips':(0,bob,0)},
        mats={'hand_ik.L':T((0.32,-0.02,hY)),'hand_ik.R':T((-0.32,-0.02,hY)),
              'elbow_pole.L':T((0.26,0.22,0.45)),'elbow_pole.R':T((-0.26,0.22,0.45))})
mk=[]
mk.append((1,  idle_key(0,0,0.0,0.30)))
mk.append((12, idle_key(3,8,-0.008,0.29)))
mk.append((24, idle_key(0,0,0.0,0.30)))
mk.append((36, idle_key(3,-8,-0.008,0.29)))
mk.append((48, idle_key(0,0,0.0,0.30)))
make_action('idle', mk)

bpy.ops.wm.save_as_mainfile(filepath='/tmp/rooftop-char.blend')
print('ANIM OK', [t.name for t in arm.animation_data.nla_tracks])
