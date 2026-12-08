-- wasteland_recycler :: server/main.lua
-- Module "recycler": machines at the safe camps (recycler.lua) that break
-- carried items down into scrap and parts. The player loads items into the
-- hopper on the screen; the server checks they stand at a machine, waits the
-- run time, checks again, takes the items and gives the outputs (what does
-- not fit is dropped on the ground beside them).

local M
local Rules = RecyclerRules
local busy = {}   -- [source] = true while a load runs
local commandRegistered = false

local function inv() return exports.wasteland_inventory end

local function playerCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
    local c = GetEntityCoords(ped)
    return { x = c.x, y = c.y, z = c.z }
end

local function near(src, index)
    local m = M.config.machines[index]
    local p = playerCoords(src)
    if not m or not p then return false end
    local c = m.coords
    local dx, dy, dz = p.x - c.x, p.y - c.y, p.z - c.z
    return math.sqrt(dx * dx + dy * dy + dz * dz) <= M.config.reach
end

local function itemInfo()
    local info = {}
    for _, it in ipairs(inv():GetItemList()) do info[it.name] = { label = it.label, image = it.image } end
    return info
end

-- A backpack (or anything with a grid) that still holds items is not taken.
local function holdsItems(uid)
    local snap = inv():GetInventory('item:' .. uid)
    if type(snap) ~= 'table' then return false end
    for _ in pairs(snap.items or {}) do return true end
    return false
end

local function qualityOf(stack)
    if stack.durability == nil then return 1 end
    local def = inv():GetItemDefinition(stack.name)
    return Rules.quality(stack.durability, def and def.durability or 0, M.config.minQuality)
end

