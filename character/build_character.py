# Rooftop XI stylized character rig - one recolorable chibi rig, hair variants, keeper gloves.
# Blender 4.2 headless. Output: /tmp/rooftop-char.blend + renders in /tmp/char_renders/
import bpy, math, os
from mathutils import Vector, Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

# ---------- materials ----------
def mat(name, rgb, rough=0.7):
    m = bpy.data.materials.new(name); m.use_nodes=True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*rgb, 1)
    b.inputs['Roughness'].default_value = rough
    return m

SKIN   = mat('skin', (0.55, 0.34, 0.22))          # warm medium brown (sheet default)
SKIN_L = mat('skin_light', (0.76, 0.52, 0.36))
SKIN_D = mat('skin_deep', (0.38, 0.24, 0.15))
TEAM1  = mat('team_primary', (0.05, 0.35, 0.42))    # teal torso (Sun Chasers)
TEAM2  = mat('team_secondary', (0.93, 0.89, 0.78))  # cream sleeves
PANTS  = mat('pants', (0.10, 0.12, 0.25))           # navy
SHOES  = mat('shoes', (0.95, 0.95, 0.92), 0.5)      # white
HAIR   = mat('hair', (0.09, 0.07, 0.06), 0.55)      # near-black
DARK   = mat('dark', (0.06, 0.05, 0.05))            # eyes
BATMAT = mat('batmat', (0.85, 0.70, 0.45))
GLOVE  = mat('gloves', (0.75, 0.78, 0.80))          # keeper gloves (pale)
BAND   = mat('headband', (0.95, 0.75, 0.10))        # yellow band

# ---------- shape helpers ----------
def add_sphere(loc, scale, m, seg=16, rings=12, name='part'):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o = bpy.context.active_object; o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    return o

