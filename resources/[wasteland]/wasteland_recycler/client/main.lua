-- wasteland_recycler :: client/main.lua
-- Recycler machines (recycler.lua): the prop on the ground at each camp, a
-- map blip, "Use recycler" on it (Left Alt), and the screen. While a load
-- runs the player works at the machine and it throws sparks.

local SCREEN = 'recycler'
local cfg = nil
local blips, props, targets = {}, {}, {}
local session = nil -- { machine, running }

local function uiRunning() return GetResourceState('wasteland_ui') == 'started' end
local function targetRunning() return GetResourceState('wasteland_target') == 'started' end
local function isOpen() return uiRunning() and exports.wasteland_ui:IsOpen(SCREEN) end

local function notice(message)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(tostring(message))
    EndTextCommandThefeedPostTicker(false, false)
end

-------------------------------------------------------------------------------
-- Working at the machine: animation and sparks
-------------------------------------------------------------------------------

local ANIM_DICT, ANIM = 'mini@repair', 'fixing_a_ped'

local function stopWork()
    if not session then return end
    session.running = false
    local ped = PlayerPedId()
    if IsEntityPlayingAnim(ped, ANIM_DICT, ANIM, 3) then StopAnimTask(ped, ANIM_DICT, ANIM, 1.0) end
end

local function work(seconds)
    if not session then return end
    session.running = true
    local token = {}
    session.token = token
    local ped = PlayerPedId()
    RequestAnimDict(ANIM_DICT)
    local deadline = GetGameTimer() + 1500
    while not HasAnimDictLoaded(ANIM_DICT) and GetGameTimer() < deadline do Citizen.Wait(0) end
    if HasAnimDictLoaded(ANIM_DICT) then TaskPlayAnim(ped, ANIM_DICT, ANIM, 3.0, 3.0, -1, 1, 0, false, false, false) end
    local prop = props[session.machine]
    RequestNamedPtfxAsset('core')
    local untilAt = GetGameTimer() + math.floor(seconds * 1000)
    while session and session.token == token and session.running and GetGameTimer() < untilAt do
        if prop and DoesEntityExist(prop) and HasNamedPtfxAssetLoaded('core') then
            local c = GetOffsetFromEntityInWorldCoords(prop, 0.0, 0.0, 0.9)
            UseParticleFxAssetNextCall('core')
            StartParticleFxNonLoopedAtCoord('ent_brk_sparking_wires', c.x, c.y, c.z, 0.0, 0.0, 0.0, 0.8, false, false, false)
        end
        Citizen.Wait(math.random(250, 600))
    end
end

-------------------------------------------------------------------------------
-- The screen
-------------------------------------------------------------------------------

local function close()
    stopWork()
    session = nil
    if isOpen() then exports.wasteland_ui:Close(SCREEN) end
end

local function open(index)
    if not cfg or not uiRunning() or session then return end
    TriggerServerEvent('wasteland:recycler:server:open', index)
end

RegisterNetEvent('wasteland:recycler:client:items', function(data)
    if type(data) ~= 'table' or not cfg then return end
    local m = cfg.machines[data.machine]
    if not m then return end
    if data.open and not session then
        session = { machine = data.machine, running = false }
        exports.wasteland_ui:Open(SCREEN, { script = 'html/recycler.js', data = {
            title = m.label, items = data.items, maxLoad = cfg.maxLoad, minQuality = cfg.minQuality,
            secondsPerItem = cfg.secondsPerItem, minSeconds = cfg.minSeconds, maxSeconds = cfg.maxSeconds,
        } })
        return
    end
    if not session then
        if data.message then notice(data.message) end
        return
    end
    stopWork()
    exports.wasteland_ui:Update(SCREEN, { items = data.items, message = data.message, ok = data.ok, got = data.got, done = true })
end)

RegisterNetEvent('wasteland:recycler:client:running', function(seconds)
    if not session then return end
    exports.wasteland_ui:Update(SCREEN, { running = tonumber(seconds) or 0 })
    Citizen.CreateThread(function() work(tonumber(seconds) or 0) end)
end)

RegisterNetEvent('wasteland:recycler:client:notice', function(message)
    if session and isOpen() then exports.wasteland_ui:Update(SCREEN, { message = message, ok = false })
    else notice(message) end
end)

