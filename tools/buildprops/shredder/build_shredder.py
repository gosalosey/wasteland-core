# Twin-shaft scrap shredder (the recycler machine): builds the model, bakes
# one 1024 texture (colour x AO) and renders a preview.
#   blender -b --python build_shredder.py
# Output: out/shredder.blend (object "piece_hi"), out/shredder_d.png, out/preview.png
# Textures: ambientCG (CC0) 2K-JPG folders in TEX (Rust004, PaintedMetal004,
# Metal024, Metal041B, Leaking008).
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'out'); os.makedirs(OUT, exist_ok=True)
TEX = os.environ.get('WL_TEX', r'F:/HollowManor_work/downloads/ambientcg')
SIZE = 1024
random.seed(7)

for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for m in list(bpy.data.meshes): bpy.data.meshes.remove(m)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)

def img(name, kind, colour=True):
    p = os.path.join(TEX, name, f'{name}_2K-JPG_{kind}.jpg')
    i = bpy.data.images.load(p, check_existing=True)
    if not colour: i.colorspace_settings.name = 'Non-Color'
    return i

# ----------------------------------------------------------------------------- materials
def material(name, tint, base='PaintedMetal004', rust=0.25, rust_scale=1.6, grime=0.35, rough=0.6, metal=0.4, stripes=False):
    m = bpy.data.materials.new(name); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    bsdf = n['Principled BSDF']
    tc = n.new('ShaderNodeTexCoord')
    def tex(tname, scale):
        mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (scale,) * 3
        l.new(tc.outputs['Object'], mp.inputs['Vector'])
        t = n.new('ShaderNodeTexImage'); t.image = img(tname, 'Color'); t.projection = 'BOX'; t.projection_blend = 0.3
        l.new(mp.outputs['Vector'], t.inputs['Vector'])
        return t.outputs['Color']
    def mix(a, b, fac, mode='MIX'):
        x = n.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = mode
        for sock, v in ((x.inputs['Factor'], fac), (x.inputs['A'], a), (x.inputs['B'], b)):
            if isinstance(v, (int, float)): sock.default_value = v
            elif isinstance(v, tuple): sock.default_value = v
            else: l.new(v, sock)
        return x.outputs['Result']
    # the texture only gives wear and detail (grey); the colour is the tint
    bw = n.new('ShaderNodeRGBToBW'); l.new(tex(base, 1.2), bw.inputs['Color'])
    detail = n.new('ShaderNodeMapRange'); detail.inputs['To Min'].default_value = 0.72; detail.inputs['To Max'].default_value = 1.08
    l.new(bw.outputs['Val'], detail.inputs['Value'])
    paint = mix(tint + (1,), detail.outputs['Result'], 1.0, 'MULTIPLY')
    if stripes:
        w = n.new('ShaderNodeTexWave'); w.wave_type = 'BANDS'; w.bands_direction = 'DIAGONAL'
        w.inputs['Scale'].default_value = 3.2; w.inputs['Distortion'].default_value = 0
        l.new(tc.outputs['Object'], w.inputs['Vector'])
        r = n.new('ShaderNodeValToRGB'); r.color_ramp.interpolation = 'CONSTANT'
        r.color_ramp.elements[0].color = (0.015, 0.015, 0.015, 1); r.color_ramp.elements[1].position = 0.5
        r.color_ramp.elements[1].color = (0.85, 0.6, 0.05, 1)
        l.new(w.outputs['Fac'], r.inputs['Fac'])
        paint = mix(paint, r.outputs['Color'], 0.9)
    # rust where a noise mask says so (more at the bottom)
    noise = n.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value = rust_scale; noise.inputs['Detail'].default_value = 8
    l.new(tc.outputs['Object'], noise.inputs['Vector'])
    ramp = n.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = max(0.0, 0.62 - rust * 0.35); ramp.color_ramp.elements[1].position = 0.7 - rust * 0.25 + 0.06
    l.new(noise.outputs['Fac'], ramp.inputs['Fac'])
    col = mix(paint, tex('Rust004', 1.5), ramp.outputs['Color'])
    # grime streaks
    g = tex('Leaking008', 0.8)
    col = mix(col, g, grime, 'MULTIPLY')
    l.new(col, bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Metallic'].default_value = metal
    return m

MAT = {
    'yellow': material('yellow', (0.95, 0.62, 0.08), rust=0.35),
    'stripes': material('stripes', (1, 1, 1), rust=0.25, stripes=True),
    'steel': material('steel', (0.42, 0.43, 0.45), base='Metal041B', rust=0.45, rust_scale=3.0, grime=0.25, metal=0.8),
    'blade': material('blade', (0.78, 0.78, 0.8), base='Metal024', rust=0.22, rust_scale=6.0, grime=0.08, rough=0.3, metal=0.9),
    'green': material('green', (0.18, 0.28, 0.2), rust=0.3),
    'dark': material('dark', (0.12, 0.12, 0.12), base='Metal041B', rust=0.15, grime=0.3, metal=0.5),
    'red': material('red', (0.75, 0.05, 0.03), rust=0.05, grime=0.1, rough=0.35),
    'go': material('go', (0.1, 0.55, 0.12), rust=0.05, grime=0.1, rough=0.35),
}

parts = []

def obj(bm, mat, name='p'):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    me.materials.append(MAT[mat]); parts.append(o)
    return o

def box(x0, y0, z0, x1, y1, z1, mat, bevel=0.006):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector(((x0 + x1) / 2 + v.co.x * (x1 - x0), (y0 + y1) / 2 + v.co.y * (y1 - y0), (z0 + z1) / 2 + v.co.z * (z1 - z0)))
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect='EDGES')
    return obj(bm, mat)