def add_capsule(p1, p2, r, m, seg=12, name='part'):
    p1, p2 = Vector(p1), Vector(p2)
    mid = (p1+p2)/2; d = p2-p1
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=d.length, location=mid)
    o = bpy.context.active_object; o.name = name
    o.rotation_mode='QUATERNION'
    o.rotation_quaternion = Vector((0,0,1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True)
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    add_sphere(p1, (r,r,r), m, seg, seg//2+2, name).select_set(False)
    add_sphere(p2, (r,r,r), m, seg, seg//2+2, name).select_set(False)
    bpy.context.view_layer.objects.active = bpy.context.scene.objects.get(o.name)
    return o


def add_limb(pts, radii, mat_ids, materials, seg=12, name='limb'):
    """Smooth tube along pts with per-segment material ids."""
    pts=[Vector(p) for p in pts]
    verts=[]; faces=[]; midx=[]; rings=[]
    n=len(pts)
    for i in range(n):
        p=pts[i]
        if i==0: d=(pts[1]-p).normalized()
        elif i==n-1: d=(p-pts[i-1]).normalized()
        else: d=(pts[i+1]-pts[i-1]).normalized()
        a=Vector((0,0,1)) if abs(d.z)<0.9 else Vector((1,0,0))
        u=d.cross(a).normalized(); v=d.cross(u)
        ring=[]
        for j in range(seg):
            ang=2*math.pi*j/seg
            off=(u*math.cos(ang)+v*math.sin(ang))*radii[i]
            verts.append(tuple(p+off)); ring.append(len(verts)-1)
        rings.append(ring)
    for i in range(n-1):
        for j in range(seg):
            faces.append((rings[i][j],rings[i][(j+1)%seg],rings[i+1][(j+1)%seg],rings[i+1][j]))
            midx.append(mat_ids[i])
    faces.append(tuple(reversed(rings[0]))); midx.append(mat_ids[0])
    faces.append(tuple(rings[-1])); midx.append(mat_ids[-1])
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
    for m in materials: o.data.materials.append(m)
    for poly,mi in zip(o.data.polygons,midx): poly.material_index=mi
    for p in o.data.polygons: p.use_smooth=True
    return o

def add_box(loc, scale, m, bevel=0.02, name='part'):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.active_object; o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.modifier_add(type='BEVEL')
    o.modifiers['Bevel'].width = bevel; o.modifiers['Bevel'].segments = 3
    bpy.ops.object.modifier_apply(modifier='Bevel')
    o.data.materials.append(m)
    return o

def add_torus(loc, major, minor, m, rot=(0,0,0), name='part'):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
        major_segments=20, minor_segments=8, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o

# ---------- body (chibi: total height ~1.0, head oversized) ----------
parts = []
parts.append(add_sphere((0,0,0.78),(0.185,0.175,0.185), SKIN, 24, 18, 'head'))   # big head
parts.append(add_sphere((0,-0.155,0.755),(0.045,0.035,0.045), SKIN, 12, 8, 'nose'))
parts.append(add_sphere((0,-0.172,0.728),(0.032,0.012,0.014), DARK, 10, 8, 'mouth'))
for sx in (1,-1):
    parts.append(add_sphere((0.065*sx,-0.155,0.80),(0.020,0.012,0.024), DARK, 10, 8, 'eye'))  # eyes
    parts.append(add_sphere((0.155*sx,-0.02,0.78),(0.03,0.02,0.045), SKIN, 10, 8, 'ear'))
# neck + torso (team primary) + hips (pants)
parts.append(add_capsule((0,0,0.55),(0,0,0.63),0.055, SKIN, 12, 'neck'))
parts.append(add_sphere((0,0,0.47),(0.175,0.125,0.155), TEAM1, 18, 12, 'torso'))
parts.append(add_sphere((0,0,0.335),(0.155,0.115,0.095), PANTS, 16, 10, 'hips'))
# arms: smooth tube, raglan sleeve (team2) to mid upper arm, skin below
def lerp(a,b,t): return tuple(x+(y-x)*t for x,y in zip(a,b))
for sx in (1,-1):
    sh=(0.165*sx,0,0.555); el=(0.265*sx,-0.005,0.435); wr=(0.30*sx,-0.01,0.33)
    pts=[sh, lerp(sh,el,0.5), lerp(sh,el,0.85), el, lerp(el,wr,0.55), wr]
    rad=[0.055,0.052,0.047,0.042,0.037,0.033]
    mid=[0,0,1,1,1]  # 0=team2 sleeve, 1=skin
    parts.append(add_limb(pts,rad,mid,[TEAM2,SKIN],12,'arm'))
    parts.append(add_sphere((0.305*sx,-0.01,0.31),(0.045,0.04,0.05), SKIN, 14, 10, 'hand'))
    parts.append(add_sphere((0.278*sx,-0.028,0.325),(0.017,0.015,0.024), SKIN, 10, 8, 'thumb'))
# legs: smooth tube (pants) + shoes
for sx in (1,-1):
    hip=(0.085*sx,0,0.305); kn=(0.095*sx,0.005,0.16); an=(0.10*sx,0,0.075)
    pts=[hip, lerp(hip,kn,0.5), kn, lerp(kn,an,0.6), an]
    rad=[0.070,0.062,0.054,0.047,0.042]
    parts.append(add_limb(pts,rad,[0,0,0,0],[PANTS],12,'leg'))
    parts.append(add_box((0.10*sx,-0.05,0.035),(0.055,0.095,0.035), SHOES, 0.02, 'shoe'))
    parts.append(add_box((0.10*sx,-0.05,0.012),(0.058,0.10,0.012), TEAM2, 0.008, 'sole'))

# join body parts by material-group into one body object
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.data.objects['head']
bpy.ops.object.join()
body = bpy.context.active_object
body.name = 'body'
bpy.ops.object.modifier_add(type='SUBSURF'); body.modifiers['Subdivision'].levels=1; body.modifiers['Subdivision'].render_levels=1
bpy.ops.object.modifier_apply(modifier='Subdivision')

# ---------- hair variants (separate objects, toggleable) ----------
def hair_mop(name='hair_mop'):
    bpy.ops.object.select_all(action='DESELECT')
    hs = []
    hs.append(add_sphere((0,0.01,0.925),(0.175,0.165,0.10), HAIR, 18, 12, name+'_cap'))
    import random; random.seed(7)
    for i in range(14):
        a = i/14*2*math.pi
        r = 0.14
        x, y = math.cos(a)*r, math.sin(a)*r*0.9 + 0.01
        z = 0.925 + 0.055 + random.uniform(-0.02, 0.03)
        s = random.uniform(0.05, 0.075)
        hs.append(add_sphere((x,y,z),(s,s,s*0.9), HAIR, 12, 8, name+f'_c{i}'))
    hs.append(add_sphere((0,-0.06,1.02),(0.09,0.08,0.07), HAIR, 12, 8, name+'_top'))
    for h in hs: h.select_set(True)
    bpy.context.view_layer.objects.active = hs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    return o

def hair_braid(name='hair_braid'):
    bpy.ops.object.select_all(action='DESELECT')
    hs = []
    hs.append(add_sphere((0,0.01,0.915),(0.17,0.16,0.095), HAIR, 18, 12, name+'_cap'))
    # side part sweep: flatten front
    hs.append(add_sphere((0,-0.10,0.88),(0.15,0.07,0.075), HAIR, 14, 10, name+'_front'))
    # braid beads down the left shoulder, starting at the ear
    z = 0.80; r = 0.040
    for i in range(6):
        hs.append(add_sphere((0.15-0.006*i, -0.055-0.016*i, z-0.082*i), (r,r,r), HAIR, 12, 8, name+f'_b{i}'))
        r *= 0.88
    hs.append(add_sphere((0.12,-0.15,0.32),(0.02,0.02,0.03), BAND, 10, 8, name+'_tie'))
    for h in hs: h.select_set(True)
    bpy.context.view_layer.objects.active = hs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    return o

def hair_headband(name='hair_headband'):
    bpy.ops.object.select_all(action='DESELECT')
    hs = []
    hs.append(add_sphere((0,0.02,0.93),(0.165,0.155,0.095), HAIR, 18, 12, name+'_cap'))
    import random; random.seed(11)
    for i in range(10):
        a = i/10*2*math.pi
        x, y = math.cos(a)*0.13, math.sin(a)*0.12+0.02
        z = 0.95 + random.uniform(-0.01,0.04)
        s = random.uniform(0.045,0.065)
        hs.append(add_sphere((x,y,z),(s,s,s*0.9), HAIR, 12, 8, name+f'_c{i}'))
    hs.append(add_torus((0,0,0.885), 0.165, 0.018, BAND, (0,0,0), name+'_band'))
    for h in hs: h.select_set(True)
    bpy.context.view_layer.objects.active = hs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    return o

def hair_wavy(name='hair_wavy'):
    bpy.ops.object.select_all(action='DESELECT')
    hs = []
    hs.append(add_sphere((0,0.01,0.92),(0.175,0.165,0.10), HAIR, 18, 12, name+'_cap'))
    import random; random.seed(21)
    for sx in (1,-1):   # side falls to the shoulders
        for i in range(3):
            z = 0.88-0.07*i
            s = 0.055-0.008*i
            hs.append(add_sphere((0.16*sx+0.01*sx*i, 0.02+0.01*i, z),(s,s,s*1.2), HAIR, 12, 8, name+f'_s{sx}_{i}'))
    for i in range(3):  # back fall
        hs.append(add_sphere(((-0.06+0.06*i), 0.15, 0.86),(0.05,0.05,0.07), HAIR, 12, 8, name+f'_bk{i}'))
    for h in hs: h.select_set(True)
    bpy.context.view_layer.objects.active = hs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    return o

def hair_cap(name='hair_cap'):
    bpy.ops.object.select_all(action='DESELECT')
    hs = []
    hs.append(add_sphere((0,0.01,0.925),(0.18,0.17,0.095), TEAM1, 18, 12, name+'_dome'))
    hs.append(add_sphere((0,-0.175,0.885),(0.09,0.075,0.018), TEAM1, 14, 8, name+'_brim'))
    hs.append(add_sphere((0,0.01,1.02),(0.03,0.03,0.02), TEAM2, 10, 8, name+'_button'))
    for h in hs: h.select_set(True)
    bpy.context.view_layer.objects.active = hs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    return o

def glasses(name='glasses'):
    bpy.ops.object.select_all(action='DESELECT')
    hs = []
    for sx in (1,-1):
        hs.append(add_torus((0.065*sx,-0.163,0.80), 0.032, 0.007, DARK, (math.radians(90),0,0), name+f'_r{sx}'))
    hs.append(add_box((0,-0.163,0.80),(0.035,0.006,0.006), DARK, 0.003, name+'_bridge'))
    for h in hs: h.select_set(True)
    bpy.context.view_layer.objects.active = hs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    return o

def chest_logo(name='chest_logo'):
    # yellow sun: disc + ray bumps
    bpy.ops.object.select_all(action='DESELECT')
    hs = [add_sphere((0,-0.132,0.50),(0.045,0.030,0.045), BAND, 16, 12, name+'_disc')]
    for i in range(8):
        a = i/8*2*math.pi
        hs.append(add_sphere((math.cos(a)*0.058,-0.115+math.sin(a)*0.008,0.50+math.sin(a)*0.058*0),(0.014,0.014,0.014), BAND, 10, 8, name+f'_ray{i}'))
    # rays around the disc edge in the facing plane
    hs = hs[:1]
    import math as m
    for i in range(8):
        a = i/8*2*m.pi
        hs.append(add_sphere((m.cos(a)*0.058,-0.126,m.sin(a)*0.058+0.50),(0.013,0.012,0.013), BAND, 10, 8, name+f'_ray{i}'))
    for h in hs: h.select_set(True)
    bpy.context.view_layer.objects.active = hs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    return o

sw = []
for i,m in enumerate((SKIN,SKIN_L,SKIN_D)):
    sw.append(add_sphere((0.15*i,0.30,-0.05),(0.04,0.04,0.04), m, 10, 8, 'swatch'))
bpy.ops.object.select_all(action='DESELECT')
for o in sw: o.select_set(True)
bpy.context.view_layer.objects.active = sw[0]
bpy.ops.object.join()
swatches = bpy.context.active_object; swatches.name='skin_swatches'
swatches.hide_set(True); swatches.hide_render=True

hm = hair_mop(); hb = hair_braid(); hh = hair_headband(); hw = hair_wavy(); hc = hair_cap(); gl2 = glasses(); logo = chest_logo()
for o in (hb,hh,hw,hc,gl2):
    o.hide_render = True; o.hide_set(True)

# ---------- keeper gloves (separate, toggleable) ----------
bpy.ops.object.select_all(action='DESELECT')
gl = []
for sx in (1,-1):
    gl.append(add_sphere((0.315*sx,-0.01,0.295),(0.058,0.05,0.065), GLOVE, 14, 10, 'glove'))
    # cuff
    gl.append(add_box((0.30*sx,-0.005,0.37),(0.05,0.045,0.028), TEAM2, 0.012, 'cuff'))
for g in gl: g.select_set(True)
bpy.context.view_layer.objects.active = gl[0]
bpy.ops.object.join()
gloves = bpy.context.active_object; gloves.name='keeper_gloves'

# ---------- bat ----------
# geometry: grip at object origin, handle+blade along local +Y, flat faces +/-Z
blade = add_box((0,0.39,0),(0.05,0.21,0.016), BATMAT, 0.008, 'blade')
bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.016, depth=0.22, location=(0,0.11,0), rotation=(math.radians(90),0,0))
handle = bpy.context.active_object; handle.data.materials.append(DARK)
bpy.ops.object.select_all(action='DESELECT')
blade.select_set(True); handle.select_set(True)
bpy.context.view_layer.objects.active = blade
bpy.ops.object.join()
bat = bpy.context.active_object; bat.name='bat'
bpy.context.scene.cursor.location = (0,0,0)
bpy.ops.object.origin_set(type='ORIGIN_CURSOR')   # grip = origin, blade along local +Y

# ---------- rig ----------
bpy.ops.object.armature_add(enter_editmode=True)
arm = bpy.context.active_object; arm.name='rig'
arm.show_in_front=True
eb = arm.data.edit_bones
def bone(n, h, t, parent=None, connect=False):
    b = eb.new(n); b.head=h; b.tail=t
    if parent: b.parent = eb[parent]
    b.use_connect = connect
    return b
bone('hips',(0,0,0.28),(0,0,0.36))
bone('spine',(0,0,0.36),(0,0,0.46),parent='hips',connect=True)
bone('chest',(0,0,0.46),(0,0,0.58),parent='spine',connect=True)
bone('neck',(0,0,0.58),(0,0,0.66),parent='chest',connect=True)
bone('head',(0,0,0.66),(0,0,0.80),parent='neck',connect=True)
for sx,tag in ((1,'.L'),(-1,'.R')):
    bone('clavicle'+tag,(0.04*sx,0,0.56),(0.14*sx,0,0.56),parent='chest')
    bone('upperarm'+tag,(0.15*sx,0,0.56),(0.265*sx,-0.005,0.435),parent='clavicle'+tag)
    bone('forearm'+tag,(0.265*sx,-0.005,0.435),(0.30*sx,-0.01,0.33),parent='upperarm'+tag,connect=True)
    bone('hand'+tag,(0.30*sx,-0.01,0.33),(0.31*sx,-0.01,0.28),parent='forearm'+tag,connect=True)
    bone('thigh'+tag,(0.085*sx,0,0.31),(0.095*sx,0.005,0.16),parent='hips')
    bone('shin'+tag,(0.095*sx,0.005,0.16),(0.10*sx,0,0.075),parent='thigh'+tag,connect=True)
    bone('foot'+tag,(0.10*sx,0,0.075),(0.10*sx,-0.13,0.03),parent='shin'+tag,connect=True)
def ctrl(n,h,t):
    b = eb.new(n); b.head=h; b.tail=t; return b
for sx,tag in ((1,'.L'),(-1,'.R')):
    ctrl('hand_ik'+tag,(0.32*sx,-0.02,0.30),(0.32*sx,-0.02,0.24))
    ctrl('elbow_pole'+tag,(0.26*sx,0.22,0.45),(0.26*sx,0.28,0.45))
ctrl('bat',(0.33,-0.02,0.40),(0.33,-0.02,0.30))

bpy.ops.object.mode_set(mode='POSE')
for sx,tag in ((1,'.L'),(-1,'.R')):
    pb = arm.pose.bones['forearm'+tag]
    c = pb.constraints.new('IK')
    c.target=arm; c.subtarget='hand_ik'+tag
    c.pole_target=arm; c.pole_subtarget='elbow_pole'+tag
    c.pole_angle = math.radians(90 if sx>0 else -90)
    c.chain_count=2
bpy.ops.object.mode_set(mode='OBJECT')

# parent body + extras to armature
for obj,auto in ((body,True),(hm,False),(hb,False),(hh,False),(hw,False),(hc,False),(gl2,False),(gloves,True),(logo,True)):
    obj.hide_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True); arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type='ARMATURE_AUTO' if auto else 'ARMATURE')
