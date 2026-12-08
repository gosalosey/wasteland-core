import bpy, os
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.sollumz.import_assets(directory=os.path.join(HERE, 'out', 'export') + os.sep, files=[{"name": "wl_recycler_shredder.ydr"}])
for o in bpy.data.objects:
    line = ['VERIFY', o.name, o.sollum_type]
    if o.type == 'MESH':
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        line += [[round(min(v[i] for v in bb), 2) for i in range(3)], [round(max(v[i] for v in bb), 2) for i in range(3)]]
    if o.sollum_type == 'sollumz_drawable_model':
        line.append(sum(len(p.vertices) - 2 for p in o.data.polygons))
        for n in o.data.materials[0].node_tree.nodes:
            if n.name == 'DiffuseSampler': line += ['tex', n.image and n.image.size[0], n.texture_properties.embedded]
    print(*line)
