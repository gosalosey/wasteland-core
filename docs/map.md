# Map: The Apocalypse Project

Wasteland uses **The Apocalypse Project**, a free post-apocalyptic map of
Los Santos and Blaine County: https://bs19.org/map/ ,
source https://github.com/Arcainex/The-Apocalypse-Project .

Terms (from bs19.org/map): free to use and modify, credit required, no
reselling. Do not put it behind a paywall or a Tebex package.

It is **not stored in this repository** (about 1.1 GB). `update_wasteland.bat`
downloads it from its own GitHub at the version pinned in `tools/update.ps1`
(`$MapCommit`) into `resources/[map]/[the_apocalypse_project]` and adds the
`ensure apocalypse-*` lines to server.cfg. It needs OneSync (on in Wasteland).

Admin commands from the map: `/tapiplstatus`, `/tapmapaudit`, `/worldstatus`,
`/worldprofile low|balanced|high` (wreck / clutter detail).

## Credits

The Apocalypse Project by Arcainex (xanderptv), rebuild and fixes by Savolent,
with merged forks SparksScripts - Total Apocalypse and SantosMods - Total
Apocalypse Revisited.

Original map authors / converters: denedwin, miltonalves, YopatPA,
All_NightGamer, Limu, MrAvenue, Fr0zzty23, Michal10d.

Community maps included: Crazy city (Los Santos Zombie Apocalypse),
roosybigmods / Ultimate ShotHD (The Walking Dead Inspired: Zombie Survival
Map), ManuGammer (Metro Apocalypse), RDK_Ulman (VEST Military Base in the
Desert), 2ManyYears (2 Many Years: Bridge and The Lost), Den Edwin (Last Of Us
Map 1 and 2), Calplusprime India (Post Apocalyptic Map), MarkVince
(LS-Canal Apocalypse Map), and the other authors listed in the project's
README.

## Satellite pause map and minimap

The detailed satellite map (with postal numbers and street names) is
oulsen_satmap by Oulsen, MIT License (Copyright (c) 2021 Oulsen):
https://github.com/Oulsen/oulsen_satmap. The updater installs only its map
images as `resources/[map]/wasteland_satmap`, with its LICENSE file.