--- What the player can put in: every recyclable stack in pockets and worn
--- bag (not worn items), with what one of it gives at full quality.
local function recyclables(src)
    local info, out = itemInfo(), {}
    for _, s in ipairs(inv():GetTradeable(src)) do
        local outputs = M.config.recipes[s.name]
        if outputs then
            local yields = {}
            for name, per in pairs(outputs) do
                local i = info[name] or {}
                yields[#yields + 1] = { name = name, label = i.label or name, image = i.image, per = per }
            end
            table.sort(yields, function(a, b) return a.per > b.per or (a.per == b.per and a.label < b.label) end)
            local i = info[s.name] or {}
            out[#out + 1] = { uid = s.uid, name = s.name, label = i.label or s.name, image = i.image, count = s.count,
                quality = qualityOf(s), worn = s.durability ~= nil, yields = yields }
        end
    end
    table.sort(out, function(a, b) return a.label < b.label or (a.label == b.label and a.uid < b.uid) end)
    return out
end

local function sendItems(src, index, extra)
    local data = extra or {}
    data.items = recyclables(src)
    data.machine = index
    TriggerClientEvent('wasteland:recycler:client:items', src, data)
end

M = Wasteland.DefineModule({
    name = 'recycler',
    version = '0.1.0',
    description = 'Recyclers at the safe camps: break items down into scrap and parts',
    core = '^1.1.0',
    dependencies = { players = '^0.1.0', inventory = '^0.1.0' },
    config = {
        file = 'recycler.lua',
        optional = true,
        schema = { type = 'table', fields = {
            reach = { type = 'number', default = 3.5, min = 1, max = 20 },
            models = { type = 'array', default = { 'prop_ind_mech_03a', 'prop_ind_mech_02b' },
                items = { type = 'string', pattern = '^[%w_]+$', maxLength = 64 },
                description = 'Prop for the machine; the first one the game has is used' },
            secondsPerItem = { type = 'number', default = 0.6, min = 0, max = 60 },
            minSeconds = { type = 'number', default = 2, min = 0, max = 60 },
            maxSeconds = { type = 'number', default = 12, min = 0, max = 300 },
            maxLoad = { type = 'integer', default = 20, min = 1, max = 40, description = 'Different stacks in one load' },
            minQuality = { type = 'number', default = 0.5, min = 0, max = 1, description = 'A worn-out item still gives this share' },
            blip = { type = 'table', fields = {
                enabled = { type = 'boolean', default = true },
                sprite = { type = 'integer', default = 365, min = 0, max = 1000 },
                color = { type = 'integer', default = 47, min = 0, max = 100 },
                label = { type = 'string', default = 'Recycler', maxLength = 40 },
            } },
            machines = { type = 'array', default = {}, items = { type = 'table', fields = {
                label = { type = 'string', required = true, minLength = 1, maxLength = 40 },
                coords = { type = 'table', required = true, fields = {
                    x = { type = 'number', required = true }, y = { type = 'number', required = true },
                    z = { type = 'number', required = true }, heading = { type = 'number', default = 0 },
                } },
            } } },
            recipes = { type = 'map', default = {}, keys = { type = 'string', pattern = '^[%w_]+$', maxLength = 64 },
                values = { type = 'map', keys = { type = 'string', pattern = '^[%w_]+$', maxLength = 64 },
                    values = { type = 'number', min = 0, max = 1000 } },
                description = 'item = { output = amount per item } (fractions add up over several items)' },
            adminAce = { type = 'string', default = 'wasteland.admin', maxLength = 64 },
        } },
    },
    onInit = function(mod)
        M = mod
        for item, outputs in pairs(M.config.recipes) do
            if not inv():GetItemDefinition(item) then M.log:warn('recipes: unknown item %s (ignored)', item) end
            for out in pairs(outputs) do
                if not inv():GetItemDefinition(out) then M.log:warn('recipes: %s gives unknown item %s', item, out) end
            end
        end
        TriggerClientEvent('wasteland:recycler:client:config', -1, M.config)
        if not commandRegistered then
        commandRegistered = true
        RegisterCommand('recyclerpos', function(src)
            src = tonumber(src) or 0
            if src == 0 or not IsPlayerAceAllowed(tostring(src), M.config.adminAce) then return end
            local ped = GetPlayerPed(src)
            local c, hdg = GetEntityCoords(ped), GetEntityHeading(ped)
            M.log:info("recycler spot (paste into recycler.lua machines): { label = 'Recycler', coords = { x = %.2f, y = %.2f, z = %.2f, heading = %.1f } },",
                c.x, c.y, c.z - 1.0, hdg)
            TriggerClientEvent('wasteland:recycler:client:notice', src, 'Spot printed to the server console (txAdmin).')
        end, false)
        end
        return true
    end,
})

M.netEvent('wasteland:recycler:server:config', { rateLimit = { burst = 3, perSecond = 0.5 } }, function(src)
    TriggerClientEvent('wasteland:recycler:client:config', src, M.config)
end)

M.netEvent('wasteland:recycler:server:open', {
    args = { { type = 'integer', required = true, min = 1, max = 100 } },
    rateLimit = { burst = 4, perSecond = 1 },
}, function(src, index)
    if not near(src, index) then
        TriggerClientEvent('wasteland:recycler:client:notice', src, 'You are too far from the recycler.')
        return
    end
    sendItems(src, index, { open = true })
end)

local function finish(src, index, load)
    busy[src] = nil
    if not GetPlayerName(src) then return end
    if not near(src, index) then
        sendItems(src, index, { message = 'You walked away. Nothing was recycled.', ok = false })
        return
    end
    local carried = {}
    for _, s in ipairs(inv():GetTradeable(src)) do carried[s.uid] = s end
    -- Check the whole load first: nothing is taken unless all of it is there.
    for _, e in ipairs(load) do
        local s = carried[e.uid]
        if not s or s.count < e.count or not M.config.recipes[s.name] then
            sendItems(src, index, { message = 'Some of those items are not in your bags any more.', ok = false })
            return
        end
        if holdsItems(e.uid) then
            sendItems(src, index, { message = 'Empty the bag before you recycle it.', ok = false })
            return
        end
    end
    local totals, taken = {}, 0
    for _, e in ipairs(load) do
        local s = carried[e.uid]
        local ok
        if e.count >= s.count then ok = inv():DestroyItem(src, e.uid)
        else ok = inv():RemoveItem(src, s.name, e.count) end
        if ok then
            Rules.addYield(totals, M.config.recipes[s.name], e.count, qualityOf(s))
            taken = taken + e.count
        end
    end
    local got, spill = {}, {}
    local info = itemInfo()
    for name, n in pairs(totals) do
        local ok = inv():AddItem(src, name, n)
        if not ok then spill[#spill + 1] = { name = name, count = n } end
        local i = info[name] or {}
        got[#got + 1] = { name = name, label = i.label or name, image = i.image, count = n }
    end
    table.sort(got, function(a, b) return a.count > b.count end)
    local message = string.format('Recycled %d item%s.', taken, taken == 1 and '' or 's')
    if #spill > 0 then
        local p = playerCoords(src)
        if p then inv():CreateLootDrop(p, spill, { label = 'Recycled scrap', lifetimeMinutes = 30 }) end
        message = message .. ' Your bags are full: the rest is on the ground beside you.'
    end
    M.log:info('player %d recycled %d item(s) at %s', src, taken, M.config.machines[index].label)
    sendItems(src, index, { message = message, ok = true, got = got })
end

-- load: list of { uid, count } from the player's pockets / worn bag.
M.netEvent('wasteland:recycler:server:recycle', {
    args = {
        { type = 'integer', required = true, min = 1, max = 100 },
        { type = 'array', required = true, minItems = 1, maxItems = 40, items = { type = 'table', fields = {
            uid = { type = 'string', required = true, maxLength = 64 },
            count = { type = 'integer', required = true, min = 1, max = 100000 },
        } } },
    },
    rateLimit = { burst = 3, perSecond = 1 },
}, function(src, index, load)
    if busy[src] then return end
    if #load > M.config.maxLoad then
        sendItems(src, index, { message = ('At most %d different items in one load.'):format(M.config.maxLoad), ok = false })
        return
    end
    if not near(src, index) then
        TriggerClientEvent('wasteland:recycler:client:notice', src, 'You are too far from the recycler.')
        return
    end
    local seen, total = {}, 0
    for _, e in ipairs(load) do
        if seen[e.uid] then return end
        seen[e.uid] = true
        total = total + e.count
    end
    local seconds = Rules.seconds(total, M.config.secondsPerItem, M.config.minSeconds, M.config.maxSeconds)
    busy[src] = true
    TriggerClientEvent('wasteland:recycler:client:running', src, seconds)
    Citizen.SetTimeout(math.floor(seconds * 1000), function() finish(src, index, load) end)
end)

AddEventHandler('playerDropped', function() busy[source] = nil end)

--- GetRecyclers() -> list of { label, coords }
exports('GetRecyclers', function() return M and M.config.machines or {} end)
