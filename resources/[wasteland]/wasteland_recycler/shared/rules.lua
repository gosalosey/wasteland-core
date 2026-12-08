-- wasteland_recycler :: shared/rules.lua
-- Pure recycling maths (unit-tested; html/recycler.js mirrors it).

RecyclerRules = {}
local R = RecyclerRules

--- Quality of one stack, 0..1: worn tools and weapons give back less, never
--- below minQuality. Items without durability are always 1.
function R.quality(current, max, minQuality)
    current, max = tonumber(current), tonumber(max)
    if not current or not max or max <= 0 then return 1 end
    local q = math.max(0, math.min(1, current / max))
    return math.max(minQuality or 0, q)
end

--- How many of one output `count` items give: per (each), quality q.
function R.amount(per, count, q)
    return math.floor(per * count * (q or 1) + 0.5)
end

--- Seconds a load takes.
function R.seconds(totalItems, perItem, minSeconds, maxSeconds)
    return math.max(minSeconds, math.min(maxSeconds, totalItems * perItem))
end

--- Add the outputs of `count` of an item into totals ({ [name] = n }).
function R.addYield(totals, outputs, count, q)
    for name, per in pairs(outputs or {}) do
        local n = R.amount(per, count, q)
        if n > 0 then totals[name] = (totals[name] or 0) + n end
    end
    return totals
end

return R
