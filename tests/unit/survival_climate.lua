-- Air temperature, wetness and effect bands (wasteland_survival/shared/climate.lua)
-- with the shipped config.

local env = setmetatable({}, { __index = _G })
assert(loadfile(RESOURCES .. '/wasteland_survival/shared/model.lua', 't', env))()
assert(loadfile(RESOURCES .. '/wasteland_survival/shared/climate.lua', 't', env))()
local Model, Climate = env.WLS.Model, env.WLS.Climate

local function shippedConfig()
    local f = assert(io.open(RESOURCES .. '/wasteland_config/config/survival.lua', 'rb'))
    local src = f:read('a'); f:close()
    return assert(load(src, '@survival.lua', 't', { math = math }))()
end
local cfg = shippedConfig()
local c = cfg.climate

local DESERT = { x = 1500, y = 3200, z = 40 }
local CITY = { x = -300, y = -900, z = 30 }
local function at(p, extra)
    local ctx = { weather = 'CLEAR', hour = 12, minute = 0, x = p.x, y = p.y, z = p.z }
    for k, v in pairs(extra or {}) do ctx[k] = v end
    return Climate.air(c, ctx)
end

describe('survival climate', function()
    it('day curve: coldest at 05:00, warmest at 15:00, smooth in between', function()
        local curve = c.dayCurve
        expect(math.abs(Climate.dayOffset(5, 0, curve) + curve.swing / 2) < 1e-9).toBe(true)
        expect(math.abs(Climate.dayOffset(15, 0, curve) - curve.swing / 2) < 1e-9).toBe(true)
        expect(Climate.dayOffset(10, 0, curve) > Climate.dayOffset(8, 0, curve)).toBe(true)
        expect(Climate.dayOffset(22, 0, curve) < Climate.dayOffset(18, 0, curve)).toBe(true)
        -- no jump anywhere: a minute never moves it more than a few hundredths of a degree
        for m = 0, 24 * 60 - 1 do
            local a = Climate.dayOffset(math.floor(m / 60), m % 60, curve)
            local b = Climate.dayOffset(math.floor((m + 1) / 60) % 24, (m + 1) % 60, curve)
            expect(math.abs(a - b) < 0.05).toBe(true)
        end
    end)

    it('the smallest zone containing the point wins; outside every zone: none', function()
        expect(Climate.zoneAt(c.zones, DESERT.x, DESERT.y).label).toBe('Desert')
        expect(Climate.zoneAt(c.zones, CITY.x, CITY.y).label).toBe('City')
        expect(Climate.zoneAt(c.zones, 500, 5600).label).toBe('Mountain') -- inside Forest too; smaller wins
        expect(Climate.zoneAt(c.zones, 9000, 9000) == nil).toBe(true)
    end)

    it('desert: hot days, cold nights; the city is milder', function()
        local dayDesert = at(DESERT, { hour = 15 })
        local nightDesert = at(DESERT, { hour = 4 })
        local dayCity = at(CITY, { hour = 15 })
        local nightCity = at(CITY, { hour = 4 })
        expect(dayDesert > dayCity).toBe(true)
        expect(nightDesert < nightCity).toBe(true)
        expect(dayDesert - nightDesert > 15).toBe(true)
    end)

    it('rain and storms are colder and wet you; shelter blocks wind and rain and evens the air', function()
        local clear = at(CITY)
        local rain, info = at(CITY, { weather = 'RAIN' })
        local storm = at(CITY, { weather = 'THUNDER' })
        expect(rain < clear).toBe(true)
        expect(storm < rain).toBe(true)
        expect(info.raining).toBe(true)
        local inside, sheltered = at(CITY, { weather = 'THUNDER', hour = 3, sheltered = true })
        expect(sheltered.raining).toBe(false)
        expect(sheltered.wind).toBe(0)
        expect(inside >= c.shelter.min).toBe(true)
        local hotInside = at(DESERT, { weather = 'EXTRASUNNY', hour = 15, sheltered = true })
        expect(hotInside <= c.shelter.max).toBe(true)
    end)

    it('higher is colder', function()
        local low = at({ x = 9000, y = 9000, z = 100 })
        local high = at({ x = 9000, y = 9000, z = 800 })
        expect(high < low - 5).toBe(true)
    end)

    it('clothes get wet slowly in rain, at once in water, and dry (faster by a fire)', function()
        local w = c.wetness
        local wet = Climate.wetness(0, 60, w, { rain = 1 })
        expect(wet > 0 and wet < 20).toBe(true) -- not soaked in a minute
        expect(Climate.wetness(0, 60, w, { swimming = true })).toBe(100)
        local outside = Climate.wetness(50, 60, w, {})
        local roof = Climate.wetness(50, 60, w, { sheltered = true })
        local fire = Climate.wetness(50, 60, w, { heat = true })
        expect(outside < 50).toBe(true)
        expect(roof < outside).toBe(true)
        expect(fire < roof).toBe(true)
        expect(Climate.wetness(1, 600, w, { heat = true })).toBe(0)
    end)

    it('wet clothes feel colder in proportion; heavy clothes still hurt in the heat, but less', function()
        local dry = Model.targetTemperature(cfg, { ambient = 5, warmth = 6, wetness = 0 })
        local half = Model.targetTemperature(cfg, { ambient = 5, warmth = 6, wetness = 50 })
        local soaked = Model.targetTemperature(cfg, { ambient = 5, warmth = 6, wetness = 100 })
        expect(dry > half and half > soaked).toBe(true)
        expect(Model.targetTemperature(cfg, { ambient = 5, warmth = 6, wet = true })).toBe(soaked) -- old boolean still works
        local light = Model.targetTemperature(cfg, { ambient = 34, warmth = 2 })
        local coat = Model.targetTemperature(cfg, { ambient = 34, warmth = 20 })
        expect(coat > light).toBe(true)
        expect(coat < cfg.temperature.hyperthermia).toBe(true) -- a coat in the desert: hot, not deadly on its own
    end)

    it('balance: a dressed player is fine in the city day and night; the desert afternoon is hot but only harsh sun hurts', function()
        local function target(p, extra, warmth, wet)
            return Model.targetTemperature(cfg, { ambient = at(p, extra), warmth = warmth or 14, wetness = wet or 0 })
        end
        local st = cfg.temperature.stages
        expect(target(CITY, { hour = 12 }) < st.slightHeat).toBe(true)
        expect(target(CITY, { hour = 15 }) < st.slightHeat).toBe(true)
        expect(target(CITY, { hour = 2 }) > st.slightCold).toBe(true)
        expect(target(DESERT, { hour = 15 }) >= st.slightHeat).toBe(true)
        expect(target(DESERT, { hour = 15 }) < cfg.temperature.hyperthermia).toBe(true)
        expect(target(DESERT, { hour = 15, weather = 'EXTRASUNNY' }, 22) >= cfg.temperature.hyperthermia).toBe(true)
        -- a soaked night in a city storm: cold, not deadly
        local storm = target(CITY, { hour = 2, weather = 'THUNDER' }, 14, 100)
        expect(storm < st.slightCold).toBe(true)
        expect(storm > cfg.temperature.hypothermia).toBe(true)
        -- clothes matter at night and in the desert, both ways
        expect(target(CITY, { hour = 2 }, 0) < cfg.temperature.normal - 0.2).toBe(true)
        expect(math.abs(target(DESERT, { hour = 4 }, 14) - cfg.temperature.normal) < 0.05).toBe(true)
        expect(target(DESERT, { hour = 15 }, 0) < target(DESERT, { hour = 15 }, 14)).toBe(true)
        -- rain: dry clothes keep you fine; soaked through on a rainy day you start to shiver
        expect(target(CITY, { hour = 12, weather = 'RAIN' }, 14, 0)).toBe(cfg.temperature.normal)
        expect(target(CITY, { hour = 12, weather = 'RAIN' }, 14, 100) <= st.slightCold).toBe(true)
        expect(target(CITY, { hour = 12, weather = 'RAIN' }, 14, 100) > st.cold).toBe(true)
        -- the desert night undressed is cold
        expect(target(DESERT, { hour = 4 }, 0) <= st.slightCold).toBe(true)
    end)

    it('a campfire warms a cold, wet player back up; its heat is not halved like clothes in the heat', function()
        local cold = Model.targetTemperature(cfg, { ambient = 5, warmth = 14, wetness = 100 })
        local byFire = Model.targetTemperature(cfg, { ambient = 5, warmth = 14, wetness = 100, fire = 16 })
        expect(cold < cfg.temperature.normal).toBe(true)
        expect(byFire > cold + 1).toBe(true)
        local hot = Model.targetTemperature(cfg, { ambient = 34, warmth = 14 })
        local hotFire = Model.targetTemperature(cfg, { ambient = 34, warmth = 14, fire = 16 })
        expect(hotFire > hot + 1).toBe(true) -- standing over a fire in the desert heat is worse
    end)

    it('water cools a hot player a little, never a cold one', function()
        local hot = Model.fresh(cfg); hot.temperature = 38.2; hot.thirst = 20
        Model.consume(hot, cfg.consumables.water_bottle)
        expect(hot.temperature < 38.2).toBe(true)
        local cold = Model.fresh(cfg); cold.temperature = 35.5; cold.thirst = 20
        Model.consume(cold, cfg.consumables.water_bottle)
        expect(cold.temperature).toBe(35.5)
    end)

    it('effect bands', function()
        local st = cfg.temperature.stages
        expect(Climate.band(37.0, st)).toBe(0)
        expect(Climate.band(35.9, st)).toBe(-1)
        expect(Climate.band(34.9, st)).toBe(-2)
        expect(Climate.band(34.4, st)).toBe(-3)
        expect(Climate.band(37.6, st)).toBe(1)
        expect(Climate.band(38.2, st)).toBe(2)
        expect(Climate.band(38.9, st)).toBe(3)
    end)
end)
