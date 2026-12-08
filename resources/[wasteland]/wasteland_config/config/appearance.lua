-- Wasteland Core :: appearance (module "appearance", resource wasteland_appearance)
-- The character creator opens automatically for every new character.
return {
    -- Admin command to reopen the creator for a player: /appearance <server id>
    commandName = 'appearance',

    -- ACE an admin needs for that command.
    adminAce = 'wasteland.admin',

    -- Clothing players may not pick in the creator (for example police or
    -- military uniforms), per model and clothing slot:
    --   slots: 11 = top, 8 = undershirt, 3 = arms, 4 = legs, 6 = shoes
    -- Example:
    --   mp_m_freemode_01 = { [11] = { 55, 93 } },
    blockedClothing = {
        -- mp_m_freemode_01 = { [11] = {} },
        -- mp_f_freemode_01 = { [11] = {} },
    },

    -- Preset survivors. While enabled, players pick one of these faces and
    -- hairstyles and only choose their clothes; admins (adminAce) keep the
    -- full editor. Characters that already have a look are not changed.
    -- To make your own: build a face with the full editor (as admin), then
    -- run  /appearancepreset <server id>  and copy the line it prints to the
    -- server console into the list below.
    --   heritage: mother/father 0-45, mixes 0-1
    --   features: [1-20] = -1..1 (unlisted = 0)
    --   overlays: [1] = facial hair, [2] = eyebrows, [3] = ageing
    presets = {
        enabled = true,
        male = {
            { label = 'Veteran (buzz cut)', heritage = { mother = 21, father = 0, shapeMix = 0.7, skinMix = 0.6 },
              features = { [7] = 0.2, [14] = 0.1, [19] = 0.2 }, hair = { style = 1, color = 3 }, eyeColor = 3,
              overlays = { [1] = { style = 11, opacity = 0.5, color = 3 }, [2] = { style = 12, opacity = 0.9, color = 3 } } },
            { label = 'Drifter (long hair)', heritage = { mother = 25, father = 4, shapeMix = 0.6, skinMix = 0.5 },
              features = { [8] = 0.1, [12] = -0.1 }, hair = { style = 15, color = 4 }, eyeColor = 6,
              overlays = { [1] = { style = 10, opacity = 0.8, color = 4 }, [2] = { style = 7, opacity = 0.9, color = 4 } } },
            { label = 'Young (side part)', heritage = { mother = 28, father = 2, shapeMix = 0.5, skinMix = 0.5 },
              features = { [10] = -0.1 }, hair = { style = 4, color = 9 }, eyeColor = 2,
              overlays = { [2] = { style = 1, opacity = 0.8, color = 9 } } },
            { label = 'Mechanic (caesar)', heritage = { mother = 24, father = 12, shapeMix = 0.65, skinMix = 0.8 },
              features = { [14] = 0.1 }, hair = { style = 12, color = 0 }, eyeColor = 5,
              overlays = { [1] = { style = 3, opacity = 0.7, color = 0 }, [2] = { style = 3, opacity = 1.0, color = 0 } } },
            { label = 'Old timer (full beard)', heritage = { mother = 22, father = 7, shapeMix = 0.7, skinMix = 0.4 },
              features = { [7] = 0.1 }, hair = { style = 10, color = 27 }, eyeColor = 4,
              overlays = { [1] = { style = 14, opacity = 1.0, color = 27 }, [2] = { style = 12, opacity = 0.9, color = 27 },
                           [3] = { style = 3, opacity = 0.5, color = 0 } } },
        },
        female = {
            { label = 'Scout (ponytail)', heritage = { mother = 21, father = 1, shapeMix = 0.2, skinMix = 0.4 },
              features = { [12] = 0.1 }, hair = { style = 4, color = 4 }, eyeColor = 3,
              overlays = { [2] = { style = 1, opacity = 0.8, color = 4 } } },
            { label = 'Medic (pixie)', heritage = { mother = 33, father = 3, shapeMix = 0.25, skinMix = 0.5 },
              features = {}, hair = { style = 12, color = 2 }, eyeColor = 5,
              overlays = { [2] = { style = 5, opacity = 0.8, color = 2 } } },
            { label = 'Soldier (top knot)', heritage = { mother = 31, father = 12, shapeMix = 0.3, skinMix = 0.75 },
              features = { [19] = 0.1 }, hair = { style = 14, color = 0 }, eyeColor = 5,
              overlays = { [2] = { style = 3, opacity = 0.9, color = 0 } } },
            { label = 'Farmer (blonde bob)', heritage = { mother = 26, father = 0, shapeMix = 0.2, skinMix = 0.3 },
              features = {}, hair = { style = 7, color = 12 }, eyeColor = 2,
              overlays = { [2] = { style = 1, opacity = 0.6, color = 10 } } },
            { label = 'Elder (messy bun)', heritage = { mother = 39, father = 6, shapeMix = 0.25, skinMix = 0.4 },
              features = {}, hair = { style = 16, color = 26 }, eyeColor = 4,
              overlays = { [2] = { style = 1, opacity = 0.7, color = 26 }, [3] = { style = 2, opacity = 0.4, color = 0 } } },
        },
    },
}
