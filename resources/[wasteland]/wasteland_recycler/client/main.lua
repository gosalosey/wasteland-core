-- wasteland_recycler :: client/main.lua
-- Recycler machines (recycler.lua): the prop on the ground at each camp, a
-- map blip, "Use recycler" on it (Left Alt), and the screen. While a load
-- runs the player works at the machine and it throws sparks.

local SCREEN = 'recycler'
local cfg = nil
local blips, props, targets = {}, {}, {}
local session = nil -- { machine, running }
local placing, stopPlacing = nil, nil -- admin placement (below)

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
    local obj
    if c.exact then
        -- placed in-game by an admin: exactly as they left it
        obj = CreateObjectNoOffset(hash, c.x + 0.0, c.y + 0.0, c.z + 0.0, false, false, false)
        SetEntityRotation(obj, (c.pitch or 0.0) + 0.0, (c.roll or 0.0) + 0.0, (c.heading or 0.0) + 0.0, 2, true)
    else
        -- Stand it on the ground right here: probe from just above the spot,
        -- so a roof or tree overhead is never picked.
        local z = c.z
        local found, ground = GetGroundZFor_3dCoord(c.x + 0.0, c.y + 0.0, c.z + 1.0, false)
        if found and math.abs(ground - c.z) < 3.0 then z = ground end
        obj = CreateObjectNoOffset(hash, c.x + 0.0, c.y + 0.0, z + 0.0, false, false, false)
        SetEntityHeading(obj, (c.heading or 0.0) + 0.0)
        PlaceObjectOnGroundProperly(obj)
        if (c.pitch or 0) ~= 0 or (c.roll or 0) ~= 0 then
            SetEntityRotation(obj, c.pitch + 0.0, c.roll + 0.0, (c.heading or 0.0) + 0.0, 2, true)
        end
    end
    SetModelAsNoLongerNeeded(hash)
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
    stopPlacing()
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

-------------------------------------------------------------------------------
-- Admin placement (/recyclerplace): move the nearest machine or put down a
-- new one, with turning, tilting, leaning and height.
-------------------------------------------------------------------------------


local function nearestMachine(maxDist)
    if not cfg then return nil end
    local me = GetEntityCoords(PlayerPedId())
    local best, bestD = nil, maxDist
    for i, m in ipairs(cfg.machines) do
        local d = #(me - vector3(m.coords.x, m.coords.y, m.coords.z))
        if d < bestD then best, bestD = i, d end
    end
    return best
end

local function drawLines(lines)
    for i, line in ipairs(lines) do
        SetTextFont(4); SetTextScale(0.0, 0.38); SetTextColour(255, 255, 255, 230)
        SetTextOutline()
        BeginTextCommandDisplayText('STRING')
        AddTextComponentSubstringPlayerName(line)
        EndTextCommandDisplayText(0.015, 0.30 + (i - 1) * 0.027)
    end
end

-- keys
local K = {
    fwd = 172, back = 173, left = 174, right = 175,   -- arrow keys: move
    up = 10, down = 11,                               -- Page Up / Page Down: height
    turnL = 44, turnR = 38,                           -- Q / E: turn
    tiltUp = 45, tiltDown = 23,                       -- R / F: tilt forward / back
    leanL = 20, leanR = 73,                           -- Z / X: lean left / right
    ground = 47,                                      -- G: drop onto the ground, level
    slow = 21,                                        -- Shift: fine steps
    save = 191, cancel = 194,                         -- Enter / Backspace
}

stopPlacing = function()
    if not placing then return end
    if DoesEntityExist(placing.obj) then
        pcall(function() SetEntityDrawOutline(placing.obj, false) end)
        DeleteEntity(placing.obj)
    end
    if placing.hidden and DoesEntityExist(placing.hidden) then SetEntityVisible(placing.hidden, true, false); SetEntityCollision(placing.hidden, true, true) end
    placing = nil
