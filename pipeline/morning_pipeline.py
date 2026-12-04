# Morning pipeline: import Hunyuan mesh, normalize, skin, texture from art, render deliverables.
import bpy, math, os, sys
from mathutils import Vector

bpy.ops.wm.open_mainfile(filepath='/tmp/scene_anim.blend')
sc = bpy.context.scene
arm = bpy.data.objects['rig']

# ---- import hunyuan mesh ----
argv = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
GLB = argv[0] if argv else '/tmp/aarav-shape.glb'
old = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=GLB)
new = [o for o in bpy.data.objects if o not in old]
meshes = [o for o in new if o.type=='MESH']
print('imported meshes:', [m.name for m in meshes])
# join hunyuan meshes
bpy.ops.object.select_all(action='DESELECT')
for m in meshes: m.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.join()
hm = bpy.context.active_object
hm.name='aarav'
# drop its materials/textures (we reproject our own)
hm.data.materials.clear()

# remove mannequin body
bpy.data.objects.remove(bpy.data.objects['body'])

# ---- normalize: fit to rig space (feet z=0, head z=1.62, center x=y=0) ----
import numpy as np
vs = np.array([hm.matrix_world @ v.co for v in hm.data.vertices])
mn, mx = vs.min(0), vs.max(0)
h = mx[2]-mn[2]
scale = 1.62/h
hm.scale = (scale,scale,scale)
bpy.ops.object.transform_apply(scale=True)
vs = np.array([hm.matrix_world @ v.co for v in hm.data.vertices])
mn, mx = vs.min(0), vs.max(0)
hm.location = (-(mn[0]+mx[0])/2, -(mn[1]+mx[1])/2, -mn[2])
bpy.ops.object.transform_apply(location=True)

# ---- skin ----
bpy.ops.object.select_all(action='DESELECT')
hm.select_set(True); arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
bpy.context.view_layer.objects.active = hm
me = hm.data
adj = {v.index:set() for v in me.vertices}
for e in me.edges:
    adj[e.vertices[0]].add(e.vertices[1]); adj[e.vertices[1]].add(e.vertices[0])
def get_w(vi, gi):
    for x in me.vertices[vi].groups:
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
            neww[(v.index,gi)] = get_w(v.index,gi)*0.5 + (w/n)*0.5
    for (vi,gi),w in neww.items():
        hm.vertex_groups[gi].add([vi], w, 'REPLACE')
for v in me.vertices:
    ws = sorted([(x.group,x.weight) for x in v.groups], key=lambda t:-t[1])
    if len(ws)>3:
        keep = dict(ws[:3]); t=sum(keep.values()) or 1.0
        for gi,w in ws:
            if gi in keep: hm.vertex_groups[gi].add([v.index], keep[gi]/t, 'REPLACE')
            else: hm.vertex_groups[gi].add([v.index], 0.0, 'REPLACE')
if 'head' in hm.vertex_groups:
    vg = hm.vertex_groups['head']
    for v in me.vertices:
        if v.co.z > 1.16:
            vg.add([v.index], 1.0, 'REPLACE')

# ---- texture: build atlas (front | side | back), project per face by normal ----
from PIL import Image
FW,FH = 210,172
SW,SH = 94,190
BW,BH = 100,190
# crops prepared by shell: atlas_front.png atlas_side.png atlas_back.png
atlas = Image.new('RGB',(FW+SW+BW, max(FH,SH,BH)))
atlas.paste(Image.open('/tmp/atlas_front.png'),(0,0))
atlas.paste(Image.open('/tmp/atlas_side.png'),(FW,0))
atlas.paste(Image.open('/tmp/atlas_back.png'),(FW+SW,0))
atlas_path='/tmp/atlas.png'; atlas.save(atlas_path)
AW, AH = atlas.size

img = bpy.data.images.load(atlas_path)
mat = bpy.data.materials.new('aaravmat'); mat.use_nodes=True
bsdf = mat.node_tree.nodes['Principled BSDF']
tex = mat.node_tree.nodes.new('ShaderNodeTexImage')
tex.image = img
mat.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
bsdf.inputs['Roughness'].default_value=0.75
hm.data.materials.append(mat)
uv = me.uv_layers.new(name='AtlasUV')
me.uv_layers.active = uv