def cyl(axis, c, r, length, mat, seg=20, rot=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=length)
    m = Matrix.Rotation(rot, 4, 'Z')
    if axis == 'X': m = Matrix.Rotation(math.pi / 2, 4, 'Y') @ m
    elif axis == 'Y': m = Matrix.Rotation(math.pi / 2, 4, 'X') @ m
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(c)) @ m, verts=bm.verts)
    return obj(bm, mat)

def plate(quad, thick, mat):
    """A plate from 4 corners (outer face), pushed `thick` along its normal."""
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in quad]
    f = bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=[f])
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    nrm = f.normal.copy()
    moved = [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=-nrm * thick, verts=moved)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(bm, mat)

def cutter(x, y, z, angle):
    """A hooked cutter disc in the YZ plane, `x` thick 0.05."""
    bm = bmesh.new()
    pts, teeth, steps = [], 3, 54
    for k in range(steps):
        t = k / steps
        a = 2 * math.pi * t + angle
        s = (t * teeth) % 1.0
        r = 0.165 + 0.085 * (s / 0.82 if s < 0.82 else (1 - s) / 0.18 * 1.0)   # slow rise, sharp hook
        pts.append(bm.verts.new((x - 0.025, y + math.cos(a) * r, z + math.sin(a) * r)))
    f = bm.faces.new(pts)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=Vector((0.05, 0, 0)), verts=[e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(bm, 'blade')

# ----------------------------------------------------------------------------- model
# x: along the shafts (motor at +x), y: front (+y, controls) / back, z: up. Origin: ground, middle of the chamber.
# skid
for y in (-0.5, 0.5):
    box(-0.95, y - 0.06, 0.0, 1.45, y + 0.06, 0.12, 'steel')
for x in (-0.85, 0.0, 0.85, 1.35):
    box(x - 0.05, -0.5, 0.02, x + 0.05, 0.5, 0.1, 'steel')
# legs and frame under the chamber
for x in (-0.55, 0.55):
    for y in (-0.38, 0.38):
        box(x - 0.05, y - 0.05, 0.12, x + 0.05, y + 0.05, 0.6, 'yellow')
box(-0.62, -0.46, 0.5, 0.62, -0.38, 0.6, 'yellow'); box(-0.62, 0.38, 0.5, 0.62, 0.46, 0.6, 'yellow')
# cutting chamber: side plates and heavy bearing end plates
box(-0.6, -0.47, 0.58, 0.6, -0.41, 1.17, 'yellow')
box(-0.6, 0.41, 0.58, 0.6, 0.47, 1.17, 'yellow')
box(-0.72, -0.47, 0.58, -0.6, 0.47, 1.2, 'yellow')
box(0.6, -0.47, 0.58, 0.72, 0.47, 1.2, 'yellow')
# ribs on the side plates
for x in (-0.3, 0.0, 0.3):
    box(x - 0.025, 0.47, 0.62, x + 0.025, 0.51, 1.12, 'yellow'); box(x - 0.025, -0.51, 0.62, x + 0.025, -0.47, 1.12, 'yellow')
# discharge chute (back, under the chamber)
plate([(-0.55, -0.4, 0.6), (0.55, -0.4, 0.6), (0.55, -0.8, 0.32), (-0.55, -0.8, 0.32)], 0.03, 'steel')
for x in (-0.56, 0.56):
    plate([(x, -0.4, 0.6), (x, -0.8, 0.32), (x, -0.8, 0.42), (x, -0.4, 0.68)], 0.02, 'steel')
# two shafts with interleaved hooked cutters, spacers between
SHAFT_Z = 0.93
for j, y in enumerate((-0.165, 0.165)):
    cyl('X', (0.0, y, SHAFT_Z), 0.055, 1.44, 'dark', seg=6)
    off = 0.0 if j == 0 else 0.06
    for i in range(10):
        x = -0.54 + off + i * 0.12
        if x > 0.56: continue
        cutter(x, y, SHAFT_Z, random.uniform(0, 2 * math.pi) + (math.pi / 3 if j else 0))
        if x + 0.06 < 0.57:
            cyl('X', (x + 0.06, y, SHAFT_Z), 0.09, 0.07, 'dark', seg=16)
    # bearing caps on both end plates
    for x in (-0.74, 0.74):
        cyl('X', (x, y, SHAFT_Z), 0.11, 0.05, 'dark', seg=20)
        for b in range(6):
            a = b * math.pi / 3
            cyl('X', (x + (0.03 if x > 0 else -0.03), y + math.cos(a) * 0.085, SHAFT_Z + math.sin(a) * 0.085), 0.012, 0.03, 'steel', seg=6)
# bolts along the side plates
for y, d in ((0.47, 1), (-0.47, -1)):
    for x in (-0.55, -0.15, 0.15, 0.55):
        for z in (0.66, 1.1):
            cyl('Y', (x, y + d * 0.012, z), 0.014, 0.025, 'steel', seg=6)
# hopper (flared) with a hazard-striped rim
H0, H1 = 1.17, 1.78
lo = (0.6, 0.41); hi = (0.88, 0.7)
corners_lo = [(-lo[0], -lo[1]), (lo[0], -lo[1]), (lo[0], lo[1]), (-lo[0], lo[1])]
corners_hi = [(-hi[0], -hi[1]), (hi[0], -hi[1]), (hi[0], hi[1]), (-hi[0], hi[1])]
for k in range(4):
    a, b = k, (k + 1) % 4
    q = [(corners_lo[a][0], corners_lo[a][1], H0), (corners_lo[b][0], corners_lo[b][1], H0),
         (corners_hi[b][0], corners_hi[b][1], H1), (corners_hi[a][0], corners_hi[a][1], H1)]
    plate(q, 0.03, 'yellow')
R = 0.06
box(-hi[0] - 0.03, -hi[1] - 0.03, H1 - 0.01, hi[0] + 0.03, -hi[1] + R, H1 + 0.05, 'stripes')
box(-hi[0] - 0.03, hi[1] - R, H1 - 0.01, hi[0] + 0.03, hi[1] + 0.03, H1 + 0.05, 'stripes')
box(-hi[0] - 0.03, -hi[1] + R, H1 - 0.01, -hi[0] + R, hi[1] - R, H1 + 0.05, 'stripes')
box(hi[0] - R, -hi[1] + R, H1 - 0.01, hi[0] + 0.03, hi[1] - R, H1 + 0.05, 'stripes')
# gearbox and motor (+x end)
box(0.72, -0.26, 0.62, 1.02, 0.26, 1.12, 'green', bevel=0.02)
box(0.74, -0.3, 0.58, 1.0, 0.3, 0.64, 'green')
cyl('X', (1.06, 0.0, 0.85), 0.11, 0.1, 'dark', seg=20)             # coupling guard
cyl('X', (1.3, 0.0, 0.85), 0.19, 0.4, 'green', seg=28)             # motor
for k in range(14):                                                 # cooling fins
    a = k * 2 * math.pi / 14
    c = (1.3, math.cos(a) * 0.2, 0.85 + math.sin(a) * 0.2)
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * 0.36, v.co.y * 0.02, v.co.z * 0.03))
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(c)) @ Matrix.Rotation(a, 4, 'X'), verts=bm.verts)
    obj(bm, 'green')
