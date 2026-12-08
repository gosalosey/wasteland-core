-- Recyclers: machines at the safe camps that break items down into scrap
-- and parts. Hold Left Alt on one and choose "Use recycler".
--
--   machines   where they stand (x, y, z as /coords shows them, heading;
--              optional pitch and roll tilt it).
--              Easier: place them in-game as an admin. /recyclerplace picks
--              up the nearest machine (or puts down a new one if none is
--              within 25 m): arrows move, PgUp/PgDn height, Q/E turn, R/F
--              tilt, Z/X lean, G drops it level on the ground, Shift for fine
--              steps, Enter saves, Backspace cancels. /recyclerremove takes
--              away the nearest one. In-game placements are saved on the
--              server and used instead of this list; /recyclerreset goes
--              back to this list.
--   recipes    item = { output = amount per item }. Fractions add up over a
--              load (10 cans at 0.5 = 5 scrap). Worn tools and weapons give
--              back less, down to minQuality (0.5 = half).
--              Kept at about half (or less) of what an item costs to craft,
--              so crafting and recycling can never make scrap from nothing.
--   models     the machine's prop; the first the game has is used.
--              Admins: /recyclerstyle shredder switches every machine to the
--              custom twin-shaft shredder model (wl_recycler_shredder);
--              /recyclerstyle machine goes back to this list.
return {
    reach = 3.5,
    models = { 'prop_ind_mech_03a', 'prop_ind_mech_02b' },
    secondsPerItem = 0.6, minSeconds = 2, maxSeconds = 12,
    maxLoad = 20,
    minQuality = 0.5,
    blip = { enabled = true, sprite = 365, color = 47, label = 'Recycler' },

    -- Beside each camp's traders, on open ground (VERIFY IN-GAME).
    machines = {
        { label = 'Airfield Camp', coords = { x = 1743.36, y = 3263.51, z = 41.29, heading = 90.0 } },
        { label = 'Yellow Jack Camp', coords = { x = 1987.90, y = 3065.49, z = 47.04, heading = 90.0 } },
        { label = 'Mirror Park Camp', coords = { x = 956.72, y = -200.14, z = 73.07, heading = 90.0 } },
    },

    recipes = {
        -- cans and tins: metal
        soda_can = { scrap_metal = 0.5 }, sprunk = { scrap_metal = 0.5 }, beer = { scrap_metal = 0.5 },
        canned_beans = { scrap_metal = 0.5 }, canned_peaches = { scrap_metal = 0.5 }, canned_tuna = { scrap_metal = 0.5 },
        canned_salmon = { scrap_metal = 0.5 }, canned_soup = { scrap_metal = 0.5 }, canned_stew = { scrap_metal = 0.5 },

        -- clothes and bags: cloth
        clothing_top = { rag = 2 }, clothing_pants = { rag = 2 }, clothing_shoes = { rag = 1 }, clothing_hat = { rag = 1 },
        clothing_glasses = { scrap_metal = 1 },
        backpack_small = { rag = 4, scrap_metal = 1 }, backpack_large = { rag = 8, scrap_metal = 2 },

        -- tools
        flashlight = { scrap_metal = 2 }, pickaxe = { scrap_metal = 1, wood_planks = 1 }, crowbar = { scrap_metal = 3 },
        lockpick = { scrap_metal = 0.25 }, siphon_hose = { rag = 1 }, jerry_can = { scrap_metal = 3 },
        sewing_kit = { rag = 1 }, metal_sheet = { scrap_metal = 2 },

        -- melee weapons
        weapon_knife = { scrap_metal = 1 }, weapon_switchblade = { scrap_metal = 1 }, weapon_knuckle = { scrap_metal = 1 },
        weapon_hatchet = { scrap_metal = 1, wood_planks = 1 }, weapon_machete = { scrap_metal = 2 },
        weapon_hammer = { scrap_metal = 1, wood_planks = 1 }, weapon_wrench = { scrap_metal = 2 },
        weapon_bat = { wood_planks = 2 }, weapon_battleaxe = { scrap_metal = 4, wood_planks = 1 },
        scrap_spiked_bat = { wood_planks = 1, nails = 4 }, scrap_pipe_club = { scrap_metal = 2 }, scrap_axe = { scrap_metal = 2 },
        scrap_machete = { scrap_metal = 2 }, scrap_maul = { scrap_metal = 5 },

        -- guns: metal and gun parts
        weapon_pistol = { scrap_metal = 3, gun_parts = 2 }, weapon_revolver = { scrap_metal = 3, gun_parts = 2 },
        weapon_dbshotgun = { scrap_metal = 4, gun_parts = 2 }, weapon_pumpshotgun = { scrap_metal = 5, gun_parts = 3 },
        weapon_microsmg = { scrap_metal = 4, gun_parts = 3 }, weapon_smg = { scrap_metal = 5, gun_parts = 3 },
        weapon_huntingrifle = { scrap_metal = 5, gun_parts = 3, wood_planks = 1 },
        weapon_carbine = { scrap_metal = 6, gun_parts = 4 }, weapon_assaultrifle = { scrap_metal = 6, gun_parts = 4 },
        scrap_pipe_shotgun = { scrap_metal = 3 }, scrap_double_barrel = { scrap_metal = 4, gun_parts = 1 },
        scrap_pump_shotgun = { scrap_metal = 4, gun_parts = 1 }, scrap_lever_rifle = { scrap_metal = 5, gun_parts = 1 },
        scrap_bolt_rifle = { scrap_metal = 5, gun_parts = 1 },
        att_suppressor = { scrap_metal = 1, gun_parts = 1 }, att_flashlight = { scrap_metal = 1 }, att_scope = { scrap_metal = 1, gun_parts = 1 },
        att_grip = { scrap_metal = 1 }, att_extmag = { scrap_metal = 1, gun_parts = 1 },

        -- armor
        armor_plate = { scrap_metal = 3, rag = 1 }, armor_insert = { scrap_metal = 2 },

        -- car parts
        car_battery = { scrap_metal = 4 }, engine_parts = { scrap_metal = 6, nails = 10 }, car_wheel = { scrap_metal = 3, rag = 2 },
        vehicle_repair_kit = { scrap_metal = 2, nails = 4 },
    },
}