# character bbox for mapping
vs = np.array([v.co for v in me.vertices])
mn, mx = vs.min(0), vs.max(0)
# views: (viewdir, atlas_x_off, atlas_w, img_w_px, img_h_px)
views = [((0,-1,0),0,FW,FW,FH),      # front: camera at -Y
         ((1,0,0),FW,SW,SW,SH),      # side: camera at +X (character faces -Y; side view from +X shows him facing +x? measure)
         ((0,1,0),FW+SW,BW,BW,BH)]   # back
def world_to_uv(co, vdir, ax, aw, flip_u):
    if abs(vdir[1])==1:  # front/back: x->u, z->v
        u3, v3 = co[0], co[2]
        urange = (mn[0],mx[0])
    else:                # side: y->u, z->v
        u3, v3 = co[1], co[2]
        urange = (mn[1],mx[1])
    u01 = (u3-urange[0])/max(1e-6,(urange[1]-urange[0]))
    v01 = (v3-mn[2])/max(1e-6,(mx[2]-mn[2]))
    if flip_u: u01 = 1-u01
    return ((ax + u01*aw)/AW, v01)   # blender v=0 = image bottom row = feet
for poly in me.polygons:
    n = poly.normal
    best = max(views, key=lambda vv: abs(Vector(vv[0]).dot(n)))
    vdir, ax, aw, iw, ih = best
    # side image shows boy facing left (-Y at u=0): flip for -X faces so both
    # sides put his front at u=0; back view is seen from behind: mirror x.
    if vdir[0] != 0: flip_u = (n.x < 0)
    elif vdir[1] == 1: flip_u = True
    else: flip_u = False
    for li in poly.loop_indices:
        loop = me.loops[li]
        co = me.vertices[loop.vertex_index].co
        u,v = world_to_uv(co, vdir, ax, aw, flip_u)
        uv.data[li].uv = (u, v)

# ---- lights for textured look (softer) ----
# keep existing 3 area lights

# ---- render swing frames (EEVEE, transparent, 384px) ----
sc.render.engine='BLENDER_EEVEE_NEXT'
sc.render.resolution_x=384; sc.render.resolution_y=384
sc.render.film_transparent=True
cam = bpy.data.objects['Camera']
cam.location = (3.6,-0.6,1.0)
look = Vector((0,0,0.75))-Vector(cam.location)
cam.rotation_euler = look.to_track_quat('-Z','Y').to_euler()
os.makedirs('/tmp/final', exist_ok=True)
frames = [1,8,14,20,30,44]
for f in frames:
    sc.frame_set(f)
    sc.render.filepath=f'/tmp/final/swing_f{f:02d}.png'
    bpy.ops.render.render(write_still=True)

# ---- turntable: rest pose, 8 angles ----
sc.frame_set(1)
# clear pose to rest? keep stance frame 1; instead reset to A-pose rest
for pb in arm.pose.bones:
    pb.location = Vector((0,0,0))
    pb.rotation_mode='QUATERNION'; pb.rotation_quaternion = (1,0,0,0)
import math as m2
for i in range(8):
    ang = m2.radians(i*45)
    R = 4.2
    cam.location = (R*m2.sin(ang), -R*m2.cos(ang), 1.0)
    look = Vector((0,0,0.85))-Vector(cam.location)
    cam.rotation_euler = look.to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'/tmp/final/turntable_{i}.png'
    bpy.ops.render.render(write_still=True)

# ---- sprite strip: montage swing frames side by side ----
from PIL import Image as _Im
frames_imgs = [_Im.open(f'/tmp/final/swing_f{f:02d}.png') for f in frames]
sw, sh = frames_imgs[0].size
strip = _Im.new('RGBA',(sw*len(frames_imgs), sh))
for i,im in enumerate(frames_imgs): strip.paste(im,(i*sw,0),im)
strip.save('/tmp/final/sprite_strip.png')
bpy.ops.wm.save_as_mainfile(filepath='/tmp/scene_final.blend')
print('MORNING OK')
