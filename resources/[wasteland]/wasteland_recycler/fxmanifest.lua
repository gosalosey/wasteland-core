fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'wasteland_recycler'
author 'Wasteland Core contributors'
description 'Wasteland Core - recyclers at the safe camps: break items down into scrap and parts'
version '0.1.0'

dependencies {
    'wasteland_core',
    'wasteland_players',
    'wasteland_inventory',
}

shared_scripts {
    'shared/rules.lua',
}

server_scripts {
    '@wasteland_core/sdk/module.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}

files {
    'html/recycler.js',
    'stream/wl_recycler.ytyp',
}

-- The shredder model (tools/buildprops/shredder, Blender; textures ambientCG CC0).
data_file 'DLC_ITYP_REQUEST' 'stream/wl_recycler.ytyp'
