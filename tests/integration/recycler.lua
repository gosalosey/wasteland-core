-- wasteland_recycler (server): loading items, the wait, outputs, checks.

local CFG = {
    ['database.lua'] = 'return { connectTimeoutSeconds = 2, queryTimeoutMs = 1000, healthCheckSeconds = 2 }',
    ['players.lua'] = 'return { restoreDelayMs = 200 }',
    ['recycler.lua'] = [[return { secondsPerItem = 0.5, minSeconds = 1, maxSeconds = 5, maxLoad = 3,
        machines = { { label = 'Test Camp', coords = { x = 10.0, y = 10.0, z = 30.0, heading = 0.0 } } },
        recipes = { soda_can = { scrap_metal = 0.5 }, crowbar = { scrap_metal = 4 }, clothing_top = { rag = 2 },
            weapon_pistol = { scrap_metal = 3, gun_parts = 2 }, backpack_small = { rag = 4 } } }]],
}

local function defaults(model)
    local env = setmetatable({}, { __index = _G })
    assert(loadfile(RESOURCES .. '/wasteland_appearance/shared/defs.lua', 't', env))()
    return env.WLA.defaults(model)
end

local function last(list) return list[#list] end

describe('recycler', function()
    local server = newServer({ config = CFG })
    boot(server, { 'wasteland_players', 'wasteland_appearance', 'wasteland_inventory', 'wasteland_recycler' })
    local id = server:connectAndJoin({ name = 'P-r', license = 'recy' })
    server:advance(200)
    server.players[id].coords = { x = 11.0, y = 10.0, z = 30.0 }
    server:command(id, 'character create John Doe'); server:advance(300)
    server:command(id, 'character select 1'); server:advance(500)
    server:clientEvent(id, 'wasteland:appearance:server:save', defaults('mp_m_freemode_01'))
    server:advance(500)
    local function I(fn, ...) return server:export('wasteland_inventory', fn, ...) end
    local function items() return last(server:clientEventsFor(id, 'wasteland:recycler:client:items')).args[1] end
    local function open() server:clientEvent(id, 'wasteland:recycler:server:open', 1); server:advance(100); return items() end
    local function find(list, name) for _, it in ipairs(list) do if it.name == name then return it end end end
    local function recycle(load, wait) server:clientEvent(id, 'wasteland:recycler:server:recycle', 1, load); server:advance(wait or 6000) end

    it('runs and lists only recyclable items you carry, with what they give', function()
        expect(states(server).recycler).toBe('running')
        I('AddItem', id, 'soda_can', 10); I('AddItem', id, 'crowbar', 1); I('AddItem', id, 'canned_beans', 1)
        server:advance(100)
        local list = open().items
        expect(find(list, 'soda_can').count).toBe(10)
        expect(find(list, 'crowbar').yields[1].name).toBe('scrap_metal')
        expect(find(list, 'canned_beans')).toBe(nil)
    end)

    it('takes the load after the run time and gives the outputs', function()
        local can = find(open().items, 'soda_can')
        local crow = find(open().items, 'crowbar')
        local before = I('GetItemCount', id, 'scrap_metal')
        recycle({ { uid = can.uid, count = 6 }, { uid = crow.uid, count = 1 } }, 1000)
        expect(I('GetItemCount', id, 'soda_can')).toBe(10) -- still running
        expect(last(server:clientEventsFor(id, 'wasteland:recycler:client:running')).args[1]).toBe(3.5)
        server:advance(4000)
        expect(I('GetItemCount', id, 'soda_can')).toBe(4)
        expect(I('GetItemCount', id, 'crowbar')).toBe(0)
        expect(I('GetItemCount', id, 'scrap_metal') - before).toBe(3 + 4) -- crowbar at full durability
        local d = items()
        expect(d.ok).toBe(true)
        expect(d.got[1].count).toBe(7)
    end)

    it('does nothing when the player walks away during the run', function()
        local can = find(open().items, 'soda_can')
        server:clientEvent(id, 'wasteland:recycler:server:recycle', 1, { { uid = can.uid, count = 4 } })
        server:advance(500)
        server.players[id].coords = { x = 60.0, y = 10.0, z = 30.0 }
        server:advance(5000)
        expect(I('GetItemCount', id, 'soda_can')).toBe(4)
        expect(items().message).toContain('walked away')
        server.players[id].coords = { x = 11.0, y = 10.0, z = 30.0 }
    end)

    it('refuses too far, more than it carries, too many stacks and bags with items in', function()
        server.players[id].coords = { x = 60.0, y = 10.0, z = 30.0 }
        server:clientEvent(id, 'wasteland:recycler:server:open', 1); server:advance(100)
        expect(last(server:clientEventsFor(id, 'wasteland:recycler:client:notice')).args[1]).toContain('too far')
        server.players[id].coords = { x = 11.0, y = 10.0, z = 30.0 }
        local can = find(open().items, 'soda_can')
        recycle({ { uid = can.uid, count = 50 } })
        expect(I('GetItemCount', id, 'soda_can')).toBe(4)
        recycle({ { uid = 'a', count = 1 }, { uid = 'b', count = 1 }, { uid = 'c', count = 1 }, { uid = 'd', count = 1 } })
        expect(items().message).toContain('At most 3')
    end)

    it('admins place, move, remove and reset machines; placements are kept and sent to everyone', function()
        local spot = { x = 20.0, y = 10.0, z = 31.5, heading = 45.0, pitch = 5.0, roll = -3.0 }
        server:clientEvent(id, 'wasteland:recycler:server:place', 0, spot); server:advance(100)
        local cfgOf = function() return last(server:clientEventsFor(-1, 'wasteland:recycler:client:config')).args[1] end
        expect(#cfgOf().machines).toBe(1) -- not an admin: nothing changed
        server.aces[id .. '|wasteland.admin'] = true
        server:clientEvent(id, 'wasteland:recycler:server:place', 0, spot); server:advance(100)
        local m = cfgOf().machines
        expect(#m).toBe(2)
        expect(m[2].coords.pitch).toBe(5.0); expect(m[2].coords.roll).toBe(-3.0); expect(m[2].coords.exact).toBe(true)
        spot.z = 30.2; spot.heading = 400.0
        server:clientEvent(id, 'wasteland:recycler:server:place', 1, spot); server:advance(100)
        m = cfgOf().machines
        expect(m[1].coords.z).toBe(30.2); expect(m[1].coords.heading).toBe(40.0); expect(m[1].label).toBe('Test Camp')
        expect(server.kvp['wasteland_recycler']['recycler:layout'] ~= nil).toBe(true)
        server:clientEvent(id, 'wasteland:recycler:server:remove', 2); server:advance(100)
        expect(#cfgOf().machines).toBe(1)
        server:command(id, 'recyclerreset'); server:advance(100)
        expect(cfgOf().machines[1].coords.z).toBe(30.0)
        server.aces[id .. '|wasteland.admin'] = nil
    end)

    it('/recyclerstyle switches every machine to the shredder model and back (kept in the KVP)', function()
        local cfgOf = function() return last(server:clientEventsFor(-1, 'wasteland:recycler:client:config')).args[1] end
        server:command(0, 'recyclerstyle shredder'); server:advance(100)
        expect(cfgOf().models[1]).toBe('wl_recycler_shredder')
        expect(cfgOf().models[2]).toBe('prop_ind_mech_03a')
        server:command(0, 'recyclerstyle machine'); server:advance(100)
        expect(cfgOf().models[1]).toBe('prop_ind_mech_03a')
    end)
end)
