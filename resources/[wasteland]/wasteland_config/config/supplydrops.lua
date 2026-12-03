-- Supply drops (module "supplydrops", resource wasteland_supplydrops - also
-- the SDK example module, see docs/SDK_GUIDE.md).
--
-- Every intervalMinutes (while at least minPlayers are online) a crate comes
-- down at one of the points below: a map blip, a message for everyone and
-- red smoke. The first player to open it fills it; everyone shares what is
-- inside. It is gone after lifetimeMinutes. Admins: /supplydrop (random
-- point) or /supplydrop here.
--
-- Drop points: best set in game. Stand on open ground and type
-- /supplydrop addpoint <name> (e.g. /supplydrop addpoint the old farm);
-- /supplydrop removepoint removes the nearest, /supplydrop points counts
-- them. Once one is added in game, those saved points are used instead of
-- the list below (the list is copied in first, so nothing is lost).
return {
    intervalMinutes = 45,
    lifetimeMinutes = 20,
    maxActive = 1,
    minPlayers = 1,
    minGap = 300,          -- metres between two drops that are out at once

    -- What is inside: a loot.lua table, or "" to use `items` and `rolls`.
    lootTable = 'supplydrop',
    grid = { 10, 8 },      -- the crate's size (cells), room for a full drop
    rolls = { 3, 5 },
    items = {
        { name = 'ammo_12g', min = 10, max = 25, weight = 10 },
        { name = 'bandage', min = 2, max = 4, weight = 8 },
        { name = 'antibiotics', min = 1, max = 2, weight = 4 },
        { name = 'water_bottle', min = 2, max = 3, weight = 8 },
        { name = 'canned_beans', min = 2, max = 3, weight = 8 },
        { name = 'armor_plate', min = 1, max = 1, weight = 2 },
        { name = 'scrap_pipe_shotgun', min = 1, max = 1, weight = 1 },
    },

    points = {
        { x = 195.5, y = 6618.7, z = 31.8, label = 'paletogas' },
        { x = -2145.8, y = 3089.6, z = 32.5, label = 'airstrip1' },
        { x = 1704.3, y = 3879.6, z = 34.6, label = 'sandyrandom' },
        { x = 2899.2, y = 2724.3, z = 71.8, label = 'quarry' },
        { x = 1158.6, y = -826.5, z = 55.2, label = 'random2' },
        { x = -1405.3, y = -71.0, z = 52.9, label = 'random3' },
        { x = -1050.5, y = -2576.3, z = 13.9, label = 'random4' },
        { x = 1093.9, y = -3172.1, z = 6.0, label = 'random5' },
        { x = 451.9, y = -1623.1, z = 29.1, label = 'random6' },
    },
}
