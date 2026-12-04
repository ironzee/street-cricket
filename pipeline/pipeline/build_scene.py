import bpy, math
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def add_sphere(loc, scale, seg=16, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return o

def add_capsule(p1, p2, r, seg=12):
    p1, p2 = Vector(p1), Vector(p2)
    mid = (p1+p2)/2
    d = p2-p1
    L = d.length
    bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=r, depth=L, location=mid)
    cyl = bpy.context.active_object
    cyl.rotation_mode='QUATERNION'
    cyl.rotation_quaternion = Vector((0,0,1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True)
    s1 = add_sphere(p1,(r,r,r),seg,seg//2+2)
    s2 = add_sphere(p2,(r,r,r),seg,seg//2+2)
    return [cyl,s1,s2]

def add_box(loc, scale, bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.modifier_add(type='BEVEL')
    o.modifiers['Bevel'].width = bevel
    o.modifiers['Bevel'].segments = 3
    bpy.ops.object.modifier_apply(modifier='Bevel')
    return o

parts = []
parts.append(add_sphere((0,0,1.36),(0.235,0.22,0.25)))
parts += add_capsule((0,0,1.04),(0,0,1.18),0.065)
parts.append(add_box((0,0,0.86),(0.19,0.105,0.22),0.05))
parts.append(add_box((0,0,0.60),(0.155,0.10,0.09),0.04))
parts.append(add_sphere((0.21,0,1.03),(0.075,0.075,0.075)))
parts.append(add_sphere((-0.21,0,1.03),(0.075,0.075,0.075)))
for sx in (1,-1):
    parts += add_capsule((0.22*sx,0,1.05),(0.40*sx,0,0.79),0.055)
    parts += add_capsule((0.40*sx,0,0.79),(0.55*sx,0,0.56),0.045)
    parts.append(add_sphere((0.57*sx,0,0.53),(0.055,0.05,0.07)))
for sx in (1,-1):
    parts += add_capsule((0.13*sx,0,0.58),(0.15*sx,0.01,0.30),0.085)
    parts += add_capsule((0.15*sx,0.01,0.30),(0.16*sx,0,0.10),0.06)
    parts.append(add_box((0.16*sx,-0.045,0.045),(0.055,0.10,0.045),0.025))

bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
body = bpy.context.active_object
body.name='body'
body.data.remesh_voxel_size = 0.018
bpy.ops.object.voxel_remesh()
bpy.ops.object.modifier_add(type='SUBSURF')
body.modifiers['Subdivision'].levels=1
body.modifiers['Subdivision'].render_levels=1
bpy.ops.object.modifier_apply(modifier='Subdivision')
bpy.ops.object.shade_smooth()

bpy.ops.object.armature_add(enter_editmode=True)
arm = bpy.context.active_object
arm.name='rig'
arm.show_in_front=True
eb = arm.data.edit_bones

def bone(name, head, tail, parent=None, connect=False):
    b = eb.new(name)
    b.head = head; b.tail = tail
    if parent: b.parent = eb[parent]
    b.use_connect = connect
    return b

bone('hips',(0,0,0.55),(0,0,0.66))
bone('spine',(0,0,0.66),(0,0,0.80),parent='hips',connect=True)
bone('chest',(0,0,0.80),(0,0,1.00),parent='spine',connect=True)
bone('neck',(0,0,1.00),(0,0,1.14),parent='chest',connect=True)
bone('head',(0,0,1.14),(0,0,1.34),parent='neck',connect=True)
for sx,tag in ((1,'.L'),(-1,'.R')):
    bone('clavicle'+tag,(0.05*sx,0,1.02),(0.18*sx,0,1.04),parent='chest')
    bone('upperarm'+tag,(0.20*sx,0,1.04),(0.40*sx,0,0.79),parent='clavicle'+tag,connect=False)
    bone('forearm'+tag,(0.40*sx,0,0.79),(0.55*sx,0,0.56),parent='upperarm'+tag,connect=True)
    bone('hand'+tag,(0.55*sx,0,0.56),(0.60*sx,0,0.50),parent='forearm'+tag,connect=True)
    bone('thigh'+tag,(0.13*sx,0,0.60),(0.15*sx,0.01,0.30),parent='hips',connect=False)
    bone('shin'+tag,(0.15*sx,0.01,0.30),(0.16*sx,0,0.10),parent='thigh'+tag,connect=True)
    bone('foot'+tag,(0.16*sx,0,0.10),(0.16*sx,-0.14,0.03),parent='shin'+tag,connect=True)

def ctrl(name, head, tail):
    b = eb.new(name); b.head=head; b.tail=tail; return b
for sx,tag in ((1,'.L'),(-1,'.R')):
    ctrl('hand_ik'+tag,(0.58*sx,-0.02,0.50),(0.58*sx,-0.02,0.42))
    ctrl('elbow_pole'+tag,(0.38*sx,0.35,0.85),(0.38*sx,0.45,0.85))
ctrl('bat',(0.56,-0.02,0.52),(0.56,-0.02,0.44))

bpy.ops.object.mode_set(mode='POSE')
for sx,tag in ((1,'.L'),(-1,'.R')):
    pb = arm.pose.bones['forearm'+tag]
    c = pb.constraints.new('IK')
    c.target = arm; c.subtarget = 'hand_ik'+tag
    c.pole_target = arm; c.pole_subtarget='elbow_pole'+tag
    c.pole_angle = math.radians(90 if sx>0 else -90)
    c.chain_count = 2
bpy.ops.object.mode_set(mode='OBJECT')

bpy.ops.object.select_all(action='DESELECT')
body.select_set(True); arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')

bpy.context.view_layer.objects.active = body

# manual weight smoothing (context-safe)
me = body.data
adj = {v.index:set() for v in me.vertices}
for e in me.edges:
    adj[e.vertices[0]].add(e.vertices[1])
    adj[e.vertices[1]].add(e.vertices[0])
def get_w(vi, gi):
    g = me.vertices[vi].groups
    for x in g:
        if x.group==gi: return x.weight
    return 0.0
for _ in range(3):
    neww = {}
    for v in me.vertices:
        tot = {}
        for nb in adj[v.index]:
            for x in me.vertices[nb].groups:
                tot[x.group] = tot.get(x.group,0.0)+x.weight
        n = max(1,len(adj[v.index]))
        for gi,w in tot.items():
            cur = get_w(v.index, gi)
            neww[(v.index,gi)] = cur*0.5 + (w/n)*0.5
    for (vi,gi),w in neww.items():
        body.vertex_groups[gi].add([vi], w, 'REPLACE')
# limit to 3 influences
for v in me.vertices:
    ws = sorted([(x.group,x.weight) for x in v.groups], key=lambda t:-t[1])
    if len(ws)>3:
        keep = dict(ws[:3]); tot=sum(keep.values()) or 1.0
        for gi,w in ws:
            if gi in keep: body.vertex_groups[gi].add([v.index], keep[gi]/tot, 'REPLACE')
            else: body.vertex_groups[gi].add([v.index], 0.0, 'REPLACE')
vg_head = body.vertex_groups['head']
for v in body.data.vertices:
    if v.co.z > 1.16:
        vg_head.add([v.index], 1.0, 'REPLACE')

def make_bat():
    blade = add_box((0,0,-0.05),(0.055,0.018,0.25),0.008)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.018, depth=0.28, location=(0,0,0.34))
    handle = bpy.context.active_object
    bpy.ops.object.select_all(action='DESELECT')
    blade.select_set(True); handle.select_set(True)
    bpy.context.view_layer.objects.active = blade
    bpy.ops.object.join()
    bat = bpy.context.active_object
    bat.name='bat'
    return bat
bat = make_bat()
bat.parent = arm
bat.parent_type='BONE'
bat.parent_bone='bat'
bat.matrix_parent_inverse = arm.matrix_world.inverted()

mat = bpy.data.materials.new('clay')
mat.use_nodes=True
bsdf = mat.node_tree.nodes['Principled BSDF']
bsdf.inputs['Base Color'].default_value=(0.8,0.65,0.55,1)
bsdf.inputs['Roughness'].default_value=0.7
body.data.materials.append(mat)
matb = bpy.data.materials.new('batmat')
matb.use_nodes=True
matb.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.85,0.7,0.45,1)
bat.data.materials.append(matb)

bpy.ops.object.light_add(type='AREA', location=(2,-4,4))
key = bpy.context.active_object
key.data.energy = 500; key.data.shape='DISK'; key.data.size=3
bpy.ops.object.light_add(type='AREA', location=(-3,-2,2))
fill = bpy.context.active_object
fill.data.energy=200; fill.data.size=4
bpy.ops.object.light_add(type='AREA', location=(0,3,3))
rim = bpy.context.active_object
rim.data.energy=300
bpy.ops.object.camera_add(location=(0,-4.5,1.0), rotation=(math.radians(85),0,0))
cam = bpy.context.active_object
sc.camera = cam
sc.render.engine='BLENDER_EEVEE_NEXT'
sc.render.resolution_x=512; sc.render.resolution_y=512
sc.render.film_transparent=True
sc.render.filepath='/tmp/test_mannequin.png'
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath='/tmp/scene.blend')
print('BUILD OK')
