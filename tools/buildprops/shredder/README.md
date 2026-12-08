# Recycler shredder model (Blender)

A twin-shaft scrap shredder: yellow body on a steel skid, flared hopper with a
hazard-striped rim, two shafts of hooked cutter discs, gearbox and motor,
control post. Static (nothing moves). Model name `wl_recycler_shredder`, in
`resources/[wasteland]/wasteland_recycler/stream/` with `wl_recycler.ytyp`.
Used when an admin types `/recyclerstyle shredder` (`/recyclerstyle machine` goes back).

Needs what `../scrap` needs (Blender 4.2+ with Sollumz, Python with Pillow) and
ambientCG CC0 2K-JPG textures Rust004, PaintedMetal004, Metal024, Metal041B,
Leaking008 in one folder (set `WL_TEX`, default F:/HollowManor_work/downloads/ambientcg).

```
blender -b --python build_shredder.py      # out/shredder.blend, shredder_d.png, preview*.png
python ../scrap/dds_mips.py out/shredder_d.png out/shredder_d.dds
blender -b --python export_shredder.py     # out/export/wl_recycler_shredder.ydr (box collision)
blender -b --python verify_shredder.py     # re-imports it: collision box and embedded texture
python make_ytyp.py <xmlDir>               # then: wlprops build <xmlDir> <outDir> (see ../build.ps1)
```
Collision: one box round the body (the template's structure from
wasteland_buildprops, flags 32 and physicsDictionary = the model in the ytyp).
