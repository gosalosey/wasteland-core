-- Wasteland Core :: survival (module "survival", resource wasteland_survival)
-- Hunger, thirst, bleeding, infection, body temperature, death and respawn.
-- The server keeps the numbers; players see them on the HUD (/hud cycles
-- compact -> only when it matters -> off).
return {
    -- How often (seconds) the server updates everyone's survival stats.
    tickSeconds = 10,

    -- Admin command for testing and support:
    --   /survival <server id> <hunger|thirst|infection|bleeding|temperature> <value>
    adminCommand = 'survival',
    adminAce = 'wasteland.admin',

    -- A new character starts with these (0 - 100).
    start = { hunger = 100, thirst = 100 },

    -- Moderate pace: full to empty in 2 hours (food) and 1.5 hours (water).
    hunger = { drainPerHour = 50, starvingDamagePerMinute = 2 },
    thirst = { drainPerHour = 66.7, dehydratedDamagePerMinute = 3,
        hotMultiplier = 1.5 },   -- thirst drains faster while overheated

    -- Needing the toilet (0 = empty, 100 = you really have to go). /pee and
    -- /poop empty them (with an animation); drinking fills the bladder and
    -- eating the bowels a bit faster. minToGo: below this you do not need to.
    toilet = {
        enabled = true,
        bladderPerHour = 25, bowelPerHour = 12,
        drinkToBladder = 0.2, foodToBowel = 0.15, -- share of thirst / hunger restored
        minToGo = 20,
        -- Where the pee stream starts, from the hips: offset { right, forward,
        -- up } in metres, rotation, size. Find good numbers in-game with
        -- /peetest x y z rx ry rz scale (e.g. /peetest 0.2 0.2 0 -110 0 0 2),
        -- then put them here.
        pee = {
            male = { offset = { 0.2, 0.2, 0.0 }, rotation = { -110.0, 0.0, 0.0 }, scale = 2.0 },
            female = { offset = { 0.2, 0.2, 0.0 }, rotation = { -110.0, 0.0, 0.0 }, scale = 1.2 },
        },
    },

    bleeding = {
        enabled = true,
        minDamage = 10,           -- hits below this never cause bleeding
        chancePer10Damage = 0.25, -- 25% per 10 damage of one hit (capped at 100%)
        heavyDamage = 40,         -- one hit this big starts heavy bleeding at once
        damagePerMinute = { 2, 6, 12 },          -- light, heavy, severe
        clotChancePerMinute = { 0.2, 0.02, 0 },  -- chance it gets one level better by itself
    },

    infection = {
        enabled = true,
        growthPerMinute = 0.8,     -- an untreated infection gets worse (about 2 hours from 1 to 100)
        recoveryPerMinute = 3,     -- while antibiotics work
        damageThreshold = 60,      -- symptoms and damage from here
        damagePerMinute = 2,
        lethalDamagePerMinute = 20, -- at 100
    },

    -- Body temperature. The body drifts slowly towards a target set by what it
    -- "feels like": air temperature (see `climate` below) + clothing warmth
    -- - wet clothes. Between comfortLow and comfortHigh nothing changes.
    temperature = {
        enabled = true,
        normal = 37.0,
        comfortLow = 24, comfortHigh = 36, -- "feels like" range with no change (dressed in mild weather)
        wetPenalty = 15,                   -- soaked clothes (100% wet) feel this much colder; half wet = half
        coldFactor = 0.1, heatFactor = 0.15, -- how far the body drifts per degree outside comfort
        changePerMinute = 0.3,             -- degrees the body moves per minute at most (gradual)
        units = 'F',                       -- shown to players: 'F' (Fahrenheit) or 'C'. These settings stay in C.
        clothingInHeat = 0.5,              -- in the heat clothes count this much (a coat in the desert still hurts)
        hypothermia = 34.0, hyperthermia = 39.0, -- damage from here
        coldDamagePerMinute = 2, heatDamagePerMinute = 1,
        min = 30.0, max = 42.0,
        -- Effect bands (body degrees). Cold: slight = shivering, cold = slower
        -- stamina recovery, severe = sprinting drains stamina and you move
        -- slower. Heat: slight = sweat, heat = thirstier + slower stamina
        -- recovery, severe = much slower stamina recovery.
        stages = {
            slightCold = 36.0, cold = 35.0, severeCold = 34.5,
            slightHeat = 37.5, heat = 38.0, severeHeat = 38.5,
        },
        effects = {
            shake = { 0.15, 0.3, 0.5 },        -- shivering camera per cold band (slight, cold, severe)
            staminaRegen = { 1.0, 0.6, 0.35 }, -- share of normal stamina recovery per band (both cold and heat)
            sprintDrainPerSecond = 4,          -- severe cold: extra stamina lost while sprinting
            severeColdMoveRate = 0.9,          -- severe cold: movement speed (1 = normal)
            warnings = true,                   -- one message when you get cold / hot / dangerous
        },
    },

    -- Air temperature: worked out by the server from the world's weather and
    -- clock (wasteland_world) and where the player is. Feels-like air =
    -- weather temp + zone offset + day/night curve x zone swing - altitude
    -- - wind chill. Indoors, an enclosed vehicle or under a base roof:
    -- no wind or rain and the air is kept between shelter.min and .max.
    climate = {
        enabled = true,
        debug = false,                     -- true: the server console logs each player's climate every tick
        -- per weather (GTA names): mean temperature, wind (chill), rain (0..1 wets you)
        weather = {
            EXTRASUNNY = { temp = 27, wind = 1 }, CLEAR = { temp = 23, wind = 1 }, NEUTRAL = { temp = 20, wind = 2 },
            SMOG = { temp = 21, wind = 1 }, CLOUDS = { temp = 19, wind = 3 }, OVERCAST = { temp = 16, wind = 4 },
            FOGGY = { temp = 13, wind = 1 }, CLEARING = { temp = 15, wind = 4, rain = 0.4 }, RAIN = { temp = 12, wind = 5, rain = 1 },
            THUNDER = { temp = 10, wind = 8, rain = 1 }, SNOWLIGHT = { temp = -1, wind = 4 }, SNOW = { temp = -4, wind = 6 },
            BLIZZARD = { temp = -10, wind = 12 }, XMAS = { temp = -3, wind = 3 }, HALLOWEEN = { temp = 9, wind = 3 },
        },
        -- day/night: coldest and warmest hour, total swing in degrees (smooth curve)
        dayCurve = { coldestHour = 5, warmestHour = 15, swing = 10 },
        -- Zones: circles on the map (x, y, radius in metres). Where circles
        -- overlap the smallest wins. offset: degrees warmer (+) or colder (-);
        -- swing: day/night swing x this (desert: hot days, cold nights);
        -- wind: wind x this. Add, remove or move them freely; /climate in game
        -- (admins) shows your zone, air, wind, wetness and body temperature.
        defaultZone = { label = 'Countryside', offset = 0, swing = 1.0, wind = 1.0 },
        zones = {
            { label = 'Desert', x = 1500, y = 3200, radius = 1400, offset = 2, swing = 3.0, wind = 1.0 },
            { label = 'City', x = -300, y = -900, radius = 2200, offset = 2, swing = 0.8, wind = 0.6 },
            { label = 'Forest', x = -500, y = 5500, radius = 1500, offset = -3, swing = 0.9, wind = 0.7 },
            { label = 'Mountain', x = 500, y = 5600, radius = 900, offset = -4, swing = 1.2, wind = 1.6 },
            { label = 'Swamp', x = -2200, y = 2700, radius = 700, offset = -1, swing = 0.8, wind = 0.8 },
            { label = 'Coast', x = -3100, y = 1000, radius = 900, offset = -2, swing = 0.7, wind = 1.5 },
        },
        altitude = { start = 300, perHundredMetres = 1, windPerHundredMetres = 1 }, -- higher = colder and windier
        waterTemp = 22,                    -- in the water (swimming or waist-deep) you feel at most this (C)
        windChill = 0.5,                   -- degrees colder per point of wind (out in the open)
        shelter = { min = 15, max = 28 },  -- indoors the air stays in this range
        -- Wet clothes (0..100 %): rain wets you slowly, water at once; they dry
        -- slowly in dry weather, faster under a roof, fast by a fire or heater.
        wetness = {
            rainPerMinute = 6,             -- in full rain (about 17 minutes to soaked)
            swimPerMinute = 100,
            dryPerMinute = 2,              -- outside, dry weather
            shelterDryPerMinute = 4,       -- extra under a roof
            heatDryPerMinute = 15,         -- extra by a campfire / heater
            changeClothesKeeps = 0.3,      -- putting different clothes on keeps this share of the wetness
        },
    },

    -- Death and respawn.
    respawn = {
        delaySeconds = 15,                  -- before the Respawn button works
        stats = { hunger = 70, thirst = 70 }, -- after respawning (infection and bleeding reset)
        -- Random respawn points. z is corrected to the ground on arrival.
        points = {
            { x = 1856.17, y = 3681.37, z = 34.27, heading = 213.11 },   -- Sandy safe zone
            { x = -438.82, y = 6021.24, z = 31.49, heading = 313.63 },   -- Paleto safe zone
            { x = 292.82, y = -607.50, z = 43.34, heading = 72.26 },     -- Pillbox safe zone
            { x = -1128.59, y = 4924.85, z = 219.44, heading = 133.84 }, -- Chiliad safe zone
        },
    },

    -- What eating, drinking and medicine do (item names from inventory.lua).
    -- Fields: hunger, thirst, health (hit points), stopBleeding (levels),
    -- infection (+/-), treatmentMinutes (infection cannot grow meanwhile),
    -- temperature (degrees), animation ('eat' | 'drink' | 'treat'), message,
    -- prop (game model held in the hand while using it; an unknown model is skipped).
    consumables = {
        water_bottle = { thirst = 45, temperature = -0.4, animation = 'drink', prop = 'prop_ld_flow_bottle' }, -- cools you a little when hot
        soda_can = { thirst = 25, hunger = 5, animation = 'drink', prop = 'prop_ecola_can' },
        canned_beans = { hunger = 35, thirst = -5, animation = 'eat', prop = 'prop_ecola_can' },
        canned_peaches = { hunger = 25, thirst = 10, animation = 'eat', prop = 'prop_ecola_can' },
        energy_bar = { hunger = 15, animation = 'eat', prop = 'prop_choc_ego' },
        raw_meat = { hunger = 10, infection = 5, animation = 'eat', prop = 'prop_cs_steak',
            message = 'Raw meat. Your stomach does not like it.' },
        cooked_meat = { hunger = 45, thirst = -5, health = 5, animation = 'eat', prop = 'prop_cs_steak' },
        raw_fish = { hunger = 8, infection = 5, animation = 'eat', prop = 'prop_cs_steak',
            message = 'Raw fish. Your stomach does not like it.' },
        cooked_fish = { hunger = 40, thirst = -5, health = 5, animation = 'eat', prop = 'prop_cs_steak' },
        canned_tuna = { hunger = 25, thirst = -5, animation = 'eat', prop = 'prop_ld_can_01' },
        canned_salmon = { hunger = 30, thirst = -5, animation = 'eat', prop = 'prop_ld_can_01' },
        canned_soup = { hunger = 25, thirst = 15, temperature = 0.5, animation = 'eat', prop = 'prop_ld_can_01' },
        canned_stew = { hunger = 40, thirst = 5, temperature = 0.5, animation = 'eat', prop = 'prop_ld_can_01' },
        mre_beef = { hunger = 60, thirst = -5, health = 5, animation = 'eat', prop = 'prop_food_bs_chips' },
        mre_chicken = { hunger = 60, thirst = -5, health = 5, animation = 'eat', prop = 'prop_food_bs_chips' },
        crisps = { hunger = 10, thirst = -10, animation = 'eat', prop = 'ng_proc_food_chips01a' },
        peanut_butter = { hunger = 30, thirst = -10, animation = 'eat', prop = 'prop_ld_can_01' },
        bread = { hunger = 20, thirst = -5, animation = 'eat', prop = 'prop_food_bs_burger2' },
        -- farming produce (farming.lua)
        lettuce = { hunger = 8, thirst = 8, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        strawberry = { hunger = 6, thirst = 6, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        carrot = { hunger = 12, thirst = 3, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        cucumber = { hunger = 8, thirst = 15, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        onion = { hunger = 8, thirst = 2, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        tomato = { hunger = 10, thirst = 10, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        bell_pepper = { hunger = 10, thirst = 6, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        blueberry = { hunger = 6, thirst = 4, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        cranberry = { hunger = 5, thirst = 5, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        beetroot = { hunger = 14, thirst = 4, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        corn = { hunger = 20, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        potato = { hunger = 16, thirst = -2, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        cabbage = { hunger = 22, thirst = 8, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        watermelon = { hunger = 15, thirst = 40, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        pumpkin = { hunger = 35, thirst = 5, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        apple = { hunger = 10, thirst = 8, animation = 'eat', prop = 'ng_proc_food_aple1a' },
        banana = { hunger = 12, thirst = 3, animation = 'eat', prop = 'ng_proc_food_bag01a' },
        orange = { hunger = 8, thirst = 12, animation = 'eat', prop = 'ng_proc_food_ornge1a' },
        sprunk = { thirst = 25, hunger = 5, animation = 'drink', prop = 'ng_proc_sodacan_01b' },
        coffee = { thirst = 15, temperature = 0.8, animation = 'drink', prop = 'p_amb_coffeecup_01', message = 'The coffee warms you up.' },
        milk = { thirst = 30, hunger = 10, animation = 'drink', prop = 'prop_cs_milk_01' },
        grape_juice = { thirst = 35, hunger = 3, animation = 'drink', prop = 'prop_ld_flow_bottle' },
        beer = { thirst = 15, hunger = 3, animation = 'drink', prop = 'prop_cs_beer_bot_01' },
        whiskey = { thirst = -10, temperature = 1.0, health = 3, animation = 'drink', prop = 'prop_whiskey_bottle',
            message = 'It burns on the way down, but you feel warmer.' },
        bandage = { stopBleeding = 3, health = 10, animation = 'treat', prop = 'prop_ld_health_pack',
            message = 'You bandage your wounds.' },
        rag = { stopBleeding = 1, animation = 'treat', prop = 'prop_shower_towel',
            message = 'You press the rag on the wound.' },
        painkillers = { health = 15, animation = 'eat', prop = 'prop_cs_pills', message = 'The pain fades a little.' },
        antibiotics = { infection = -40, treatmentMinutes = 20, animation = 'eat', prop = 'prop_cs_pills',
            message = 'You take the antibiotics.' },
    },

    -- Clothing durability (clothing items with `durability` in inventory.lua).
    -- A zombie hit wears one worn piece; a ruined piece gives no warmth
    -- (a worn one gives at least half). Repair items: how much one use mends
    -- (percent of new); each use uses up one.
    clothing = {
        hitWear = { 4, 10 },
        repairItems = { sewing_kit = { percent = 50 } },
    },

    -- Armor (the vest worn in the Armor slot, and the plates in its slots):
    -- incoming damage goes to the plates first, then the vest, then you.
    -- While anything holds, zombie hits cannot cause bleeding (infection
    -- still can). The vest loses wearPerDamage durability per point of damage
    -- it stops (0.25: a new vest stops about 400); a plate loses
    -- plateWearPerDamage (0.5: about 200). A plate that is used up breaks and
    -- is gone; the vest can be repaired (repairItems: percent of new per use).
    armor = {
        wearPerDamage = 0.25,
        plateWearPerDamage = 0.5,
        repairItems = { armor_repair_kit = { percent = 40 } },
    },
}
