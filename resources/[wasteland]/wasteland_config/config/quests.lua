-- Quests (jobs): given by camp traders (hold Left Alt on a trader, "Jobs").
-- Every quest is repeatable after its cooldown. Progress is shown in the
-- tracker on screen; places are marked on the map.
--
-- Quest fields:
--   label, description
--   camps            camp ids that offer it (camps.lua); leave out = every camp
--   cooldownMinutes  how long before it can be done again (real minutes)
--   objectives       list (see below)
--   rewards          { cash = n, items = { { name, count } } }
--
-- Objectives:
--   { type = 'bring', item = 'scrap_metal', count = 6 }           handed in (taken) at the camp
--   { type = 'kill', count = 10 }                                 zombies you kill
--   { type = 'kill', count = 8, near = { x, y, z, radius = 80 }, label = 'Pillbox Hospital' }
--   { type = 'visit', coords = { x, y, z }, radius = 40, label = 'the airfield' }
--   { type = 'search', container = 'crate', count = 3 }           loot.lua container types
--   { type = 'craft', recipe = 'bandage', count = 2 }             crafting.lua recipes
--   { type = 'have', item = 'pickaxe' }                           carried once (not taken)
--   { type = 'have', items = { 'weapon_hatchet', 'scrap_axe' }, label = 'an axe' }   any of these
--   { type = 'gather', kind = 'tree', count = 3 }                 trees chopped (kind 'rock': rocks mined)
--   { type = 'sell', items = { 'wood_log', 'stone' }, count = 3 } sold to a camp trader (no items = anything)
-- Any objective can have `hint = '...'`: the how-to line shown under it.
-- A `have` objective can list `materials = { { item = 'scrap_metal', count = 2 } }`:
-- the tracker shows how many you carry, and a pop-up tells you each time you
-- pick one up (and how many more), then when you have everything.
--
-- VERIFY IN-GAME: places are picked from the map.
return {
    maxActive = 3,

    -- The new player tutorial: offered once to every character a few seconds
    -- after they spawn, with Start / No thanks. Skipping is fine; /tutorial
    -- asks again later, /tutorial stop drops it. It is the quest below with
    -- `tutorial = true`: not on the job boards, not counted in maxActive,
    -- done once, and it finishes by itself (no hand-in) when every step is done.
    tutorial = {
        enabled = true,
        quest = 'first_steps',
        askDelaySeconds = 8,
        command = 'tutorial',
        doneText = 'That is the loop: loot scrap and rags, make tools, chop wood and mine stone, make what you need, sell the rest. Next: hold Left Alt on any camp trader and choose Jobs. The Getting started jobs show you farming the land, building a base, scavenging and fighting, and pay well. Good luck out there.',
    },

    quests = {
        first_steps = {
            label = 'First steps', tutorial = true,
            description = 'New out here? Let us get you a hatchet and a pickaxe, then put them to work and turn what you gather into cash.',
            objectives = {
                { type = 'have', items = { 'weapon_hatchet', 'scrap_axe', 'weapon_battleaxe' }, label = 'a hatchet',
                    materials = { { item = 'wood_log', count = 1 }, { item = 'scrap_metal', count = 1 }, { item = 'rag', count = 1 } },
                    hint = 'Craft one (K): 1 log + 1 scrap metal + 1 rag. Logs: log piles (hold Left Alt, Take logs from; no tool needed). Scrap and rags: search dumpsters, trash cans, wrecked cars and crates.' },
                { type = 'have', item = 'pickaxe', label = 'a pickaxe',
                    materials = { { item = 'wood_log', count = 1 }, { item = 'scrap_metal', count = 2 }, { item = 'rag', count = 1 } },
                    hint = 'Craft one (K): 1 log + 2 scrap metal + 1 rag. Another log pile for the log; keep searching dumpsters, trash cans, wrecks and crates for scrap and rags.' },
                { type = 'gather', kind = 'tree', count = 3, label = 'Chop trees',
                    hint = 'Go to a tree zone (the Lumber marks on your map). With the hatchet on you, hold Left Alt on a tree, choose Chop tree, and press E while the needle is in the green.' },
                { type = 'gather', kind = 'rock', count = 3, label = 'Mine rocks',
                    hint = 'Go to a rock zone (the Mining marks on your map). With the pickaxe on you, hold Left Alt on a big rock, choose Mine rock, and press E in the green.' },
                { type = 'sell', items = { 'wood_log', 'stone' }, count = 5, label = 'wood or stone',
                    hint = 'Go to a camp trader, hold Left Alt on them, choose Trade and sell your wood logs and stone. Traders buy almost anything you find.' },
                { type = 'craft', recipe = 'campfire', count = 1, label = 'Campfire',
                    hint = 'Craft a campfire (K): 2 logs. Place it from your inventory and light it (a match and 2 firewood) to cook food and get warm at night.' },
            },
            rewards = { cash = 50, items = { { name = 'water_bottle', count = 1 }, { name = 'canned_beans', count = 1 } } },
        },
        -- Getting started: one job per thing the server has, so new players
        -- learn how it works (every camp gives them; each can be done again).
        starter_timber = {
            label = 'Starter: Timber', cooldownMinutes = 30,
            description = 'Everything here is built from wood. Take a hatchet to a tree zone (Lumber on the map), chop trees and bring the logs back. Logs also sell well.',
            objectives = {
                { type = 'gather', kind = 'tree', count = 4,
                    hint = 'Tree zones are the Lumber marks on your map. Hold Left Alt on a tree with a hatchet on you, Chop tree, press E in the green.' },
                { type = 'bring', item = 'wood_log', count = 6 },
            },
            rewards = { cash = 90 },
        },
        starter_stone = {
            label = 'Starter: Stone for the walls', cooldownMinutes = 30,
            description = 'Stone walls stop the dead far better than wood. Mine rocks with a pickaxe in a rock zone (Mining on the map) and bring stone.',
            objectives = {
                { type = 'gather', kind = 'rock', count = 4,
                    hint = 'Rock zones are the Mining marks on your map. Hold Left Alt on a big rock with a pickaxe on you, Mine rock, press E in the green.' },
                { type = 'bring', item = 'stone', count = 20 },
            },
            rewards = { cash = 90 },
        },
        starter_planks = {
            label = 'Starter: Saw some planks', cooldownMinutes = 30,
            description = 'Building pieces cost planks, not logs. Saw logs into planks in the crafting menu, then bring some for the camp walls.',
            objectives = {
                { type = 'craft', recipe = 'saw_planks', count = 3, hint = 'Crafting (K): Wood planks (saw a log) turns 1 log into 4 planks.' },
                { type = 'bring', item = 'wood_planks', count = 10 },
            },
            rewards = { cash = 70 },
        },
        starter_base = {
            label = 'Starter: Claim some ground', cooldownMinutes = 120,
            description = 'A base keeps your things safe. Make a building plan, then place a tool cupboard where you want to build: it claims the ground and keeps the dead out for a while.',
            objectives = {
                { type = 'craft', recipe = 'building_plan', count = 1,
                    hint = 'Crafting (K): Building plan (1 rag + 1 duct tape). Use it to open the build menu; the tool cupboard comes first.' },
                { type = 'have', item = 'building_plan', label = 'a building plan',
                    hint = 'Keep it: use the building plan from your inventory to build (outside camps and gather zones).' },
            },
            rewards = { cash = 60, items = { { name = 'wood_planks', count = 20 } } },
        },
        starter_scavenge = {
            label = 'Starter: Learn to scavenge', cooldownMinutes = 30,
            description = 'Most of what you need is lying around. Search anything you can: dumpsters, trash cans, fridges, wrecked cars, crates, bodies.',
            objectives = {
                { type = 'search', count = 6, label = 'containers',
                    hint = 'Hold Left Alt on a dumpster, bin, fridge, crate or wreck and choose Search. Press E to take everything.' },
            },
            rewards = { cash = 60, items = { { name = 'bandage', count = 2 } } },
        },
        starter_trade = {
            label = 'Starter: Know your trader', cooldownMinutes = 30,
            description = 'Traders buy almost anything, so nothing you find is worthless. Sell what you do not need, then buy what you do.',
            objectives = {
                { type = 'sell', count = 10, label = 'anything to a trader',
                    hint = 'Hold Left Alt on a camp trader, choose Trade, and sell from your inventory (items they buy show a price).' },
            },
            rewards = { cash = 50 },
        },
        starter_fire = {
            label = 'Starter: A warm night', cooldownMinutes = 60,
            description = 'Nights are cold and the dead run in the dark. Make a campfire, and bring firewood to keep it going.',
            objectives = {
                { type = 'craft', recipe = 'campfire', count = 1, hint = 'Crafting (K): Campfire (2 logs). Light it with a match and 2 firewood; cook on it.' },
                { type = 'bring', item = 'firewood', count = 4 },
            },
            rewards = { cash = 60, items = { { name = 'matches', count = 5 } } },
        },
        starter_fight = {
            label = 'Starter: Hold your ground', cooldownMinutes = 45,
            description = 'Sooner or later you will have to fight. Zombies only walk by day and run at night, so learn on them in daylight. Shots draw more of them.',
            objectives = {
                { type = 'kill', count = 5, hint = 'Any zombie counts. A melee weapon is quiet; a gun is loud (a suppressor helps).' },
            },
            rewards = { cash = 80, items = { { name = 'bandage', count = 2 } } },
        },

        scrap_run = {
            label = 'Scrap run', cooldownMinutes = 45,
            description = 'We need metal for the walls. Bring scrap.',
            objectives = { { type = 'bring', item = 'scrap_metal', count = 6 } },
            rewards = { cash = 50, items = { { name = 'duct_tape', count = 1 } } },
        },
        food_drive = {
            label = 'Food drive', cooldownMinutes = 60,
            description = 'People here are hungry. Bring food and water.',
            objectives = { { type = 'bring', item = 'canned_beans', count = 2 }, { type = 'bring', item = 'water_bottle', count = 2 } },
            rewards = { cash = 80 },
        },
        thin_the_herd = {
            label = 'Thin the herd', cooldownMinutes = 60,
            description = 'Too many of them out there. Kill zombies anywhere.',
            objectives = { { type = 'kill', count = 10 } },
            rewards = { cash = 120, items = { { name = 'ammo_12g', count = 10 } } },
        },
        field_dressing = {
            label = 'Field dressings', cooldownMinutes = 90,
            description = 'Make bandages, then bring some for the infirmary.',
            objectives = { { type = 'craft', recipe = 'bandage', count = 3 }, { type = 'bring', item = 'bandage', count = 3 } },
            rewards = { cash = 90, items = { { name = 'antibiotics', count = 1 } } },
        },
        crate_scavenger = {
            label = 'Crate scavenger', cooldownMinutes = 60,
            description = 'Search wooden crates for anything useful.',
            objectives = { { type = 'search', container = 'crate', count = 3, label = 'crates' } },
            rewards = { cash = 60 },
        },

        -- Camp-specific
        airfield_check = {
            label = 'Check the airfield', camps = { 'airfield' }, cooldownMinutes = 120,
            description = 'Someone reported a plane. Go and look at the Sandy Shores airfield.',
            objectives = { { type = 'visit', coords = { x = 1730.0, y = 3300.0, z = 41.2 }, radius = 45, label = 'Sandy Shores Airfield' } },
            rewards = { cash = 70 },
        },
        sawmill_check = {
            label = 'Check the sawmill', camps = { 'yellowjack' }, cooldownMinutes = 120,
            description = 'The sawmill crew stopped answering. Find out what happened.',
            objectives = { { type = 'visit', coords = { x = -565.0, y = 5300.0, z = 73.0 }, radius = 60, label = 'the Paleto sawmill' } },
            rewards = { cash = 70 },
        },
        clear_pillbox = {
            label = 'Clear Pillbox Hospital', camps = { 'mirrorpark' }, cooldownMinutes = 120,
            description = 'We need the hospital. Kill the zombies around Pillbox.',
            objectives = {
                { type = 'visit', coords = { x = 300.0, y = -585.0, z = 43.3 }, radius = 50, label = 'Pillbox Hospital' },
                { type = 'kill', count = 8, near = { x = 300.0, y = -585.0, z = 43.3, radius = 120 }, label = 'Pillbox Hospital' },
            },
            rewards = { cash = 150, items = { { name = 'painkillers', count = 2 } } },
        },
    },
}
