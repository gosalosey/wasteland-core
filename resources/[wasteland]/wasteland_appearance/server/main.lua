-- wasteland_appearance :: server/main.lua
-- Module "appearance": decides when the character creator opens, validates
-- and stores the result (character data key "appearance"), and sends the
-- stored appearance to the client whenever a character is loaded.
--
-- A player may only submit an appearance when the server opened the
-- creator for them: for a new character (no appearance yet) or when an
-- admin reopened it. Everything submitted is validated (WLA.validate).

local PLAYERS = 'wasteland_players'
local DATA_KEY = 'appearance'

local creatorOpen = {}  -- [characterId] = { source, reason = 'new' | 'admin' }
local commandRegistered = false
local M

local function players() return exports[PLAYERS] end

local function getAppearance(characterId)
    local value, err = players():GetCharacterData(characterId, DATA_KEY)
    if err then return nil, err end
    return value
end

-- Preset faces: players pick a ready-made face and hair (appearance.lua
-- presets) and only choose clothes. Admins keep the full editor.
local function usesPresets(src)
    local p = M.config.presets
    if not p or not p.enabled then return false end
    if #(p.male or {}) == 0 and #(p.female or {}) == 0 then return false end
    return not IsPlayerAceAllowed(tostring(src), M.config.adminAce)
end

local function presetList(model)
    local p = M.config.presets
    return model == 'mp_f_freemode_01' and (p.female or {}) or (p.male or {})
end

local function creatorInfo(src, info)
    if usesPresets(src) then
        info.presets = { male = M.config.presets.male or {}, female = M.config.presets.female or {} }
    end
    return info
end

--- Send the client what it needs for its loaded character: the creator
--- (no appearance yet) or the stored appearance to apply.
local function sendTo(src, characterId)
    local appearance, err = getAppearance(characterId)
    if err then
        M.log:error('could not read appearance of character %d: %s', characterId, tostring(err))
        return
    end
    if appearance == nil then
        creatorOpen[characterId] = { source = src, reason = 'new', presets = usesPresets(src) }
        TriggerClientEvent('wasteland:appearance:client:openCreator', src, creatorInfo(src, { reason = 'new', cancellable = false }))
    else
        TriggerClientEvent('wasteland:appearance:client:apply', src, appearance)
    end
end

-- Also for characters restored after a players restart: this resource's
-- client restarted with it and needs the look again (for later respawns).
-- Re-applying is harmless: the model is unchanged, so the ped is not reset.
AddEventHandler('wasteland:players:characterLoaded', function(src, character)
    if not M or not M.active or type(character) ~= 'table' then return end
    sendTo(src, character.id)
end)

AddEventHandler('wasteland:players:characterUnloading', function(_, character)
    if type(character) == 'table' then creatorOpen[character.id] = nil end
end)

--- The admin command: reopen the creator for a player.
local function adminReopen(src, args)
    local cfg = M.config
    if src ~= 0 and not IsPlayerAceAllowed(tostring(src), cfg.adminAce) then
        M.log:warn('player %d tried "%s" without the %s ACE', src, cfg.commandName, cfg.adminAce)
        return
    end
    local target = tonumber(args[1])
    local reply = function(msg)
        if src == 0 then print(msg) else TriggerClientEvent('wasteland:core:client:consoleOutput', src, { msg }) end
    end
    if not target then reply(string.format('usage: %s <server id>', cfg.commandName)); return end
    local characterId = players():GetCharacterId(target)
    if not characterId then reply(string.format('player %d has no loaded character', target)); return end
    local appearance = getAppearance(characterId)
    creatorOpen[characterId] = { source = target, reason = 'admin', presets = usesPresets(target) }
    TriggerClientEvent('wasteland:appearance:client:openCreator', target,
        creatorInfo(target, { reason = 'admin', cancellable = true, current = appearance }))
    M.log:info('%s reopened the appearance creator for player %d (character %d)',
        src == 0 and 'console' or ('player ' .. src), target, characterId)
    reply(string.format('Opened the appearance creator for player %d.', target))
end

