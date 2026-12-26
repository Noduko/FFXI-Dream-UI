--[[
Buff/debuff tracking for TargetBar.

The debuff rules (overwrites, special durations, Dazes, dispel/wipe handling,
movement checks) and the icons in icons/status are adapted from Bars.
Bars: Copyright (c) 2026, Key. All rights reserved. BSD 3-Clause License.
https://github.com/iLVL-Key/FFXI/tree/main/addons/Bars

Redistribution and use in source and binary forms, with or without modification,
are permitted provided that redistributions retain the above copyright notice,
this condition and the following disclaimer (in the documentation and/or other
materials for binary forms). Neither the name of Bars nor the names of its
contributors may be used to endorse or promote derived products without specific
prior written permission. THIS SOFTWARE IS PROVIDED "AS IS" AND ANY EXPRESS OR
IMPLIED WARRANTIES, INCLUDING MERCHANTABILITY AND FITNESS FOR A PARTICULAR
PURPOSE, ARE DISCLAIMED. IN NO EVENT SHALL KEY BE LIABLE FOR ANY DAMAGES
ARISING FROM THE USE OF THIS SOFTWARE.

The client is never told a monster's effects or their durations, so everything
here (except you and your party's effect list) is inferred from action packets.
]]

res = require('resources')

tracked_debuff = {}   -- [mob id][effect id] = entry (holds buffs as well)
party_buffs = {}      -- [party member id] = {effect ids}, from packet 0x076
tracked_debuff_ids = S{2,19,7,28}

local DEBUFFS = S{1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,28,29,30,31,
    128,129,130,131,132,133,134,135,136,137,138,139,140,141,142,144,145,146,147,148,149,
    156,167,168,174,175,186,189,192,193,194,217,223,291,296,346,378,379,380,
    386,387,388,389,390,391,392,393,394,395,396,397,398,399,400,404,430,448,449,450,451,452,
    536,557,558,559,560,561,562,563,564,571,572,609}

local damaging_messages = S{2,252,264,265}
local gain_messages = S{127,141,186,194,203,205,230,236,237,242,243,266,267,268,269,270,271,272,
    277,278,279,280,319,320,375,412,645}
local removal_messages = S{83,123,321,322,341,342,378}
local expire_messages = S{64,204,206,350,531}
local death_messages = S{6,20,113,406,605,646}
local wipe_abilities = S{'Benediction','Depuration','Stygian Sphere','Oppressive Yawp',
    'Raksha Stance','Yaksha Stance','Tabbiyaa Gambit'}
local daze_messages = {[519]=386, [520]=391, [521]=396, [591]=448}
local daze_durations = {60,90,120,120,120}
local roman = {II='ii', III='iii', IV='iv', V='v', VI='vi', VII='vii', VIII='viii'}

local icon_cache = {}
local function icon_path(effect, spell)
    local numeral = spell and res.spells[spell] and res.spells[spell].en:match(' ([IVX]+)$')
    local key = effect..(roman[numeral] and '_'..roman[numeral] or '')
    if icon_cache[key] == nil then
        local path = windower.addon_path..'icons/status/'..key..'.png'
        if not windower.file_exists(path) then
            path = windower.addon_path..'icons/status/'..effect..'.png'
            if not windower.file_exists(path) then path = false end
        end
        icon_cache[key] = path
    end
    return icon_cache[key]
end

local function remove_status(target_id, effect)
    if tracked_debuff[target_id] then tracked_debuff[target_id][effect] = nil end
end

-- false if a stronger spell is already up; removes any weaker ones
local function handle_overwrites(target_id, new_spell)
    local current = tracked_debuff[target_id]
    if not current then return true end
    local new = res.spells[new_spell]
    for effect, entry in pairs(current) do
        local old = entry.spell and res.spells[entry.spell]
        if old then
            for _, v in ipairs(old.overwrites or {}) do
                if v == new_spell then return false end
            end
            for _, v in ipairs(new and new.overwrites or {}) do
                if v == entry.spell then current[effect] = nil end
            end
        end
    end
    return true
end

local function apply_status(target_id, effect, spell, duration)
    if not effect or effect < 1 or effect > 640 then return end
    if spell and not handle_overwrites(target_id, spell) then return end

    if spell then
        if effect == 10 then duration = 3                        -- Stun
        elseif effect == 156 then duration = 13                  -- Flash
        elseif spell == 376 or spell == 463 then duration = 30   -- Foe Lullaby (wrong in res)
        elseif spell == 377 or spell == 471 then duration = 60   -- Horde Lullaby
        end
    end
    if duration == 0 then duration = nil end

    tracked_debuff[target_id] = tracked_debuff[target_id] or {}
    if effect == 21 then remove_status(target_id, 223) end       -- Addle replaces Nocturne

    local mob = windower.ffxi.get_mob_by_id(target_id)
    local now = os.clock()
    tracked_debuff[target_id][effect] = {
        effect = effect, spell = spell, duration = duration, applied = now,
        expires = duration and now + duration,
        pos = mob and {x = mob.x, y = mob.y},
    }
end

-- a monster that acts is not asleep, stunned, petrified or terrorized
local function check_conflicting(ai)
    local current = tracked_debuff[ai.actor_id]
    if not current or not is_npc(ai.actor_id) then return end
    for _, effect in ipairs({2,7,10,19,28}) do
        local entry = current[effect]
        if entry and os.clock() - entry.applied > 1 then current[effect] = nil end
    end
end

function track_status(ai)
    check_conflicting(ai)

    local category = ai.category
    -- only completed actions: weapon skill, spell, item, ability, mob/pet moves, steps
    if not S{3,4,5,6,11,13,14,15}:contains(category) then return end

    local spell = category == 4 and res.spells[ai.param] and ai.param or nil
    local ability = (category == 6 or category == 14) and res.job_abilities[ai.param] or nil
    local used = ability or (category == 11 and res.monster_abilities[ai.param])
    local wipes = used and wipe_abilities:contains(used.en)

    for _, t in ipairs(ai.targets) do
        local a = t.actions[1]
        local msg = a.message

        if wipes and tracked_debuff[t.id] then
            for effect in pairs(tracked_debuff[t.id]) do
                if DEBUFFS:contains(effect) then tracked_debuff[t.id][effect] = nil end
            end
        end

        if removal_messages:contains(msg) then
            remove_status(t.id, a.param)
        elseif a.add_effect_message == 168 then
            remove_status(t.id, a.add_effect_param)
        elseif daze_messages[msg] then
            local base = daze_messages[msg]
            local level = math.max(1, math.min(a.param, 5))
            for i = 0, 4 do remove_status(t.id, base + i) end
            apply_status(t.id, base + level - 1, nil, daze_durations[level])
        elseif spell and damaging_messages:contains(msg) then
            local effect = res.spells[spell].status
            if spell == 23 or spell == 33 then effect = 134 end   -- Dia / Diaga
            apply_status(t.id, effect, spell, res.spells[spell].duration)
        elseif spell and gain_messages:contains(msg) then
            apply_status(t.id, a.param, spell, res.spells[spell].duration)
        elseif gain_messages:contains(msg) then
            local duration = ability and ability.status == a.param and ability.duration or nil
            apply_status(t.id, a.param, nil, duration)
        elseif category == 6 and msg == 100 and ability and ability.status then
            apply_status(t.id, ability.status, nil, ability.duration)
        end
    end
end

function handle_action_message(data)
    local message_id = data:unpack('H', 0x19)
    if not message_id then return end
    message_id = message_id % 0x8000
    local target_id = data:unpack('I', 0x09)
    if death_messages:contains(message_id) then
        tracked_debuff[target_id] = nil
    elseif expire_messages:contains(message_id) then
        remove_status(target_id, data:unpack('I', 0x0D))
    end
end

-- party members' real effect list (no durations are sent)
function handle_party_buffs(data)
    for k = 0, 4 do
        local id = data:unpack('I', k*48 + 5)
        if id and id ~= 0 then
            local list = {}
            for i = 1, 32 do
                local low = data:byte(k*48 + 5 + 16 + i - 1)
                local high = math.floor(data:byte(k*48 + 5 + 8 + math.floor((i-1)/4)) / 4^((i-1)%4)) % 4
                local buff = low + 256*high
                if buff ~= 255 and buff ~= 0 then list[#list+1] = buff end
            end
            party_buffs[id] = list
        end
    end
end

function clean_status()
    local now = os.clock()
    for id, list in pairs(tracked_debuff) do
        local mob = windower.ffxi.get_mob_by_id(id)
        if not mob or mob.hpp == 0 then
            tracked_debuff[id] = nil
        else
            for effect, e in pairs(list) do
                -- keep "??" for a while, since gear can extend durations
                if now - e.applied > (e.duration and e.duration * 2 or 600) then list[effect] = nil end
            end
        end
    end
end

function reset_status()
    tracked_debuff = {}
    party_buffs = {}
end

local function format_time(seconds)
    if seconds >= 3600 then return math.floor(seconds/3600)..'h'
    elseif seconds >= 60 then return math.floor(seconds/60)..'m' end
    return tostring(math.floor(seconds))
end

local function describe(effect, entry, now)
    local debuff = DEBUFFS:contains(effect)
    local item = {effect = effect, debuff = debuff, path = icon_path(effect, entry and entry.spell),
        text = '', color = debuff and {255,255,255} or {160,255,160}}
    if not entry then return item end
    if not entry.expires then
        item.text = '+'..format_time(now - entry.applied)       -- unknown duration: count up
        item.color = {190,190,190}
    else
        local left = entry.expires - now
        if left <= 0 then item.text, item.color = '??', {255,90,90}
        else
            item.text = format_time(left)
            if left <= 10 then item.color = {255,90,90}
            elseif left <= 30 then item.color = {255,220,90} end
        end
    end
    return item
end

-- debuffs first (rightmost), then buffs
function get_status_list(mob)
    local now = os.clock()
    local list, entries = {}, tracked_debuff[mob.id] or {}

    -- movement breaks sleep, petrify, stun and bind
    for _, effect in ipairs({2,7,10,11,19}) do
        local e = entries[effect]
        if e and e.pos and now - e.applied > 1 and
            (math.abs(e.pos.x - mob.x) > 2 or math.abs(e.pos.y - mob.y) > 2) then
            entries[effect] = nil
        end
    end

    local real = nil
    local me = windower.ffxi.get_player()
    if me and mob.id == me.id then real = me.buffs
    elseif party_members[mob.id] then real = party_buffs[mob.id] end

    if real then
        local seen = {}
        for _, effect in pairs(real) do
            if effect ~= 255 and not seen[effect] then
                seen[effect] = true
                list[#list+1] = describe(effect, entries[effect], now)
            end
        end
    else
        for effect, entry in pairs(entries) do
            list[#list+1] = describe(effect, entry, now)
        end
    end

    table.sort(list, function(a, b)
        if a.debuff ~= b.debuff then return a.debuff end
        return a.effect < b.effect
    end)
    return list
end
