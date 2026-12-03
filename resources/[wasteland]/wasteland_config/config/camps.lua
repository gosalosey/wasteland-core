-- Camps: safe zones (no zombies), map blips, traders.
--
-- A camp is a circle on the map (coords + radius). Zombies never spawn in
-- a safe camp, ones that wander in are removed, and they stop chasing a
-- player who is inside. Players see the camp on the map and a message when
-- they enter or leave.
--
-- Traders stand at fixed spots; hold Left Alt on one and choose "Trade".
-- Prices were lowered (2026-10-17): food and basics about 40 % less, gear
-- about half, big-ticket items (guns, car parts, backpacks) about a third.
-- They buy and sell for cash. Each item they sell has a stock that refills
-- by `restock` every `restockMinutes` (up to `stock`). Selling an item to a
-- trader that also sells it raises its stock.
--
-- VERIFY IN-GAME: trader positions and headings are picked from the map;
-- move a trader by editing its coords (x, y, z, heading).
return {
    restockMinutes = 10,

    -- /stuck (any player): go to the nearest safe camp after standing still
    -- for waitSeconds (moving, getting hurt or getting in a vehicle cancels
    -- it); once every cooldownMinutes.
    stuck = { enabled = true, command = 'stuck', waitSeconds = 10, cooldownMinutes = 30 },

    -- Returning characters choose where they wake up: their last known
    -- position or one of the safe camps (new characters always pick a camp).
    chooseSpawnOnLogin = false,
    -- New characters start at this camp (its `spawn` spot) without a choice.
    -- nil: they pick a camp after the character creator.
    newCharacterCamp = 'airfield',

    -- Traders buy anything you carry (except cash), not only what is on
    -- their list. A shop's own `sell` price wins; otherwise the price is
    -- prices[item], or `blueprints` for blueprints, or the item's category.
    -- Never more than half of what any trader sells the item for, so nobody
    -- can buy cheap at one trader and sell dear at another.
    buyAnything = {
        enabled = true,
        default = 2,
        blueprints = 25,
        categories = {
            food = 4, drink = 3, medical = 6, material = 2, tool = 10, clothing = 4,
            armor = 30, container = 40, weapon = 15, ammo = 1, misc = 3,
        },
        prices = {
            -- guns are worth more than the weapon category's 15
            weapon_pistol = 60, weapon_revolver = 80, weapon_dbshotgun = 70, weapon_pumpshotgun = 100,
            weapon_microsmg = 120, weapon_smg = 150, weapon_huntingrifle = 150,
            weapon_carbine = 200, weapon_assaultrifle = 220,
            weapon_battleaxe = 25, weapon_machete = 20,
            scrap_pipe_shotgun = 50, scrap_double_barrel = 70, scrap_pump_shotgun = 100, scrap_lever_rifle = 130,
            scrap_bolt_rifle = 150, scrap_axe = 20, scrap_maul = 30, scrap_machete = 20, scrap_spiked_bat = 18, scrap_pipe_club = 16,
            gun_parts = 8, gunpowder = 3, engine_parts = 25, car_battery = 30, car_wheel = 20,
            jerry_can = 12, vehicle_repair_kit = 30, weapon_repair_kit = 25, armor_repair_kit = 20,
            backpack_large = 80,
            animal_pelt = 15, cooked_meat = 6, raw_meat = 3,
        },
        except = { 'cash' },
    },

    shops = {
        general = {
            label = 'General trader',
            greet = { 'What do you need? I got a bit of everything.', 'Cash or trade, friend. No credit.', 'Back again? Take a look.' },
            items = {
                { name = 'water_bottle', buy = 12, sell = 5, stock = 10, restock = 2 },
                { name = 'soda_can', buy = 7, sell = 3, stock = 10, restock = 2 },
                { name = 'canned_beans', buy = 15, sell = 6, stock = 8, restock = 2 },
                { name = 'sugar', buy = 8, sell = 3, stock = 20, restock = 6 },
                { name = 'seeds_lettuce', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_strawberry', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_carrot', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_cucumber', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_onion', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_tomato', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_bell_pepper', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_banana', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_blueberry', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_cranberry', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_beetroot', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_corn', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_potato', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_cabbage', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_watermelon', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'seeds_pumpkin', buy = 8, sell = 2, stock = 6, restock = 2 },
                { name = 'canned_peaches', buy = 15, sell = 6, stock = 8, restock = 2 },
                { name = 'energy_bar', buy = 9, sell = 4, stock = 10, restock = 2 },
                { name = 'sprunk', buy = 7, sell = 3, stock = 10, restock = 2 },
                { name = 'coffee', buy = 11, sell = 4, stock = 6, restock = 2 },
                { name = 'milk', buy = 12, sell = 5, stock = 6, restock = 2 },
                { name = 'grape_juice', buy = 12, sell = 5, stock = 6, restock = 2 },
                { name = 'beer', buy = 9, sell = 4, stock = 8, restock = 2 },
                { name = 'whiskey', buy = 25, sell = 12, stock = 3, restock = 1 },
                { name = 'canned_tuna', buy = 13, sell = 5, stock = 8, restock = 2 },
                { name = 'canned_soup', buy = 15, sell = 6, stock = 6, restock = 2 },
                { name = 'canned_stew', buy = 18, sell = 7, stock = 6, restock = 2 },
                { name = 'bread', buy = 9, sell = 4, stock = 6, restock = 2 },
                { name = 'apple', buy = 5, sell = 2, stock = 10, restock = 3 },
                { name = 'crisps', buy = 5, sell = 2, stock = 10, restock = 3 },
                { name = 'mre_beef', buy = 35, sell = 17, stock = 2, restock = 1 },
                { name = 'duct_tape', buy = 18, sell = 8, stock = 5, restock = 1 },
                { name = 'matches', buy = 1, stock = 50, restock = 10 },
                { name = 'wood_planks', buy = 8, stock = 120, restock = 30 },
                { name = 'wood_log', buy = 25, sell = 10, stock = 20, restock = 5 },
                { name = 'stone', buy = 9, stock = 40, restock = 10 },
                { name = 'pickaxe', buy = 60, sell = 20, stock = 3, restock = 1 },
                { name = 'building_plan', buy = 30, stock = 3, restock = 1 },
                { name = 'firewood', buy = 4, stock = 20, restock = 5 },
                { name = 'campfire', buy = 25, stock = 3, restock = 1 },
                { name = 'flashlight', buy = 40, sell = 20, stock = 2, restock = 1 },
                { name = 'backpack_small', buy = 140, sell = 70, stock = 2, restock = 1 },
                { name = 'clothing_top', buy = 25, sell = 10, stock = 4, restock = 1 },
                { name = 'clothing_pants', buy = 25, sell = 10, stock = 4, restock = 1 },
                { name = 'clothing_shoes', buy = 20, sell = 8, stock = 4, restock = 1 },
                { name = 'clothing_hat', buy = 12, sell = 5, stock = 4, restock = 1 },
                { name = 'sewing_kit', buy = 35, sell = 15, stock = 3, restock = 1 },
                { name = 'scrap_metal', sell = 4 },
                { name = 'rag', sell = 2 },
                { name = 'jerry_can', buy = 60, sell = 30, stock = 3, restock = 1 },
                { name = 'siphon_hose', buy = 30, sell = 15, stock = 3, restock = 1 },
                { name = 'vehicle_repair_kit', buy = 120, sell = 60, stock = 2, restock = 1 },
                { name = 'car_battery', buy = 180, sell = 90, stock = 1, restock = 1 },
                { name = 'engine_parts', buy = 210, sell = 105, stock = 1, restock = 1 },
                { name = 'car_wheel', buy = 120, sell = 60, stock = 4, restock = 1 },
                { name = 'vehicle_lock', buy = 100, sell = 50, stock = 3, restock = 1 },
                { name = 'lockpick', buy = 30, sell = 15, stock = 5, restock = 2 },
            },
        },
        medic = {
            label = 'Medic',
            greet = { 'Bitten? Show me. No? Good. What do you need?', 'Bandages are cheap. Infections are not.', 'Keep pressure on it. Now, what can I get you?' },
            items = {
                { name = 'bandage', buy = 15, sell = 7, stock = 10, restock = 2 },
                { name = 'rag', buy = 5, sell = 2, stock = 10, restock = 3 },
                { name = 'painkillers', buy = 30, sell = 15, stock = 5, restock = 1 },
                { name = 'antibiotics', buy = 120, sell = 60, stock = 2, restock = 1 },
            },
        },
        gunsmith = {
            label = 'Gunsmith',
            greet = { 'Looking for something with a little more bite?', 'Every round counts out there. Buy smart.', "Don't point that at me. What are you after?" },
            items = {
                { name = 'weapon_knife', buy = 60, sell = 30, stock = 3, restock = 1 },
                { name = 'scrap_spiked_bat', buy = 45, sell = 20, stock = 3, restock = 1 },
                { name = 'scrap_machete', buy = 100, sell = 50, stock = 2, restock = 1 },
                { name = 'scrap_pipe_shotgun', buy = 520, sell = 260, stock = 1, restock = 1 },
                { name = 'scrap_pump_shotgun', buy = 1050, sell = 525, stock = 1, restock = 1 },
                { name = 'ammo_12g', buy = 5, sell = 2, stock = 40, restock = 10 },
                { name = 'weapon_repair_kit', buy = 150, sell = 75, stock = 2, restock = 1 },
                { name = 'armor_plate', buy = 260, sell = 130, stock = 2, restock = 1 },
                { name = 'armor_insert', buy = 140, sell = 70, stock = 4, restock = 2 },
                { name = 'armor_repair_kit', buy = 75, sell = 35, stock = 3, restock = 1 },
                { name = 'weapon_smg', sell = 900 },
                { name = 'weapon_carbine', sell = 1800 },
                { name = 'weapon_assaultrifle', sell = 1800 },
                { name = 'weapon_huntingrifle', sell = 1200 },
            },
        },
    },

    -- blip: GTA blip sprite and colour (2 = green).
    -- Safe zones (no zombies) with traders. Placed for the Apocalypse Project map;
    -- the traders stand round the middle: move them with /coords if needed.
    camps = {
        {
            id = 'airfield', label = 'Airfield Camp', coords = { x = 1748.36, y = 3263.51, z = 41.29 }, radius = 70,
            spawn = { x = 1766.48, y = 3261.57, z = 43.14, heading = 105.56 },  -- new characters start here
            blip = { sprite = 40, color = 2 },
            traders = {
                { shop = 'general', model = 's_m_m_trucker_01', coords = { x = 1751.86, y = 3263.51, z = 41.29, heading = 90.0 } },
                { shop = 'medic', model = 's_m_m_paramedic_01', coords = { x = 1746.61, y = 3266.54, z = 41.29, heading = 210.0 } },
                { shop = 'gunsmith', model = 's_m_y_ammucity_01', coords = { x = 1746.61, y = 3260.48, z = 41.29, heading = 330.0 } },
            },
        },
        {
            id = 'yellowjack', label = 'Yellow Jack Camp', coords = { x = 1992.90, y = 3065.49, z = 47.04 }, radius = 70,
            blip = { sprite = 40, color = 2 },
            traders = {
                { shop = 'general', model = 's_m_m_trucker_01', coords = { x = 1996.40, y = 3065.49, z = 47.04, heading = 90.0 } },
                { shop = 'medic', model = 's_m_m_paramedic_01', coords = { x = 1991.15, y = 3068.52, z = 47.04, heading = 210.0 } },
                { shop = 'gunsmith', model = 's_m_y_ammucity_01', coords = { x = 1991.15, y = 3062.46, z = 47.04, heading = 330.0 } },
            },
        },
        {
            id = 'mirrorpark', label = 'Mirror Park Camp', coords = { x = 961.72, y = -200.14, z = 73.07 }, radius = 70,
            blip = { sprite = 40, color = 2 },
            traders = {
                { shop = 'general', model = 's_m_m_trucker_01', coords = { x = 965.22, y = -200.14, z = 73.07, heading = 90.0 } },
                { shop = 'medic', model = 's_m_m_paramedic_01', coords = { x = 959.97, y = -197.11, z = 73.07, heading = 210.0 } },
                { shop = 'gunsmith', model = 's_m_y_ammucity_01', coords = { x = 959.97, y = -203.17, z = 73.07, heading = 330.0 } },
            },
        },
    },
}