AddEventHandler('wasteland:ui:client:action', function(screen, action, payload)
    if screen ~= SCREEN or not session then return end
    if action == 'close' then
        close()
    elseif action == 'recycle' and type(payload) == 'table' and type(payload.load) == 'table' and not session.running then
        local load = {}
        for _, e in ipairs(payload.load) do
            local n = math.tointeger(tonumber(e.count))
            if type(e.uid) == 'string' and n and n > 0 then load[#load + 1] = { uid = e.uid, count = n } end
        end
        if #load > 0 then TriggerServerEvent('wasteland:recycler:server:recycle', session.machine, load) end
    end
end)

-- Close when the player dies, walks off or something else takes the screen.
Citizen.CreateThread(function()
    while true do
        Citizen.Wait(500)
        if session then
            local m = cfg and cfg.machines[session.machine]
            local ped = PlayerPedId()
            local far = m and #(GetEntityCoords(ped) - vector3(m.coords.x, m.coords.y, m.coords.z)) > (cfg.reach + 2.0)
            if IsEntityDead(ped) or far or not isOpen() then close() end
        end
    end
end)

-------------------------------------------------------------------------------
-- Machines and blips
-------------------------------------------------------------------------------

local function removeMachine(i)
    if targets[i] and targetRunning() then pcall(function() exports.wasteland_target:Remove(targets[i]) end) end
    if props[i] and DoesEntityExist(props[i]) then DeleteEntity(props[i]) end
    props[i], targets[i] = nil, nil
end

local function clearAll()
    for _, b in ipairs(blips) do RemoveBlip(b) end
    for i in pairs(props) do removeMachine(i) end
    blips, props, targets = {}, {}, {}
end

local function pickModel()
    for _, name in ipairs(cfg.models or {}) do
        local hash = GetHashKey(name)
        if IsModelInCdimage(hash) then return hash end
    end
    return nil
end

local function spawnMachine(i, m)
    local hash = pickModel()
    if not hash then return end
    RequestModel(hash)
    local deadline = GetGameTimer() + 3000
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Citizen.Wait(0) end
    if not HasModelLoaded(hash) or props[i] then return end
    local c = m.coords
    -- Stand it on the ground right here: probe from just above the spot, so a
    -- roof or tree overhead is never picked.
    local z = c.z
    local found, ground = GetGroundZFor_3dCoord(c.x + 0.0, c.y + 0.0, c.z + 1.0, false)
    if found and math.abs(ground - c.z) < 3.0 then z = ground end
    local obj = CreateObjectNoOffset(hash, c.x + 0.0, c.y + 0.0, z + 0.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityHeading(obj, (c.heading or 0.0) + 0.0)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetEntityInvincible(obj, true)
    props[i] = obj
    if targetRunning() then
        targets[i] = exports.wasteland_target:AddEntity(obj, {
            { label = 'Use recycler', icon = '♻', distance = 3.0, onSelect = function() open(i) end },
        })
    end
end

local function makeBlips()
    if not cfg.blip.enabled then return end
    for _, m in ipairs(cfg.machines) do
        local b = AddBlipForCoord(m.coords.x + 0.0, m.coords.y + 0.0, m.coords.z + 0.0)
        SetBlipSprite(b, cfg.blip.sprite)
        SetBlipColour(b, cfg.blip.color)
        SetBlipScale(b, 0.7)
        SetBlipAsShortRange(b, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(cfg.blip.label)
        EndTextCommandSetBlipName(b)
        blips[#blips + 1] = b
    end
end

RegisterNetEvent('wasteland:recycler:client:config', function(c)
    if type(c) ~= 'table' then return end
    close()
    clearAll()
    cfg = c
    makeBlips()
end)

-- The target resource restarted: its options are gone, spawn again.
AddEventHandler('onClientResourceStart', function(res)
    if res == 'wasteland_target' and cfg then for i in pairs(props) do removeMachine(i) end end
end)

Citizen.CreateThread(function()
    TriggerServerEvent('wasteland:recycler:server:config')
    while true do
        Citizen.Wait(1000)
        if cfg then
            local me = GetEntityCoords(PlayerPedId())
            for i, m in ipairs(cfg.machines) do
                local d = #(me - vector3(m.coords.x, m.coords.y, m.coords.z))
                if d < 120.0 and not props[i] then spawnMachine(i, m)
                elseif d > 150.0 and props[i] then removeMachine(i) end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    close()
    clearAll()
end)