cyl('X', (1.52, 0.0, 0.85), 0.16, 0.05, 'dark', seg=28)             # fan cover
box(1.18, -0.08, 1.02, 1.36, 0.08, 1.12, 'dark')                    # terminal box
box(1.12, -0.22, 0.12, 1.48, 0.22, 0.66, 'steel', bevel=0.01)       # motor stand
# control post at the front
box(-0.42, 0.72, 0.12, -0.36, 0.78, 1.1, 'steel')
box(-0.56, 0.68, 1.02, -0.22, 0.84, 1.38, 'yellow', bevel=0.015)
cyl('Y', (-0.46, 0.855, 1.22), 0.045, 0.04, 'red', seg=20)          # emergency stop
cyl('Y', (-0.46, 0.875, 1.22), 0.055, 0.02, 'red', seg=20)
cyl('Y', (-0.31, 0.855, 1.26), 0.025, 0.03, 'go', seg=16)           # start
cyl('Y', (-0.31, 0.855, 1.15), 0.025, 0.03, 'dark', seg=16)
box(-0.42, 0.66, 0.48, -0.36, 0.72, 0.54, 'steel')                  # brace to the frame
box(-0.42, 0.46, 0.48, -0.36, 0.68, 0.54, 'steel')
# ----------------------------------------------------------------------------- join, uv, bake
for o in bpy.context.selected_objects: o.select_set(False)
for o in parts: o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
hi_obj = bpy.context.view_layer.objects.active
hi_obj.name = 'piece_hi'
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
bpy.ops.object.mode_set(mode='OBJECT')
hi_obj.data.uv_layers[0].name = 'bake'

