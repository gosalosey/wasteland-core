-- Lists every spoken story line: "<npc id>\t<text as shown>" per line.
-- Used by make_voices.py. Run: lua list_lines.lua <path to story.lua>
local story = dofile(arg[1])
local seen = {}
local function out(npc, text)
    if type(text) ~= 'string' or text == '' or text == '...' then return end
    local key = npc .. '\t' .. text
    if seen[key] then return end
    seen[key] = true
    io.write(npc, '\t', (text:gsub('\n', '\n')), '\n')
end
for _, act in ipairs(story.acts or {}) do
    local names = {}
    for id, n in pairs(act.npcs or {}) do
        names[n.name] = id
        for w in n.name:gmatch("%S+") do names[w] = names[w] or id end
        out(id, n.idle)
    end
    for _, step in ipairs(act.steps or {}) do
        local d = step.dialogue
        if d then
            for _, l in ipairs(d.lines or {}) do out(l.who or step.npc, l.text) end
            for _, c in ipairs(d.choices or {}) do
                if c.reply then
                    -- "Hollis: ..." means Hollis says it, otherwise the NPC you talk to
                    local who = c.reply:match('^([^:]+):')
                    out((who and names[who]) or step.npc, c.reply)
                end
            end
        end
    end
end

-- Shop NPCs: greetings when a player opens the shop (arg 2 camps.lua, arg 3 tailor.lua)
if arg[2] then
    for id, shop in pairs(dofile(arg[2]).shops or {}) do
        for _, t in ipairs(shop.greet or {}) do out('shop_' .. id, t) end
    end
end
if arg[3] then
    for _, t in ipairs(dofile(arg[3]).greet or {}) do out('tailor', t) end
end
