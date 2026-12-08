# Puts out/shredder.blend into a Sollumz drawable (the structure of a working
# wasteland_buildprops model, its box collision resized to the shredder) with
# the embedded texture, and exports out/export/wl_recycler_shredder.ydr.
import bpy, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'out', 'export'); os.makedirs(OUT, exist_ok=True)
SRC = r"F:/zombiecoreframeworkfivem/wasteland/resources/[wasteland]/wasteland_buildprops/stream/"
NAME = 'wl_recycler_shredder'
TEMPLATE = 'wl_bp_wall_wood'
sm = sys.modules[[k for k in sys.modules if k.endswith('sollumz.ydr.shader_materials')][0]]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.sollumz.import_assets(directory=SRC, files=[{"name": TEMPLATE + ".ydr"}])
with bpy.data.libraries.load(os.path.join(HERE, 'out', 'shredder.blend')) as (src, dst):
    dst.objects = ['piece_hi']
hi = dst.objects[0]
root = bpy.data.objects[TEMPLATE]
model = bpy.data.objects[TEMPLATE + '.model']
comp = bpy.data.objects[TEMPLATE + '.col']
boxo = [o for o in bpy.data.objects if o.sollum_type == 'sollumz_bound_box'][0]
me = hi.data.copy(); me.name = NAME + '_mesh'
me.uv_layers[0].name = 'UVMap 0'
ca = me.color_attributes.new('Color 1', 'BYTE_COLOR', 'CORNER')
for d in ca.data: d.color_srgb = (1, 1, 1, 1)
me.materials.clear()
mat = sm.create_shader('default.sps'); mat.name = 'wlrc_shredder'
tex = bpy.data.images.load(os.path.join(HERE, 'out', 'shredder_d.dds')); tex.name = 'wlrc_shredder_d'
for n in mat.node_tree.nodes:
    if n.type == 'TEX_IMAGE' and n.name == 'DiffuseSampler':
        n.image = tex; n.texture_properties.embedded = True
me.materials.append(mat)
model.data = me
# collision: one box round the machine body, skid to hopper rim (the motor end too)
bb = [Vector(c) for c in hi.bound_box]
mn = Vector([min(v[i] for v in bb) for i in range(3)]); mx = Vector([max(v[i] for v in bb) for i in range(3)])
mn.y = -0.72; mx.y = 0.75   # the chute and the control post stick out a little; keep the walk-up side reachable
c = (mn + mx) / 2; half = (mx - mn) / 2
boxo.location = c
for v in boxo.data.vertices:
    v.co = Vector((half.x if v.co.x > 0 else -half.x, half.y if v.co.y > 0 else -half.y, half.z if v.co.z > 0 else -half.z))
bpy.data.objects.remove(hi)
root.name = NAME; model.name = NAME + '.model'; comp.name = NAME + '.col'
for x in bpy.context.selected_objects: x.select_set(False)
for o in [root] + list(root.children_recursive): o.select_set(True)
bpy.context.view_layer.objects.active = root
r = bpy.ops.sollumz.export_assets(directory=OUT, direct_export=True, use_custom_settings=True,
                                  target_formats={'NATIVE'}, target_versions={'GEN8'}, limit_to_selected=True)
f = os.path.join(OUT, NAME + '.ydr')
print('EXPORTED', r, os.path.getsize(f) if os.path.exists(f) else 'MISSING')
print('BOX', [round(v, 3) for v in mn], [round(v, 3) for v in mx])