local PRESET = { type = 'table', fields = {
    label = { type = 'string', default = 'Survivor', maxLength = 40 },
    heritage = { type = 'table', fields = {
        mother = { type = 'integer', default = 21, min = 0, max = WLA.PARENT_MAX },
        father = { type = 'integer', default = 0, min = 0, max = WLA.PARENT_MAX },
        shapeMix = { type = 'number', default = 0.5, min = 0, max = 1 }, skinMix = { type = 'number', default = 0.5, min = 0, max = 1 },
    } },
    features = { type = 'map', default = {}, keys = { type = 'integer', min = 1, max = WLA.FEATURE_COUNT },
        values = { type = 'number', min = -1, max = 1 } },
    hair = { type = 'table', fields = {
        style = { type = 'integer', default = 0, min = 0, max = 511 },
        color = { type = 'integer', default = 0, min = 0, max = 63 },
        highlight = { type = 'integer', min = 0, max = 63 },
    } },
    eyeColor = { type = 'integer', default = 0, min = 0, max = 31 },
    overlays = { type = 'map', default = {}, keys = { type = 'integer', min = 0, max = WLA.OVERLAY_COUNT - 1 },
        values = { type = 'table', fields = {
            style = { type = 'integer', required = true, min = 0, max = 254 },
            opacity = { type = 'number', default = 1.0, min = 0, max = 1 },
            color = { type = 'integer', default = 0, min = 0, max = 63 },
        } } },
} }

