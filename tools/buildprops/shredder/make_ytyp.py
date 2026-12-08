# wl_recycler.ytyp.xml: one archetype for the shredder. flags 32 and
# physicsDictionary = the model itself (that is what makes the collision work).
import math, os, sys
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
mn, mx = (-0.95, -0.8, 0.0), (1.545, 0.885, 1.83)
c = tuple((a + b) / 2 for a, b in zip(mn, mx)); r = math.dist(mn, mx) / 2
v = lambda tag, p: f'<{tag} x="{p[0]:.4f}" y="{p[1]:.4f}" z="{p[2]:.4f}" />'
name = 'wl_recycler_shredder'
xml = f'''<?xml version="1.0" encoding="UTF-8"?>
<CMapTypes>
 <extensions />
 <archetypes>
  <Item type="CBaseArchetypeDef">
   <lodDist value="200" />
   <flags value="32" />
   <specialAttribute value="0" />
   {v('bbMin', mn)}
   {v('bbMax', mx)}
   {v('bsCentre', c)}
   <bsRadius value="{r:.4f}" />
   <hdTextureDist value="60" />
   <name>{name}</name>
   <textureDictionary>{name}</textureDictionary>
   <clipDictionary />
   <drawableDictionary />
   <physicsDictionary>{name}</physicsDictionary>
   <assetType>ASSET_TYPE_DRAWABLE</assetType>
   <assetName>{name}</assetName>
   <extensions />
  </Item>
 </archetypes>
 <name>wl_recycler</name>
 <dependencies />
 <compositeEntityTypes itemType="CCompositeEntityType" />
</CMapTypes>
'''
open(os.path.join(out, 'wl_recycler.ytyp.xml'), 'w', encoding='utf-8').write(xml)
print('ok')