scene = bpy.context.scene
scene.render.engine = 'CYCLES'; scene.cycles.device = 'CPU'; scene.cycles.samples = 64

def bake(kind, name):
    im = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    for m in hi_obj.data.materials:
        nd = m.node_tree.nodes.new('ShaderNodeTexImage'); nd.image = im
        m.node_tree.nodes.active = nd
    if kind == 'DIFFUSE':
        scene.render.bake.use_pass_direct = False; scene.render.bake.use_pass_indirect = False; scene.render.bake.use_pass_color = True
    scene.render.bake.margin = 6
    bpy.ops.object.bake(type=kind)
    for m in hi_obj.data.materials:
        for nd in [x for x in m.node_tree.nodes if x.type == 'TEX_IMAGE' and x.image == im]: m.node_tree.nodes.remove(nd)
    return im

col = bake('DIFFUSE', 'bake_col')
scene.cycles.samples = 48
ao = bake('AO', 'bake_ao')
cp, ap = list(col.pixels), list(ao.pixels)
out = [0.0] * len(cp)
for i in range(0, len(cp), 4):
    a = 0.35 + 0.65 * ap[i]
    out[i], out[i + 1], out[i + 2], out[i + 3] = cp[i] * a, cp[i + 1] * a, cp[i + 2] * a, 1.0
final = bpy.data.images.new('shredder_d', SIZE, SIZE, alpha=False)
final.pixels = out
final.filepath_raw = os.path.join(OUT, 'shredder_d.png'); final.file_format = 'PNG'; final.save()

# one simple material with the baked texture (what the game will show)
bm_mat = bpy.data.materials.new('baked'); bm_mat.use_nodes = True
t = bm_mat.node_tree.nodes.new('ShaderNodeTexImage'); t.image = final
bsdf = bm_mat.node_tree.nodes['Principled BSDF']; bsdf.inputs['Roughness'].default_value = 0.7
bm_mat.node_tree.links.new(t.outputs['Color'], bsdf.inputs['Base Color'])
hi_obj.data.materials.clear(); hi_obj.data.materials.append(bm_mat)
print('TRIS', sum(len(p.vertices) - 2 for p in hi_obj.data.polygons))
bb = [hi_obj.matrix_world @ Vector(c) for c in hi_obj.bound_box]
print('BOUNDS', [round(min(v[i] for v in bb), 3) for i in range(3)], [round(max(v[i] for v in bb), 3) for i in range(3)])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'shredder.blend'))

# ----------------------------------------------------------------------------- preview
def shot(path, loc, look):
    cam = bpy.data.cameras.new('c'); cam.lens = 40
    co = bpy.data.objects.new('cam', cam); scene.collection.objects.link(co)
    co.location = loc
    d = Vector(look) - Vector(loc); co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    scene.camera = co
    scene.render.resolution_x, scene.render.resolution_y = 1100, 800
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
ground = bpy.data.meshes.new('g'); gbm = bmesh.new(); bmesh.ops.create_grid(gbm, x_segments=1, y_segments=1, size=8); gbm.to_mesh(ground)
go = bpy.data.objects.new('ground', ground); scene.collection.objects.link(go)
gm = bpy.data.materials.new('gm'); gm.use_nodes = True; gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.25, 0.23, 0.2, 1)
ground.materials.append(gm)
sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 3.5; so = bpy.data.objects.new('sun', sun); scene.collection.objects.link(so)
so.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
scene.world = bpy.data.worlds.new('w'); scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.45, 0.5, 0.58, 1)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.8
scene.cycles.samples = 96
shot(os.path.join(OUT, 'preview.png'), (2.9, 3.2, 2.9), (0.2, 0.0, 0.9))
shot(os.path.join(OUT, 'preview_top.png'), (0.6, 1.9, 3.4), (0.0, 0.0, 1.0))
print('BUILD DONE')