--- /<commandName>preset <server id>: print a player's current face and hair as
--- a preset to paste into appearance.lua (make it with the full editor first).
local function presetDump(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(tostring(src), M.config.adminAce) then return end
    local reply = function(msg)
        if src == 0 then print(msg) else TriggerClientEvent('wasteland:core:client:consoleOutput', src, { msg }) end
    end
    local target = tonumber(args[1]) or src
    local cid = target and players():GetCharacterId(target)
    local a = cid and getAppearance(cid)
    if type(a) ~= 'table' then reply('usage: ' .. M.config.commandName .. 'preset <server id> (a player with a saved look)'); return end
    local f = function(v) return (('%.2f'):format(v):gsub('0+$', ''):gsub('%.$', '.0')) end
    local feats, ovs = {}, {}
    for i = 1, WLA.FEATURE_COUNT do
        local v = a.features[i] or 0
        if math.abs(v) > 0.001 then feats[#feats + 1] = ('[%d] = %s'):format(i, f(v)) end
    end
    for i = 1, WLA.OVERLAY_COUNT do
        local o = a.overlays[i]
        if o and o.style ~= 255 then ovs[#ovs + 1] = ('[%d] = { style = %d, opacity = %s, color = %d }'):format(i - 1, o.style, f(o.opacity), o.color) end
    end
    local line = ('{ label = \'Survivor\', heritage = { mother = %d, father = %d, shapeMix = %s, skinMix = %s }, features = { %s }, hair = { style = %d, color = %d, highlight = %d }, eyeColor = %d, overlays = { %s } },'):format(
        a.heritage.mother, a.heritage.father, f(a.heritage.shapeMix), f(a.heritage.skinMix), table.concat(feats, ', '),
        a.hair.style, a.hair.color, a.hair.highlight, a.eyeColor, table.concat(ovs, ', '))
    M.log:info('%s preset (paste into appearance.lua presets.%s): %s', a.model == 'mp_f_freemode_01' and 'female' or 'male',
        a.model == 'mp_f_freemode_01' and 'female' or 'male', line)
    reply('Preset printed to the server console (txAdmin).')
end

M = Wasteland.DefineModule({
    name = 'appearance',
    version = '0.1.0',
    description = 'Character creator: face, hair, overlays and starter clothing',
    core = '^1.1.0',
    dependencies = { players = '^0.1.0', ui = '^0.1.0' },
    config = {
        file = 'appearance.lua',
        optional = true,
        schema = {
            type = 'table',
            fields = {
                commandName = { type = 'string', default = 'appearance', pattern = '^[a-z][a-z0-9_]*$', maxLength = 32,
                    description = 'Admin command that reopens the creator for a player.' },
                adminAce = { type = 'string', default = 'wasteland.admin', minLength = 1,
                    description = 'ACE needed for the admin command.' },
                blockedClothing = {
                    type = 'map', default = {},
                    keys = { type = 'enum', values = WLA.MODELS },
                    values = { type = 'map', keys = { type = 'integer', min = 0, max = 11 },
                        values = { type = 'array', items = { type = 'integer', min = 0, max = 1023 } } },
                    description = 'Clothing drawables players may not pick, per model and component id.',
                },
                presets = { type = 'table', fields = {
                    enabled = { type = 'boolean', default = false },
                    male = { type = 'array', default = {}, items = PRESET },
                    female = { type = 'array', default = {}, items = PRESET },
                } },
            },
        },
    },
    onInit = function(M)
        creatorOpen = {}
        if not commandRegistered then
            -- FiveM commands cannot be unregistered; register once per resource start.
            RegisterCommand(M.config.commandName, function(src, args) adminReopen(tonumber(src) or 0, args) end, false)
            RegisterCommand(M.config.commandName .. 'preset', function(src, args) presetDump(tonumber(src) or 0, args) end, false)
            commandRegistered = true
        end
        -- Players already playing when this module (re)starts.
        for _, c in ipairs(players():GetOnlineCharacters()) do
            if c.source then sendTo(c.source, c.id) end
        end
        return true
    end,
    onShutdown = function()
        creatorOpen = {}
    end,
})

-------------------------------------------------------------------------------
-- Net events
-------------------------------------------------------------------------------

M.netEvent('wasteland:appearance:server:request', { rateLimit = { burst = 3, perSecond = 0.2 } }, function(src)
    local characterId = players():GetCharacterId(src)
    if characterId then sendTo(src, characterId) end
end)

M.netEvent('wasteland:appearance:server:save', {
    args = { WLA.SCHEMA, { type = 'integer', min = 1, max = 100 } },
    rateLimit = { burst = 3, perSecond = 0.5 },
}, function(src, submitted, presetIndex)
    local characterId = players():GetCharacterId(src)
    local open = characterId and creatorOpen[characterId]
    if not open or open.source ~= src then
        M.log:warn('player %d submitted an appearance without an open creator; ignored', src)
        TriggerClientEvent('wasteland:appearance:client:saveFailed', src, 'The character creator is not open.')
        return
    end
    -- preset mode: the face and hair are the chosen preset's, whatever was sent
    if open.presets then
        local list = presetList(submitted.model)
        local preset = list[presetIndex or 1] or list[1]
        if not preset then
            TriggerClientEvent('wasteland:appearance:client:saveFailed', src, 'Pick one of the survivors first.')
            return
        end
        WLA.applyPreset(submitted, preset)
    end
    local appearance, err = WLA.validate(Wasteland.Schema(), submitted, M.config.blockedClothing)
    if not appearance then
        M.log:warn('player %d submitted an invalid appearance: %s', src, err)
        TriggerClientEvent('wasteland:appearance:client:saveFailed', src, 'This look cannot be saved: ' .. err)
        return
    end
    local ok, setErr = players():SetCharacterData(characterId, DATA_KEY, appearance)
    if not ok then
        TriggerClientEvent('wasteland:appearance:client:saveFailed', src, 'Could not store the look: ' .. tostring(setErr))
        return
    end
    players():SaveCharacter(characterId, function(saved, saveErr)
        if not saved then
            M.log:error('could not save the appearance of character %d: %s', characterId, tostring(saveErr))
            TriggerClientEvent('wasteland:appearance:client:saveFailed', src, 'The server could not save your look. Please try again.')
            return
        end
        creatorOpen[characterId] = nil
        M.log:info('player %d saved the appearance of character %d (%s)', src, characterId, open.reason)
        TriggerClientEvent('wasteland:appearance:client:saved', src, appearance)
        -- Other modules (inventory: starting outfit becomes clothing items).
        TriggerEvent('wasteland:appearance:saved', src, characterId, appearance, open.reason)
    end)
end)

M.netEvent('wasteland:appearance:server:cancel', { rateLimit = { burst = 3, perSecond = 0.5 } }, function(src)
    local characterId = players():GetCharacterId(src)
    local open = characterId and creatorOpen[characterId]
    if not open or open.source ~= src then return end
    if open.reason == 'new' then
        -- A new character must have a look; reopen instead.
        TriggerClientEvent('wasteland:appearance:client:openCreator', src, { reason = 'new', cancellable = false })
        return
    end
    creatorOpen[characterId] = nil
    sendTo(src, characterId) -- back to the stored look
end)

-------------------------------------------------------------------------------
-- Exports
-------------------------------------------------------------------------------

--- GetAppearance(characterId) -> appearance (copy) | nil
exports('GetAppearance', function(characterId)
    if not M.active then return nil end
    return getAppearance(tonumber(characterId) or -1)
end)