end

local function startPlacing()
    if placing or not cfg then return end
    local hash = pickModel()
    if not hash then notice('The recycler model is missing.'); return end
    RequestModel(hash)
    local deadline = GetGameTimer() + 3000
    while not HasModelLoaded(hash) and GetGameTimer() < deadline do Citizen.Wait(0) end
    if not HasModelLoaded(hash) then return end
    local index = nearestMachine(25.0) or 0
    local ped = PlayerPedId()
    local x, y, z, heading, pitch, roll
    if index > 0 then
        local obj = props[index]
        if obj and DoesEntityExist(obj) then
            local c, r = GetEntityCoords(obj), GetEntityRotation(obj, 2)
            x, y, z, pitch, roll, heading = c.x, c.y, c.z, r.x, r.y, r.z
        else
            local c = cfg.machines[index].coords
            x, y, z, heading, pitch, roll = c.x, c.y, c.z, c.heading or 0.0, c.pitch or 0.0, c.roll or 0.0
        end
    else
        local f = GetOffsetFromEntityInWorldCoords(ped, 0.0, 2.5, 0.0)
        local found, ground = GetGroundZFor_3dCoord(f.x, f.y, f.z + 1.0, false)
        x, y, z = f.x, f.y, found and ground or (f.z - 1.0)
        heading, pitch, roll = GetEntityHeading(ped), 0.0, 0.0
    end
    local obj = CreateObjectNoOffset(hash, x + 0.0, y + 0.0, z + 0.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    -- Solid (alpha makes some props vanish completely) with an orange outline.
    SetEntityVisible(obj, true, false)
    pcall(function() SetEntityDrawOutline(obj, true); SetEntityDrawOutlineColor(255, 150, 40, 255); SetEntityDrawOutlineShader(1) end)
    local minD, maxD = GetModelDimensions(hash)
    placing = { index = index, obj = obj, x = x, y = y, z = z, heading = heading, pitch = pitch, roll = roll, min = minD, max = maxD }
    if index > 0 and props[index] then
        placing.hidden = props[index]
        SetEntityVisible(props[index], false, false)
        SetEntityCollision(props[index], false, false)
    end
    Citizen.CreateThread(function()
        while placing do
            Citizen.Wait(0)
            for _, c in pairs(K) do DisableControlAction(0, c, true) end
            DisableControlAction(0, 24, true); DisableControlAction(0, 25, true); DisableControlAction(0, 140, true)
            local p = placing
            local fine = IsDisabledControlPressed(0, K.slow)
            local move, turn, lift = fine and 0.005 or 0.03, fine and 0.25 or 1.5, fine and 0.003 or 0.02
            -- move relative to where the camera looks
            local camH = math.rad(GetGameplayCamRot(2).z)
            local fx, fy = -math.sin(camH), math.cos(camH)
            local rx, ry = fy, -fx
            if IsDisabledControlPressed(0, K.fwd) then p.x, p.y = p.x + fx * move, p.y + fy * move end
            if IsDisabledControlPressed(0, K.back) then p.x, p.y = p.x - fx * move, p.y - fy * move end
            if IsDisabledControlPressed(0, K.right) then p.x, p.y = p.x + rx * move, p.y + ry * move end
            if IsDisabledControlPressed(0, K.left) then p.x, p.y = p.x - rx * move, p.y - ry * move end
            if IsDisabledControlPressed(0, K.up) then p.z = p.z + lift end
            if IsDisabledControlPressed(0, K.down) then p.z = p.z - lift end
            if IsDisabledControlPressed(0, K.turnL) then p.heading = (p.heading + turn) % 360.0 end
            if IsDisabledControlPressed(0, K.turnR) then p.heading = (p.heading - turn) % 360.0 end
            if IsDisabledControlPressed(0, K.tiltUp) then p.pitch = math.min(90.0, p.pitch + turn * 0.5) end
            if IsDisabledControlPressed(0, K.tiltDown) then p.pitch = math.max(-90.0, p.pitch - turn * 0.5) end
            if IsDisabledControlPressed(0, K.leanL) then p.roll = math.max(-90.0, p.roll - turn * 0.5) end
            if IsDisabledControlPressed(0, K.leanR) then p.roll = math.min(90.0, p.roll + turn * 0.5) end
            if IsDisabledControlJustPressed(0, K.ground) then
                p.pitch, p.roll = 0.0, 0.0
                SetEntityCoordsNoOffset(p.obj, p.x, p.y, p.z + 1.0, false, false, false)
                SetEntityRotation(p.obj, 0.0, 0.0, p.heading, 2, true)
                PlaceObjectOnGroundProperly(p.obj)
                local c = GetEntityCoords(p.obj)
                p.z = c.z
            end
            SetEntityCoordsNoOffset(p.obj, p.x, p.y, p.z, false, false, false)
            SetEntityRotation(p.obj, p.pitch, p.roll, p.heading, 2, true)
            -- a box round it and an arrow above, so it is always easy to see
            local a, b = p.min, p.max
            local corner = function(cx, cy, cz) return GetOffsetFromEntityInWorldCoords(p.obj, cx, cy, cz) end
            local c = {
                corner(a.x, a.y, a.z), corner(b.x, a.y, a.z), corner(b.x, b.y, a.z), corner(a.x, b.y, a.z),
                corner(a.x, a.y, b.z), corner(b.x, a.y, b.z), corner(b.x, b.y, b.z), corner(a.x, b.y, b.z),
            }
            local line = function(i, j) DrawLine(c[i].x, c[i].y, c[i].z, c[j].x, c[j].y, c[j].z, 255, 150, 40, 255) end
            line(1, 2); line(2, 3); line(3, 4); line(4, 1)
            line(5, 6); line(6, 7); line(7, 8); line(8, 5)
            line(1, 5); line(2, 6); line(3, 7); line(4, 8)
            -- front edge in green, so you can see which way it faces
            local f1, f2 = corner(a.x, b.y, a.z), corner(b.x, b.y, a.z)
            DrawLine(f1.x, f1.y, f1.z + 0.02, f2.x, f2.y, f2.z + 0.02, 80, 255, 80, 255)
            local top = corner(0.0, 0.0, b.z + 0.6)
            DrawMarker(2, top.x, top.y, top.z, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.35, 0.35, 0.35, 255, 150, 40, 200, true, true, 2, false, nil, nil, false)
            drawLines({
                (p.index > 0 and ('~o~Moving recycler %d'):format(p.index) or '~o~Placing a new recycler'),
                'Arrows: move   PgUp / PgDn: up / down',
                'Q / E: turn   R / F: tilt   Z / X: lean',
                'G: drop onto the ground (level)   Shift: fine steps',
                '~g~Enter~w~: save   ~r~Backspace~w~: cancel',
                ('turn %.0f   tilt %.1f   lean %.1f'):format(p.heading, p.pitch, p.roll),
            })
            if IsDisabledControlJustPressed(0, K.save) then
                TriggerServerEvent('wasteland:recycler:server:place', p.index,
                    { x = p.x, y = p.y, z = p.z, heading = p.heading, pitch = p.pitch, roll = p.roll })
                stopPlacing()
            elseif IsDisabledControlJustPressed(0, K.cancel) then
                stopPlacing()
                notice('Placement cancelled.')
            end
        end
    end)
end

RegisterNetEvent('wasteland:recycler:client:place', function() startPlacing() end)

RegisterNetEvent('wasteland:recycler:client:removeNearest', function()
    local i = nearestMachine(10.0)
    if not i then notice('Stand next to the recycler you want to remove.'); return end
    TriggerServerEvent('wasteland:recycler:server:remove', i)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    stopPlacing()
    close()
    clearAll()
end)