# hair must follow head bone only
for hobj in (hm,hb,hh,hw,hc,gl2):
    vg = hobj.vertex_groups.get('head')
    # wipe all groups, assign head
    for v in hobj.data.vertices:
        for g in list(hobj.vertex_groups):
            pass
for hobj in (hm,hb,hh,hw,hc,gl2):
    # ensure full weight to head bone
    if 'head' not in [g.name for g in hobj.vertex_groups]:
        hobj.vertex_groups.new(name='head')
    vg = hobj.vertex_groups['head']
    vg.add(list(range(len(hobj.data.vertices))), 1.0, 'REPLACE')

# gloves: rigid-follow hands (replace auto weights with hand-bone groups)
for vg in list(gloves.vertex_groups):
    gloves.vertex_groups.remove(vg)
vgL = gloves.vertex_groups.new(name='hand.L'); vgR = gloves.vertex_groups.new(name='hand.R')
idxL=[i for i,v in enumerate(gloves.data.vertices) if v.co.x>0]
idxR=[i for i,v in enumerate(gloves.data.vertices) if v.co.x<=0]
if idxL: vgL.add(idxL,1.0,'REPLACE')
if idxR: vgR.add(idxR,1.0,'REPLACE')

bat.parent = arm; bat.parent_type='BONE'; bat.parent_bone='bat'
bat.matrix_parent_inverse = Matrix.Identity(4)
bat.matrix_basis = Matrix.Identity(4)

for nm,on in (('hair_mop',True),('hair_braid',False),('hair_headband',False),('hair_wavy',False),('hair_cap',False),('glasses',False),('keeper_gloves',False),('bat',True),('skin_swatches',False)):
    o=bpy.data.objects[nm]; o.hide_set(not on); o.hide_render=not on

# ---------- lights + camera ----------
bpy.ops.object.light_add(type='AREA', location=(2,-4,3))
k=bpy.context.active_object; k.data.energy=400; k.data.shape='DISK'; k.data.size=3
bpy.ops.object.light_add(type='AREA', location=(-3,-2,2))
f=bpy.context.active_object; f.data.energy=180; f.data.size=4
bpy.ops.object.light_add(type='AREA', location=(0,3,3))
r=bpy.context.active_object; r.data.energy=250
bpy.ops.object.camera_add(location=(0,-2.8,0.6), rotation=(math.radians(85),0,0))
cam = bpy.context.active_object; sc.camera=cam
sc.render.engine='BLENDER_EEVEE_NEXT'
sc.render.resolution_x=512; sc.render.resolution_y=512
sc.render.film_transparent=True

bpy.ops.wm.save_as_mainfile(filepath='/tmp/rooftop-char.blend')
print('CHAR BUILD OK')
