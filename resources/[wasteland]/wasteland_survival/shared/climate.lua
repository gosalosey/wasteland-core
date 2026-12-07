-- wasteland_survival :: shared/climate.lua
-- Air temperature and clothing wetness as pure functions (no natives, no
-- state). The server runs them with the world's weather and clock and the
-- player's position; the tests check them exactly. All numbers come from
-- survival.lua `climate` (see the comments there).

WLS = WLS or {}
WLS.Climate = WLS.Climate or {}
local Climate = WLS.Climate

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

--- Day/night offset in degrees: -swing/2 at the coldest hour, +swing/2 at the
--- warmest, a smooth (cosine) curve between them, both ways round the clock.
function Climate.dayOffset(hour, minute, curve)
    local t = (hour or 12) + (minute or 0) / 60
    local cold, warm = curve.coldestHour, curve.warmestHour
    local half = curve.swing / 2
    local rise = (warm - cold) % 24 -- hours from coldest to warmest
    local since = (t - cold) % 24
    local f
    if since <= rise then
        f = since / rise                          -- 0 at coldest -> 1 at warmest
    else
        f = 1 - (since - rise) / (24 - rise)      -- 1 at warmest -> 0 at coldest
    end
    return -half * math.cos(math.pi * f)
end

--- The zone at (x, y): the smallest circle containing the point, else nil.
function Climate.zoneAt(zones, x, y)
    local best
    for _, z in ipairs(zones or {}) do
        local dx, dy = x - z.x, y - z.y
        if dx * dx + dy * dy <= z.radius * z.radius and (not best or z.radius < best.radius) then best = z end
    end
    return best
end

--- Air temperature where the player is.
--- ctx = { weather, hour, minute, x, y, z, sheltered }
--- -> degrees C, info = { zone (label), wind, raining (falling on you), weather }
function Climate.air(c, ctx)
    local w = c.weather[ctx.weather or ''] or c.weather.NEUTRAL or { temp = 20 }
    local zone = Climate.zoneAt(c.zones, ctx.x or 0, ctx.y or 0)
    local base = c.defaultZone or { offset = 0, swing = 1 }
    local offset = zone and zone.offset or base.offset or 0
    local swing = zone and zone.swing or base.swing or 1
    local temp = w.temp + offset + Climate.dayOffset(ctx.hour, ctx.minute, c.dayCurve) * swing
    local alt = c.altitude
    if alt and (ctx.z or 0) > alt.start then temp = temp - ((ctx.z - alt.start) / 100) * alt.perHundredMetres end
    local wind = (w.wind or 0) * (zone and zone.wind or base.wind or 1)
    if alt and (ctx.z or 0) > alt.start then wind = wind + ((ctx.z - alt.start) / 100) * (alt.windPerHundredMetres or 0) end
    local raining = (w.rain or 0) > 0
    if ctx.sheltered then
        wind, raining = 0, false
        temp = clamp(temp, c.shelter.min, c.shelter.max)
    else
        temp = temp - wind * c.windChill
    end
    return clamp(temp, -40, 60), {
        zone = zone and zone.label or base.label, wind = wind, raining = raining, rain = raining and w.rain or 0,
        weather = ctx.weather,
    }
end

--- Clothing wetness 0..100 after `dt` seconds.
--- e = { rain (0..1 falling on you), swimming, sheltered, heat (a fire or heater near), dryWeather }
function Climate.wetness(wet, dt, cfg, e)
    local m = dt / 60
    wet = wet or 0
    if e.swimming then
        wet = wet + cfg.swimPerMinute * m
    elseif (e.rain or 0) > 0 then
        wet = wet + cfg.rainPerMinute * e.rain * m
    else
        local dry = cfg.dryPerMinute
        if e.sheltered then dry = dry + cfg.shelterDryPerMinute end
        if e.heat then dry = dry + cfg.heatDryPerMinute end
        wet = wet - dry * m
    end
    return clamp(wet, 0, 100)
end

--- Which band a body temperature is in: -3..3 (0 = fine).
--- stages = { slightCold, cold, severeCold, slightHeat, heat, severeHeat }
function Climate.band(t, s)
    if t <= s.severeCold then return -3 end
    if t <= s.cold then return -2 end
    if t <= s.slightCold then return -1 end
    if t >= s.severeHeat then return 3 end
    if t >= s.heat then return 2 end
    if t >= s.slightHeat then return 1 end
    return 0
end

return Climate
