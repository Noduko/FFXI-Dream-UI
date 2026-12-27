--[[
    TimersPlus - buff, recast, target debuff and party buff timers, for Windower 4.
    Copyright (c) 2026, Draylo. All rights reserved.

    Redistribution and use in source and binary forms, with or without modification, are permitted
    provided that the copyright notice, this list of conditions and the following disclaimer are kept.
    THIS SOFTWARE IS PROVIDED "AS IS" AND WITHOUT ANY WARRANTY.

    A Lua replacement for Windower's Timers plugin, made to be set up the way you like:
      * five kinds of timers: Buffs and Debuffs (on you), Party (what you cast on others: songs, rolls, Haste,
        Refresh, Indi/Geo...), Target (debuffs on your target, yours and others') and Recasts
        (spells and job abilities)
      * each kind goes in the main panel, in a box of its own, or nowhere - and each box can be
        dragged and resized on its own
      * //tmr setup opens the settings window; everything in it is a click
      * drag anything any time; Ctrl + mouse wheel over it resizes it; double right-click a timer to hide it
      * 31 colour themes (the same set as the other addons; //adm theme switches them together)
      * 17 skins (//tmr skin): the old Timers plugin's look, bars with no background, cards, icons only and more;
        each works with every colour theme, and an own box can have its own
      * bars under the names, behind the rows, or none; icons from the game's own files
      * learns real durations: when a song or debuff wears off, its time is remembered for next time
      * //tmr dur <name> <seconds> sets a duration yourself (for your gear's song or roll bonus)
      * takes the Timers plugin's commands (timers create / timers delete) so GearSwap timers still work
      * settings are kept per character (data/<name>.lua); each game window acts only for itself
      * //tmr demo shows made-up timers and names, for testing and screenshots
]]
_addon.name = 'TimersPlus'
_addon.version = '1.9.0'
_addon.author = 'Draylo'
_addon.commands = {'timersplus', 'tmr'}

require('luau')
local images = require('images')
local texts = require('texts')
local res = require('resources')
require('updatecheck')                          -- says when a newer version is out (//tmr updates off: don't)
-- small helper (libs/_TimersMenu.dll): which spell the game's magic menu cursor is on
local HOVER
do
    package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
    for _, n in ipairs({'_TimersMenu3', '_TimersMenu2', '_TimersMenu'}) do     -- newest first (the game keeps a loaded one locked)
        local ok, m = pcall(require, n)
        if ok and type(m) == 'table' then HOVER = m; break end
    end
end
-- (1.8.3) the spell, ability and weapon skill under the cursor are read from fixed places in the game, which a game update can
-- move: paused when the game's version changes, until //tmr menuhover ok (gamebuild.lua)
local BUILD = {mod = require('gamebuild'), old = false}
function BUILD.path(name) return windower.addon_path .. 'data/gamebuild_' .. name .. '.txt' end

local PATH = windower.addon_path
local DATA = PATH .. 'data/'
local ICON_DIR = PATH .. 'icons/'
local XIV_ICONS = PATH .. '../XivParty/assets/buffIcons/'

local function msg(s) windower.add_to_chat(207, '[TimersPlus] ' .. s) end

local GROUPS = {'buffs', 'debuffs', 'party', 'target', 'recasts', 'sleep', 'others', 'menu'}
local TITLE = {buffs = 'Buffs', debuffs = 'Debuffs', party = 'Party', target = 'Target', recasts = 'Recasts',
    sleep = 'Sleeping', others = 'Others', menu = 'Menu'}
local LONG = {buffs = 'Buffs on you', debuffs = 'Debuffs on you', party = 'Party buffs', target = 'Target debuffs',
    recasts = 'Recasts', sleep = 'Sleeping mobs', others = 'Other characters', menu = 'Menu recasts'}
local GREEN = {110, 235, 120}
-- buffs that are mostly noise: hidden while "Hide clutter" is on (lower case; a name starting with one counts)
local CLUTTER = {'ensphere',        -- (1.6.3: Atma left out: TimersPlus names each one now)
    'signet', 'sanction', 'sigil', 'ionis', 'voidwatcher', 'reive mark', 'battlefield',
    'level restriction', 'allied tags', 'visitant', 'mounted', 'besieged', 'campaign', 'elvorseal', 'confrontation',
    'level sync', 'enchantment', 'abyssea', 'vorseal', 'reive', 'geas fete', 'moogle amplifier', 'costume', 'auto-regen',
    'auto-refresh', 'commitment', 'dedication', 'emporox', 'rapture', 'trust', 'pennant', 'retaliation', 'kupofried'}
-- your own effects that count as debuffs (everything else on you is a buff)
local DEBUFF = {}
for id = 1, 31 do DEBUFF[id] = true end
for id = 128, 149 do DEBUFF[id] = true end
for id = 557, 567 do DEBUFF[id] = true end
for _, id in ipairs({156, 167, 168, 174, 175, 177, 186, 189, 192, 193, 194, 223, 259, 404, 540, 572}) do DEBUFF[id] = true end
local GOLD, WHITE, GREY, ORANGE, RED = {255, 215, 120}, {235, 235, 235}, {150, 150, 155}, {255, 170, 60}, {255, 80, 80}

----------------------------------------------------------------------------- themes (the shared 31)
local themes = {
    classic    = {bg = {0, 0, 0, 72}, border = false, cells = false, btn = {38, 48, 78}, btn_on = {50, 130, 210}},
    slate      = {bg = {16, 18, 24, 190}, border = {150, 160, 180, 255, 2}, cells = {255, 255, 255, 18}, btn = {44, 48, 60}, btn_on = {96, 112, 150}},
    vanadiel   = {bg = {10, 20, 60, 200}, border = {170, 190, 255, 255, 2}, cells = {120, 150, 255, 30}, btn = {30, 44, 100}, btn_on = {80, 110, 230}},
    azure      = {bg = {4, 22, 40, 200}, border = {60, 180, 230, 255, 2}, cells = {90, 200, 255, 26}, btn = {18, 52, 80}, btn_on = {40, 150, 210}},
    gold       = {bg = {20, 14, 4, 200}, border = {220, 180, 90, 255, 2}, cells = {255, 210, 120, 24}, btn = {70, 52, 20}, btn_on = {190, 140, 50}},
    crimson    = {bg = {30, 6, 8, 200}, border = {200, 70, 70, 255, 2}, cells = {255, 120, 120, 24}, btn = {80, 24, 28}, btn_on = {190, 60, 60}},
    glass      = {bg = {255, 255, 255, 28}, border = {255, 255, 255, 120, 1}, cells = false, btn = {60, 62, 72}, btn_on = {90, 130, 190}},
    sandoria   = {bg = {40, 8, 12, 205}, border = {200, 200, 215, 255, 2}, cells = {255, 120, 120, 24}, btn = {90, 24, 30}, btn_on = {180, 50, 60}},
    bastok     = {bg = {18, 26, 36, 205}, border = {80, 150, 230, 255, 2}, cells = {120, 170, 240, 24}, btn = {40, 60, 84}, btn_on = {60, 130, 210}},
    windurst   = {bg = {8, 28, 14, 205}, border = {220, 190, 80, 255, 2}, cells = {140, 220, 120, 24}, btn = {28, 70, 36}, btn_on = {70, 150, 60}},
    jeuno      = {bg = {30, 12, 34, 205}, border = {225, 185, 90, 255, 2}, cells = {230, 180, 255, 24}, btn = {70, 34, 78}, btn_on = {160, 90, 170}},
    ahturhgan  = {bg = {4, 32, 34, 205}, border = {215, 180, 110, 255, 2}, cells = {100, 220, 210, 24}, btn = {16, 76, 78}, btn_on = {40, 160, 150}},
    adoulin    = {bg = {34, 40, 44, 200}, border = {225, 240, 225, 255, 2}, cells = {140, 220, 160, 24}, btn = {58, 74, 70}, btn_on = {70, 160, 110}},
    ffwindow   = {bg = {8, 16, 96, 215}, border = {225, 230, 240, 255, 2}, cells = {120, 140, 255, 28}, btn = {28, 44, 150}, btn_on = {70, 100, 220}},
    promathia  = {bg = {8, 6, 12, 215}, border = {190, 170, 230, 255, 2}, cells = {190, 170, 230, 20}, btn = {36, 28, 48}, btn_on = {110, 90, 150}},
    abyssea    = {bg = {24, 6, 30, 210}, border = {220, 60, 200, 255, 2}, cells = {220, 90, 220, 24}, btn = {64, 20, 74}, btn_on = {170, 50, 160}},
    dynamis    = {bg = {16, 2, 4, 215}, border = {170, 20, 30, 255, 2}, cells = {200, 40, 50, 24}, btn = {60, 10, 14}, btn_on = {150, 25, 35}},
    moghouse   = {bg = {40, 26, 16, 210}, border = {235, 220, 180, 255, 2}, cells = {240, 210, 160, 22}, btn = {84, 58, 36}, btn_on = {170, 120, 70}},
    crystal    = {bg = {170, 220, 235, 60}, border = {235, 250, 255, 200, 1}, cells = {255, 255, 255, 30}, btn = {60, 110, 130}, btn_on = {110, 190, 220}},
    fire       = {bg = {36, 8, 4, 205}, border = {240, 90, 40, 255, 2}, cells = {255, 120, 80, 24}, btn = {90, 26, 12}, btn_on = {210, 70, 30}},
    ice        = {bg = {10, 26, 40, 200}, border = {170, 230, 255, 255, 2}, cells = {190, 235, 255, 26}, btn = {40, 80, 104}, btn_on = {110, 190, 235}},
    wind       = {bg = {6, 30, 16, 200}, border = {90, 220, 120, 255, 2}, cells = {120, 240, 150, 24}, btn = {24, 80, 44}, btn_on = {60, 180, 90}},
    earth      = {bg = {34, 24, 6, 205}, border = {220, 160, 50, 255, 2}, cells = {240, 190, 90, 24}, btn = {84, 60, 18}, btn_on = {190, 130, 40}},
    lightning  = {bg = {24, 8, 40, 205}, border = {190, 120, 255, 255, 2}, cells = {200, 150, 255, 24}, btn = {60, 30, 100}, btn_on = {140, 80, 230}},
    water      = {bg = {4, 12, 40, 205}, border = {50, 120, 240, 255, 2}, cells = {90, 150, 255, 24}, btn = {16, 40, 100}, btn_on = {40, 100, 220}},
    light      = {bg = {40, 36, 24, 190}, border = {255, 245, 200, 255, 2}, cells = {255, 250, 220, 26}, btn = {96, 88, 60}, btn_on = {220, 200, 120}},
    dark       = {bg = {8, 4, 14, 220}, border = {120, 70, 170, 255, 2}, cells = {140, 90, 190, 20}, btn = {34, 20, 50}, btn_on = {100, 60, 150}},
    moogle     = {bg = {40, 34, 40, 200}, border = {230, 50, 70, 255, 2}, cells = {255, 170, 200, 26}, btn = {120, 70, 96}, btn_on = {225, 110, 150}},
    chocobo    = {bg = {44, 36, 6, 205}, border = {250, 210, 60, 255, 2}, cells = {255, 225, 110, 24}, btn = {110, 90, 20}, btn_on = {220, 180, 40}},
    mythril    = {bg = {28, 32, 38, 200}, border = {200, 210, 225, 255, 2}, cells = {220, 230, 245, 22}, btn = {70, 78, 92}, btn_on = {140, 155, 180}},
    tonberry   = {bg = {14, 30, 20, 205}, border = {255, 150, 40, 255, 2}, cells = {120, 200, 140, 24}, btn = {36, 76, 48}, btn_on = {230, 130, 40}},
}
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok', 'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse', 'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo', 'mythril', 'tonberry'}

----------------------------------------------------------------------------- settings (one file per character)
local defaults = {
    x = 600, y = 300,               -- the main panel (top left; bottom left when growing up)
    size = 18,                      -- row height in pixels; everything else scales with it
    width = 210,                    -- panel width at size 18
    font = 'Arial',
    theme = 'slate',
    skin = 'panel',                 -- the shape of it all (B.SKINS); the colours are the theme's
    bg = {16, 18, 24, 190},
    border = {150, 160, 180, 255, 2},   -- false = no border
    cells = {255, 255, 255, 18},        -- the empty part of a bar
    btn = {44, 48, 60}, btn_on = {96, 112, 150},
    bars = 'under',                 -- under | full | none
    bar_colors = 'group',           -- group (each kind its own colour) | theme (the border colour) | time (green, orange, red by the time left)
    colors = {buffs = {90, 200, 110}, debuffs = {200, 90, 210}, sleep = {150, 170, 255}, others = {175, 175, 185}, menu = {80, 150, 240}, party = {230, 180, 70}, target = {220, 90, 90}, recasts = {80, 150, 240}},
    icons = true,
    headers = true,
    decimals = true,                -- tenths of a second under 10s
    warn = 10,                      -- seconds left when a timer turns orange (red under 3)
    blink = true,                   -- its bar blinks then
    grow = 'down',                  -- down, up, right, left, downright, downleft, upright, upleft: which way new timers go
    wrap = 0,                       -- timers per column (down, up) or per line (right, left) before a new one starts; 0 = all
    step = 20,                      -- diagonal: how far each timer moves over
    order = 'buffs,debuffs,party,target,recasts,sleep,others,menu',
    groups = {
        buffs   = {where = 'panel', max = 14, sort = 'time', x = 820, y = 300, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = ''},
        debuffs = {where = 'panel', max = 8,  sort = 'time', x = 820, y = 420, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = ''},
        party   = {where = 'panel', max = 10, sort = 'time', x = 820, y = 500, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = ''},
        target  = {where = 'panel', max = 8,  sort = 'time', x = 820, y = 650, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = ''},
        recasts = {where = 'panel', max = 10, sort = 'time', x = 820, y = 800, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = ''},
        sleep   = {where = 'hide',  max = 8,  sort = 'time', x = 600, y = 650, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = ''},
        others  = {where = 'panel', max = 10, sort = 'time', x = 600, y = 800, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = ''},
        menu    = {where = 'own',   max = 8,  sort = 'time', x = 1000, y = 300, size = 18, theme = '', skin = '', wrap = 0, step = 20, grow = 'up'},   -- only while a game menu is open
    },
    untimed = false,                -- buffs that have no timer (Signet, Reraise from gear...)
    recast_min = 2,                 -- recasts shorter than this are left out
    target_mine = false,            -- target debuffs: only the ones you cast
    mob_ids = true,                 -- (1.7.0) a mob's ID beside its name, as InfoBarPlus shows it: Locus Wivre (1A3)
    dim_party = false,              -- grey your party's debuffs too (other players' are always grey)
    learn = true,                   -- remember how long things really lasted
    sources = true,                 -- show where a buff came from: Blink (Occultation), Colure Active (Indi-Fury)
    bundle = true,                  -- songs kept together in the list, and rolls together
    hidden = {},                    -- name (lower case) -> true   (blacklist: everything shows except these)
    list_mode = 'black',            -- black | white (whitelist: only the names in "only" show)
    only = {},                      -- name (lower case) -> true   (the whitelist)
    dur = {},                       -- name (lower case) -> seconds, set by you
    learned = {},                   -- name (lower case) -> seconds, learned (the middle of its recent times)
    selfdur = {},                   -- (1.8.1) name (lower case) -> seconds: how long your own cast of it lasted on you (what the game said)
    lhist = {},                     -- name, or name@monster, (lower case) -> its last 8 real times
    win = {x = -1, y = -1, scale = 1, sm = {}},   -- the settings window; sm: how big its background's characters are on this screen
    opacity = 100,                  -- everything (%)
    bg_opacity = 100,               -- the background, on top of that (%)
    recast_icons = 'menu',          -- menu | status (recasts: the icon from the game's magic / ability menus, or of the status it gives)
    debuff_icons = 'xivparty',      -- xivparty | same (debuffs use XivParty's icons, or the same set as buffs)
    hover_details = true,           -- point at a timer: a box with its full name, effects and how the number was worked out
    two_lines = true,               -- buff values (Phalanx -61, Refresh 10/t, March 22.3%...) on a line of their own
    effects = true,                 -- say what a debuff does: Sluggish Daze 3 (Def. Down), Water Bomb (Silence)
    clutter = true,                 -- hide noise buffs (Atma, Ensphere, Signet...)
    sub_lines = 3,                  -- (1.6.4) a timer's second line (an Atma's effects...) may wrap onto this many lines before it's cut (1-3)
    sleep_alert = true,             -- chat line when a mob you slept wakes early
    immunity = true,                -- remember "no effect" per mob type and show it
    immune = {},                    -- mob name -> status name -> true
    want = {},                      -- job -> buff name (lower case) -> true: shown as missing when it's not on
    want_battle = false,            -- missing buffs only while engaged
    ready = {},                     -- recast name (lower case) -> true: a READY line when it comes back
    ready_chat = false,             -- and a chat line
    share = {},                     -- timer name (lower case) -> true: sent to your other characters
    show_others = true,             -- show what the other characters share
    menu_hover = true,              -- menu box: the spell under the magic menu cursor, with its MP cost and recast / READY
    menu_only_keys = false,         -- menu recasts: only for menus opened with Ctrl+M / Ctrl+J / Ctrl+W / Ctrl+B (off: any menu)
    click_open = false,             -- a click on a panel opens the settings window (off: //tmr setup does)
    locked = false,
    visible = true,
    hide_on_zone = true,
    hide_on_cutscene = true,
    hide_in_windows = true,         -- (1.9.0) hidden while a game window is open over the screen: items, equipment, search, trade, the AH...
    border_off = false,             -- (1.9.0) no border round the boxes, whatever the theme (a theme no longer brings it back)
    retire_plugin = true,           -- unload the Timers plugin, which draws the same things
    icon_set = 'auto',              -- auto | xipivot | xivparty | game
    learn_ver = 2,
    sleep_off = true,
    synced = 0,
}
local DICTS = {sm = true, lhist = true, only = true, hidden = true, dur = true, learned = true, immune = true, want = true, ready = true, share = true}

local st, me = nil, nil
local U = {}
function U.copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = type(v) == 'table' and U.copy(v) or v end
    return o
end
function U.overlay(base, over)
    for k, v in pairs(over) do
        if DICTS[k] and type(v) == 'table' then base[k] = U.copy(v)
        elseif type(v) == 'table' and type(base[k]) == 'table' then U.overlay(base[k], v)
        elseif type(v) == type(base[k]) or (base[k] == false and type(v) == 'table') or (type(base[k]) == 'table' and v == false) then
            base[k] = v
        end
    end
    return base
end
function U.ser(v, ind)
    if type(v) == 'table' then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == 'number'
        end)
        local out = {'{\n'}
        for _, k in ipairs(keys) do
            local kk = type(k) == 'number' and ('[' .. k .. ']') or
                (k:match('^[%a_][%w_]*$') and k or ('[' .. ('%q'):format(k) .. ']'))
            out[#out + 1] = ind .. '    ' .. kk .. ' = ' .. U.ser(v[k], ind .. '    ') .. ',\n'
        end
        out[#out + 1] = ind .. '}'
        return table.concat(out)
    elseif type(v) == 'string' then
        return ('%q'):format(v)
    end
    return tostring(v)
end
function U.clamp(v, a, b) return math.max(a, math.min(b, v)) end
function U.lighter(c) return {U.round(c[1] + (255 - c[1]) * 0.45), U.round(c[2] + (255 - c[2]) * 0.45), U.round(c[3] + (255 - c[3]) * 0.45)} end
function U.round(v) return math.floor(v + 0.5) end
function U.nice(s)              -- 'paralysis' -> 'Paralysis'
    s = tostring(s or '?')
    return (s:gsub('^%l', string.upper))
end
function U.fmt(left)
    if not left then return '' end
    if left < 0 then left = 0 end
    if left >= 3600 then
        return ('%d:%02d:%02d'):format(math.floor(left / 3600), math.floor(left % 3600 / 60), math.floor(left % 60))
    elseif left >= 60 then
        return ('%d:%02d'):format(math.floor(left / 60), math.floor(left % 60))
    elseif left < 10 and st.decimals then
        return ('%.1f'):format(math.floor(left * 10) / 10)
    end
    return tostring(math.floor(left))
end

local S = {}
local B = {boxes = {}}            -- the boxes on screen (further down)
-- (1.9.0) a box can have its own Whitelist / Hidden list instead of the main ones: false = it uses the main lists
for _, g in ipairs(GROUPS) do defaults.groups[g].own_list = false end
function S.save()
    if not st or not me then return end
    local file, tmp = DATA .. me .. '.lua', DATA .. me .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write('return ' .. U.ser(st, '') .. '\n')
    f:close()
    os.remove(file)
    os.rename(tmp, file)
end
S.save_at = nil
function S.later() S.save_at = os.clock() + 3 end        -- learned times: saved a moment later, in one go
function S.sanitize()
    local seen, list = {}, {}
    for g in (st.order or ''):gmatch('[%a]+') do
        if TITLE[g] and not seen[g] then seen[g] = true; list[#list + 1] = g end
    end
    for _, g in ipairs(GROUPS) do if not seen[g] then list[#list + 1] = g end end
    st.order = table.concat(list, ',')
    for _, g in ipairs(GROUPS) do
        local c = st.groups[g]
        if c.where ~= 'panel' and c.where ~= 'own' and c.where ~= 'hide' then c.where = 'panel' end
        if c.sort ~= 'time' and c.sort ~= 'name' and c.sort ~= 'order' then c.sort = 'time' end
        c.max = U.clamp(math.floor(c.max), 1, 40)
        if type(c.own_list) == 'table' then
            local o = c.own_list
            if o.mode ~= 'white' then o.mode = 'black' end
            if type(o.only) ~= 'table' then o.only = {} end
            if type(o.hidden) ~= 'table' then o.hidden = {} end
        else c.own_list = false end
        if not st.colors[g] then st.colors[g] = U.copy(defaults.colors[g]) end
        c.size = U.clamp(math.floor(c.size), 10, 48)
        if type(c.theme) ~= 'string' or (c.theme ~= '' and not themes[c.theme]) then c.theme = '' end
        if c.skin ~= '' and not B.SKINS[c.skin] then c.skin = '' end
        if not B.WAY[c.grow] then c.grow = '' end
        c.wrap, c.step = U.clamp(math.floor(c.wrap), 0, 20), U.clamp(math.floor(c.step), 0, 300)
    end
    if st.bars ~= 'under' and st.bars ~= 'full' and st.bars ~= 'none' then st.bars = 'under' end
    if st.bar_colors ~= 'group' and st.bar_colors ~= 'theme' and st.bar_colors ~= 'time' then st.bar_colors = 'group' end
    if not B.SKINS[st.skin] then st.skin = 'panel' end
    if not B.WAY[st.grow] then st.grow = 'down' end
    st.wrap, st.step = U.clamp(math.floor(st.wrap), 0, 20), U.clamp(math.floor(st.step), 0, 300)
    st.size = U.clamp(math.floor(st.size), 10, 48)
    st.width = U.clamp(math.floor(st.width), 120, 500)
    st.win.scale = U.clamp(st.win.scale, 0.6, 2)
    st.opacity = U.clamp(math.floor(st.opacity), 10, 100)
    st.bg_opacity = U.clamp(math.floor(st.bg_opacity), 0, 100)
    if st.list_mode ~= 'white' then st.list_mode = 'black' end
    if type(st.only) ~= 'table' then st.only = {} end
    if st.recast_icons ~= 'menu' and st.recast_icons ~= 'status' then st.recast_icons = 'menu' end
    if st.debuff_icons ~= 'xivparty' and st.debuff_icons ~= 'same' then st.debuff_icons = 'xivparty' end
end
function S.order()
    local t = {}
    for g in st.order:gmatch('[%a]+') do t[#t + 1] = g end
    return t
end
function S.read(path)
    local fn = loadfile(path)
    if not fn then return nil end
    local ok, t = pcall(fn)
    return ok and type(t) == 'table' and t or nil
end
function S.load()
    st = U.copy(defaults)
    local t = S.read(DATA .. me .. '.lua')
    if t then U.overlay(st, t) end
    if t and t.groups and t.groups.menu and t.groups.menu.grow == nil then st.groups.menu.grow = 'up'; st.groups.menu.grow_fix = true end
    if t and not t.sleep_off then st.groups.sleep.where = 'hide' end         -- 1.1.0 had it on: off until you turn it on
    st.sleep_off = true
    if t and (t.learn_ver or 0) < 2 then st.learned = {}; st.learn_ver = 2; S.save() end   -- older versions could learn too-short times
    S.sanitize()
end
function S.apply_theme(name)
    local t = themes[name]
    if not t then return false end
    st.theme = name
    st.bg = U.copy(t.bg)
    st.border = t.border and U.copy(t.border) or false
    st.cells = t.cells and U.copy(t.cells) or false
    st.btn, st.btn_on = U.copy(t.btn), U.copy(t.btn_on)
    return true
end
function S.step_theme(dir)
    local at = 1
    for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
    return theme_names[(at - 1 + dir) % #theme_names + 1]
end
-- //tmr sync: this character's setup copied to the others. Each character keeps its own file;
-- data/_sync.lua only says whose file to copy, and is written by the window the command was typed in.
local SYNC_PATH = DATA .. '_sync.lua'
function S.adopt(from, stamp)
    if not st or not me or from == me or (st.synced or 0) >= stamp then return false end
    local t = S.read(DATA .. from .. '.lua')
    if not t then return false end
    local keep_learned, keep_naked, keep_base, keep_hist, keep_self = st.learned, st.naked_skill3, st.skill_base, st.lhist, st.selfdur
    st = U.overlay(U.copy(defaults), t)
    st.learned, st.lhist, st.selfdur = keep_learned, keep_hist, keep_self or {}  -- what this character learned stays its own
    st.naked_skill3, st.skill_base = keep_naked, keep_base   -- and its own magic skills (they differ per character)
    S.sanitize()
    st.synced = stamp
    S.save()
    return true
end
function S.adopt_pending()
    local s = S.read(SYNC_PATH)
    if s and type(s.from) == 'string' and type(s.t) == 'number' then return S.adopt(s.from, s.t) end
    return false
end

-- how long something lasts: yours first, then what was learned, then the game's resources
-- Learned times: each real duration seen (the game saying it wore off) is kept, the last 8 per spell and
-- the last 8 per spell on each kind of monster. A timer uses the middle one of those (so one resist or
-- one odd time doesn't throw it): for that monster once it's been seen twice there, else for the spell.
local function middle(list)
    local t = {}
    for i, v in ipairs(list) do t[i] = v end
    table.sort(t)
    local n = #t
    if n == 0 then return nil end
    if n % 2 == 1 then return t[(n + 1) / 2] end
    return U.round((t[n / 2] + t[n / 2 + 1]) / 2)
end
local function dur_of(name, fallback, mob)
    local k = (name or ''):lower()
    if st.dur[k] then return st.dur[k] end                          -- one you set yourself wins
    local h = mob and st.lhist[k .. '@' .. mob:lower()]
    local l = h and #h >= 2 and middle(h) or st.learned[k]
    if l and fallback and l < fallback * 0.5 then l = nil end      -- a learned time far short of the spell's: not trusted
    return l or fallback
end
local function remember(key, v)
    local h = st.lhist[key]
    if not h then
        h = {}
        st.lhist[key] = h
    end
    h[#h + 1] = v
    while #h > 8 do table.remove(h, 1) end
    return h
end
local function learn(name, start, now, expected, mob)
    if not st.learn or not name or not start then return end
    local d = now - start
    if d < 2 or d > 3 * 3600 then return end   -- (short ones count too: a stun is a few seconds)
    -- ended early (a sleep broken by damage, a dispel, overwritten): not a real duration, don't learn it
    if expected and d < expected * 0.5 then return end   -- far shorter than expected: it ended early, not learned
    local k = name:lower()
    local v = U.round(d)
    st.learned[k] = middle(remember(k, v))
    if mob and mob ~= '' then remember(k .. '@' .. mob:lower(), v) end
    S.later()
end
TMR_PICKING = false              -- whitelist mode with the settings window open: everything shows, greyed if not listed
-- a name on a list: exactly, or through a * wildcard (as the Timers plugin's filters use: "*Spikes", "Sneak*")
local WILD = {}
function on_list(tbl, k)
    if tbl[k] then return true end
    for key in pairs(tbl) do
        if key:find('*', 1, true) then
            local pat = WILD[key]
            if not pat then
                pat = '^' .. key:gsub('[%^%$%(%)%%%.%[%]%+%-%?]', '%%%0'):gsub('%*', '.*') .. '$'
                WILD[key] = pat
            end
            if k:find(pat) then return true end
        end
    end
    return false
end
-- (1.9.0) the lists a box goes by: its own if it has them, otherwise the main ones. 4th value: they're its own
local function list_of(g)
    local o = g and st.groups[g] and st.groups[g].own_list
    if type(o) == 'table' then return o.mode, o.only, o.hidden, true end
    return st.list_mode, st.only, st.hidden, false
end
-- whitelist with the settings window open: everything shows, greyed if it's not listed
local function picking(g)
    local mode, _, _, own = list_of(g)
    if own then return mode == 'white' and TMR_WINDOW_OPEN == true end
    return TMR_PICKING
end
local function hidden(name, g)
    local k = (name or ''):lower()
    local mode, only, hid = list_of(g)
    if mode == 'white' then return not (picking(g) or on_list(only, k)) end
    if on_list(hid, k) then return true end
    if st.clutter then
        for _, c in ipairs(CLUTTER) do if k:sub(1, #c) == c then return true end end
    end
    return false
end

----------------------------------------------------------------------------- icons (pulled from the game's files once)
local R = {queue = {}, queued = {}, have = {}, miss = {}}
local XIP_DATS = PATH .. '../XIPivot/data/DATs/'
-- Where icons come from (st.icon_set): auto = an XIPivot pack with its own status icons (ROM/119/57.DAT,
-- e.g. your "Icons" pack) if there is one, else XivParty's icons, else the game's own.
-- (1.7.3) a status icon file whose pictures are all see-through (BuffBar's HideStatus pack, or one copied into the
-- game folder) has nothing to show: such a file is skipped. A few icons are looked at (their alpha bytes).
function R.blank(path)
    local f = io.open(path, 'rb')
    if not f then return true end
    local blank = true
    for _, n in ipairs({1, 10, 40, 100}) do
        if f:seek('set', n * 0x1800 + 0x2BD) then
            local px = f:read(4096) or ''
            for i = 4, #px, 4 do if px:byte(i) ~= 0 then blank = false; break end end
        end
        if not blank then break end
    end
    f:close()
    return blank
end
function R.pick()
    R.have, R.miss, R.queue, R.queued = {}, {}, {}, {}
    R.xip, R.xiv_ok = nil, windower.dir_exists(XIV_ICONS)
    local want = st and st.icon_set or 'auto'
    if want == 'auto' or want == 'xipivot' then
        local packs = windower.dir_exists(XIP_DATS) and (windower.get_dir(XIP_DATS) or {}) or {}
        table.sort(packs, function(x, y)                    -- a pack called "Icons" first
            local ix, iy = x:lower():find('icon') ~= nil, y:lower():find('icon') ~= nil
            if ix ~= iy then return ix end
            return x < y
        end)
        for _, n in ipairs(packs) do
            local dat = XIP_DATS .. n .. '/ROM/119/57.DAT'
            if windower.file_exists(dat) and not R.blank(dat) then R.xip = XIP_DATS .. n; R.xip_name = n; break end
        end
    end
    R.mode = (R.xip and 'xipivot') or ((want == 'auto' or want == 'xivparty') and R.xiv_ok and 'xivparty') or 'game'
    -- the game's own file hidden (see-through, e.g. for BuffBar): XivParty's pictures if there are any
    if R.mode == 'game' and R.xiv_ok and R.blank(windower.ffxi_path .. '/ROM/119/57.DAT') then R.mode = 'xivparty' end
    R.dir = ICON_DIR .. (R.mode == 'xipivot' and ('xip_' .. R.xip_name:gsub('[^%w]', '') .. '/') or '')
    R.set_path = false
end
R.have_x = {}
function R.buff_icon(id, debuff)
    if not id or id <= 0 or id >= 0x400 then return nil end
    -- debuffs: XivParty's icon first (clearer Def. Down, Eva. Down... than some packs)
    if debuff and st and st.debuff_icons == 'xivparty' then
        local h = R.have_x[id]
        if h == nil then
            local xiv = XIV_ICONS .. id .. '.png'
            h = (windower.dir_exists(XIV_ICONS) and windower.file_exists(xiv)) and xiv or false
            R.have_x[id] = h
        end
        if h then return h end
    end
    if R.have[id] then return R.have[id] end
    if not R.mode then R.pick() end
    if R.mode == 'xivparty' then
        local xiv = XIV_ICONS .. id .. '.png'
        if windower.file_exists(xiv) then R.have[id] = xiv; return xiv end
    end
    local now = os.clock()
    if R.miss[id] and now - R.miss[id] < 3 then return nil end
    local p = R.dir .. id .. '.bmp'
    if windower.file_exists(p) then R.have[id] = p; return p end
    R.miss[id] = now
    if not R.queued[id] then R.queued[id] = true; R.queue[#R.queue + 1] = id end
    return nil
end
function R.extract_next()
    local id = table.remove(R.queue, 1)
    if not id then return false end
    R.miss[id] = nil
    if R.extractor == nil then
        local ok, m = pcall(require, 'icon_extractor')
        R.extractor = ok and m or false
    end
    if not R.extractor then return false end
    if not R.set_path then                              -- read from the XIPivot pack, or the game
        R.set_path = true
        pcall(R.extractor.ffxi_path, R.mode == 'xipivot' and R.xip or nil)
    end
    if not windower.dir_exists(ICON_DIR) then windower.create_dir(ICON_DIR) end
    if not windower.dir_exists(R.dir) then windower.create_dir(R.dir) end
    local p = R.dir .. id .. '.bmp'
    if windower.file_exists(p) then return true end
    local tmp = p .. '.' .. (me or 'x') .. '.tmp'      -- each game window writes its own file, then moves it into place
    local ok = pcall(R.extractor.buff_by_id, id, tmp)
    if ok and windower.file_exists(tmp) then
        if windower.file_exists(p) then os.remove(tmp) else os.rename(tmp, p) end
    else
        os.remove(tmp)
    end
    return true
end
-- recasts: the icon the game's own magic / ability menus use (menu_icons.lua), found by name.
-- Returns the picture and whether it's a generic one (all blue magic shares a snake, all songs a note...).
R.menu_have = {}
function R.menu_icon(name)
    local h = R.menu_have[name]
    if h == nil then
        h = false
        if R.menu == nil then
            local ok, m = pcall(require, 'menu_icons')
            R.menu = ok and m or false
        end
        if R.menu then
            local n = name:gsub(' %(%d+ MP%)$', '')
            local x = res.spells:with('en', n) or res.job_abilities:with('en', n)
            if not x and n:find('^%a+: ') then              -- "Kozuki: Benediction" (the demo's names)
                n = n:gsub('^%a+: ', '')
                x = res.spells:with('en', n) or res.job_abilities:with('en', n)
            end
            if not x then                                   -- shared recasts that aren't an ability themselves
                local r = res.ability_recasts:with('en', n)
                for id, ja in pairs(res.job_abilities) do
                    if r and r.id ~= 0 and ja.recast_id == r.id and ja.icon_id and (not x or id < x.id) then x = ja end
                end
            end
            local ok, p = pcall(R.menu.of, x)
            if ok and p then h = {p, R.menu.generic(x)} end
        end
        R.menu_have[name] = h
    end
    if h then return h[1], h[2] end
end
-- the picture for a row: recasts use the menu icon, but a generic one gives way to the status icon if there is one
function R.row_icon(e, g)
    if st.recast_icons == 'menu' and (g == 'recasts' or g == 'menu' or (g == 'others' and not e.icon)) then
        local p, generic = R.menu_icon(e.base or e.name or '')
        if p and not generic then return p end
        return e.icon and R.buff_icon(e.icon, e.debuff) or p
    end
    return e.icon and R.buff_icon(e.icon, e.debuff)
end
-- the status an ability gives, by recast
R.rec_icon = nil
function R.recast_status(recast_id)
    if not R.rec_icon then
        R.rec_icon = {}
        for _, ja in pairs(res.job_abilities) do
            if ja.recast_id and ja.status and ja.status > 0 and not R.rec_icon[ja.recast_id] then R.rec_icon[ja.recast_id] = ja.status end
        end
    end
    return R.rec_icon[recast_id]
end

----------------------------------------------------------------------------- what's being timed
local D = {
    me_id = nil,
    buffs = {},         -- your buffs, in the game's order: {id, end_c, total, aura}
    refresh = {},       -- buff id -> when its timer was topped up (to spot bubble effects)
    src = {},           -- buff id -> what gave it to you (Occultation for Blink, Indi-Fury for Colure Active...)
    custom = {},        -- timers made with //tmr create (or the plugin's "timers create"): name -> {end_c, total, up, start}
    recasts = {},       -- {key, name, end_c, total, icon}
    rec_seen = {},      -- key -> {end_c, total}
    mobs = {},          -- mob id -> status id -> {spell, name, start, end_c, total, mine}
    party = {},         -- key -> {base, name, status, start, end_c, total, targets = {id = true}, n, self_status, pet}
    last_roll = nil,
    mob_names = {},     -- mob id -> name (for the sleep list)
    woke = {},          -- mob id -> {name, until}: just woke up early
    ready_show = {},    -- recast name -> until when READY shows
    reset_show = {},    -- recast name -> {till, icon}: reset early (Random Deal...), blinks RESET
    raw_prev = {},      -- recasts above 0 last time (for ready alerts)
    others = {},        -- character -> {t, list} from your other windows
    zoning = false, cutscene = false,
    demo = false, demo_t0 = 0,
}

-- (1.7.0) a mob's name with its ID (the last three hex digits, as InfoBarPlus shows it), if that's on
function D.with_id(name, id)
    if st.mob_ids == false or not id then return name end
    return ('%s (%03X)'):format(name, id % 0x1000)
end
local function mob_name(id)
    local m = windower.ffxi.get_mob_by_id(id)
    return m and m.name or '?'
end
local function u16(data, o) local a, b = data:byte(o + 1, o + 2); return (a or 0) + (b or 0) * 256 end
local function u32(data, o)
    local a, b, c, d = data:byte(o + 1, o + 4)
    return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end

D.self_cast = {}                                 -- (1.8.1) status -> {name, t}: your own spell that just landed on you
-- the game's buff timers (packet 0x063, part 9): your buffs and when each one ends, in server time
function D.take_buffs(data)
    if not data or #data < 0xC8 or u16(data, 0x04) ~= 9 then return end
    local now_c, now_t = os.clock(), os.time()
    local old = {}
    local occ = {}
    for _, b in ipairs(D.buffs) do
        occ[b.id] = (occ[b.id] or 0) + 1
        old[b.id .. '#' .. occ[b.id]] = b
    end
    occ = {}
    local list = {}
    for i = 0, 31 do
        local id = u16(data, 0x08 + i * 2)
        if id ~= 0 and id ~= 255 and id ~= 0xFFFF then
            local raw = u32(data, 0x48 + i * 4)
            local wrap = 4294967296 / 60
            local t = raw / 60 + 572662306 + 1009810800
            while t < now_t - wrap / 2 do t = t + wrap end
            while t > now_t + wrap / 2 do t = t - wrap end
            local left = t - now_t
            local end_c = (left > 0 and left <= 6 * 3600) and (now_c + left) or nil
            occ[id] = (occ[id] or 0) + 1
            local o = old[id .. '#' .. occ[id]]
            local total = end_c and (end_c - now_c) or nil
            local aura = o and o.aura or false
            if o and o.end_c and end_c and math.abs(o.end_c - end_c) < 1.5 then
                total = o.total                                     -- the same buff, not refreshed
            elseif o and o.end_c and end_c and end_c > o.end_c + 1.5 and total <= 120 then
                -- refreshed: a Geo/Indi bubble (or an aura) keeps topping up a short timer while
                -- you stand in it. Refreshed twice within half a minute = an aura: shown with no countdown.
                local r = D.refresh[id] or {}
                r[#r + 1] = now_c
                while r[1] and now_c - r[1] > 30 do table.remove(r, 1) end
                D.refresh[id] = r
                if #r >= 2 then aura = true end
            end
            list[#list + 1] = {id = id, end_c = end_c, total = total, aura = aura}
            local sc = D.self_cast[id]                      -- (1.8.1) your own cast of it, just landed on you: its real length
            if sc and end_c and now_c - sc.t < 6 then
                local d = U.round(end_c - sc.t)
                if d >= 10 and d <= 3 * 3600 then st.selfdur[sc.name:lower()] = d; S.later() end
                D.self_cast[id] = nil
            end
        end
    end
    for id, sc in pairs(D.self_cast) do if now_c - sc.t > 6 then D.self_cast[id] = nil end end
    D.buffs = list
    local have = {}
    for _, b in ipairs(list) do have[b.id] = true end
    for id in pairs(D.refresh) do if not have[id] then D.refresh[id] = nil end end
    local now = os.clock()
    for id, s in pairs(D.src) do if not have[id] and now - s.t > 3 then D.src[id] = nil end end
end
-- between packets: buffs the game no longer lists are dropped, new ones are added (without a timer)
function D.check_buffs()
    local p = windower.ffxi.get_player()
    if not p or not p.buffs then return end
    local have = {}
    for _, id in ipairs(p.buffs) do if id and id ~= 255 then have[id] = (have[id] or 0) + 1 end end
    local list, used = {}, {}
    for _, b in ipairs(D.buffs) do
        used[b.id] = (used[b.id] or 0) + 1
        if used[b.id] <= (have[b.id] or 0) then list[#list + 1] = b end
    end
    for id, n in pairs(have) do
        for _ = (used[id] or 0) + 1, n do list[#list + 1] = {id = id} end
    end
    D.buffs = list
    local now = os.clock()
    D.mount_check(have, now)
    for id, s in pairs(D.src) do if not have[id] and now - s.t > 3 then D.src[id] = nil end end
    for id, l in pairs(D.songs) do                          -- keep only as many as are still on
        local n = have[id] or 0
        while #l > n and now - l[#l].t > 3 do table.remove(l, 1) end
        if #l == 0 then D.songs[id] = nil end
    end
    -- a roll you're in ends when its effect goes; a luopan when it's gone
    for k, e in pairs(D.party) do
        if e.self_status and now - e.start > 4 and not have[e.self_status] then D.party[k] = nil
        elseif e.pet and now - e.start > 5 and not windower.ffxi.get_mob_by_target('pet') then D.party[k] = nil end
    end
end
-- songs: two Marches are both "March" to the game. Each song that lands on you is remembered with when it
-- landed; the oldest one is paired with the March that ends first, and so on.
D.songs = {}                                   -- status -> list of {name, t}, oldest first
function D.song_landed(status, name)
    local l = D.songs[status] or {}
    for i = #l, 1, -1 do if l[i].name == name then table.remove(l, i) end end     -- recast: it's the newest again
    l[#l + 1] = {name = name, t = os.clock()}
    while #l > 4 do table.remove(l, 1) end
    D.songs[status] = l
end
function D.song_names()                        -- buff index in D.buffs -> the song's own name
    local out, by = {}, {}
    for i, b in ipairs(D.buffs) do
        if D.songs[b.id] then by[b.id] = by[b.id] or {}; table.insert(by[b.id], i) end
    end
    for id, idx in pairs(by) do
        table.sort(idx, function(x, y)
            local ex, ey = D.buffs[x].end_c or math.huge, D.buffs[y].end_c or math.huge
            if ex ~= ey then return ex < ey end
            return x < y
        end)
        local src = D.songs[id]
        local first = math.max(1, #src - #idx + 1)          -- the newest sources, as many as there are songs
        for k, i in ipairs(idx) do
            local s = src[first + k - 1]
            if s then out[i] = s.name end
        end
    end
    return out
end
function D.has_buff(id)
    for _, b in ipairs(D.buffs) do if b.id == id then return true end end
    return false
end

-- SP abilities: the game's recast list only says "SP Ability" (recast 0) and "SP Ability II" (recast 254);
-- which one it is depends on your main job
local SP = {
    WAR = {'Mighty Strikes', 'Brazen Rush'}, MNK = {'Hundred Fists', 'Inner Strength'}, WHM = {'Benediction', 'Asylum'},
    BLM = {'Manafont', 'Subtle Sorcery'}, RDM = {'Chainspell', 'Stymie'}, THF = {'Perfect Dodge', 'Larceny'},
    PLD = {'Invincible', 'Intervene'}, DRK = {'Blood Weapon', 'Soul Enslavement'}, BST = {'Familiar', 'Unleash'},
    BRD = {'Soul Voice', 'Clarion Call'}, RNG = {'Eagle Eye Shot', 'Overkill'}, SAM = {'Meikyo Shisui', 'Yaegasumi'},
    NIN = {'Mijin Gakure', 'Mikage'}, DRG = {'Spirit Surge', 'Fly High'}, SMN = {'Astral Flow', 'Astral Conduit'},
    BLU = {'Azure Lore', 'Unbridled Wisdom'}, COR = {'Wild Card', 'Cutting Cards'}, PUP = {'Overdrive', 'Heady Artifice'},
    DNC = {'Trance', 'Grand Pas'}, SCH = {'Tabula Rasa', 'Caper Emissarius'}, GEO = {'Bolster', 'Widened Compass'},
    RUN = {'Elemental Sforzo', 'Odyllic Subterfuge'},
}
local function ability_recast_name(id)
    if id == 0 or id == 254 then
        local p = windower.ffxi.get_player()
        local names = p and SP[p.main_job or '']
        if names then return names[id == 0 and 1 or 2] end
    end
    local r = res.ability_recasts[id]
    return r and (r.en or r.english) or ('Ability ' .. id)
end
local function ability_icon(name)
    local ja = res.job_abilities:with('en', name)
    return ja and ja.status
end
-- recasts: read a few times a second; the time left in between is counted down here
-- (1.8.1) Stratagems (bg-wiki): the game's recast is the time until every charge is back. Charges and the time
-- for each by Scholar level (main job, or sub job's own level): 10+ 1 x 4:00, 30+ 2 x 2:00, 50+ 3 x 1:20, 70+ 4 x 1:00,
-- 90+ 5 x 0:48, and 0:33 with the 550 job points gift. So: charges used = the recast / one charge's time (rounded
-- up), and the next one is back when what's left over runs out.
function D.strat(v)
    local p = windower.ffxi.get_player()
    if not p then return nil end
    local lv = p.main_job == 'SCH' and p.main_job_level or (p.sub_job == 'SCH' and p.sub_job_level) or nil
    if not lv or lv < 10 then return nil end
    local most, unit = 1, 240
    if lv >= 90 then most, unit = 5, 48 elseif lv >= 70 then most, unit = 4, 60 elseif lv >= 50 then most, unit = 3, 80 elseif lv >= 30 then most, unit = 2, 120 end
    if p.main_job == 'SCH' and lv >= 99 then
        local j = p.job_points and p.job_points.sch
        if j and (j.jp_spent or 0) >= 550 then unit = 33 end
    end
    if v > most * unit + 2 then unit = v / most end  -- (longer than the table allows: whatever it is, spread over the charges)
    local used = math.min(most, math.max(1, math.ceil(v / unit - 0.02)))
    local left = v - (used - 1) * unit
    return {name = ('Stratagems: %d Used, %d Left'):format(used, most - used), left = left, unit = unit}
end
function D.poll_recasts()
    local now = os.clock()
    local list, seen = {}, {}
    local sr = windower.ffxi.get_spell_recasts() or {}
    for id, v in pairs(sr) do
        if v and v > 0 then
            local left = v / 60
            local sp = res.spells[id]
            if sp and left >= st.recast_min then
                local key = 's' .. id
                seen[key] = true
                list[#list + 1] = {key = key, name = sp.en, left = left, icon = sp.status, mp = sp.mp_cost}
            end
        end
    end
    local ar = windower.ffxi.get_ability_recasts() or {}
    for id, v in pairs(ar) do
        if v and v > 0 and v >= st.recast_min then
            local key = 'a' .. id
            seen[key] = true
            local name = ability_recast_name(id)
            local icon = (id == 0 or id == 254) and ability_icon(name) or R.recast_status(id)
            local sg = id == 231 and D.strat(v)            -- (1.8.1) Stratagems: charges used, and the time to the next one
            if sg then list[#list + 1] = {key = key, name = sg.name, left = sg.left, icon = icon, unit = sg.unit}
            else list[#list + 1] = {key = key, name = name, left = v, icon = icon} end
        end
    end
    for _, e in ipairs(list) do
        local o = D.rec_seen[e.key]
        e.end_c = now + e.left
        if o and math.abs(o.end_c - e.end_c) < 1.5 then
            e.end_c = o.end_c; e.total = o.total               -- keep the smooth count, not the rounded one
        else
            e.total = (o and e.end_c < o.end_c and o.total) or e.left
        end
        if e.unit then e.total = e.unit end            -- (a stratagem: its bar runs over one charge)
        D.rec_seen[e.key] = {end_c = e.end_c, total = e.total, name = e.name, icon = e.icon}
    end
    for k, o in pairs(D.rec_seen) do
        if not seen[k] then
            -- gone well before its time: reset (Random Deal, or anything else that resets recasts)
            if o.end_c - now > math.max(3, st.recast_min + 1.5) and not D.demo then
                D.reset_show[o.name] = {till = now + 5, icon = o.icon}
            end
            D.rec_seen[k] = nil
        end
    end
    D.recasts = list
    -- READY: a watched recast that was counting down and now isn't
    local raw = {}
    for id, v in pairs(sr) do if v and v > 0 and res.spells[id] then raw[res.spells[id].en] = true end end
    for id, v in pairs(ar) do if v and v > 0 and (res.ability_recasts[id] or id == 0 or id == 254) then raw[ability_recast_name(id)] = true end end
    for name in pairs(D.raw_prev) do
        if not raw[name] and st.ready[name:lower()] then
            D.ready_show[name] = now + 4
            if st.ready_chat then msg(name .. ' is ready.') end
        end
    end
    D.raw_prev = raw
end

-- target debuffs: from what lands (anyone's), until it wears off, the mob dies or its time is up
-- Blue magic: the game data has no durations for most of it, so these are rough base times (seconds)
-- for the debuffs it lands; anything not listed gets 60s. As with everything else, once one wears off
-- the real time is learned and used from then on, and //tmr dur <spell> <seconds> sets it yourself.
-- checked against BG Wiki, Dec 2026 (where it gives a range, the low end): Dream Flower 90-120, Yawn 70-90,
-- Sheep Song 40-60, Soporific 90, Lowing 40-60, Tenebral Crush 180 (90 on NMs), Sweeping Gouge 90 (up to 135
-- with TP), Tourbillion 60-120, Benthic Typhoon 60, Frightful Roar 180, Filamented Hold 90, Embalming Earth 180,
-- Barbed Crescent 120, Entomb ~60, Silent Storm ~300, Cruel Joke 60, Mortal Ray 63, Venom Shell 45, Sudden
-- Lunge 7+. Pages with no time given keep the old one, and the real time is learned.
local BLU_DUR = {
    ['Sheep Song'] = 60, ['Yawn'] = 90, ['Dream Flower'] = 90, ['Soporific'] = 90, ['Pinecone Bomb'] = 10,
    ['Frightful Roar'] = 180, ['Filamented Hold'] = 90, ['Cimicine Discharge'] = 90, ['Embalming Earth'] = 180,
    ['Sound Blast'] = 30, ['Lowing'] = 60, ['Mortal Ray'] = 63, ['Cruel Joke'] = 60, ['Infrasonics'] = 60,
    ['Light of Penance'] = 30, ['Silent Storm'] = 300, ['Chaotic Eye'] = 180, ['Auroral Drape'] = 60,
    ['Sandspray'] = 90, ['Tourbillion'] = 60, ['Barbed Crescent'] = 120, ['Benthic Typhoon'] = 60,
    ['Tenebral Crush'] = 180, ['Paralyzing Triad'] = 30, ['Venom Shell'] = 45, ['Mysterious Light'] = 30,
    ['Stinking Gas'] = 60, ['Bad Breath'] = 60, ['Sweeping Gouge'] = 90, ['Corrosive Ooze'] = 60,
    ['Awful Eye'] = 60, ['Demoralizing Roar'] = 30, ['Feather Storm'] = 30, ['Searing Tempest'] = 30,
    ['Cold Wave'] = 30, ['Subduction'] = 30, ['Polar Roar'] = 30, ['Delta Thrust'] = 40, ['Blistering Roar'] = 60,
    ['Absolute Terror'] = 10, ['Jettatura'] = 5, ['Actinic Burst'] = 12, ['Blinding Fulgor'] = 12,
    ['Scouring Spate'] = 30, ['Entomb'] = 60, ['Grand Slam'] = 5, ['Dark Orb'] = 60, ['Saurian Slide'] = 30,
    ['Palling Salvo'] = 60, ['Osmosis'] = 60, ['Atra. Libations'] = 60, ['Disseverment'] = 180,
    ['Frenetic Rip'] = 5, ['Mind Blast'] = 30, ['Head Butt'] = 5, ['Sudden Lunge'] = 7, ['Thunderbolt'] = 5, ['Tail Slap'] = 5, ['Whirl of Rage'] = 5, ['Frypan'] = 5,
    ['Spiral Spin'] = 60, ['Silent Storm'] = 60,
    ['Blitzstrahl'] = 5, ['Anvil Lightning'] = 5, ['Feather Tickle'] = 60, ['Regurgitation'] = 30,
    ['Smite of Rage'] = 30, ['Queasyshroom'] = 90, ['Ice Break'] = 30, ['Cursed Sphere'] = 30,
    -- added effects of damage spells (BG Wiki minimums where it gives one, else 30s)
    ['Water Bomb'] = 30, ['Blastbomb'] = 30, ['Magnetite Cloud'] = 30, ['Gates of Hades'] = 30,
    ['Spectral Floe'] = 10, ['Embalming Earth'] = 180, ['Frost Breath'] = 30, ['Hecatomb Wave'] = 30,
    ['Thermal Pulse'] = 30, ['Radiant Breath'] = 30, ['Poison Breath'] = 30, ['Acrid Stream'] = 120,
    ['Tem. Upheaval'] = 30, ['Bilgestorm'] = 30, ['Sub-zero Smash'] = 180,
    -- physical spells (BG Wiki minimums; "varies with TP" ones: 30s)
    ['Seedspray'] = 90, ['Terror Touch'] = 60, ['Battle Dance'] = 30, ['Wild Oats'] = 30, ['Sprout Smack'] = 30,
}
-- weapon skills, job abilities, steps, pet and trust moves that debuff: rough base times (seconds);
-- anything not listed gets 60s, and the real time is learned once one wears off
local ABIL_DUR = {
    ['Armor Break'] = 180, ['Shield Break'] = 180, ['Weapon Break'] = 180, ['Full Break'] = 180,
    ['Shell Crusher'] = 180, ['Tachi: Kasha'] = 60, ['Tachi: Gekko'] = 60, ['Tachi: Ageha'] = 180,
    ['Tachi: Hobaku'] = 5, ['Smash Axe'] = 5, ['Brainshaker'] = 5, ['Shoulder Tackle'] = 5, ['Leg Sweep'] = 5,
    ['Infernal Scythe'] = 180, ['Guillotine'] = 60, ['Blade: Yu'] = 90, ['Flaming Arrow'] = 60,
    ['Angon'] = 90, ['Tomahawk'] = 90, ['Weapon Bash'] = 5, ['Shield Bash'] = 5, ['Violent Flourish'] = 5,
    ['Gambit'] = 96, ['Rayke'] = 47, ['Bully'] = 30, ['Feint'] = 60, ['Swordplay'] = 60,
    ['Lethargic Daze'] = 60, ['Sluggish Daze'] = 60, ['Weakened Daze'] = 60, ['Bewildered Daze'] = 60,
}
-- messages that say a debuff landed: 236/237/268/271 (single), 242/267/270/272/277/278 (the other mobs
-- of an AoE: "<mob> is asleep" is 267), 127/141 (abilities)
local DEBUFF_MSG = {[127] = true, [141] = true, [236] = true, [237] = true, [242] = true, [267] = true,
    [268] = true, [270] = true, [271] = true, [272] = true, [277] = true, [278] = true, [243] = true}   -- (243: a monster's move "receives the effect of")
-- added-effect messages that are damage, drains or skillchains, not a debuff
local function not_debuff_msg(m)
    return m == nil or m == 0 or m == 163 or m == 229 or m == 152 or m == 161 or m == 162
        or (m >= 288 and m <= 302) or (m >= 385 and m <= 399) or (m >= 767 and m <= 770)
end
for id = 386, 400 do DEBUFF[id] = true end            -- Lethargic / Sluggish / Weakened Daze 1-5
for id = 448, 452 do DEBUFF[id] = true end            -- Bewildered Daze 1-5
DEBUFF[217] = true                                     -- Threnody
local DAZE = {[519] = 386, [520] = 391, [521] = 396, [591] = 448}   -- step message -> its daze, level 1
local function daze_family(status)
    for _, base in pairs(DAZE) do if status >= base and status <= base + 4 then return base end end
end
-- what a debuff does, when its name doesn't say it
local EFFECT = {[134] = '', [135] = '', [194] = 'Slow', [217] = 'Elem. Resist Down',
    [192] = 'DoT', [21] = 'Cast Time Up', [186] = '', [128] = 'DoT, INT Down', [129] = 'DoT, AGI Down',
    [130] = 'DoT, VIT Down', [131] = 'DoT, DEX Down', [132] = 'DoT, MND Down', [133] = 'DoT, STR Down',
    [156] = 'Acc. Down', [31] = 'TP/MP Down', [28] = 'Can\'t Act', [12] = 'Movement Down', [168] = 'TP Gain Down',
    [23] = 'DoT', [223] = 'M.Eva. Down'}
for i = 0, 4 do
    EFFECT[386 + i] = 'Eva. Down'; EFFECT[391 + i] = 'Def. Down'; EFFECT[396 + i] = 'M.Eva. Down'; EFFECT[448 + i] = 'Crit. Rate Up'
end
local ABBR = {{'Magic Def%. Down', 'M.Def. Down'}, {'Magic Evasion Down', 'M.Eva. Down'}, {'Magic Acc%. Down', 'M.Acc. Down'},
    {'Magic Atk%. Down', 'M.Atk. Down'}, {'Defense Down', 'Def. Down'}, {'Attack Down', 'Att. Down'},
    {'Evasion Down', 'Eva. Down'}, {'Accuracy Down', 'Acc. Down'}, {'Critical Hit', 'Crit.'}}
-- "Water Bomb" -> "Water Bomb (Silence)"; nothing added when the name already says it (Paralyze II / Paralysis)
local function with_effect(name, status)
    if not st.effects or not status or name:find('%(') then return name end
    local eff = EFFECT[status]
    if eff == '' then return name end                -- Dia, Bio, helices: well known, the name says enough
    if not eff then
        local r = res.buffs[status]
        local sn = r and U.nice(r.en or r.english)
        if not sn or name:lower():sub(1, 4) == sn:lower():sub(1, 4) then return name end
        eff = sn
        for _, ab in ipairs(ABBR) do eff = eff:gsub(ab[1], ab[2]) end
    end
    return name .. ' (' .. eff .. ')'
end

-- one debuff on a mob. src: {id = spell id or nil, base = name for durations/learning, fallback = seconds,
-- overwrites = {spell ids it replaces}}
function D.put_debuff(target, status, src, actor_kind)
    local m = D.mobs[target]
    if not m then m = {}; D.mobs[target] = m end
    if src.id then
        for eff, e in pairs(m) do                 -- a stronger one already on stops this one; a weaker one is replaced
            local stronger = e.spell and res.spells[e.spell] and res.spells[e.spell].overwrites or {}
            for _, v in ipairs(stronger) do if v == src.id then return end end
            for _, v in ipairs(src.overwrites or {}) do if e.spell == v then m[eff] = nil end end
        end
    end
    local now = os.clock()
    local mobn = D.mob_names[target] or mob_name(target)
    -- Stun gets weaker each time it lands on the same monster: its times are learned by how many have landed
    -- (1st, 2nd, 3rd, 4th or later; counting starts again after a minute without one). A later one with nothing
    -- learned yet starts from three quarters of the one before.
    local key = src.base
    if status == 10 and src.base then
        D.stun_n = D.stun_n or {}
        local sn = D.stun_n[target]
        if not sn or now - sn.t > 60 then sn = {n = 0} end
        sn.n, sn.t = sn.n + 1, now
        D.stun_n[target] = sn
        local n = math.min(sn.n, 4)
        local fb = src.fallback
        for i = 1, n do
            local k_i = i == 1 and src.base or (src.base .. ' #' .. i)
            fb = dur_of(k_i, i == 1 and src.fallback or fb * 0.75, mobn)
        end
        key = n == 1 and src.base or (src.base .. ' #' .. n)
        src.fallback = fb
    end
    local d = (key ~= src.base) and src.fallback or dur_of(src.base, src.fallback, mobn)
    if src.family then                            -- a daze: the next step adds 30s (to 2 minutes) and replaces the level
        local old = nil
        for eff, e in pairs(m) do if e.family == src.family then old = e; m[eff] = nil end end
        if old and old.end_c then
            local end_c = math.min(old.end_c + 30, now + 120)
            d = end_c - now
            src.start = old.start
        else
            d = 60
        end
    end
    if D.immune_has and st.immunity then D.immune_drop(target, status) end      -- it landed: not immune after all
    local name = src.name or src.base
    m[status] = {spell = src.id, family = src.family, name = name, label = name, base = key, status = status,
        start = src.start or now, end_c = d and (now + d) or nil, total = d, mine = actor_kind == 'me',
        party = actor_kind == 'party'}
    D.mob_names[target] = D.mob_names[target] or mob_name(target)
end
-- damage blue magic whose added effect the game doesn't report: the debuff it usually gives, assumed
-- when the damage lands (an approximation: a resisted effect still shows until its time is up)
local BLU_ADD = {
    ['Water Bomb'] = 6, ['Regurgitation'] = 11, ['Ice Break'] = 11, ['Blastbomb'] = 11, ['Mysterious Light'] = 12,
    ['Magnetite Cloud'] = 12, ['Subduction'] = 12, ['Corrosive Ooze'] = 147, ['Searing Tempest'] = 128,
    ['Gates of Hades'] = 128, ['Blinding Fulgor'] = 156, ['Tenebral Crush'] = 149, ['Benthic Typhoon'] = 149,
    ['Entomb'] = 7, ['Spectral Floe'] = 28, ['Embalming Earth'] = 13, ['Frost Breath'] = 4, ['Mind Blast'] = 4,
    ['Hecatomb Wave'] = 5, ['Thermal Pulse'] = 5, ['Radiant Breath'] = 13, ['Poison Breath'] = 3,
    ['Acrid Stream'] = 167, ['Cold Wave'] = 129, ['Cursed Sphere'] = 3, ['Feather Storm'] = 3,
    ['Disseverment'] = 3, ['Scouring Spate'] = 146, ['Sweeping Gouge'] = 149, ['Saurian Slide'] = 11,
    ['Polar Roar'] = 4, ['Tem. Upheaval'] = 148, ['Barbed Crescent'] = 146, ['Tourbillion'] = 149,
    ['Paralyzing Triad'] = 4, ['Delta Thrust'] = 31, ['Grand Slam'] = 10, ['Head Butt'] = 10,
    ['Sudden Lunge'] = 10, ['Anvil Lightning'] = 10, ['Thunderbolt'] = 10, ['Blitzstrahl'] = 10,
    ['Smite of Rage'] = 149, ['Frenetic Rip'] = 10,
    ['Bilgestorm'] = 147, ['Heavy Strike'] = 10, ['Sub-zero Smash'] = 4,
    ['Seedspray'] = 149, ['Terror Touch'] = 147, ['Battle Dance'] = 137, ['Wild Oats'] = 138, ['Sprout Smack'] = 13,
    ['Pinecone Bomb'] = 2, ['Queasyshroom'] = 3,
    -- stuns and others that were missing (Dec 16)
    ['Tail Slap'] = 10, ['Whirl of Rage'] = 10, ['Frypan'] = 10, ['Spiral Spin'] = 146,
    ['Silent Storm'] = 6,
}
DEBUFF[10] = true
-- enfeebling blue magic whose status the game data doesn't give (for "no effect" = immune)
local BLU_EN = {['Dream Flower'] = 2, ['Yawn'] = 2, ['Sheep Song'] = 2, ['Soporific'] = 2, ['Frightful Roar'] = 149,
    ['Filamented Hold'] = 13, ['Cimicine Discharge'] = 13, ['Silent Storm'] = 6, ['Chaotic Eye'] = 6, ['Sound Blast'] = 140,
    ['Lowing'] = 31, ['Infrasonics'] = 148, ['Awful Eye'] = 136, ['Jettatura'] = 28, ['Absolute Terror'] = 28,
    ['Sandspray'] = 5, ['Mortal Ray'] = 15, ['Cruel Joke'] = 15, ['Auroral Drape'] = 6, ['Venom Shell'] = 3,
    ['Stinking Gas'] = 138, ['Demoralizing Roar'] = 147}
-- immunity memory: "no effect" on a mob that didn't already have it = that mob type is immune
D.immune_has = true
function D.no_effect(tid, sp)
    if not st.immunity then return end
    local status = sp.status or BLU_ADD[sp.en] or BLU_EN[sp.en]
    if not status or not DEBUFF[status] then return end
    local mb = D.mobs[tid]
    if mb and mb[status] then return end                       -- it already had it: not immunity
    if mb then for _, e in pairs(mb) do if e.family and daze_family(status) == e.family then return end end end
    local r = res.buffs[status]
    local sn = r and U.nice(r.en or r.english)
    local name = mob_name(tid)
    if not sn or name == '?' then return end
    st.immune[name] = st.immune[name] or {}
    if not st.immune[name][sn] then st.immune[name][sn] = true; S.later() end
end
function D.immune_drop(tid, status)
    local name = D.mob_names[tid] or mob_name(tid)
    local r = res.buffs[status]
    local sn = r and U.nice(r.en or r.english)
    if sn and st.immune[name] and st.immune[name][sn] then
        st.immune[name][sn] = nil
        if not next(st.immune[name]) then st.immune[name] = nil end
        S.later()
    end
end
function D.add_debuff(target, sp, actor_kind, status)
    status = status or sp.status
    local fallback = sp.duration
    if sp.type == 'BlueMagic' then fallback = BLU_DUR[sp.en] or sp.duration or 60 end
    local base, info = sp.en, nil
    -- yours: what your gear and abilities do to its time. Saboteur or Troubadour are learned apart ("Slow II +Saboteur"),
    -- since they change the time so much that one learned time can't cover both
    if actor_kind == 'me' and D.dur_bonus and fallback then
        local ok, f, tag, why = pcall(D.dur_bonus, sp, fallback)
        if ok and f then fallback, info = f, why; if tag then base = sp.en .. ' +' .. tag end end
    end
    D.put_debuff(target, status, {id = sp.id, base = base, name = sp.en, fallback = fallback or 60, overwrites = sp.overwrites, info = info}, actor_kind)
end

-- who did it: 'me' (you or your pet), 'party' (your party or alliance: your other characters, trusts, their
-- pets), 'ally' (any other player), or nil (a mob)
local PARTY_KEYS = {'p1', 'p2', 'p3', 'p4', 'p5', 'a10', 'a11', 'a12', 'a13', 'a14', 'a15', 'a20', 'a21', 'a22', 'a23', 'a24', 'a25'}
function D.friendly(id)
    if id == D.me_id then return 'me' end
    local m = windower.ffxi.get_mob_by_id(id)
    local mine = windower.ffxi.get_mob_by_target('me')
    if m and mine and mine.pet_index and mine.pet_index ~= 0 and m.index == mine.pet_index then return 'me' end
    local party = windower.ffxi.get_party()
    if party then
        for _, k in ipairs(PARTY_KEYS) do
            local pm = party[k]
            if pm and pm.mob then
                if pm.mob.id == id then return 'party' end
                if m and pm.mob.pet_index and pm.mob.pet_index ~= 0 and pm.mob.pet_index == m.index then return 'party' end
            end
        end
    end
    if m and (m.in_party or m.in_alliance) then return 'party' end
    if id < 0x01000000 then return 'ally' end
    if not m then return nil end
    if m.spawn_type == 14 then return 'party' end            -- a trust
    return nil
end
function D.is_enemy(id)
    if not id or id < 0x01000000 then return false end
    return D.friendly(id) == nil
end
-- the debuff an action landed, if any: from the message itself or from an added effect
-- loose (spells, blue magic): any status the game names; strict (abilities, weapon skills, pets):
-- only known debuffs, since their numbers can mean other things
local function landed(a, own_status, loose)
    local ok = function(p) return p and p > 0 and p < 1024 and (DEBUFF[p] or p == own_status or (loose and res.buffs[p] ~= nil)) end
    if DEBUFF_MSG[a.message] and ok(a.param) then return a.param end
    if a.has_add_effect and ok(a.add_effect_param) and not not_debuff_msg(a.add_effect_message) then
        return a.add_effect_param
    end
end
local function action_name(cat, param)
    local r
    if cat == 3 then r = res.weapon_skills[param]
    elseif cat == 11 then r = res.monster_abilities and res.monster_abilities[param]
    else r = res.job_abilities[param] end
    return r and (r.en or r.english) or nil
end


-- party buffs: what you cast on others. A spell that lands on several people at once is one line.
function D.add_party(sp, tids, status, self_hit)
    local now = os.clock()
    local count = #tids + (self_hit and 1 or 0)          -- everyone it landed on, you included
    local aoe = count > 1
    local key = sp.id .. ':' .. (aoe and 'aoe' or tids[1])
    -- (1.8.1) the game says nothing of how long it lasts on someone else: the time it lasts when you cast it on
    -- yourself (Regen V, songs: your gear and job points in), else its base time with your gear's bonus. Before,
    -- the base time alone: Regen V always 1:00 and songs 2:00 on others.
    local base = sp.duration
    local seen = st.selfdur[sp.en:lower()]
    local est = base and base > 0 and D.dur_bonus(sp, base) or nil
    -- (1.8.3) enhancing magic is always worked out: what your own cast lasted on you can't be used for others, as Composure
    -- (x3) and what you receive with (Embolden, Rune Fencer gifts) count for you alone
    local enh = sp.skill == 34
    local d = dur_of(sp.en, not enh and seen or est or base)
    local e = {base = sp.en, status = status or sp.status, start = now, end_c = d and (now + d) or nil, total = d,
        targets = {}, n = #tids}
    for _, t in ipairs(tids) do e.targets[t] = true end
    if self_hit then e.status = e.status or self_hit end
    if aoe then
        e.name = ('%s (x%d)'):format(sp.en, count)
        if self_hit or D.has_buff(e.status) then e.self_status = e.status end
        -- it's on you too: your buff's own end time (from the game, with your gear's bonus: Diffusion,
        -- song and roll gear...) is used instead of the base time
        -- (not when it lasts longer on you than on them: see above)
        local own = enh and (D.has_buff(419) or D.has_buff(534) or D.job_is('RUN'))
        e.mirror = self_hit ~= nil and not own
    else
        e.name = sp.en .. ' > ' .. mob_name(tids[1])
    end
    D.party[key] = e
end


-- Stoneskin: its strength when it landed. The game never says, so it's worked out from your MND and
-- Enhancing Magic skill at that moment (the gear you cast it in counts: MND from the game's stats packet,
-- skill and "Stoneskin"+ from what you're wearing, augments too), capped at 350, plus the "Stoneskin"+
-- gear on top. No countdown: hits Stoneskin absorbs come through as 0 damage, so what's left can't be known.
local SS = {left = nil, max = nil, info = nil}
local SS_BUFF, SS_SPELL = 37, 54
local SS_DMG = {[1] = true, [2] = true, [67] = true, [77] = true, [110] = true, [157] = true, [185] = true,
    [197] = true, [252] = true, [264] = true, [317] = true, [352] = true, [353] = true, [576] = true, [577] = true}
local function s16(data, o) local v = u16(data, o); return v >= 32768 and v - 65536 or v end
function SS.int()                                         -- base INT + INT from gear and buffs
    local d = windower.packets.last_incoming(0x061)
    if not d or #d < 0x30 then return nil end
    local v = u16(d, 0x1C) + s16(d, 0x2A)
    if v < 1 or v > 1500 then return nil end
    return v
end
function SS.mnd()
    local d = windower.packets.last_incoming(0x061)
    if not d or #d < 0x30 then return nil end
    local m = u16(d, 0x1E) + s16(d, 0x2C)                 -- base MND + MND from gear and buffs
    if m < 1 or m > 1500 then return nil end
    return m
end
local ok_ext, extdata = pcall(require, 'extdata')
local function gear_text(item)                             -- its text, augments too; and the augments alone (1.8.3)
    local out, aug = {}, {}
    local dsc = res.item_descriptions and res.item_descriptions[item.id]
    if dsc then out[#out + 1] = dsc.en or dsc.english or '' end
    if ok_ext and extdata and item.extdata then
        local ok, x = pcall(extdata.decode, item)
        if ok and x and x.augments then for _, a in ipairs(x.augments) do out[#out + 1] = tostring(a); aug[#aug + 1] = tostring(a) end end
    end
    local function tidy(t) return (table.concat(t, '\n'):lower():gsub('"', ''):gsub('%s*%+%s*', '+')) end
    return tidy(out), tidy(aug)
end
-- what you're wearing adds: Enhancing Magic skill and "Stoneskin"+, and which pieces
-- Stoneskin pieces whose description gives no number (Enhances "Stoneskin" effect); amounts from bg-wiki
local SS_ITEMS = {['Stone Gorget'] = 30, ['Stone Mufflers'] = 30, ['Siegel Sash'] = 20, ['Haven Hose'] = 20,
    ['Earthcry Earring'] = 10, ['Nodens Gorget'] = 30, ['Shedir Seraweels'] = 35}
function SS.gear()
    local skill, plus, pieces = 0, 0, {}
    local eq = windower.ffxi.get_items('equipment')
    if not eq then return 0, 0, pieces end
    for _, slot in ipairs({'main', 'sub', 'range', 'ammo', 'head', 'neck', 'left_ear', 'right_ear', 'body', 'hands',
            'left_ring', 'right_ring', 'back', 'waist', 'legs', 'feet'}) do
        local idx, bag = eq[slot], eq[slot .. '_bag']
        if idx and idx > 0 and bag then
            local item = windower.ffxi.get_items(bag, idx)
            if item and item.id and item.id > 0 then
                local t = gear_text(item)
                local k = 0
                for n in t:gmatch('enhancing magic skill%+(%d+)') do k = k + tonumber(n) end
                for n in t:gmatch('enh%. mag%. skill%+(%d+)') do k = k + tonumber(n) end
                local p = 0
                for n in t:gmatch('stoneskin%+(%d+)') do p = p + tonumber(n) end
                if p == 0 then
                    local r = res.items[item.id]
                    p = SS_ITEMS[r and (r.en or r.english) or ''] or 0
                end
                skill, plus = skill + k, plus + p
                if k > 0 or p > 0 then
                    local r = res.items[item.id]
                    pieces[#pieces + 1] = (r and (r.en or r.english) or ('item ' .. item.id))
                        .. (p > 0 and (' Stoneskin+' .. p) or '') .. (k > 0 and (' skill+' .. k) or '')
                end
            end
        end
    end
    return skill, plus, pieces
end
function SS.start()
    local base = skill_parts('enhancing_magic')
    local gskill, plus, pieces = SS.gear()
    gskill = 0                                              -- the game's skill already counts gear
    local skill = base
    local mnd = SS.mnd()
    if not mnd then SS.left, SS.max, SS.info = nil, nil, 'no MND from the game yet'; return end
    local x = skill / 3 + mnd
    local amt
    if x < 80 then amt = x elseif x < 130 then amt = 2 * x - 60 else amt = 3 * x - 190 end
    amt = math.floor(math.min(350, amt)) + plus
    SS.left, SS.max, SS.t = amt, amt, os.clock()
    SS.info = ('MND %d, Enhancing skill %d (%d + %d from gear), Stoneskin+ %d -> %d HP'):format(
        mnd, skill, base, gskill, plus, amt)
    SS.pieces = pieces
    if SS.verbose then msg('Stoneskin: ' .. SS.info) end
end
function SS.on_action(act)
    if not D.me_id then return end
    for _, t in ipairs(act.targets or {}) do
        if t.id == D.me_id then
            for _, a in ipairs(t.actions or {}) do
                -- recorded when your cast on yourself finishes, whatever message the game uses for it (it varies);
                -- if it didn't take, the buff never shows and the number is dropped with it
                if act.category == 4 and act.actor_id == D.me_id and act.param == SS_SPELL then
                    SS.start()
                end
            end
        end
    end
end
function SS.check()                                       -- gone when its buff is
    if not SS.left then return end
    if os.clock() - (SS.t or 0) < 4 then return end           -- the buff can show up a moment after the cast
    local p = windower.ffxi.get_player()
    if not p or not p.buffs then return end
    for _, id in ipairs(p.buffs) do if id == SS_BUFF then return end end
    if SS.verbose then msg(('Stoneskin (%d) wore off'):format(SS.max or 0)) end
    SS.left, SS.max = nil, nil
end

-- Shadows that count down. Every shadow used is its own log message ("shadow absorbs the damage and
-- disappears"), so the count is exact. Starting counts (bg-wiki): Occultation Floor(Blue Magic skill / 50)
-- with the skill you're wearing when it lands; Zephyr Mantle 4; Blink 2; Utsusemi: Ichi 3, Ni 3 (4 with
-- NIN main), San 5, each +1 per "Utsusemi" shadow piece you wear. Copy Image's own buff (1, 2, 3, 4+)
-- also corrects the count. Only spells you cast on yourself are counted.
local SH = {left = nil, max = nil, spell = nil, info = nil, buffs = nil}
local BLINK = {[36] = true}
local COPY = {[66] = 1, [444] = 2, [445] = 3, [446] = 4}   -- Copy Image, (2), (3), (4+)
local SH_ABSORB = {[31] = true}                            -- "<you>'s shadow absorbs the damage and disappears"
local function spell_ids(name)
    local ids = {}
    for id, r in pairs(res.spells) do if (r.en or r.english) == name then ids[#ids + 1] = id end end
    return ids
end
-- A magic skill as the spells use it: the game's own number, which already counts your gear, merits and
-- job point gifts (it's what the status menu shows). The game updates it a moment after a gear change, so
-- while you cast it's sampled, and the highest it reached during the cast (your midcast gear) is used.
SK = {cast = nil}                                          -- {t = when the cast started, max = {key = skill}}
local SK_KEYS = {'enhancing_magic', 'blue_magic', 'geomancy', 'handbell'}
function SK.now(key)
    local p = windower.ffxi.get_player()
    local sk = p and p.skills or {}
    return sk[key] or sk[key:gsub('_', ' ')] or 0
end
function SK.sample()                                       -- from prerender, while a cast of yours is going
    local c = SK.cast
    if not c then return end
    local now = os.clock()
    if now - c.t > 12 then SK.cast = nil; return end
    if c.last and now - c.last < 0.2 then return end
    c.last = now
    c.start = c.start or {}
    for _, k in ipairs(SK_KEYS) do
        local v = SK.now(k)
        if c.start[k] == nil then c.start[k] = v end           -- the skill as the cast began
        if v > (c.max[k] or 0) then c.max[k] = v end
    end
end
function skill_parts(key)
    local v = SK.now(key)
    local c = SK.cast
    if c and c.max[key] and c.max[key] > v then v = c.max[key] end
    return v, v, 0, 0
end
local function worn_text()                                 -- everything you're wearing, as gear_text, one list
    local out = {}
    local eq = windower.ffxi.get_items('equipment')
    if not eq then return out end
    for _, slot in ipairs({'main', 'sub', 'range', 'ammo', 'head', 'neck', 'left_ear', 'right_ear', 'body', 'hands',
            'left_ring', 'right_ring', 'back', 'waist', 'legs', 'feet'}) do
        local idx, bag = eq[slot], eq[slot .. '_bag']
        if idx and idx > 0 and bag then
            local item = windower.ffxi.get_items(bag, idx)
            if item and item.id and item.id > 0 then
                local r = res.items[item.id]
                local text, aug = gear_text(item)
                out[#out + 1] = {name = r and (r.en or r.english) or ('item ' .. item.id), text = text, aug = aug, id = item.id}
            end
        end
    end
    return out
end
-- adds up the numbers after any of the patterns, and which pieces had them
-- Adds up the numbers after any of the patterns. A piece with no number but "Enhances <enh> effect" in its
-- text counts as names[item] if known, else default (or is listed as unknown when there's no default).
local function gear_sum(patterns, label, enh, names, default)
    local total, pieces = 0, {}
    for _, g in ipairs(worn_text()) do
        local k = 0
        for _, pat in ipairs(patterns) do for n in g.text:gmatch(pat) do k = k + tonumber(n) end end
        if k == 0 and names and names[g.name] then k = names[g.name]
        elseif k == 0 and enh and g.text:find('enhances ' .. enh .. ' effect', 1, true) then
            if default then k = default else pieces[#pieces + 1] = g.name .. ' ' .. label .. ' (amount unknown, not counted)' end
        end
        if k > 0 then total = total + k; pieces[#pieces + 1] = g.name .. ' ' .. label .. '+' .. k end
    end
    return total, pieces
end
-- A magic skill as the spells use it. The game's own number (player.skills) has merits but, for Blue Magic at
-- least, not your gear's "+N skill" (500 at most), so the skill on the gear you're wearing is added. If the game's
-- number does rise while you cast (your midcast gear counted by the game), that number is used instead.
local GEAR_SKILL = {
    blue_magic = {'blue magic skill%+(%d+)', 'blue mag%. skill%+(%d+)', 'blue magic%+(%d+)', 'magic skills%+(%d+)'},
    enhancing_magic = {'enhancing magic skill%+(%d+)', 'enh%. mag%. skill%+(%d+)', 'enhancing magic%+(%d+)',
        'magic skills%+(%d+)'},
    geomancy = {'geomancy skill%+(%d+)', 'geomancy magic skill%+(%d+)', 'magic skills%+(%d+)'},
    handbell = {'handbell skill%+(%d+)'},
}
-- The game's skill number does count gear, but it's sent a moment after a gear change, so at the moment a cast
-- lands it can still be the number for the gear you wore before. So each time the game sends it (packet 0x062),
-- the skill of what you're wearing right then is taken off: that's your skill without gear (merits and gifts in).
-- A cast then adds the skill of the gear worn for it.
-- pieces that raise every magic skill, by name, for when the game's item text isn't there to read
local ALL_MAGIC = {['Hoxne Torque'] = 30}
local function gear_skill(key)
    if key == 'handbell' then return gear_sum(GEAR_SKILL[key] or {}, 'skill') end
    return gear_sum(GEAR_SKILL[key] or {}, 'skill', nil, ALL_MAGIC)
end
SK.naked = {}
-- The number Windower shows can be left over from earlier gear (after a cast it kept the casting set's number
-- in idle). The game's own skill update (packet 0x062) comes when you zone or log in, with the skill for the gear
-- you have on at that moment. That one is trusted when you weren't changing gear just then (your own gear swaps
-- only - the game resending your gear as you zone in doesn't count), and the result is saved per character.
SK.eq_t = 0                                                -- your last gear change (outgoing 0x050, GearSwap)
SK.STILL = 2.5
function SK.learn_naked()
    local got = {}
    for _, k in ipairs(SK_KEYS) do
        local v = SK.now(k)
        if v > 0 then SK.naked[k] = v - gear_skill(k); got[k] = SK.naked[k] end
    end
    if st and next(got) then st.naked_skill3 = got; S.later() end
end
function SK.fixed(k) return st and type(st.skill_base) == 'table' and st.skill_base[k] end
function SK.tick()                                         -- from prerender
    if not next(SK.naked) and st and type(st.naked_skill3) == 'table' then
        for k, v in pairs(st.naked_skill3) do SK.naked[k] = v end
    end
    if SK.load_learn and st then
        SK.load_learn = nil
        if type(st.naked_skill3) ~= 'table' then SK.pending = os.clock() end
    end
    if not SK.pending then return end
    local now = os.clock()
    if SK.eq_t > SK.pending then SK.pending = nil; return end          -- gear changed after it came: not trusted
    if now - SK.pending < 1 then return end                           -- a moment to make sure gear stays put
    SK.pending = nil
    pcall(SK.learn_naked)
end
function SK.skill_packet()                                 -- packet 0x062 arrived
    local since = os.clock() - SK.eq_t
    if SK.watch then SK.watch_at = os.clock(); SK.watch_since = since end
    if since >= SK.STILL then SK.pending = os.clock() end  -- only if gear was already still
end
function SK.watch_tick()                                   -- //tmr skill watch: what the game sent, a moment later
    if not (SK.watch and SK.watch_at and os.clock() - SK.watch_at > 0.2) then return end
    SK.watch_at = nil
    local v = SK.now('blue_magic')
    local g = gear_skill('blue_magic')
    windower.add_to_chat(207, ('[TimersPlus] skill packet: Blue Magic %d, gear on now +%d (-> %d without gear), %.1fs since last gear change')
        :format(v, g, v - g, SK.watch_since or -1))
end
function skill_parts(key)
    local g, pieces = gear_skill(key)
    local base = SK.fixed(key) or SK.naked[key] or SK.now(key)   -- your fixed number first, then the learned one
    return base + g, base, g, pieces or {}
end
function SH.blue_skill()
    local p = windower.ffxi.get_player()
    local _, base, gear, pieces = skill_parts('blue_magic')    -- the game's number plus your gear's skill
    return base, gear, pieces
end
local function utsu_extra()                                -- gear that gives Utsusemi one more shadow
    local n, pieces = 0, {}
    for _, g in ipairs(worn_text()) do
        if g.text:find('utsusemi') and (g.text:find('additional shadow') or g.text:find('utsusemi%+1')
                or g.text:find('enhances utsusemi effect', 1, true)) then
            n = n + 1; pieces[#pieces + 1] = g.name .. ' +1 shadow'
        end
    end
    return n, pieces
end
local function utsu(base_sub, base_main)
    return function()
        local p = windower.ffxi.get_player()
        local main = p and p.main_job == 'NIN'
        local base = main and base_main or base_sub
        local extra, pieces = utsu_extra()
        return base + extra, ('%d shadows%s + %d from gear'):format(base, main and ' (NIN main)' or '', extra), pieces
    end
end
local SH_SPELLS = {
    ['Occultation'] = {buffs = BLINK, count = function()
        local base, gear, pieces = SH.blue_skill()
        local n = math.max(2, math.floor((base + gear) / 50))
        return n, ('Blue Magic skill %d (%d + %d from gear) -> %d shadows'):format(base + gear, base, gear, n), pieces
    end},
    ['Zephyr Mantle'] = {buffs = BLINK, count = function() return 4, '4 shadows', {} end},
    ['Blink'] = {buffs = BLINK, count = function() return 2, '2 shadows', {} end},
    ['Utsusemi: Ichi'] = {buffs = COPY, count = utsu(3, 3)},
    ['Utsusemi: Ni'] = {buffs = COPY, count = utsu(3, 4)},
    ['Utsusemi: San'] = {buffs = COPY, count = utsu(5, 5)},
}
local SH_BY_ID = {}
for name, d in pairs(SH_SPELLS) do for _, id in ipairs(spell_ids(name)) do SH_BY_ID[id] = {name = name, d = d} end end

-- Strength of a buff when it landed (no countdown: the game doesn't report its use). bg-wiki formulas:
-- Phalanx: Floor(skill / 10) - 2 up to 300 skill, then 28 + Floor((skill - 300) / 28.5), capped at 35,
--   plus "Phalanx"+ gear. Aquaveil: 1 interruption, 2 above 300 skill, 3 above 500, plus "Aquaveil"+ gear.
-- Elemental Barspells: 40 + Floor(skill / 5) resistance, capped at 150 (gear and merits not counted).
local STR = {}                                             -- buff id -> {spell, text, info}
local function enh_skill()
    local p = windower.ffxi.get_player()
    local total, base, gear = skill_parts('enhancing_magic')   -- the game's number plus your gear's skill
    return total, base, gear
end
local STR_SPELLS = {
    ['Phalanx'] = function()
        local sk, b, g = enh_skill()
        local v = sk <= 300 and (math.floor(sk / 10) - 2) or (28 + math.floor((sk - 300) / 28.5))
        v = math.max(0, math.min(35, v))
        local plus, pieces = gear_sum({'phalanx%+(%d+)', 'phalanx received%+(%d+)', 'phalanx potency%+(%d+)'}, 'Phalanx', 'phalanx')
        return '-' .. (v + plus) .. ' dmg/hit', ('Enhancing skill %d (%d + %d from gear) -> -%d, Phalanx+ %d -> -%d damage per hit')
            :format(sk, b, g, v, plus, v + plus), pieces
    end,
    ['Aquaveil'] = function()
        local sk, b, g = enh_skill()
        local v = sk > 500 and 3 or sk > 300 and 2 or 1
        local plus, pieces = gear_sum({'aquaveil%+(%d+)'}, 'Aquaveil', 'aquaveil', nil, 1)   -- Enhances Aquaveil effect = +1
        return (v + plus) .. ' interrupts', ('Enhancing skill %d (%d + %d from gear) -> %d, Aquaveil+ %d -> %d interruptions')
            :format(sk, b, g, v, plus, v + plus), pieces
    end,
}
-- Blue Magic (bg-wiki): Magic Barrier absorbs magic damage equal to Blue Magic skill; Diamondhide's Stoneskin is
-- (skill / 3) * 2 with skill capped at 500, no Stoneskin gear; Metallic Body's is skill * 0.375 + 12.5;
-- Carcharian Verve's Aquaveil blocks 10 interruptions (no gear or skill); Barrier Tusk is -15% damage taken.
local function blu(label, calc, short)
    return function()
        local base, gear, pieces = SH.blue_skill()
        local v = calc(base + gear)
        return v .. (short or ''), ('Blue Magic skill %d (%d + %d from gear) -> %d %s'):format(base + gear, base, gear, v, label), pieces
    end
end
STR_SPELLS['Magic Barrier'] = blu('magic damage absorbed', function(sk) return sk end, ' magic dmg absorbed')
STR_SPELLS['Diamondhide'] = blu('damage absorbed (Stoneskin gear not counted)', function(sk) return math.floor(math.min(sk, 500) / 3 * 2) end, ' dmg absorbed')
STR_SPELLS['Metallic Body'] = blu('damage absorbed', function(sk) return math.floor(sk * 0.375 + 12.5) end, ' dmg absorbed')
STR_SPELLS['Carcharian Verve'] = function() return '10 interrupts', '10 interruptions (gear and skill have no effect)', {} end
STR_SPELLS['Barrier Tusk'] = function() return '-15% DT', '-15% damage taken, after your DT gear', {} end
-- Your own casts, worked out from Enhancing Magic skill (bg-wiki):
-- Temper: 5% Double Attack below 360 skill, then Floor((skill - 300) / 10)%. Temper II: Floor((skill - 300) / 10)%
-- Triple Attack, capped at 700 skill (40%). Enspells: Floor(skill / 9) + 5 up to 180 skill, then
-- Floor((skill - 180) / 8) + 25 base damage. Gain/Boost: Floor((skill - 300) / 10) + 5, between +5 and +25.
-- Spikes, from INT when cast: Blaze Floor((INT + 50) / 12) capped at 25, Ice/Shock Floor((INT + 50) / 20) capped at 15,
-- before Magic Attack Bonus.
local function enh(label, calc, prefix, suffix)
    return function()
        local sk, b, g = enh_skill()
        local v = calc(sk)
        return (prefix or '') .. v .. (suffix or ''), ('Enhancing skill %d (%d + %d from gear) -> %s%d%s %s')
            :format(sk, b, g, prefix or '', v, suffix or '', label), {}
    end
end
STR_SPELLS['Temper'] = enh('Double Attack', function(sk) return sk < 360 and 5 or math.floor((sk - 300) / 10) end, '', '% DA')
STR_SPELLS['Temper II'] = enh('Triple Attack', function(sk) return math.max(0, math.floor((math.min(sk, 700) - 300) / 10)) end, '', '% TA')
local function en_dmg(sk) return sk <= 180 and (math.floor(sk / 9) + 5) or (math.floor((sk - 180) / 8) + 25) end
for _, e in ipairs({'fire', 'blizzard', 'aero', 'stone', 'thunder', 'water'}) do
    local n = 'En' .. e
    STR_SPELLS[n] = enh('base damage per hit', en_dmg, '', ' dmg/hit')
    STR_SPELLS[n .. ' II'] = enh('base damage, rising to double', en_dmg, '', '+ dmg/hit')
end
local function gain(sk) return math.max(5, math.min(25, math.floor((sk - 300) / 10) + 5)) end
for _, st in ipairs({'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR'}) do
    STR_SPELLS['Gain-' .. st] = enh(st, gain, '+', ' ' .. st)
    STR_SPELLS['Boost-' .. st] = enh(st, gain, '+', ' ' .. st)
end
local function spikes(div, cap)
    return function()
        local int = SS.int()
        if not int then return '?', 'no INT from the game yet', {} end
        local v = math.min(cap, math.floor((int + 50) / div))
        return v .. ' spike dmg', ('INT %d -> %d base damage per hit (before Magic Attack Bonus)'):format(int, v), {}
    end
end
STR_SPELLS['Blaze Spikes'] = spikes(12, 25)
STR_SPELLS['Ice Spikes'] = spikes(20, 15)
STR_SPELLS['Shock Spikes'] = spikes(20, 15)
STR_SPELLS['Plasma Charge'] = spikes(20, 15)                -- works like Shock Spikes
-- Fantod stacks with each cast while it's up (bg-wiki): attack % and Magic Attack Bonus by number of casts
local FANTOD_ATT = {2.7, 5.8, 9, 11.7, 14.8, 18, 20.7, 23.8, 27, 29.7}
STR_SPELLS['Fantod'] = function()
    local n = 1
    for _, v in pairs(STR) do if v.spell == 'Fantod' and v.n then n = math.min(10, v.n + 1) end end
    return ('+%s%% ATT +%d MAB'):format(FANTOD_ATT[n], n * 2), ('%d cast%s: +%s%% attack, +%d Magic Attack Bonus'):format(n,
        n == 1 and '' or 's', FANTOD_ATT[n], n * 2), {}, nil, n
end
local STR_BUFF = {['Carcharian Verve'] = 'Aquaveil'}     -- shown on this buff instead of the spell's listed one
-- spells that put up more than one buff: each buff gets its own value (bg-wiki)
local MULTI_BUFF = {
    ['Warm-Up'] = {{'Accuracy Boost', '+10 ACC', '+10 accuracy'}, {'Evasion Boost', '+10 EVA', '+10 evasion'}},
    ['Amplification'] = {{'Magic Atk. Boost', '+10 MAB', '+10 Magic Attack Bonus'},
                         {'Magic Def. Boost', '+10 MDB', '+10 Magic Defense Bonus'}},
}
local function bar(sk) return math.min(150, 40 + math.floor(sk / 5)) end
for _, n in ipairs({'Barfire', 'Barblizzard', 'Baraero', 'Barstone', 'Barthunder', 'Barwater',
        'Barfira', 'Barblizzara', 'Baraera', 'Barstonra', 'Barthundra', 'Barwatera'}) do
    STR_SPELLS[n] = function()
        local sk, b, g = enh_skill()
        local v = bar(sk)
        local plus, pieces = gear_sum({'elemental resistance spells%+(%d+)', 'barspell effect%+(%d+)', 'barspell%+(%d+)'},
            'Barspell', 'barspell')
        return '+' .. (v + plus) .. ' resist', ('Enhancing skill %d (%d + %d from gear) -> +%d, Barspell gear +%d -> +%d resistance (merits not counted)')
            :format(sk, b, g, v, plus, v + plus), pieces
    end
end
-- Refresh and Regen: the tier's base per tick (bg-wiki), plus "potency" gear when you cast it on yourself.
-- Cast on you by someone else: the base only, since their gear and merits can't be seen.
local function per_tick(base, word, unit)
    return function(own)
        if not own then return base .. ' ' .. unit .. '/t', ('%d %s/tick base (cast by someone else: their gear not counted)'):format(base, unit), {} end
        local flat, p1 = gear_sum({word .. ' potency%+(%d+)[^%%%d]', word .. ' potency%+(%d+)$',
            word .. ' effect%+(%d+)[^%%%d]', word .. ' effect%+(%d+)$'}, word)
        local pct, p2 = gear_sum({word .. ' potency%+(%d+)%%', word .. ' effect%+(%d+)%%'}, word .. ' %')
        local v = math.floor(base * (1 + pct / 100)) + flat
        for _, x in ipairs(p2) do p1[#p1 + 1] = x end
        return v .. ' ' .. unit .. '/t', ('%d %s/tick base, +%d%% and +%d from "%s potency" gear -> %d/tick (merits and Light Arts not counted)')
            :format(base, unit, pct, flat, word, v), p1
    end
end
local function fixed(text, info) return function() return text, info, {} end end
local FIXED_SPELLS = {
    ['Protect'] = fixed('+20 DEF', '+20 defense'), ['Protect II'] = fixed('+50 DEF', '+50 defense'),
    ['Protect III'] = fixed('+90 DEF', '+90 defense'), ['Protect IV'] = fixed('+140 DEF', '+140 defense'),
    ['Protect V'] = fixed('+220 DEF', '+220 defense'),
    ['Shell'] = fixed('-11% MDT', '-11% magic damage taken (27/256)'), ['Shell II'] = fixed('-16% MDT', '-16% magic damage taken (42/256)'),
    ['Shell III'] = fixed('-22% MDT', '-22% magic damage taken (56/256)'), ['Shell IV'] = fixed('-26% MDT', '-26% magic damage taken (67/256)'),
    ['Shell V'] = fixed('-29% MDT', '-29% magic damage taken (75/256)'),
    ['Haste'] = fixed('15% haste', '15% magic haste'), ['Haste II'] = fixed('30% haste', '30% magic haste'),
    ['Erratic Flutter'] = fixed('30% haste', '30% magic haste'), ['Refueling'] = fixed('10% haste', '10% magic haste'),
    ['Animating Wail'] = fixed('15% haste', '15% magic haste'),
    ['Mighty Guard'] = fixed('+25% DEF  +15 MDB  30 HP/t  15% haste',
        'Defense +25%, Magic Defense Bonus +15, Regen 30 HP/tick, 15% magic haste (bg-wiki)'),
    -- Blue Magic (bg-wiki)
    ['Cocoon'] = fixed('+50% DEF', '+50% defense'), ['Harden Shell'] = fixed('+100% DEF', '+100% defense'),
    ['Reactor Cool'] = fixed('+12% DEF', '+12% defense'), ['Nat. Meditation'] = fixed('+20% ATT', '+20% attack'),
    ['Pyric Bulwark'] = fixed('1 hit', 'physical immunity for a single attack'),
    ['Triumphant Roar'] = fixed('+15% ATT', '+15% attack'), ['Warm-Up'] = fixed('+10 ACC/EVA', '+10 accuracy and evasion'),
    -- White Magic (bg-wiki)
    ['Auspice'] = fixed('+10 Subtle Blow', 'Subtle Blow +10 (more with the WHM\'s feet gear), plus an accuracy bonus after a miss while the WHM is in Afflatus Misery'),
    ['Amplification'] = fixed('+10 MAB/MDB', '+10 Magic Attack and Magic Defense Bonus'),
    ['Memento Mori'] = fixed('+20 MAB', '+20 Magic Attack Bonus'), ['Feather Barrier'] = fixed('+25 EVA', '+25 evasion'),
    ['Orcish Counterstance'] = fixed('~+10% counter', 'about +10% counter rate and +50% counter damage'),
    ['O. Counterstance'] = fixed('~+10% counter', 'about +10% counter rate and +50% counter damage'),   -- the game's own name
    -- Saline Coat: +50 Magic Defense Bonus decaying 50 > 37 > 27 > 20 > 15 > 11 > 8 over its 180 seconds; the steps
    -- are assumed evenly spaced (every 30 seconds), so the number is approximate. The 4th value updates it.
    ['Saline Coat'] = function()
        local steps = {50, 37, 27, 20, 15, 11, 8}
        return '~+50 MDB', '+50 Magic Defense Bonus, decaying to +8 (shown approximately, a step every 30 seconds)', {},
            function(elapsed) return '~+' .. steps[math.min(7, math.floor(elapsed / 30) + 1)] .. ' MDB' end
    end,
}
for _, t in ipairs({'', ' II', ' III', ' IV', ' V'}) do
    FIXED_SPELLS['Protectra' .. t] = FIXED_SPELLS['Protect' .. t]
    FIXED_SPELLS['Shellra' .. t] = FIXED_SPELLS['Shell' .. t]
end
local TICK_SPELLS = {
    ['Refresh'] = per_tick(3, 'refresh', 'MP'), ['Refresh II'] = per_tick(6, 'refresh', 'MP'),
    ['Refresh III'] = per_tick(9, 'refresh', 'MP'), ['Battery Charge'] = per_tick(3, 'refresh', 'MP'),
    ['Regen'] = per_tick(5, 'regen', 'HP'), ['Regen II'] = per_tick(12, 'regen', 'HP'),
    ['Regen III'] = per_tick(20, 'regen', 'HP'), ['Regen IV'] = per_tick(30, 'regen', 'HP'),
    ['Regen V'] = per_tick(40, 'regen', 'HP'), ['Regeneration'] = per_tick(25, 'regen', 'HP'),
}
local STR_BY_ID = {}
for name, f in pairs(STR_SPELLS) do for _, id in ipairs(spell_ids(name)) do STR_BY_ID[id] = {name = name, f = f, own_only = true} end end
for name, f in pairs(TICK_SPELLS) do for _, id in ipairs(spell_ids(name)) do STR_BY_ID[id] = {name = name, f = f} end end
for name, f in pairs(FIXED_SPELLS) do for _, id in ipairs(spell_ids(name)) do STR_BY_ID[id] = {name = name, f = f} end end

-- Recorded the moment the cast finishes on you, whatever message the game uses for it (it differs between
-- spells), then kept while the buff is on you. A buff that never shows up is dropped after a few seconds.
local GRACE = 4
local function buff_of(spell_id)
    local r = res.spells[spell_id]
    return r and r.status
end
local function buff_named(name)
    for id, r in pairs(res.buffs) do if (r.en or r.english) == name then return id end end
end
-- BRD songs (bg-wiki, capped combined skill): base value, and each +1 of "All songs" or "<Song type>" gear adds 10%
-- (Ballad and Paeon add +1 per point instead). Your own songs also count Minuet/Madrigal/Minne merits, Minuet job points
-- (when maxed), Soul Voice x2 and Marcato x1.5. Marches, Ballads and Paeons have no merits or job points. Marches: x/1024 haste.
local SONG_TYPES = {
    march = {unit = '% haste', haste = true, base = {['Advancing March'] = 108, ['Victory March'] = 163, ['Honor March'] = 126}},
    minuet = {unit = ' ATT', base = {['Valor Minuet'] = 32, ['Valor Minuet II'] = 64, ['Valor Minuet III'] = 96,
        ['Valor Minuet IV'] = 112, ['Valor Minuet V'] = 124}},
    madrigal = {unit = ' ACC', base = {['Sword Madrigal'] = 45, ['Blade Madrigal'] = 60}},
    minne = {unit = ' DEF', base = {["Knight's Minne"] = 30, ["Knight's Minne II"] = 69, ["Knight's Minne III"] = 108,
        ["Knight's Minne IV"] = 164, ["Knight's Minne V"] = 204}},
    ballad = {unit = ' MP', flat = true, base = {["Mage's Ballad"] = 1, ["Mage's Ballad II"] = 2, ["Mage's Ballad III"] = 3}},
    paeon = {unit = ' HP', flat = true, base = {["Army's Paeon"] = 2, ["Army's Paeon II"] = 3, ["Army's Paeon III"] = 4,
        ["Army's Paeon IV"] = 5, ["Army's Paeon V"] = 6, ["Army's Paeon VI"] = 7}},
}
local SONG_OF = {}                                         -- song name -> its type
for kind, d in pairs(SONG_TYPES) do for name in pairs(d.base) do SONG_OF[name] = kind end end
-- your abilities and points, for your own songs and spells
local function has_buff(id)
    local p = windower.ffxi.get_player()
    for _, b in ipairs(p and p.buffs or {}) do if b == id then return true end end
    return false
end
local function main_job()
    local p = windower.ffxi.get_player()
    return p and p.main_job, p
end
local function merit(key)                       -- your merit level in a category (0 if none or unknown)
    local _, p = main_job()
    local m = p and p.merits
    return m and tonumber(m[key]) or 0
end
local function jp_maxed(job)                    -- every job point category maxed (2100 spent): each one counted in full
    local _, p = main_job()
    local j = p and p.job_points and p.job_points[job:lower()]
    return j and (j.jp_spent or 0) >= 2100
end
-- Marcato goes on the next song: noted when you use it, used up by that song
D.marcato_t = nil
local SONG_MERIT = {minuet = {'minuet_effect', 1}, madrigal = {'madrigal_effect', 1}, minne = {'minne_effect', 2}}
local SONG_JP = {minuet = 20}                   -- Minuet Effect: +1 Attack per tier, 20 tiers (counted when your job points are maxed)
local function song_value(name, mine)
    local kind = SONG_OF[name]
    local d = SONG_TYPES[kind]
    local plus, pieces = gear_sum({'all songs%+(%d+)', kind .. '%+(%d+)'}, 'song')
    local b = d.base[name]
    local v = d.flat and (b + plus) or math.floor(b * (1 + 0.1 * plus))
    local extra, notes = {}, {}
    if mine ~= false and main_job() == 'BRD' then
        local mk = SONG_MERIT[kind]
        local mv = mk and merit(mk[1]) * mk[2] or 0
        if mv > 0 then v = v + mv; extra[#extra + 1] = ('merits +%d'):format(mv) end
        local mult = 1
        if has_buff(52) then mult, extra[#extra + 1] = 2, 'Soul Voice x2'
        elseif D.marcato_t and os.clock() - D.marcato_t < 60 then mult, extra[#extra + 1] = 1.5, 'Marcato x1.5'; D.marcato_t = nil end
        if mult > 1 then v = math.floor(v * mult) end
        local jp = SONG_JP[kind]
        if jp and jp_maxed('BRD') then v = v + jp; extra[#extra + 1] = ('job points +%d'):format(jp)
        elseif jp then notes[#notes + 1] = 'job points not counted (not all maxed)' end
    else
        notes[#notes + 1] = 'merits, job points, Marcato and Soul Voice not counted (not your song, or not on BRD)'
    end
    local text = d.haste and ('%.1f%% haste'):format(v / 1024 * 100) or (v .. d.unit)
    if d.flat then text = text .. '/t' end
    local info = ('%s: base %s, song bonus +%d%s -> %s'):format(name, d.haste and ('%.1f%%'):format(b / 1024 * 100) or tostring(b), plus,
        #extra > 0 and (', ' .. table.concat(extra, ', ')) or '', text)
    if #notes > 0 then info = info .. ' (' .. table.concat(notes, '; ') .. ')' end
    return text, info, pieces
end

-- How long your own debuffs on monsters last, from what you wear and use as they land (bg-wiki):
--  * enfeebling and enhancing magic (1.8.3): (base, x2 with Saboteur, + seconds from RDM merits, their relic augment and job points,
--    Regen's from gear, WHM / SCH job points and Light Arts) x "duration +N%" on gear x the same as an augment x the Empyrean
--    set's Composure bonus x Perpetuance. The numbers for Perpetuance, Light Arts and the set pieces are from tTimers (Thorny, MIT)
--  * songs (Lullaby, Elegy, Requiem, Threnody, Nocturne...): each +1 "All songs" or of its type +10%, "Song duration +N%" gear,
--    Troubadour x2, Lullaby Duration job points (+1 s per tier), Marcato's job points (+1 s per tier, with Marcato)
--  * dark magic (Bio, Absorbs...): "Dark magic duration +N%" gear
-- The monster's own resistance can still shorten it: that's what the learning catches
local SONG_KIND_OF = {['Lullaby'] = 'lullaby', ['Elegy'] = 'elegy', ['Requiem'] = 'requiem', ['Threnody'] = 'threnody',
    ['Nocturne'] = 'nocturne', ['Finale'] = 'finale', ['Virelai'] = 'virelai', ['Mambo'] = 'mambo'}
local RDM_SET = {}                              -- Lethargy and Estoqueur's, every version
for _, id in ipairs({11068, 11088, 11108, 11128, 11148, 23089, 23156, 23223, 23290, 23357, 23424, 23491, 23558, 23625, 23692, 26748, 26749,
    26906, 26907, 27060, 27061, 27245, 27246, 27419, 27420}) do RDM_SET[id] = true end
local SET_BONUS = {[2] = 1.1, [3] = 1.2, [4] = 1.35, [5] = 1.5}
local PERPETUANCE = {[11223] = 0.25, [11123] = 0.50, [27090] = 0.50, [27091] = 0.55, [23238] = 0.60, [23573] = 0.65}
function D.job_is(j) return main_job() == j end
D.has_buff = D.has_buff or has_buff
-- enfeebling / enhancing: "+N%" on the gear and on its augments, apart; and "<kind> magic duration" with no number, the relic augment
local function dur_gear(kind, short)
    local gear, aug, relic, set, perp = 0, 0, false, 0, 0
    for _, g in ipairs(worn_text()) do
        local function sum(t)
            local n = 0
            for _, pat in ipairs({kind .. ' magic effect duration%+(%d+)', kind .. ' magic duration%+(%d+)', short .. '%. mag%. eff%. dur%.%+(%d+)'}) do
                for v in t:gmatch(pat) do n = n + tonumber(v) end
            end
            return n
        end
        local all, a = sum(g.text), sum(g.aug or '')
        gear, aug = gear + all - a, aug + a
        if a == 0 and (g.aug or ''):find(kind .. ' magic duration', 1, true) then relic = true end
        if RDM_SET[g.id] then set = set + 1 end
        perp = perp + (PERPETUANCE[g.id] or 0)
    end
    return gear, aug, relic, set, perp
end
function D.magic_dur(sp, base, kind)
    local enh = kind == 'enhancing'
    local job, p = main_job()
    local gear, aug, relic, set, perp = dur_gear(kind, enh and 'enh' or 'enf')
    local d, tag, why = base, nil, {}
    local function add(n, what) if n > 0 then d = d + n; why[#why + 1] = ('%s +%ds'):format(what, n) end end
    if not enh and has_buff(454) then d, tag = d * 2, 'Saboteur'; why[#why + 1] = 'Saboteur x2' end
    if job == 'RDM' then
        add(merit(kind .. '_magic_duration') * (relic and 9 or 6), relic and 'merits and relic augment' or 'merits')
        if jp_maxed('RDM') then add((not enh and has_buff(494)) and 40 or 20, 'job points') end      -- 494: Stymie
    end
    if enh and sp.en:find('^Regen') then
        add((gear_sum({'regen effect duration%+(%d+)', 'regen duration%+(%d+)'}, 'regen')), 'regen gear')
        if job == 'WHM' and jp_maxed('WHM') then add(60, 'job points') end
        if has_buff(358) or has_buff(401) then             -- Light Arts, Addendum: White
            local lv = p and (job == 'SCH' and p.main_job_level or p.sub_job == 'SCH' and p.sub_job_level) or 0
            if lv > 40 then add(math.floor((lv - 1) / 4) * 2 * (has_buff(377) and 2 or 1), 'Light Arts') end
            if job == 'SCH' and jp_maxed('SCH') then add(60, 'job points') end
        end
    end
    if gear > 0 then d = d * (1 + gear / 100); why[#why + 1] = ('gear +%d%%'):format(gear) end
    if aug > 0 then d = d * (1 + aug / 100); why[#why + 1] = ('augments +%d%%'):format(aug) end
    -- the set's bonus: with Composure up, on others and on monsters (nothing already at 30 minutes or more)
    if has_buff(419) and SET_BONUS[set] and d < 1800 then d = d * SET_BONUS[set]; why[#why + 1] = ('Composure set x%s'):format(SET_BONUS[set]) end
    if enh and has_buff(469) then d, tag = d * (2 + perp), 'Perpetuance'; why[#why + 1] = ('Perpetuance x%s'):format(2 + perp) end
    if #why == 0 then return nil end
    d = math.floor(d + 1e-6)
    return d, tag, ('%s: base %ds, %s -> %ds'):format(sp.en, base, table.concat(why, ', '), d)
end
function D.dur_bonus(sp, base)
    local skill = res.skills[sp.skill or 0]
    local sk = skill and (skill.en or skill.english) or ''
    local pct, mult, add, tag, why = 0, 1, 0, nil, {}
    local job = main_job()
    if sk == 'Enfeebling Magic' then return D.magic_dur(sp, base, 'enfeebling') end
    if sk == 'Enhancing Magic' then return D.magic_dur(sp, base, 'enhancing') end
    if sp.type == 'BardSong' then
        local kind
        for word, k in pairs(SONG_KIND_OF) do if sp.en:find(word, 1, true) then kind = k end end
        local plus = gear_sum({'all songs%+(%d+)', (kind or 'nosuch') .. '%+(%d+)'}, 'song')
        local g = gear_sum({'song effect duration%+(%d+)%%', 'song duration%+(%d+)%%'}, 'duration')
        if plus > 0 then pct = pct + 10 * plus; why[#why + 1] = ('song bonus +%d (+%d%%)'):format(plus, 10 * plus) end
        if g > 0 then pct = pct + g; why[#why + 1] = ('gear +%d%%'):format(g) end
        if has_buff(348) then mult, tag = 2, 'Troubadour'; why[#why + 1] = 'Troubadour x2' end
        if job == 'BRD' and jp_maxed('BRD') then
            if kind == 'lullaby' then add = add + 20; why[#why + 1] = 'job points +20s' end
            if has_buff(231) or (D.marcato_t and os.clock() - D.marcato_t < 60) then add = add + 20; why[#why + 1] = 'Marcato job points +20s' end
        end
    elseif sk == 'Dark Magic' then
        local g = gear_sum({'dark magic duration%+(%d+)%%'}, 'duration')
        if g > 0 then pct = pct + g; why[#why + 1] = ('gear +%d%%'):format(g) end
    end
    if pct == 0 and mult == 1 and add == 0 then return nil end
    local d = math.floor(base * (1 + pct / 100) * mult + add)
    return d, tag, ('%s: base %ds, %s -> %ds'):format(sp.en, base, table.concat(why, ', '), d)
end

-- GEO (bg-wiki): potency = min + Floor(combined skill / skill per tier) x step, up to max at 900 combined skill
-- (Geomancy + Handbell, gear included), plus one tier per Geomancy+ (only the highest piece counts).
-- step per Geomancy+ = the Eminent Bell (+3) column / 3.
local GEO = {   -- effect = {min, max, skill per tier, Eminent Bell bonus, unit}
    Regen = {1, 30, 20, 6, ' HP/t'}, Refresh = {1, 6, 120, 3, ' MP/t'}, Haste = {2.4, 29.9, 33, 3.3, '% haste'},
    Fury = {4.6, 34.7, 30, 8.1, '% ATT'}, Barrier = {9.7, 39.8, 30, 13.8, '% DEF'}, Acumen = {3, 15, 75, 9, ' MAB'},
    Fend = {5, 20, 60, 12, ' MDB'}, Precision = {1, 50, 18, 15, ' ACC'}, Focus = {1, 50, 18, 15, ' M.ACC'},
    Voidance = {1, 65, 14, 18, ' EVA'}, Attunement = {1, 65, 14, 18, ' M.EVA'},
}
for _, st in ipairs({'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR'}) do GEO[st] = {1, 25, 37, 6, ' ' .. st} end
local GEO_BUFFS = {   -- the buff names the effect shows up as on you; the Geo- named one is preferred when it exists
    Regen = {'Geo-Regen', 'Regen'}, Refresh = {'Geo-Refresh', 'Refresh'}, Haste = {'Geo-Haste', 'Haste'},
    Fury = {'Geo-Attack Boost', 'Attack Boost'}, Barrier = {'Geo-Defense Boost', 'Defense Boost'},
    Acumen = {'Geo-Magic Atk. Boost', 'Magic Atk. Boost'}, Fend = {'Geo-Magic Def. Boost', 'Magic Def. Boost'},
    Precision = {'Geo-Accuracy Boost', 'Accuracy Boost'}, Focus = {'Geo-Magic Acc. Boost', 'Magic Acc. Boost'},
    Voidance = {'Geo-Evasion Boost', 'Evasion Boost'}, Attunement = {'Geo-Magic Evasion Boost', 'Magic Evasion Boost'},
}
for _, st in ipairs({'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR'}) do GEO_BUFFS[st] = {'Geo-' .. st, st .. ' Boost'} end
local function geo_value(effect)
    local d = GEO[effect]
    local p = windower.ffxi.get_player()
    local sk = p and p.skills or {}
    local g1, b1, gs1, p1 = skill_parts('geomancy')
    local g2, b2, gs2, p2 = skill_parts('handbell')
    local base, gs, pieces = b1 + b2, gs1 + gs2, p1
    for _, x in ipairs(p2) do pieces[#pieces + 1] = x end
    local best, best_name = 0, nil
    for _, g in ipairs(worn_text()) do
        for n in g.text:gmatch('geomancy%+(%d+)') do
            if tonumber(n) > best then best, best_name = tonumber(n), g.name end
        end
    end
    if best_name then pieces[#pieces + 1] = best_name .. ' Geomancy+' .. best end
    local skill = base + gs
    local tiers = math.floor(900 / d[3])
    local v = math.min(d[2], d[1] + math.floor(skill / d[3]) * (d[2] - d[1]) / tiers) + best * d[4] / 3
    local pct = d[5]:find('%%')
    local shown = pct and ('%.1f'):format(v) or tostring(math.floor(v + 0.0001))
    local text = (v >= 0 and '+' or '') .. shown .. d[5]
    if d[5]:find('/t') then text = shown .. d[5] end
    return text, ('combined skill %d (%d + %d from gear), Geomancy+ %d -> %s'):format(skill, base, gs, best, text), pieces
end

-- Your own windows tell each other what your casts on each other are worth, since only the caster's window can see
-- the caster's skill and gear. Message: tmr str2|kind|key|target ids or *|text|info
local NAMED, GEOSTR = {}, {}                              -- song name -> value; buff id -> GEO value
local function share(kind, key, targets, text, info)
    windower.send_ipc_message(table.concat({'tmr str2', kind, tostring(key), targets, text, (info:gsub('|', '/'))}, '|'))
end
local function take(kind, key, text, info, pieces)
    local now = os.clock()
    if kind == 'song' then NAMED[key] = {text = text, info = info, pieces = pieces, t = now}
    elseif kind == 'buff' then
        local b = tonumber(key)
        if b then STR[b] = {spell = info:match('^([^:]+):') or 'Buff', text = text, info = info, pieces = pieces or {}, t = now, shared = true} end
    elseif kind == 'geo' then
        for _, n in ipairs(GEO_BUFFS[key] or {}) do
            local id = buff_named(n)
            if id then GEOSTR[id] = {spell = key, text = text, info = info, pieces = pieces or {}, t = now}; break end
        end
    end
end
function SH.extra()                                       -- songs and GEO values, for //tmr sh
    local out = {}
    for _, v in pairs(NAMED) do out[#out + 1] = v.info end
    for _, v in pairs(GEOSTR) do out[#out + 1] = v.info end
    return out
end
function SH.ipc(m)
    local kind, key, targets, text, info = m:match('^tmr str2|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$')
    if not kind or not D.me_id then return end
    if targets ~= '*' then
        local hit = false
        for id in targets:gmatch('%d+') do if tonumber(id) == D.me_id then hit = true end end
        if not hit then return end
    end
    take(kind, key, text, info)
end
-- your own casts: songs and GEO for everyone they reach, and buffs you put on your other characters
function SH.share_cast(act)
    if act.category ~= 4 or act.actor_id ~= D.me_id then return end
    local r = res.spells[act.param]
    local name = r and (r.en or r.english)
    if not name then return end
    local ids, others = {}, {}
    for _, t in ipairs(act.targets or {}) do
        ids[#ids + 1] = tostring(t.id)
        if t.id ~= D.me_id then others[#others + 1] = tostring(t.id) end
    end
    if SONG_OF[name] then
        local text, info, pieces = song_value(name, true)
        take('song', name, text, info, pieces)
        if #others > 0 then share('song', name, table.concat(others, ','), text, info) end
        return
    end
    local effect = name:match('^Indi%-(.+)$') or name:match('^Geo%-(.+)$')
    if effect and GEO[effect] then
        local text, info, pieces = geo_value(effect)
        take('geo', effect, text, name .. ': ' .. info, pieces)
        share('geo', effect, '*', text, name .. ': ' .. info)
        return
    end
    local sp = STR_BY_ID[act.param]
    if sp and not sp.own_only and #others > 0 then
        local buff = buff_of(act.param)
        if buff then
            local text, info = sp.f(true)
            share('buff', buff, table.concat(others, ','), text, sp.name .. ': ' .. info)
        end
    end
end

-- Phantom Roll: the action carries the roll's total, so the number is exact. Double-Up changes the total of
-- the last roll that same Corsair made.
local ROLL_LAST = {}                                       -- corsair id -> {buff, name}
local function roll_action(act, a)
    local ja = res.job_abilities[act.param]
    local name = ja and (ja.en or ja.english)
    if not name or not a.param or a.param < 1 or a.param > 12 then return end
    local roll
    if name == 'Double-Up' then roll = ROLL_LAST[act.actor_id]
    elseif name:sub(-5) == ' Roll' then
        local buff = buff_named(name)
        if buff then roll = {buff = buff, name = name}; ROLL_LAST[act.actor_id] = roll end
    end
    if not roll then return end
    STR[roll.buff] = {spell = roll.name, text = tostring(a.param), info = roll.name .. ': rolled ' .. a.param, pieces = {}, t = os.clock()}
    if SH.verbose then msg(('%s: %d (msg %s)'):format(roll.name, a.param, tostring(a.message))) end
end
function SH.on_action(act)
    if not D.me_id then return end
    pcall(SH.share_cast, act)
    for _, t in ipairs(act.targets or {}) do
        if t.id == D.me_id then
            for _, a in ipairs(t.actions or {}) do
                if act.category == 6 then pcall(roll_action, act, a) end
                local cast = act.category == 4
                local mine = act.actor_id == D.me_id
                local sp = cast and mine and SH_BY_ID[act.param]
                local st_sp = cast and STR_BY_ID[act.param]
                if SH.verbose and cast and (sp or st_sp) then
                    msg(('%s landed: msg %s param %s'):format((sp or st_sp).name, tostring(a.message), tostring(a.param)))
                end
                if sp then
                    local n, info, pieces = sp.d.count()
                    SH.left, SH.max, SH.spell, SH.info, SH.pieces, SH.buffs, SH.t = n, n, sp.name, info, pieces, sp.d.buffs, os.clock()
                    if SH.verbose then msg(sp.name .. ': ' .. info) end
                elseif cast and SH.left and SH.buffs and not mine and SH.buffs[buff_of(act.param) or -1] then
                    SH.left, SH.max, SH.spell, SH.buffs = nil, nil, nil, nil   -- someone else's shadows replaced yours
                elseif SH.left and not mine and SH_ABSORB[a.message] then
                    local used = (a.param and a.param > 0) and a.param or 1
                    SH.left = math.max(0, SH.left - used)
                    if SH.verbose then msg(('%s: shadow used, %d left'):format(SH.spell or 'Shadows', SH.left)) end
                elseif SH.verbose and SH.left and not mine then
                    msg(('hit on you: cat %d msg %s param %s'):format(act.category, tostring(a.message), tostring(a.param)))
                end
                if st_sp and MULTI_BUFF[st_sp.name] then
                    for _, mb in ipairs(MULTI_BUFF[st_sp.name]) do
                        local id = buff_named(mb[1])
                        if id then
                            STR[id] = {spell = st_sp.name, text = mb[2], info = st_sp.name .. ': ' .. mb[3], pieces = {}, t = os.clock()}
                            D.src[id] = {name = st_sp.name, t = os.clock()}
                        end
                    end
                elseif st_sp and (mine or not st_sp.own_only) then
                    local buff = buff_of(act.param)
                    local over = STR_BUFF[st_sp.name]
                    if over then
                        for id, r in pairs(res.buffs) do if (r.en or r.english) == over then buff = id; break end end
                    end
                    if buff == SS_BUFF then SS.left, SS.max = nil, nil end
                    local keep = buff and not mine and STR[buff] and STR[buff].shared and os.clock() - STR[buff].t < 5
                    if buff and not keep then
                        local text, info, pieces, dyn, n = st_sp.f(mine)
                        STR[buff] = {spell = st_sp.name, text = text, info = info, pieces = pieces, t = os.clock(), dyn = dyn, n = n}
                        if SH.verbose then msg(st_sp.name .. ': ' .. info) end
                    end
                end
            end
        end
    end
end
function SH.check()                       -- dropped when their buff is gone; Copy Image's own count corrects ours
    local p = windower.ffxi.get_player()
    if not p or not p.buffs then return end
    local have = {}
    for _, id in ipairs(p.buffs) do have[id] = true end
    local now = os.clock()
    for k, v in pairs(NAMED) do if now - v.t > 1200 then NAMED[k] = nil end end       -- songs are recast long before
    for id, v in pairs(GEOSTR) do if now - v.t > 3600 then GEOSTR[id] = nil end end
    for id, v in pairs(STR) do
        if not have[id] and now - (v.t or 0) > GRACE then STR[id] = nil
        elseif v.dyn then v.text = v.dyn(now - (v.t or now)) end            -- numbers that change over time
    end
    if not SH.left then return end
    local found = false
    for id in pairs(SH.buffs or {}) do
        if have[id] then
            found = true
            local shown = COPY[id]
            if shown then
                if shown < 4 and SH.left ~= shown then SH.left = shown
                elseif shown == 4 and SH.left < 4 then SH.left = 4 end
            end
        end
    end
    if found or now - (SH.t or 0) <= GRACE then return end
    if SH.verbose then msg(('%s wore off with %d of %d left by the count'):format(SH.spell or 'Shadows', SH.left, SH.max or 0)) end
    SH.left, SH.max, SH.spell, SH.buffs = nil, nil, nil, nil
end
-- Debuffs monsters give your pet: the game keeps no list of a pet's effects, so they're worked out from the monster's moves, and
-- learned like yours on monsters (the real time each one lasted, per move and per pet). Until then: the usual time for that effect
D.petfx = {}            -- pet id -> effect -> {base, start, end_c, total}
local MOB_FX_DUR = {[2] = 30, [3] = 60, [4] = 60, [5] = 60, [6] = 60, [7] = 30, [8] = 120, [9] = 120, [10] = 5, [11] = 30, [12] = 60,
    [13] = 60, [14] = 30, [15] = 10, [16] = 60, [17] = 60, [19] = 30, [20] = 120, [21] = 60, [28] = 10, [31] = 60, [134] = 60, [135] = 60,
    [128] = 60, [129] = 60, [130] = 60, [131] = 60, [132] = 60, [133] = 60, [136] = 60, [137] = 60, [138] = 60, [139] = 60, [140] = 60,
    [141] = 60, [142] = 60, [144] = 60, [145] = 60, [146] = 60, [147] = 60, [148] = 60, [149] = 60, [156] = 30, [167] = 60, [168] = 60,
    [174] = 60, [175] = 60, [177] = 60, [186] = 60, [189] = 60, [192] = 60, [193] = 30, [194] = 60, [404] = 60, [540] = 60}
function D.my_pet()
    local p = windower.ffxi.get_mob_by_target('pet')
    return p and p.id and (p.hpp or 0) > 0 and p or nil
end
function D.pet_debuffs(act)
    local pet = D.my_pet()
    if not pet then return end
    local am = windower.ffxi.get_mob_by_id(act.actor_id)
    if not am or am.spawn_type ~= 16 then return end
    local cat, name, own = act.category, nil, nil
    if cat == 11 then name = action_name(11, act.param)
    elseif cat == 4 then local sp = res.spells[act.param]; name, own = sp and sp.en, sp and sp.status
    elseif cat == 1 then name = 'Attack'
    else return end
    if not name then return end
    local now = os.clock()
    for _, t in ipairs(act.targets or {}) do
        if t.id == pet.id then
            for _, a in ipairs(t.actions or {}) do
                local status = landed(a, own)
                if status then
                    local d = dur_of(name, MOB_FX_DUR[status] or 60, pet.name)
                    D.petfx[pet.id] = D.petfx[pet.id] or {}
                    D.petfx[pet.id][status] = {base = name, start = now, end_c = now + d, total = d}
                    M.dirty = true
                end
            end
        end
    end
end
-- buffs you, your party or the pet itself put on your pet (Haste, a Blood Pact: Ward, Warcry from Crimson Howl...)
D.petbuff = {}          -- pet id -> effect -> {base, start, end_c, total}
local BUFF_MSG = {[230] = true, [266] = true, [319] = true, [320] = true, [186] = true, [194] = true, [205] = true, [375] = true}
function D.pet_buffs(act)
    local pet = D.my_pet()
    if not pet or not (act.actor_id == pet.id or D.friendly(act.actor_id)) then return end
    local cat, name, fallback = act.category, nil, nil
    if cat == 4 then local sp = res.spells[act.param]; name, fallback = sp and sp.en, sp and sp.duration
    elseif cat == 6 or cat == 13 or cat == 14 or cat == 15 then local r = res.job_abilities[act.param]; name, fallback = r and (r.en or r.english), r and r.duration
    elseif cat == 5 then local r = res.items[act.param]; name = r and r.en
    elseif cat == 3 then local r = res.weapon_skills[act.param]; name = r and (r.en or r.english)
    else return end
    if not name then return end
    local now = os.clock()
    for _, t in ipairs(act.targets or {}) do
        if t.id == pet.id then
            for _, a in ipairs(t.actions or {}) do
                local b = a.param
                if BUFF_MSG[a.message] and b and b > 0 and b < 1024 and not DEBUFF[b] and res.buffs[b] then
                    local d = dur_of(name, (fallback and fallback > 0) and fallback or 180, pet.name)
                    D.petbuff[pet.id] = D.petbuff[pet.id] or {}
                    D.petbuff[pet.id][b] = {base = name, start = now, end_c = now + d, total = d}
                    M.dirty = true
                end
            end
        end
    end
end
function D.on_action(act)
    if not act or not D.me_id then return end
    pcall(D.pet_debuffs, act)
    pcall(D.pet_buffs, act)
    if act.actor_id == D.me_id and act.category == 6 then          -- Marcato: kept for your next song
        local ja = res.job_abilities[act.param]
        if ja and (ja.en or ja.english) == 'Marcato' then D.marcato_t = os.clock() end
    end
    if act.actor_id == D.me_id and act.category == 8 then SK.cast = {t = os.clock(), max = {}}; SK.sample() end
    if act.category ~= 8 then pcall(D.hit_wakes, act) end
    if D.debug and act.actor_id == D.me_id and act.category ~= 1 then
        for _, t in ipairs(act.targets or {}) do
            for _, a in ipairs(t.actions or {}) do
                windower.add_to_chat(207, ('[TimersPlus debug] cat %d id %d -> %s (enemy %s): msg %s param %s | add %s msg %s param %s'):format(
                    act.category, act.param or 0, mob_name(t.id), tostring(D.is_enemy(t.id)), tostring(a.message), tostring(a.param),
                    tostring(a.has_add_effect), tostring(a.add_effect_message), tostring(a.add_effect_param)))
            end
        end
    end
    pcall(SS.on_action, act)
    pcall(SH.on_action, act)
    local mine = act.actor_id == D.me_id
    local kind = D.friendly(act.actor_id)          -- nil for mobs: their spells aren't timed on mobs
    local cat = act.category
    if kind and (cat == 3 or cat == 6 or cat == 11 or cat == 13 or cat == 14 or cat == 15) then
        -- weapon skills, job abilities, pet and trust moves, steps and flourishes that debuff a mob
        local name = action_name(cat, act.param)
        for _, t in ipairs(act.targets or {}) do
            if D.is_enemy(t.id) then
                for _, a in ipairs(t.actions or {}) do
                    if cat == 14 and DAZE[a.message] and a.param and a.param >= 1 then
                        local base = DAZE[a.message]
                        local lvl = math.min(a.param, 10)
                        local status = base + math.min(lvl, 5) - 1
                        local r = res.buffs[base]
                        local fam = r and U.nice((r.en or r.english):gsub('%s*%d+$', '')) or 'Daze'
                        D.put_debuff(t.id, status, {base = fam, name = fam .. ' ' .. lvl, fallback = 60, family = base}, kind)
                    else
                        local status = landed(a)
                        if status and name then
                            D.put_debuff(t.id, status, {base = name, fallback = ABIL_DUR[name] or 60}, kind)
                        end
                    end
                end
            end
        end
    end
    if act.category == 4 then                       -- a spell finished
        local sp = res.spells[act.param]
        if not sp then return end
        local others = {}
        local self_hit = nil
        for _, t in ipairs(act.targets or {}) do
            for _, a in ipairs(t.actions or {}) do
                local m = a.message
                if kind and m == 75 and D.is_enemy(t.id) then
                    D.no_effect(t.id, sp)
                elseif kind and D.is_enemy(t.id) then
                    -- a debuff on a mob: the spell's own effect (single target or every mob of an AoE),
                    -- or an added effect; damage spells with a status (Dia, Bio, helices) count when they hit
                    local status = landed(a, sp.status, true)
                    local hit = m == 2 or m == 252 or m == 264 or m == 1 or m == 67 or m == 185 or m == 197
                    if not status and hit and sp.status then status = sp.status end
                    if not status and hit and sp.type == 'BlueMagic' then status = BLU_ADD[sp.en] end
                    if status then D.add_debuff(t.id, sp, kind, status) end
                elseif t.id == D.me_id and (m == 230 or m == 266 or m == 319) and a.param and a.param > 0 then
                    D.src[a.param] = {name = sp.en, t = os.clock()}       -- where this buff on you came from
                    if a.param >= 195 and a.param <= 222 then D.song_landed(a.param, sp.en) end
                    if mine then
                        self_hit = a.param                                 -- your own spell landed on you too (AoE, Diffusion)
                        D.self_cast[a.param] = {name = sp.en, t = os.clock()}   -- (1.8.1) its real length comes with the game's buff times
                    end
                elseif mine and t.id ~= D.me_id and (m == 230 or m == 266) then
                    others[#others + 1] = t.id
                end
            end
        end
        if #others > 0 then D.add_party(sp, others, nil, self_hit) end
        if mine and sp.en:find('^Geo%-') then
            D.party.luopan = {base = sp.en, name = sp.en .. ' (luopan)', status = sp.status, start = os.clock(), targets = {}, n = 1, pet = true}
        end
    elseif act.category == 5 and mine then          -- an item: remember it as the source of what it gave you
        local it = res.items and res.items[act.param]
        for _, t in ipairs(act.targets or {}) do
            for _, a in ipairs(t.actions or {}) do
                if t.id == D.me_id and it and (a.message == 375 or a.message == 230 or a.message == 266) and a.param and a.param > 0 then
                    D.src[a.param] = {name = it.en, t = os.clock()}
                end
            end
        end
    elseif act.category == 6 and mine then          -- a job ability
        local ja = res.job_abilities[act.param]
        if not ja then return end
        local t1 = act.targets and act.targets[1]
        local a1 = t1 and t1.actions and t1.actions[1]
        if not a1 then return end
        if ja.type == 'CorsairRoll' and (a1.message == 420 or a1.message == 424) then
            local now = os.clock()
            local d = dur_of(ja.en, 300)
            local key = 'roll' .. ja.id
            D.party[key] = {base = ja.en, name = ja.en .. ' ' .. a1.param, status = ja.status, start = now,
                end_c = now + d, total = d, targets = {}, n = 1, self_status = ja.status, mirror = true}
            D.last_roll = key
        elseif ja.en == 'Double-Up' and D.last_roll and D.party[D.last_roll] then
            local e = D.party[D.last_roll]
            if a1.message == 426 then D.party[D.last_roll] = nil; D.last_roll = nil       -- bust
            elseif a1.message == 424 or a1.message == 420 then e.name = e.base .. ' ' .. a1.param end
        elseif a1.message == 426 and D.last_roll then
            D.party[D.last_roll] = nil
        end
    end
end

local DEATH = {[6] = true, [20] = true, [97] = true, [113] = true, [406] = true, [605] = true, [646] = true}
local WEAR = {[64] = true, [204] = true, [206] = true, [350] = true, [531] = true}
function D.on_message(data)
    local target = u32(data, 0x08)
    local param = u32(data, 0x0C)
    local m = u16(data, 0x18) % 32768
    local now = os.clock()
    if DEATH[m] then
        D.petfx[target] = nil
        D.petbuff[target] = nil
        D.mobs[target] = nil
        D.woke[target] = nil
        for k, e in pairs(D.party) do
            if e.targets[target] then
                e.targets[target] = nil; e.n = e.n - 1
                if e.n <= 0 then D.party[k] = nil end
            end
        end
    elseif WEAR[m] then
        local pf = D.petfx[target] and D.petfx[target][param]
        if pf then                                   -- off your pet: learned (not bind, which breaks at random)
            if param ~= 11 then learn(pf.base, pf.start, now, pf.total, mob_name(target)) end
            D.petfx[target][param] = nil
        end
        local pb = D.petbuff[target] and D.petbuff[target][param]
        if pb then learn(pb.base, pb.start, now, pb.total, mob_name(target)); D.petbuff[target][param] = nil end
        local mb = D.mobs[target]
        if mb and not mb[param] and daze_family(param) then                  -- a daze level we keep under another id
            for eff, e in pairs(mb) do if e.family == daze_family(param) then param = eff end end
        end
        if mb and mb[param] then
            local e = mb[param]
            local breaks = param == 11   -- (sleep and petrify ended by damage are already taken off when the hit lands, so one still here wore off by itself and is learned; bind can break at random)
            if not e.family and not breaks then learn(e.base or e.name, e.start, now, e.total, D.mob_names[target] or mob_name(target)) end   -- damage can end those early
            if (param == 2 or param == 19) and e.end_c and now < e.end_c - 3 then      -- woke up early
                local nm = D.mob_names[target] or mob_name(target)
                D.woke[target] = {name = D.with_id(nm, target), till = now + 5}
                if st.sleep_alert then msg(D.with_id(nm, target) .. ' woke up! (' .. (e.base or 'Sleep') .. ')') end
            end
            mb[param] = nil
        end
        for k, e in pairs(D.party) do
            if e.status == param and e.targets[target] then
                e.targets[target] = nil; e.n = e.n - 1
                local brk = param == 11   -- (sleep and petrify ended by damage are already taken off when the hit lands, so one still here wore off by itself and is learned; bind can break at random)
                if e.n <= 0 then if not e.mirror and not brk then learn(e.base, e.start, now, e.total) end; D.party[k] = nil end
            end
        end
    end
end
-- Sleep and petrification end the moment the mob takes damage, and the game doesn't always say so: a hit
-- on a mob that has one ends it here (not the hit that put it there).
local BROKEN_BY_DAMAGE = {2, 19, 7}
function D.hit_wakes(act)
    local now = os.clock()
    for _, t in ipairs(act.targets or {}) do
        local mb = D.mobs[t.id]
        if mb then
            local hit = false
            for _, a in ipairs(t.actions or {}) do
                if SS_DMG[a.message] and (a.param or 0) > 0 then hit = true end
                if a.has_add_effect and (a.add_effect_param or 0) > 0 and a.add_effect_message
                    and not_debuff_msg(a.add_effect_message) then hit = true end
            end
            if hit then
                for _, eff in ipairs(BROKEN_BY_DAMAGE) do
                    local e = mb[eff]
                    if e and e.start and now - e.start > 0.5 then
                        if (eff == 2 or eff == 19) and e.end_c and now < e.end_c - 3 then
                            local nm = D.mob_names[t.id] or mob_name(t.id)
                            D.woke[t.id] = {name = D.with_id(nm, t.id), till = now + 5}
                            if st.sleep_alert then msg(D.with_id(nm, t.id) .. ' woke up! (' .. (e.base or 'Sleep') .. ')') end
                        end
                        mb[eff] = nil
                        for k, pe in pairs(D.party) do
                            if pe.status == eff and pe.targets[t.id] then
                                pe.targets[t.id] = nil; pe.n = pe.n - 1
                                if pe.n <= 0 then D.party[k] = nil end
                            end
                        end
                        M.dirty = true
                    end
                end
            end
        end
    end
end

function D.expire(now)
    local pet = D.my_pet()
    for id, l in pairs(D.petbuff) do
        if not pet or pet.id ~= id then D.petbuff[id] = nil
        else for eff, e in pairs(l) do if now > e.end_c + 3 then l[eff] = nil end end end      -- (a buff past its time: gone)
    end
    for id, l in pairs(D.petfx) do
        if not pet or pet.id ~= id then D.petfx[id] = nil       -- (gone, or another one out now)
        else
            for eff, e in pairs(l) do
                local grace = math.min(300, math.max(30, e.total or 30))
                if now > e.end_c + grace then l[eff] = nil end
            end
        end
    end
    for id, mb in pairs(D.mobs) do
        local any = false
        for eff, e in pairs(mb) do
            -- past its expected time it stays (the time may be a guess) until the game says it wore off, the
            -- mob dies, or it's well past: as long again as it was meant to last, 30s to 5 minutes
            local grace = math.min(300, math.max(30, e.total or 30))
            if e.end_c and now > e.end_c + grace then mb[eff] = nil else any = true end
        end
        if not any then D.mobs[id] = nil end
    end
    for k, e in pairs(D.party) do
        if e.end_c and now > e.end_c + 1 then D.party[k] = nil end
    end
    for k, e in pairs(D.custom) do
        if not e.up and e.end_c and now > e.end_c + 1 then D.custom[k] = nil end
    end
end

function D.forget_sources() D.src = {} end
function D.clear_fight(keep_self)       -- keep_self: rolls and songs you're in carry on through a zone
    D.mobs = {}
    local kept = {}
    if keep_self then
        for k, e in pairs(D.party) do if e.self_status then e.targets, e.n = {}, 1; kept[k] = e end end
    end
    D.party = kept
    if not (D.last_roll and kept[D.last_roll]) then D.last_roll = nil end
end

----------------------------------------------------------------------------- demo: made-up timers and names
local DEMO_MOB = 'Gilded Tortoise'
local DEMO = {
    buffs = {{40, 'Protect (Protect V)', 1800, '+220 DEF'}, {41, 'Shell (Shell V)', 1800, '-29% MDT'}, {33, 'Haste (Haste II)', 180, '30% haste'},
        {43, 'Refresh', 150, '11 MP/t'}, {36, 'Occultation (13)', 300}, {612, 'Colure Active (Indi-Fury)', 180, '+61.7% ATT'},
        {251, 'Food', 1800}, {116, 'Phalanx', 180, '-61 dmg/hit'}, {42, 'Regen', 60, '25 HP/t'}, {93, 'Cocoon', 90, '+50% DEF'}},
    debuffs = {{4, 'Paralysis', 60}, {13, 'Slow', 90}, {148, 'Evasion Down', 45}},
    party = {{214, 'Victory March (x5)', 180}, {214, "Honor March (x5)", 180}, {33, 'Haste > Pyrra', 180},
        {43, 'Refresh > Aldric', 150}, {'Chaos Roll', 'Chaos Roll 11', 300}},
    target = {{134, 'Dia III', 180}, {4, 'Paralyze II', 120}, {13, 'Slow II', 180}, {148, 'Distract III', 150},
        {5, 'Blind II', 120}},
    sleep = {{2, "Om'aern (Dream Flower)", 90, nil, "Om'aern (0B2): Dream Flower"}, {2, "Om'hpemde (Yawn)", 90, nil, "Om'hpemde (0C5): Yawn"},
        {2, 'Gilded Tortoise (Sheep Song)', 60, nil, 'Gilded Tortoise (0A7): Sheep Song'}},
    others = {{nil, 'Kozuki: Benediction', 7200}, {33, 'Mimiru: Haste', 180}, {nil, 'Kozuki: Divine Seal', 600}},
    menu = {{nil, 'Magic Fruit (72 MP)', 13}, {33, 'Haste (40 MP)', 20}, {nil, 'Chain Affinity', 120}},
    recasts = {{nil, 'Chain Affinity', 120}, {nil, 'Burst Affinity', 120}, {nil, 'Unbridled Learning', 300},
        {nil, 'Haste', 20}, {nil, 'Refresh', 18}, {nil, 'Magic Fruit', 13}, {nil, 'Blue Magic (spells set)', 60}, {252, 'Mount', 60}},
}
-- the demo's pet: what monsters did to it (Debuffs) and what you gave it (Buffs), under your own lines
local DEMO_PET = {
    debuffs = {{4, 'Paralysis', 60, 'Paralyzing Roar'}, {13, 'Slow', 90, 'Slowga'}, {147, 'Attack Down', 45, 'Tail Roar'}, {3, 'Poison', 30, 'Poison Breath'}},
    buffs = {{33, 'Haste', 180, 'Haste'}, {68, 'Warcry', 90, 'Crimson Howl'}, {39, 'Aquaveil', 120, 'Aquaveil'}},
}
function D.demo_list(g, now)
    local out = {}
    local t = now - D.demo_t0
    local pets = DEMO_PET[g]
    if pets then
        for i, d in ipairs(pets) do
            local left = d[3] - ((t + i * 23) % d[3])
            out[#out + 1] = {name = 'Ifrit: ' .. d[2] .. (st.sources and (' (' .. d[4] .. ')') or ''), base = d[2], icon = d[1], left = left,
                total = d[3], order = 1000 + i, debuff = g == 'debuffs', pet = true}
        end
        if D.demo_pet then return out end         -- //tmr demo pet: only the pet's
    end
    for i, d in ipairs(DEMO[g]) do
        local total = d[3]
        local left = total - ((t + i * 37 + (g == 'recasts' and i * 7 or 0)) % total)
        local icon = d[1]
        if type(icon) == 'string' then
            local r = res.buffs:with('en', icon)
            icon = r and r.id
        end
        out[#out + 1] = {name = d[2], base = d[2], icon = icon, left = left, total = total, order = i,
            dim = g == 'target' and i == 4, debuff = g == 'target' or g == 'debuffs' or g == 'sleep', next = g == 'menu'}
        if d[4] then
            if st.two_lines ~= false then out[#out].sub = d[4] else out[#out].name = d[2] .. ' (' .. d[4] .. ')' end
        end
        if (g == 'target' or g == 'debuffs') and st.effects then out[#out].name = with_effect(d[2], icon) end
        if d[5] and st.mob_ids ~= false then out[#out].name = d[5] end           -- (1.7.0) sleeping mobs, with their IDs
    end
    if g == 'buffs' then
        out[#out + 1] = {name = 'Reraise', base = 'Reraise', icon = 113, ts = 'missing', col = RED, nobar = true, order = 0}
        -- Abyssea: two Atma and the Cruor boosts, no timers
        for k, n in ipairs({'Atma of the Lion', 'Atma of the Razed Ruins'}) do
            local a = D.atma_by_name(n)
            out[#out + 1] = {name = a.name, base = 'Atma', icon = D.ATMA_BUFF, ts = '', nobar = true, order = 50 + k, info = a.name .. '\n' .. a.fx}
            if st.two_lines ~= false then out[#out].sub = a.fx else out[#out].name = a.name .. ' (' .. a.fx .. ')' end
        end
        local cb = 'HP +80%  MP +40%  STR/DEX/VIT/AGI/INT/MND/CHR +40'
        local foot = '\nCruor Prospector boosts (until you leave Abyssea)\nAbyssites of merit 6/6, of furtherance 3/3'
        out[#out + 1] = {name = 'Cruor HP +80%', base = 'Cruor Boosts', icon = 88, ts = '', nobar = true, order = 53, info = 'Max HP Boost' .. foot}
        out[#out + 1] = {name = 'Cruor MP +40%', base = 'Cruor Boosts', icon = 89, ts = '', nobar = true, order = 53.01, info = 'Max MP Boost' .. foot}
        out[#out + 1] = {name = 'Cruor Stats +40', base = 'Cruor Boosts', icon = 80, ts = '', nobar = true, order = 53.02,
            info = 'STR, DEX, VIT, AGI, INT, MND, CHR' .. foot}
        if st.two_lines ~= false then out[#out].sub = 'STR  DEX  VIT  AGI  INT  MND  CHR' else out[#out].name = 'Cruor Stats +40 (STR DEX VIT AGI INT MND CHR)' end
        cb = nil
    elseif g == 'recasts' then out[#out + 1] = {name = 'Burst Affinity', base = 'Burst Affinity', icon = 165, ts = 'READY', col = GREEN, tcol = GREEN, full = true, order = 0}
    elseif g == 'target' then out[#out + 1] = {name = 'Immune: Sleep, Silence', base = 'Immune', ts = '', nobar = true, dim = true, order = 99}
    end
    return out
end

----------------------------------------------------------------------------- Abyssea: Atma and Cruor boosts (1.6.0)
-- Atma: the game gives every Atma the SAME buff (287 "Atma"), once per Atma, and the buff list never says which.
-- Which ones you have comes from: the Atma Infusionist's lines ("... is now infused with Atma of the Lion!",
-- "... purged of the Atma of ...", "... purged of all infused atma."), what its menu sends when you talk to it
-- (packet 0x034: your three Atma slots), what you pick in that menu (0x05B, for "previous configuration" and the
-- history sets, whose lines don't name them). Kept per character in data/atma_<name>.lua, so a reload keeps them.
-- Cruor boosts: the Cruor Prospector's are separate buffs, one per stat (STR Boost ... CHR Boost, Max HP Boost,
-- Max MP Boost), with no timer. Shown together on one line, with amounts from your abyssites of merit (HP +10%,
-- MP +5% each) and furtherance (+10 to each stat each): HP 20%, MP 10%, stats 10 to start with.
D.ATMA = require('atma')
D.atma = {slots = {}, last = {}, histo = {}}
D.ATMA_BUFF = 287
D.ABY_ZONES = {[15] = true, [45] = true, [132] = true, [215] = true, [216] = true, [217] = true, [218] = true, [253] = true, [254] = true, [255] = true}
D.CRUOR = {['STR Boost'] = 'STR', ['DEX Boost'] = 'DEX', ['VIT Boost'] = 'VIT', ['AGI Boost'] = 'AGI', ['INT Boost'] = 'INT',
    ['MND Boost'] = 'MND', ['CHR Boost'] = 'CHR', ['Max HP Boost'] = 'HP', ['Max MP Boost'] = 'MP'}
D.CRUOR_ORDER = {'HP', 'MP', 'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR'}
function D.atma_by_name(n)
    if not n then return nil end
    local low = n:lower()
    for _, a in ipairs(D.ATMA) do if a.name:lower() == low then return a end end
end
function D.in_abyssea()
    local i = windower.ffxi.get_info()
    return i and D.ABY_ZONES[i.zone] or false
end
function D.atma_file() return me and (DATA .. 'atma_' .. me .. '.lua') or nil end
function D.atma_save()
    local p = D.atma_file()
    local f = p and io.open(p, 'w')
    if not f then return end
    local function list(t)
        local o = {}
        for i = 1, 3 do o[#o + 1] = ('%q'):format(t[i] or '') end
        return '{' .. table.concat(o, ', ') .. '}'
    end
    f:write('return {slots = ' .. list(D.atma.slots) .. ', last = ' .. list(D.atma.last) .. '}\n')
    f:close()
end
function D.atma_load()
    D.atma = {slots = {}, last = {}, histo = {}}
    local p = D.atma_file()
    local fn = p and loadfile(p)
    local ok, t = false, nil
    if fn then ok, t = pcall(fn) end
    if not ok or type(t) ~= 'table' then return end
    for _, k in ipairs({'slots', 'last'}) do
        for i = 1, 3 do local v = t[k] and t[k][i]; if v and v ~= '' then D.atma[k][i] = v end end
    end
end
function D.atma_set(slots)                         -- all three slots at once (nil = empty)
    D.atma.slots = {}
    for i = 1, 3 do D.atma.slots[i] = slots[i] end
    if next(D.atma.slots) then D.atma.last = {D.atma.slots[1], D.atma.slots[2], D.atma.slots[3]} end
    D.atma_save()
    M.dirty = true
end
function D.atma_add(name)
    local s = D.atma.slots
    for i = 1, 3 do if s[i] == name then return end end
    for i = 1, 3 do if not s[i] then s[i] = name; D.atma_set(s); return end end
end
function D.atma_remove(name)
    local s, o = D.atma.slots, {}
    for i = 1, 3 do if s[i] and s[i] ~= name then o[#o + 1] = s[i] end end
    D.atma.slots = {}
    D.atma_set(o)
end
function D.atma_of_index(i) local a = D.ATMA[i]; return a and a.name or nil end
-- the game's lines (system messages)
windower.register_event('incoming text', function(original)
    if not st or not me or not original:find('tma', 1, true) then return end
    local t = original:gsub('\30.', ''):gsub('\31.', ''):gsub('\127.', ''):gsub('[%z\1-\31]', ' ')
    if not t:find(me, 1, true) then return end
    local n = t:match('infused with.-(Atma of [^!]+)!')            -- the game says "infused with an Atma of the Razed Ruins!"
    if n and D.atma_by_name(n) then D.atma_add(D.atma_by_name(n).name); return end
    n = t:match('purged of.-(Atma of [^%.!]+)')
    if n and D.atma_by_name(n) then D.atma_remove(D.atma_by_name(n).name); return end
    if t:find('purged of all infused atma', 1, true) then D.atma_set({}); return end
    if t:find('previous atma configuration is restored', 1, true) and not D.atma.picked then
        D.atma_set({D.atma.last[1], D.atma.last[2], D.atma.last[3]})
    end
end)
-- the Atma Infusionist's menu: when it opens it sends your three slots (byte each: the Atma's number, in key item order)
function D.atma_menu_open(data)
    if #data < 0x30 then return end
    local npc = windower.ffxi.get_mob_by_id(u32(data, 0x04))
    if not npc or not (npc.name or ''):find('Atma Infusionist', 1, true) then return end
    D.atma.menu = u16(data, 0x2C)
    D.atma.picked = nil
    local mask = u32(data, 0x0C)
    local s, idxs = {}, {}
    for i = 1, 3 do
        local idx = math.floor(mask / 256 ^ (i - 1)) % 256
        idxs[i] = idx
        if idx > 0 then s[#s + 1] = D.atma_of_index(idx) end
    end
    -- a note of what the menu sent and what it was read as (data/atma_menu_<name>.txt), to check the numbering against retail
    local f = io.open(DATA .. 'atma_menu_' .. me .. '.txt', 'a')
    if f then
        f:write(('%s  mask %08X  slots %d %d %d  -> %s  (known before: %s)\n'):format(os.date('%Y-%m-%d %H:%M:%S'), mask, idxs[1], idxs[2], idxs[3],
            table.concat(s, ', '), table.concat({D.atma.slots[1] or '-', D.atma.slots[2] or '-', D.atma.slots[3] or '-'}, ', ')))
        f:close()
    end
    -- 1.6.2: the numbering was checked against retail (Dec 19 2026: Gales 18, Stout Arm 2, Stronghold 21, Razed Ruins 45),
    -- so what the menu sends is taken as it is: it's the game's own list of your Atma
    D.atma_set(s)
end
-- the menu's update: param 1 = the previous configuration, params 2-4 = the history (byte each)
function D.atma_menu_update(data)
    if not D.atma.menu or #data < 0x24 then return end
    local function bytes(v, into) for i = 0, 3 do into[#into + 1] = math.floor(v / 256 ^ i) % 256 end end
    local prev, histo = {}, {}
    bytes(u32(data, 0x04), prev)
    for k = 1, 3 do bytes(u32(data, 0x04 + k * 4), histo) end
    D.atma.prev, D.atma.histo = prev, histo
end
-- what you chose: 1 infuse (Atma number in the high half), 2 purge (slot; 4 = all), 3 previous configuration, 5 a history set
function D.atma_menu_pick(data)
    if not D.atma.menu or #data < 0x14 or u16(data, 0x12) ~= D.atma.menu then return end
    local lo, hi = u16(data, 0x08), u16(data, 0x0A)
    local what = lo % 16
    if what == 3 and D.atma.prev then
        local s = {}
        for i = 1, 3 do local n = D.atma_of_index(D.atma.prev[i] or 0); if n then s[#s + 1] = n end end
        if #s > 0 then D.atma.picked = true; D.atma_set(s) end
    elseif what == 5 and D.atma.histo then
        local mask, s = math.floor((lo + hi * 65536) / 131072), {}
        for i = 1, 12 do
            if mask % 2 == 1 then local n = D.atma_of_index(D.atma.histo[i] or 0); if n and #s < 3 then s[#s + 1] = n end end
            mask = math.floor(mask / 2)
        end
        if #s > 0 then D.atma.picked = true; D.atma_set(s) end
    end
end
-- how many abyssites you hold (merit, furtherance): key items, counted again on zoning
function D.abyssites()
    if D.aby_count and os.clock() - D.aby_count.t < 60 then return D.aby_count.merit, D.aby_count.further end
    local merit, further = 0, 0
    for _, id in ipairs(windower.ffxi.get_key_items() or {}) do
        local k = res.key_items[id]
        local n = k and (k.en or k.english or ''):lower() or ''
        if n:find('abyssite of merit', 1, true) then merit = merit + 1
        elseif n:find('abyssite of furtherance', 1, true) then further = further + 1 end
    end
    D.aby_count = {t = os.clock(), merit = merit, further = further}
    return merit, further
end
-- the lines for Atma (one per Atma, in the order the game lists them) and one for all Cruor boosts together
function D.aby_rows(i, b, name, out)
    if b.id == D.ATMA_BUFF then
        D.atma.n = (D.atma.n or 0) + 1
        local a = D.atma_by_name(D.atma.slots[D.atma.n])
        if a then
            out[#out + 1] = {name = a.name, base = 'Atma', icon = b.id, ts = '', nobar = true, order = i,
                sub = st.two_lines ~= false and a.fx or nil, info = a.name .. '\n' .. a.fx}
            if st.two_lines == false then out[#out].name = a.name .. ' (' .. a.fx .. ')' end
        else
            out[#out + 1] = {name = 'Atma (Unknown: Talk To An Atma Infusionist)', base = 'Atma', icon = b.id, ts = '',
                nobar = true, order = i, info = 'TimersPlus learns which Atma you have from the Atma Infusionist.'}
        end
        return true
    end
    local stat = D.CRUOR[name]
    if stat and not b.end_c and D.in_abyssea() then
        if not D.cruor_row then
            D.cruor_row = {name = 'Cruor Boosts', base = 'Cruor Boosts', icon = b.id, ts = '', nobar = true, order = i, have = {}, ic = {}}
            D.cruor_out = out
            out[#out + 1] = D.cruor_row
        end
        D.cruor_row.have[stat] = true
        D.cruor_row.ic[stat] = b.id
        return true
    end
end
function D.aby_finish()
    local r = D.cruor_row
    D.cruor_row, D.atma.n = nil, 0
    if not r then return end
    local merit, further = D.abyssites()
    -- (1.6.3) not one crowded line: HP, MP and the stats each get a row of their own, with their own icon
    local rows, stats = {}, {}
    local foot = ('\nCruor Prospector boosts (until you leave Abyssea)\nAbyssites of merit %d/6, of furtherance %d/3'):format(merit, further)
    if r.have.HP then rows[#rows + 1] = {name = ('Cruor HP +%d%%'):format(20 + 10 * merit), icon = r.ic.HP, info = 'Max HP Boost' .. foot} end
    if r.have.MP then rows[#rows + 1] = {name = ('Cruor MP +%d%%'):format(10 + 5 * merit), icon = r.ic.MP, info = 'Max MP Boost' .. foot} end
    local first_stat
    for _, k in ipairs(D.CRUOR_ORDER) do
        if r.have[k] and k ~= 'HP' and k ~= 'MP' then stats[#stats + 1] = k; first_stat = first_stat or k end
    end
    if #stats > 0 then
        local all = table.concat(stats, '  ')
        local row = {name = ('Cruor Stats +%d'):format(10 + 10 * further), icon = r.ic[first_stat], info = table.concat(stats, ', ') .. foot}
        if st.two_lines ~= false then row.sub = all else row.name = row.name .. ' (' .. table.concat(stats, ' ') .. ')' end
        rows[#rows + 1] = row
    end
    for j, q in ipairs(rows) do
        local e = j == 1 and r or {base = 'Cruor Boosts', ts = '', nobar = true}
        e.name, e.icon, e.info, e.sub, e.order = q.name, q.icon or r.icon, q.info, q.sub, r.order + (j - 1) * 0.01
        e.have, e.ic = nil, nil
        if j > 1 and D.cruor_out then D.cruor_out[#D.cruor_out + 1] = e end
    end
    D.cruor_out = nil
end

-- the lines of one kind, sorted, without the hidden ones
BLU_LOCK_NAME = 'Blue Magic (spells set)'
-- setting a blue magic spell (the Set Spells menu, AzureBook, AzureSets...) is outgoing packet 0x102;
-- each change starts the minute again
function D.blu_set()
    local p = windower.ffxi.get_player()
    if not p or (p.main_job ~= 'BLU' and p.sub_job ~= 'BLU') then return end
    D.blu_lock = os.clock() + 60
end
-- (1.7.1) calling a mount: no mount can be called again for a minute from the call (BG Wiki). The call is the
-- action packet (category 0x1A); a chocobo whistle has none, so then the moment Mounted (252) comes on counts.
D.MOUNT_NAME, D.MOUNT_BUFF = 'Mount', 252
function D.mount_check(have, now)
    local on = have[D.MOUNT_BUFF] and true or false
    if D.mounted == nil then D.mounted = on; return end              -- loaded while riding: no guess
    if on and not D.mounted then
        local called = D.mount_called and now - D.mount_called < 10 and D.mount_called or now
        D.mount_lock, D.mount_called = called + 60, nil        -- (on it: the call worked)
    elseif not on and not D.mounted and D.mount_called and now - D.mount_called > 6 and D.mount_lock == D.mount_called + 60 then
        D.mount_lock, D.mount_called = nil, nil              -- (1.7.2) called but never got on it (refused): no wait
    end
    D.mounted = on
end
-- sharing: every 2s, the timers you chose are sent to your other game windows (no files involved)
function D.share_send(now)
    if not next(st.share) and not D.shared_last then return end
    local parts = {}
    for _, g in ipairs({'buffs', 'debuffs', 'party', 'recasts'}) do
        for _, e in ipairs(D.list(g, now)) do
            if st.share[(e.base or ''):lower()] and not e.missing then
                parts[#parts + 1] = ('%s|%s|%s|%s'):format(e.base:gsub('[|;]', ''), e.left and ('%.1f'):format(e.left) or '',
                    e.total and math.floor(e.total) or '', e.icon or '')
            end
        end
    end
    local payload = table.concat(parts, ';')
    D.shared_last = #parts > 0 or nil
    windower.send_ipc_message('tmr share ' .. me .. ' ' .. payload)
end
function D.share_take(from, payload)
    local list = {}
    for part in (payload or ''):gmatch('[^;]+') do
        local n, l, t, i = part:match('^([^|]*)|([^|]*)|([^|]*)|([^|]*)$')
        if n then list[#list + 1] = {name = n, left = tonumber(l), total = tonumber(t), icon = tonumber(i)} end
    end
    if #list == 0 then D.others[from] = nil else D.others[from] = {t = os.clock(), list = list} end
end
-- greyed: other players' debuffs (your party's too, if you choose)
function D.dim(e)
    if e.mine then return false end
    if e.party then return st.dim_party end
    return true
end
function D.list(g, now)
    local hidden = function(name) return hidden(name, g) end      -- (1.9.0) this box's lists
    local out = {}
    if D.demo then
        out = D.demo_list(g, now)
    elseif g == 'buffs' or g == 'debuffs' then
        local songs = st.sources and D.song_names() or {}
        D.atma.n, D.cruor_row = 0, nil
        for i, b in ipairs(D.buffs) do
            local r = res.buffs[b.id]
            local name = U.nice(r and (r.en or r.english) or ('Buff ' .. b.id))
            local is_debuff = DEBUFF[b.id] == true
            if g == 'buffs' and not is_debuff and not hidden(name) and D.aby_rows(i, b, name, out) then
                -- Atma / Cruor boost: shown even without a timer
            elseif (g == 'debuffs') == is_debuff and (b.end_c or st.untimed or is_debuff) and not hidden(name) then
                local timed = b.end_c and not b.aura
                local s = st.sources and D.src[b.id]
                local shown_name = name
                if songs[i] then shown_name = songs[i]                       -- "Victory March", "Valor Minuet V"
                elseif s and s.name:lower() ~= name:lower() then shown_name = name .. ' (' .. s.name .. ')' end
                if is_debuff then shown_name = with_effect(shown_name, b.id) end
                if SH.left and SH.buffs and SH.buffs[b.id] then shown_name = (SH.spell or shown_name) .. ' (' .. SH.left .. ')' end
                local vals, infos = {}, {}
                if b.id == SS_BUFF and SS.left and not STR[b.id] then          -- Stoneskin (the spell): what it absorbs
                    vals[#vals + 1] = SS.left .. ' dmg absorbed'; infos[#infos + 1] = 'Stoneskin: ' .. (SS.info or '')
                end
                if STR[b.id] then vals[#vals + 1] = STR[b.id].text; infos[#infos + 1] = STR[b.id].info
                elseif GEOSTR[b.id] then vals[#vals + 1] = GEOSTR[b.id].text; infos[#infos + 1] = GEOSTR[b.id].info end
                if songs[i] and NAMED[songs[i]] then vals[#vals + 1] = NAMED[songs[i]].text; infos[#infos + 1] = NAMED[songs[i]].info end
                local sub = nil
                if #vals > 0 then
                    if st.two_lines ~= false then sub = table.concat(vals, '   ')
                    else for _, v in ipairs(vals) do shown_name = shown_name .. ' (' .. v .. ')' end end
                end
                out[#out + 1] = {name = shown_name, base = name, icon = b.id, left = timed and (b.end_c - now) or nil,
                    total = b.total, order = i, debuff = is_debuff, sub = sub, info = #infos > 0 and table.concat(infos, '\n') or nil}
            end
        end
        D.aby_finish()
        -- your pet's debuffs and buffs, under yours: "Ifrit: Paralysis (Paralyzing Roar)", "Ifrit: Haste"
        local pet = D.my_pet()
        local pl = pet and (g == 'debuffs' and D.petfx or D.petbuff)[pet.id]
        if pl then
            local n = #out + 1000
            for eff, e in pairs(pl) do
                local r = res.buffs[eff]
                local nm = U.nice(r and (r.en or r.english) or ('Effect ' .. eff))
                if not hidden(nm) then
                    n = n + 1
                    local shown = pet.name .. ': ' .. nm .. (st.sources and e.base and e.base ~= 'Attack' and (' (' .. e.base .. ')') or '')
                    out[#out + 1] = {name = shown, base = nm, icon = eff, left = e.end_c - now, total = e.total, order = n, debuff = g == 'debuffs', pet = true}
                end
            end
        end
        -- buffs you want kept up (for this job) that aren't on: shown as missing
        if g == 'buffs' then
            local p = windower.ffxi.get_player()
            local want = p and st.want[p.main_job or '?']
            if want and next(want) and not (st.want_battle and p.status ~= 1) then
                local have = {}
                for _, b in ipairs(D.buffs) do
                    local r = res.buffs[b.id]
                    if r then have[(r.en or r.english or ''):lower()] = true end
                end
                for k in pairs(want) do
                    if not have[k] then
                        local r = res.buffs:with('en', k) or res.buffs:with('en', U.nice(k))
                        out[#out + 1] = {name = U.nice(k), base = U.nice(k), icon = r and r.id, ts = '', col = RED,
                            tcol = RED, nobar = true, order = -1, missing = true}
                    end
                end
            end
        end
        local n = #out
        for name, e in pairs(g == 'buffs' and D.custom or {}) do
            if not hidden(name) then
                n = n + 1
                local left = e.up and (now - e.start) or (e.end_c and e.end_c - now)
                out[#out + 1] = {name = name, base = name, left = left, total = e.up and nil or e.total, order = n, up = e.up}
            end
        end
    elseif g == 'recasts' then
        -- the minute after changing blue magic spells, when none can be cast
        if D.blu_lock and D.blu_lock > now and not hidden(BLU_LOCK_NAME) then
            out[#out + 1] = {name = BLU_LOCK_NAME, base = BLU_LOCK_NAME, left = D.blu_lock - now, total = 60, order = 0}
        end
        -- (1.7.1) the minute after calling a mount, counting from the call (1.7.2: shown while riding too)
        if D.mount_lock and D.mount_lock > now and not hidden(D.MOUNT_NAME) then
            out[#out + 1] = {name = D.MOUNT_NAME, base = D.MOUNT_NAME, icon = D.MOUNT_BUFF, left = D.mount_lock - now, total = 60, order = 0}
        end
        for i, e in ipairs(D.recasts) do
            if not hidden(e.name) then
                out[#out + 1] = {name = e.name, base = e.name, icon = e.icon, left = e.end_c - now, total = e.total, order = i}
            end
        end
        for name, till in pairs(D.ready_show) do          -- just came back: READY for a few seconds
            if till < now then D.ready_show[name] = nil
            elseif not hidden(name) then
                local icon = nil
                for _, ja in pairs(res.job_abilities) do if ja.en == name and ja.status then icon = ja.status; break end end
                if not icon then local sp = res.spells:with('en', name); icon = sp and sp.status end
                out[#out + 1] = {name = name, base = name, icon = icon, ts = 'READY', col = GREEN, tcol = GREEN, full = true, order = -1}
            end
        end
        for name, r in pairs(D.reset_show) do             -- reset early: RESET, blinking, for a few seconds
            if r.till < now then D.reset_show[name] = nil
            elseif not hidden(name) then
                out[#out + 1] = {name = name, base = name, icon = r.icon, ts = 'RESET', col = GREEN, tcol = GREEN, full = true, order = -1}
            end
        end
    elseif g == 'party' then
        for _, e in pairs(D.party) do
            if not hidden(e.base) then
                local end_c, total = e.end_c, e.total
                if e.mirror and e.self_status then
                    local best = nil
                    for _, b in ipairs(D.buffs) do
                        if b.id == e.self_status and b.end_c and b.end_c > e.start and (not best or b.end_c > best) then best = b.end_c end
                    end
                    if best then end_c, total = best, best - e.start end
                end
                out[#out + 1] = {name = e.name, base = e.base, icon = e.status, left = end_c and (end_c - now),
                    total = total, order = e.start}
            end
        end
    elseif g == 'target' then
        local t = windower.ffxi.get_mob_by_target('t')
        local mb = t and D.mobs[t.id]
        if mb then
            local per = {}                          -- one spell that landed several debuffs (Bad Breath): each named
            for _, e in pairs(mb) do local k = e.spell or e.base; per[k] = (per[k] or 0) + 1 end
            for _, e in pairs(mb) do
                local r = not e.family and per[e.spell or e.base] > 1 and res.buffs[e.status]
                if r then e.name = e.base .. ' (' .. U.nice(r.en or r.english) .. ')' else e.name = e.label or e.base end
                if (e.mine or not st.target_mine) and not hidden(e.base or e.name) then
                    local over = e.end_c and now > e.end_c         -- past its expected time, not worn off yet
                    out[#out + 1] = {name = with_effect(e.name, e.status), base = e.base or e.name, icon = e.status,
                        left = not over and e.end_c and (e.end_c - now) or nil, total = e.total, order = e.start,
                        dim = D.dim(e) or over, debuff = true, ts = over and ('+' .. U.fmt(now - e.end_c)) or nil, nobar = over or nil}
                end
            end
        end
        -- what this mob type has shown to be immune to
        local imm = st.immunity and t and st.immune[t.name]
        if imm and next(imm) and not hidden('Immune') then
            local l = {}
            for k in pairs(imm) do l[#l + 1] = k end
            table.sort(l)
            out[#out + 1] = {name = 'Immune: ' .. table.concat(l, ', '), base = 'Immune', ts = '', nobar = true, dim = true,
                order = math.huge}
        end
    elseif g == 'sleep' then
        -- every mob that's asleep (from what was seen landing), not just your target
        for id, mb in pairs(D.mobs) do
            for _, s in ipairs({2, 19}) do
                local e = mb[s]
                if e and (e.mine or not st.target_mine) then
                    local nm = D.mob_names[id] or mob_name(id)
                    local over = e.end_c and now > e.end_c
                    out[#out + 1] = {name = (st.mob_ids == false and (nm .. ' (' .. (e.base or 'Sleep') .. ')') or (D.with_id(nm, id) .. ': ' .. (e.base or 'Sleep'))), base = e.base or 'Sleep', icon = s,
                        left = not over and e.end_c and (e.end_c - now) or nil, total = e.total, order = e.start,
                        dim = D.dim(e) or over, debuff = true, ts = over and ('+' .. U.fmt(now - e.end_c)) or nil, nobar = over or nil}
                end
            end
        end
        for id, w in pairs(D.woke) do
            if w.till < now then D.woke[id] = nil
            else out[#out + 1] = {name = w.name, base = 'Awake', ts = 'AWAKE', col = RED, tcol = RED, nobar = true, order = -1} end
        end
    elseif g == 'menu' then
        -- while a game menu is open: what's on recast, with its MP cost and when it's next ready
        local info = windower.ffxi.get_info()
        local open = info and info.menu_open
        -- only the magic / ability menus: opened right after Ctrl+M (magic), Ctrl+J (job abilities),
        -- Ctrl+W (weapon skills) or Ctrl+B (pet commands); stays until that menu closes
        local p = windower.ffxi.get_player()
        local engaged = p and p.status == 1
        local fresh = D.menu_key_t and now - D.menu_key_t < 1.5       -- Ctrl+M/J/W/B just pressed
        if open and fresh then D.menu_armed = true end
        if open and not D.menu_was_open then
            -- a menu just opened. In battle the game keeps its command menu open the whole time, so that one
            -- doesn't count; out of battle any menu does (unless only the Ctrl shortcuts are wanted)
            D.menu_armed = D.menu_armed or (not engaged and not st.menu_only_keys)
        end
        if open and engaged and not st.menu_only_keys and D.menu_enter_t and now - D.menu_enter_t < 1.5 then
            D.menu_armed = true                                        -- Enter in the battle menu: into Magic / Abilities
        end
        if not open and not fresh then D.menu_armed = false end
        if engaged then
            -- Switch Target (and any target cursor): the game shows a sub-target cursor while you pick, and
            -- your target changes after. Either means this wasn't the magic / ability menu.
            local sub = windower.ffxi.get_mob_by_target('st') or windower.ffxi.get_mob_by_target('stpt')
                or windower.ffxi.get_mob_by_target('stal') or windower.ffxi.get_mob_by_target('stnpc')
            local t = windower.ffxi.get_mob_by_target('t')
            local tid = t and t.id
            if sub or (D.menu_tid and tid ~= D.menu_tid) then D.menu_armed = false; D.menu_enter_t = nil end
            D.menu_tid = tid
        end
        -- the game's own name for the open menu, when the helper can read it: then there's no guessing which menu is
        -- open ("magic" / "mgcmenu": the magic menu; "ability": job abilities and weapon skills)
        local mname = HOVER and HOVER.name and HOVER.name()
        D.menu_named = nil
        if mname then
            D.menu_named = (mname == 'magic' or mname == 'mgcmenu') and 'magic' or mname == 'ability' and 'ability' or nil
            open = D.menu_named ~= nil
            D.menu_armed = open
            if not open then D.menu_was_open = false end
        end
        -- the spell under the menu cursor (shown even if it hasn't been cast): MP cost, and its recast or READY.
        -- The game remembers the last spell the cursor was on, so it only counts in the magic menu: opened with
        -- Ctrl+M, or once the cursor moves after the menu opens
        -- Same for the weapon skill menu: the weapon skill under the cursor, its skillchain properties, and READY or your TP.
        -- Which menu it is: Ctrl+M / Ctrl+W, or whichever of the two cursors moves first
        local hover
        if open and not D.menu_was_open then
            D.hover_start = HOVER and HOVER.spell() or nil
            D.ws_start = HOVER and HOVER.ws and HOVER.ws() or nil
            D.hover_live = false
            D.hover_kind = fresh and (D.menu_keykind == 'magic' and 'magic' or D.menu_keykind == 'ws' and 'ws') or nil
        end
        if open and (D.demo or D.menu_armed) and HOVER and not BUILD.old and st.menu_hover ~= false then
            local id = HOVER.spell()
            local wid = HOVER.ws and HOVER.ws()
            if id ~= D.hover_start then D.hover_live = true; D.hover_kind = 'magic'; D.hover_start = id end
            if wid ~= D.ws_start then D.hover_kind = 'ws'; D.ws_start = wid end
            if D.menu_named then D.hover_kind = D.menu_named == 'magic' and 'magic' or 'ws' end
            -- the ability menu's spot holds weapon skills as they are and job abilities after 512 of them
            local ja = D.hover_kind == 'ws' and wid and wid >= 512 and res.job_abilities[wid - 512]
            if ja then wid = nil end
            local known = windower.ffxi.get_spells() or {}
            local sp = id and res.spells[id]
            local ws = D.hover_kind == 'ws' and wid and res.weapon_skills[wid]
            if ja then
                local rid = ja.recast_id
                local left = rid and (windower.ffxi.get_ability_recasts() or {})[rid] or 0
                hover = 'a' .. tostring(rid)
                if left > 0.05 then
                    local o = D.rec_seen['a' .. tostring(rid)]
                    out[#out + 1] = {name = ja.en, base = ja.en, icon = ja.status, left = o and o.end_c - now or left,
                        total = o and o.total or left, order = -1, next = true, tcol = GOLD}
                else
                    out[#out + 1] = {name = ja.en, base = ja.en, icon = ja.status, ts = 'READY', tcol = GREEN, col = GREEN, nobar = true, order = -1}
                end
            elseif ws then
                local props = {}
                for _, k in ipairs({'skillchain_a', 'skillchain_b', 'skillchain_c'}) do
                    if ws[k] and ws[k] ~= '' then props[#props + 1] = ws[k] end
                end
                local nm = #props > 0 and ('%s (%s)'):format(ws.en, table.concat(props, '/')) or ws.en
                local tp = p and p.vitals and p.vitals.tp or 0
                if tp >= 1000 then
                    out[#out + 1] = {name = nm, base = ws.en, ts = 'READY', tcol = GREEN, col = GREEN, nobar = true, order = -1}
                else
                    out[#out + 1] = {name = nm, base = ws.en, ts = ('TP %d'):format(tp), tcol = GREY, col = GREY, nobar = true, order = -1}
                end
            elseif sp and known[id] and D.hover_kind == 'magic' then
                local r = (windower.ffxi.get_spell_recasts() or {})[id] or 0
                local left = r / 60
                hover = id
                local nm = sp.mp_cost and sp.mp_cost > 0 and ('%s (%d MP)'):format(sp.en, sp.mp_cost) or sp.en
                if left > 0.05 then
                    local o = D.rec_seen['s' .. id]
                    local lt = o and o.end_c - now or left
                    out[#out + 1] = {name = nm, base = sp.en, icon = sp.status, left = lt, total = o and o.total or left,
                        order = -1, next = true, tcol = GOLD}
                else
                    out[#out + 1] = {name = nm, base = sp.en, icon = sp.status, ts = 'READY', tcol = GREEN, col = GREEN,
                        nobar = true, order = -1}
                end
            end
        end
        if not open and not fresh then D.menu_magic = false end
        D.menu_was_open = open
        if open and (D.demo or D.menu_armed) then
            for i, e in ipairs(D.recasts) do
                local hk = type(hover) == 'number' and ('s' .. hover) or hover
                if not hidden(e.name) and e.key ~= hk then
                    out[#out + 1] = {name = e.mp and e.mp > 0 and ('%s (%d MP)'):format(e.name, e.mp) or e.name, base = e.name,
                        icon = e.icon, left = e.end_c - now, total = e.total, order = i, next = true}
                end
            end
        end
    elseif g == 'others' and st.show_others then
        -- what your other characters share (each window sends its own)
        for who, o in pairs(D.others) do
            if now - o.t > 8 then D.others[who] = nil
            else
                for i, e in ipairs(o.list) do
                    local left = e.left and (e.left - (now - o.t)) or nil
                    if not left or left > 0 then
                        out[#out + 1] = {name = who .. ': ' .. e.name, base = e.name, icon = e.icon, left = left, total = e.total, order = i}
                    end
                end
            end
        end
    end
    for _, e in ipairs(out) do
        if e.left and not e.up and e.left < 0 then e.left = 0 end
        if e.order == -1 then e.top = true end
        local id = e.icon
        if id and id >= 195 and id <= 222 and id ~= 217 then e.kind = 'song'                     -- Paeon .. Scherzo
        elseif (id and ((id >= 310 and id <= 339) or id == 600 or id == 601)) or (e.base or ''):find(' Roll$') then e.kind = 'roll' end
    end
    if picking(g) then
        local _, only = list_of(g)
        for _, e in ipairs(out) do
            if not on_list(only, (e.base or e.name or ''):lower()) and not e.missing then e.dim = true; e.unlisted = true end
        end
    end
    local how = st.groups[g].sort
    table.sort(out, function(a, b)
        if (a.top or false) ~= (b.top or false) then return a.top == true end      -- missing / READY / AWAKE first
        if how == 'name' then
            if a.name ~= b.name then return a.name < b.name end
        elseif how == 'time' then
            local la, lb = (a.up or not a.left) and math.huge or a.left, (b.up or not b.left) and math.huge or b.left
            if la ~= lb then return la < lb end
        end
        return (a.order or 0) < (b.order or 0)
    end)
    -- songs together and rolls together: each bunch sits where its first one would, in the same order
    if st.bundle and g ~= 'recasts' then
        local res_, done = {}, {}
        for _, e in ipairs(out) do
            if not e.kind then res_[#res_ + 1] = e
            elseif not done[e.kind] then
                done[e.kind] = true
                for _, f in ipairs(out) do if f.kind == e.kind then res_[#res_ + 1] = f end end
            end
        end
        out = res_
    end
    return out
end
-- (1.7.0) a title too long for its box: the name is shortened, the ID at the end always kept ("Target: Gilded Torto.. (0A7)")
function D.fit_header(t, iw, fs)
    local room = math.max(8, math.floor(iw / (fs * 0.68)))
    if #t <= room then return t end
    local name, id = t:match('^(.-)( %(%x%x%x%))$')
    if not name then return t:sub(1, room - 2) .. '..' end
    return name:sub(1, math.max(1, room - #id - 2)):gsub('%s+$', '') .. '..' .. id
end
function D.header(g)
    if g == 'others' then return 'Other characters' end
    if g == 'menu' then return 'Recasts' end
    if g == 'target' then
        if D.demo then return 'Target: ' .. D.with_id(DEMO_MOB, 0x0A7) end
        local t = windower.ffxi.get_mob_by_target('t')
        return t and ('Target: ' .. D.with_id(t.name, t.id)) or 'Target'
    end
    return TITLE[g]
end

----------------------------------------------------------------------------- screen objects
-- Every change to a Windower text or picture costs something, even when it changes nothing. So each
-- object remembers what it was last told and skips a call that would change nothing.
local FAST = {'text', 'size', 'font', 'pos', 'path', 'alpha', 'color', 'pad', 'bg_color', 'bg_alpha', 'stroke_alpha'}
local function fast(o)
    for _, n in ipairs(FAST) do
        local orig = o[n]
        if orig then
            local key = '_c_' .. n
            o[n] = function(self, a, b, c)
                if a == nil then return orig(self) end
                local k = c ~= nil and (tostring(a) .. ',' .. tostring(b) .. ',' .. tostring(c))
                    or (b ~= nil and (tostring(a) .. ',' .. tostring(b)) or a)
                if self[key] == k then return end
                self[key] = k
                return orig(self, a, b, c)
            end
        end
    end
    local show, hide = o.show, o.hide
    o.show = function(self) if self._c_vis ~= true then self._c_vis = true; show(self) end end
    o.hide = function(self) if self._c_vis ~= false then self._c_vis = false; hide(self) end end
    return o
end
local function rect()
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, pos = {x = -6000, y = -6000},
        size = {width = 1, height = 1}, draggable = false})
    fast(o); o:hide()
    return o
end
local function picture()
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = -6000, y = -6000}, size = {width = 16, height = 16}, draggable = false})
    fast(o); o:hide()
    return o
end
SUBCOL = {150, 215, 255}         -- the second line: buff values
local function label(font, right, thin)
    local o = texts.new('', {
        pos = {x = -6000, y = -6000},
        text = {font = font or st.font, size = 10, alpha = 255, red = 235, green = 235, blue = 235,
            stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 0},
        flags = {draggable = false, bold = not thin, right = right or false},
        padding = 0,
    })
    fast(o); o:hide()
    return o
end
local OP = 1                     -- overall opacity, set before each draw
local function box_at(o, x, y, w, h, c, a)
    o:pos(x, y); o:size(math.max(1, w), math.max(1, h))
    o:color(c[1], c[2], c[3]); o:alpha(math.floor((a or c[4] or 255) * OP)); o:show()
end
local function text_op(o)
    o:alpha(math.floor(255 * OP)); o:stroke_alpha(math.floor(200 * OP))
end
local function inside(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
local function screen()
    local ws = windower.get_windower_settings()
    return ws.ui_x_res, ws.ui_y_res
end

----------------------------------------------------------------------------- the panel and the own boxes
-- 'panel' holds every kind set to "panel", in the order chosen; each kind set to "own box" has a box
-- of its own with its own place and size.
for _, k in ipairs({'panel', 'buffs', 'debuffs', 'party', 'target', 'recasts', 'sleep', 'others', 'menu'}) do B.boxes[k] = {key = k} end

-- (1.8.0) skins: how a timer is built up. The colours still come from the theme and "Bar colours", so each works with all of them.
--   bg:    panel (one background and border round everything) | card (each timer its own) | none
--   lay:   (nil) a line | stack: a tall icon, the name and time over the bar | tile: only the icon, its time and a small bar
--   bar:   under | full | none; nil = the Bars setting.   bh: how thick it is under the name   fa: how solid when it's full
--   tex, over: pictures in skins/ for the filled part (tinted) and over the whole bar   back: strip | frame, behind it
--   ramp:  coloured by the time left, as the Timers plugin did: exactly its colours, and recasts fill up while the rest runs down
B.SKINS = {
    panel    = {name = 'Panel', bg = 'panel', tip = 'One background around everything, with the Bars setting'},
    original = {name = 'Original', bg = 'none', lay = 'stack', bar = 'under', bh = 8, ramp = true, thin = true, track = {0, 0, 0, 128}, tip = 'The old Timers plugin: no background, name over a green, orange, red bar'},
    origdark = {name = 'Original Dark', bg = 'card', lay = 'stack', bar = 'under', bh = 8, ramp = true, thin = true, track = {0, 0, 0, 110}, bgc = {0, 0, 0, 128}, tip = 'The Original on a see-through black plate'},
    floating = {name = 'Floating', bg = 'none', bar = 'under', bh = 3, track = {0, 0, 0, 140}, tip = 'No background: just names and thin bars'},
    words    = {name = 'Words Only', bg = 'none', bar = 'none', wordcol = true, tip = 'No background and no bars: coloured names, and times that change colour'},
    ribbon   = {name = 'Ribbon', bg = 'none', bar = 'under', bh = 2, back = 'strip', tip = 'A dark ribbon behind each timer that fades away'},
    cards    = {name = 'Cards', bg = 'card', tip = 'Each timer on a small framed card, with the Bars setting'},
    glossy   = {name = 'Glossy', bg = 'none', bar = 'full', fa = 0.85, tex = 'shade', over = 'shine', track = {0, 0, 0, 150}, tip = 'Shiny bars as tall as the line'},
    pill     = {name = 'Pill', bg = 'none', bar = 'full', fa = 0.72, caps = true, track = {0, 0, 0, 150}, tip = 'Bars with round ends'},
    fade     = {name = 'Fade', bg = 'none', bar = 'full', fa = 0.9, tex = 'fadein', track = {0, 0, 0, 90}, tip = 'Bars that get brighter towards their end'},
    candy    = {name = 'Candy', bg = 'none', bar = 'full', fa = 0.8, tex = 'shade', over = 'candy', track = {0, 0, 0, 150}, tip = 'Bars with slanted stripes'},
    blocks   = {name = 'Blocks', bg = 'none', bar = 'under', bh = 6, lay = 'stack', over = 'blocks', track = {0, 0, 0, 160}, tip = 'A row of blocks that run out one by one'},
    neon     = {name = 'Neon', bg = 'none', bar = 'under', bh = 3, glow = true, track = {0, 0, 0, 150}, tip = 'Thin glowing lines'},
    gauge    = {name = 'Gauge', bg = 'none', lay = 'stack', bar = 'under', bh = 7, tex = 'shade', back = 'frame', track = {10, 10, 16, 235}, tip = 'A framed bar like the game\'s HP gauge'},
    twin     = {name = 'Twin', bg = 'none', bar = 'under', bh = 4, twin = true, track = {0, 0, 0, 140}, tip = 'The bar closes in from both sides'},
    icons    = {name = 'Icons', bg = 'none', lay = 'tile', bar = 'under', bh = 3, track = {0, 0, 0, 160}, tip = 'Only icons with their time. Point at one for its name. Good with Direction: Right'},
    iconcards = {name = 'Icon Cards', bg = 'card', lay = 'tile', bar = 'under', bh = 3, tip = 'Icons with their time, each on a small framed card'},
}
B.SKIN_NAMES = {'panel', 'original', 'origdark', 'floating', 'words', 'ribbon', 'cards', 'glossy', 'pill', 'fade', 'candy', 'blocks', 'neon', 'gauge', 'twin', 'icons', 'iconcards'}
function B.find_skin(n)                          -- "Original Dark", "original dark" or "origdark"
    n = (n or ''):lower():gsub('[%s_]', '')
    if B.SKINS[n] then return n end
    for k, v in pairs(B.SKINS) do if v.name:lower():gsub('%s', '') == n then return k end end
end
function B.skin(b)                               -- an own box can have a skin of its own; '' = the main one
    local n = b.key ~= 'panel' and st.groups[b.key].skin or ''
    n = B.SKINS[n] and n or st.skin
    return B.SKINS[n] or B.SKINS.panel, n
end
function B.tex(o, n)                             -- a missing picture leaves a plain bar
    local p = PATH .. 'skins/' .. n .. '.png'
    if windower.file_exists(p) then o:path(p) end
    return o
end
-- green, orange, red: over half, a quarter to a half, and under a quarter left (a recast the other way round: green is nearly ready)
B.RAMP = {{90, 210, 110}, {245, 165, 60}, {230, 70, 70}}
B.RAMP_OLD = {{0, 255, 0}, {255, 160, 0}, {255, 0, 0}}         -- the plugin's own
function B.ramp(e, frac, recast, old)
    local c = old and B.RAMP_OLD or B.RAMP
    if not e.left or e.up then return c[1] end
    local i = frac > 0.5 and 1 or frac > 0.25 and 2 or 3
    return c[recast and 4 - i or i]
end

-- (1.9.0) the game's windows that open over the screen, by the names the game gives them (the same ones BuffBar steps aside for).
-- Not the magic / ability menus, the buff menu or the chat line: those are used in a fight.
local OVER = {scresult = true, statcom2 = true, evitem = true, missionm = true, trade = true, bazaar = true, shop = true,
    post1 = true, delivery = true, cmbmenu = true, cmbhlst = true, mogcont = true, bank = true,
    faqmain = true, faqsub = true, flistmai = true, friend = true, msglist = true, olstat = true}
function game_window(name)
    local low = type(name) == 'string' and name:lower() or ''
    if low == '' then return false end
    return (low:find('equip', 1, true) and not low:find('blu', 1, true)) or low:find('invent', 1, true) or low:find('item', 1, true)
        or low:find('iuse', 1, true) or low:find('sort', 1, true) or low:find('insp', 1, true) or low:find('exam', 1, true)
        or low:find('check', 1, true) or OVER[low] or low:match('^quest%d+$') or low:match('^miss%d+$') or low:match('^link%d+$')
        or low:match('^guide%d+$') or low:match('^mcr') or low:match('^auc') or false
end
function B.shown()
    return st and st.visible and not (D.zoning and st.hide_on_zone) and not (D.cutscene and st.hide_on_cutscene) and not (D.game_window and st.hide_in_windows)
end
function B.groups(b)
    local out = {}
    if b.key == 'panel' then
        for _, g in ipairs(S.order()) do if st.groups[g].where == 'panel' then out[#out + 1] = g end end
    elseif st.groups[b.key].where == 'own' then
        out[1] = b.key
    end
    return out
end
function B.size(b) return b.key == 'panel' and st.size or st.groups[b.key].size end
-- the ways a box can grow. The corner named here stays put on screen while timers come and go.
B.WAYS = {'down', 'up', 'right', 'left', 'downright', 'downleft', 'upright', 'upleft'}
B.WAY = {
    down = {name = 'Down'}, up = {name = 'Up', up = true},
    right = {name = 'Right', across = true}, left = {name = 'Left', across = true, left = true},
    downright = {name = 'Down right', diag = true}, downleft = {name = 'Down left', diag = true, left = true},
    upright = {name = 'Up right', diag = true, up = true}, upleft = {name = 'Up left', diag = true, up = true, left = true},
}
-- which way a box grows: own boxes can grow their own way; '' = like the main panel
function B.grow(b)
    local gr = b.key ~= 'panel' and st.groups[b.key].grow or ''
    return gr ~= '' and gr or st.grow
end
function B.way(b) return B.WAY[B.grow(b)] end
function B.lines(b)              -- where its "per line" and "step" come from: the box itself, or the main panel it copies
    return b.key ~= 'panel' and st.groups[b.key].grow ~= '' and st.groups[b.key] or st
end
function B.corner(b, g, way)     -- the corner of g that stays put
    way = way or B.way(b)
    return way.left and g.x + g.w or g.x, way.up and g.y + g.h or g.y
end
-- switching a box's direction keeps it where it is on screen (the anchor moves to the other edge)
function B.set_grow(b, v)
    local was = {}                                         -- the boxes that copy the main panel turn with it
    for k, o in pairs(B.boxes) do if o.geo then was[k] = B.grow(o) end end
    if b.key == 'panel' then st.grow = v else st.groups[b.key].grow = v end
    for k, w in pairs(was) do
        local o = B.boxes[k]
        if B.grow(o) ~= w then B.set_anchor(o, B.corner(o, o.geo)) end
    end
end
-- where every timer goes, measured from the box's own top left corner. blocks: {rows =, g =}, m: the sizes.
-- Down and up: one under the other, and a new column after "per line" timers. Right and left: next to each other, and a
-- new line after "per line" timers or where the screen ends. Diagonal: each timer is a small box of its own, a step further along.
function B.place(blocks, m)
    local way, full = m.way, m.colw + (m.bw + m.pad) * 2
    if way.diag then
        local list, tot, cp, cards = {}, 0, math.max(1, math.floor(m.pad / 2)), {}
        local headh = m.headh > 0 and m.headh + m.pad or 0      -- (a little air under the title)
        for _, blk in ipairs(blocks) do
            blk.cell = {}
            for i, e in ipairs(blk.rows) do
                local hh = m.bw * 2 + cp * 2 + m.size + (e.sub and m.subh > 0 and m.subh * #(e.sub_lines or {1}) or 0) + (i == 1 and headh or 0)
                list[#list + 1] = {blk = blk, i = i, h = hh}
                tot = tot + hh - m.bw
            end
        end
        tot = tot + m.bw
        local n, step = #list, m.step
        if n > 1 then step = math.max(0, math.min(step, math.floor((m.xres - full) / (n - 1)))) end
        local cy = way.up and tot or 0
        for j, it in ipairs(list) do
            local cx = (way.left and n - j or j - 1) * step
            local top = way.up and cy - it.h or cy
            cards[j] = {x = cx, y = top, w = full, h = it.h}
            cy = way.up and top + m.bw or top + it.h - m.bw
            local ix, iy = cx + m.bw + m.pad, top + m.bw + cp
            if it.i == 1 then it.blk.hx, it.blk.hy = ix, iy; iy = iy + headh end
            it.blk.cell[it.i] = {x = ix, y = iy}
        end
        return full + (n - 1) * step, tot, cards
    end
    local fits = math.max(1, math.floor((m.xres - (m.bw + m.pad) * 2 + m.cgap) / (m.colw + m.cgap)))      -- columns on the screen
    local cols, cy = 1, m.bw + m.pad
    for bi, blk in ipairs(blocks) do
        local n = #blk.rows
        local per = m.wrap > 0 and m.wrap or n
        if way.across then per = math.min(per, fits) else per = math.max(per, math.ceil(n / fits)) end
        local tall = {}
        blk.cell = {}
        for i, e in ipairs(blk.rows) do
            local a, z = (i - 1) % per, math.floor((i - 1) / per)
            local c, r = way.across and a or z, way.across and z or a
            blk.cell[i] = {c = c, r = r}
            cols = math.max(cols, c + 1)
            tall[r] = math.max(tall[r] or 0, m.size + m.rgap + (e.sub and m.subh * #(e.sub_lines or {1}) or 0))
        end
        if bi > 1 then cy = cy + m.ggap end
        blk.hy = cy
        cy = cy + m.headh
        local ys = {}
        for r = 0, #tall do if tall[r] then ys[r] = cy; cy = cy + tall[r] end end
        for _, q in ipairs(blk.cell) do q.y = ys[q.r] end
    end
    for _, blk in ipairs(blocks) do
        for _, q in ipairs(blk.cell) do q.x = m.bw + m.pad + (way.left and cols - 1 - q.c or q.c) * (m.colw + m.cgap) end
        blk.hx = blk.cell[1].x
    end
    return (m.bw + m.pad) * 2 + cols * m.colw + (cols - 1) * m.cgap, cy - m.rgap + m.pad + m.bw, nil
end
-- an own box can have a theme of its own; '' = the main theme
function B.theme(b)
    local n = b.key ~= 'panel' and st.groups[b.key].theme or ''
    return (n ~= '' and themes[n]) or st
end
function B.anchor(b)
    if b.key == 'panel' then return st.x, st.y end
    return st.groups[b.key].x, st.groups[b.key].y
end
function B.set_anchor(b, x, y)
    if b.key == 'panel' then st.x, st.y = x, y else st.groups[b.key].x, st.groups[b.key].y = x, y end
end
function B.destroy(b)
    if b.ui then for _, o in ipairs(b.ui.all) do o:destroy() end end
    b.ui, b.geo, b.rows, b.cards = nil, nil, nil, nil
end
-- Windower flashes stray coloured shapes when a lot of text and pictures are made at once, so only as many rows are made
-- as the box shows (and a few spare); when it gets fuller it's made again, bigger. need: how many rows it has to hold.
-- made in this order on purpose: boxes and bars, then icons, then all the words on top
B.gone = {}                      -- words of a box that was made again: new ones take a few frames to show, so they stay that long
function B.retire(all)
    for i = #B.gone, 1, -1 do
        local r = B.gone[i]
        r.left = r.left - 1
        if all or r.left <= 0 then for _, o in ipairs(r) do o:destroy() end table.remove(B.gone, i) end
    end
end
function B.build(b, need)
    if need and b.ui then
        local words, is = {left = 4}, {}
        for _, l in ipairs({b.ui.name, b.ui.time, b.ui.sub, b.ui.head}) do for _, o in ipairs(l) do is[o] = true; words[#words + 1] = o end end
        for _, o in ipairs(b.ui.all) do if not is[o] then o:destroy() end end
        B.gone[#B.gone + 1] = words
        b.ui = nil
        if B.tipo then B.tipo:destroy(); B.tipo = nil end      -- (newer words draw over older ones: these two are made again as well)
        B.grew = true
    else B.destroy(b) end
    local gs = B.groups(b)
    if #gs == 0 then return end
    local cap = 0
    for _, g in ipairs(gs) do cap = cap + st.groups[g].max end
    cap = math.min(cap, math.max(6, math.ceil(((need or 0) + 2) / 6) * 6))
    local ui = {all = {}, track = {}, fill = {}, icon = {}, name = {}, time = {}, sub = {}, head = {}, sig = B.sig(b)}
    local function keep(o) ui.all[#ui.all + 1] = o; return o end
    local sk = B.skin(b)
    local tex = sk.glow and 'glow' or sk.tex
    -- (a picture is a plain box until its file has been read, so bars made of pictures wait a moment before they show)
    if tex or sk.over or sk.caps or sk.back == 'strip' then ui.from = os.clock() + 0.15 end
    ui.bg = keep(rect())
    ui.edge, ui.card = {}, {}
    for i = 1, 4 do ui.edge[i] = keep(rect()) end
    if B.way(b).diag or sk.bg == 'card' then               -- diagonal, or a skin with cards: a background and a border for every timer
        for i = 1, cap do ui.card[i] = {}; for q = 1, 5 do ui.card[i][q] = keep(rect()) end end
    end
    ui.back, ui.over, ui.caps = {}, {}, {}
    if sk.back then for i = 1, cap do ui.back[i] = keep(sk.back == 'strip' and B.tex(picture(), 'fade') or rect()) end end
    for i = 1, cap do
        ui.track[i] = keep(rect()); ui.fill[i] = keep(tex and B.tex(picture(), tex) or rect())
        if sk.over then ui.over[i] = keep(B.tex(picture(), sk.over)) end
        if sk.caps then ui.caps[i] = {}; for q = 1, 4 do ui.caps[i][q] = keep(B.tex(picture(), q % 2 == 1 and 'capl' or 'capr')) end end
    end
    ui.hl = keep(rect())
    for i = 1, cap do ui.icon[i] = keep(picture()) end
    for i = 1, #gs do ui.head[i] = keep(label()) end
    for i = 1, cap do ui.name[i] = keep(label(nil, false, sk.thin)); ui.time[i] = keep(label(nil, sk.lay ~= 'tile', sk.thin)); ui.sub[i] = keep(label(nil, false, sk.thin)) end
    b.ui = ui
end
function B.sig(b)                -- what the box is made of; a change means building it again
    local _, skin = B.skin(b)
    local t = {st.font, B.way(b).diag and 'diag' or '', skin}
    for _, g in ipairs(B.groups(b)) do t[#t + 1] = g .. st.groups[g].max end
    return table.concat(t, ',')
end
function B.build_all()
    for _, b in pairs(B.boxes) do B.build(b) end
end
function B.destroy_all()
    B.retire(true)
    for _, b in pairs(B.boxes) do B.destroy(b) end
end
function B.hide(b)
    if not b.ui then return end
    for _, o in ipairs(b.ui.all) do o:hide() end
    b.geo, b.rows, b.cards = nil, nil, nil
end

-- how wide words are: by each letter's own width for the usual fonts, by a safe guess for others
local KNOWN = {arial = true, ['segoe ui'] = true, calibri = true, tahoma = true}
local width = require('view').U.width
function B.wide(s, fs) return KNOWN[st.font:lower()] and width(s, fs) or #s * fs * 0.74 end
-- a name that doesn't fit is shortened: "Tenebral Crush (Def. Down)" -> "Tenebral C. (Def. Down)", as the effect matters more
local fitted, nfitted = {}, 0
function B.fit(name, fs, room)
    local key = name .. '|' .. fs .. '|' .. math.floor(room) .. st.font
    if fitted[key] then return fitted[key] end
    local out = name
    if B.wide(name, fs) > room then
        local function cut(word, tail, least)       -- as many letters of word as fit with tail behind them
            for n = #word - 1, least, -1 do
                local t = word:sub(1, n):gsub('[%s%.,]+$', '') .. '.' .. tail
                if B.wide(t, fs) <= room then return t end
            end
        end
        local base, eff = name:match('^(.-) (%(.*%))$')
        local word, tier = (base or name):match('^(.-)( [IVX]+)$')
        if not word then word, tier = (base or name):match('^(.-)( %d+)$') end
        out = base and (word and cut(word, tier .. ' ' .. eff, 3) or cut(base, ' ' .. eff, 3)) or not base and word and cut(word, tier, 3) or cut(name, '', 1) or name:sub(1, 1)
    end
    if nfitted > 400 then fitted, nfitted = {}, 0 end
    fitted[key], nfitted = out, nfitted + 1
    return out
end

B.hover = nil                    -- {box, row} under the mouse
function B.draw(b, now, lists)
    local ui = b.ui
    if not ui then return end
    if ui.sig ~= B.sig(b) then B.build(b); ui = b.ui; if not ui then return end end
    if not B.shown() then B.hide(b); return end
    local gs = B.groups(b)
    local blocks, nrows = {}, 0
    for _, g in ipairs(gs) do
        local l = lists[g]
        if #l > 0 then
            local rows = {}
            for i = 1, math.min(#l, st.groups[g].max) do rows[i] = l[i] end
            blocks[#blocks + 1] = {g = g, rows = rows}
            nrows = nrows + #rows
        end
    end
    if #blocks == 0 then B.hide(b); return end
    if nrows > #ui.name then B.build(b, nrows); ui = b.ui end

    local size = B.size(b)
    local k = size / 18
    local th = B.theme(b)
    local sk = B.skin(b)
    local way, lim = B.way(b), B.lines(b)
    local tile, card = sk.lay == 'tile', sk.bg == 'card' and not way.diag
    local border = sk.bg ~= 'none' and not sk.bgc and not st.border_off and th.border or false
    local bw = border and math.max(1, U.round(border[5] * k * (card and 0.5 or 1))) or 0
    local pad = U.round(4 * k)
    if sk.bg == 'card' then pad = U.round(3 * k) end
    local ggap = U.round(5 * k)
    local w = U.round(st.width * k)
    local headh = st.headers and U.round(size * 0.85) or 0
    local fs = math.max(6, U.round(size * 0.47))
    local hfs = math.max(6, U.round(size * 0.42))
    local sfs = math.max(6, U.round(size * 0.42))        -- the second line's words
    local subh = U.round(sfs * 1.6)
    local xres, yres = screen()
    local iw = tile and U.round(size * 2.3) or w - bw * 2 - pad * 2
    local bars = sk.bar or st.bars
    local barh = math.max(2, U.round((sk.bh or 3) * k))
    local isz = tile and U.round(size * 1.7) or sk.lay == 'stack' and U.round(size * 25 / 18) or size     -- the icon (the plugin's timers were 25 high)
    local rowh = tile and isz + U.round(fs * 1.7) + barh + 1 or isz
    local rgap = card and pad * 2 + bw * 2 + U.round(2 * k) or sk.back == 'strip' and U.round(2 * k) or bars == 'full' and sk.bar and 1 or 0
    -- (1.6.4) the second line wraps (at commas and spaces) onto up to st.sub_lines lines, instead of being cut short
    local sroom = math.max(8, math.floor((iw - (st.icons and isz + U.round(3 * k) or 0) - U.round(4 * k)) / (sfs * 0.68)))
    local most = math.max(1, math.min(3, tonumber(st.sub_lines) or 3))
    for _, blk in ipairs(blocks) do
        for _, e in ipairs(blk.rows) do
            if e.sub and not tile then
                local txt = e.sub:gsub('/t%f[%A]', '/tick')
                -- whole effects kept together: it breaks between them (after a comma), or between words if there are no commas
                local parts = {}
                if txt:find(',', 1, true) then for q in (txt .. ','):gmatch('%s*(.-),') do if q ~= '' then parts[#parts + 1] = q .. ',' end end
                    parts[#parts] = parts[#parts]:gsub(',$', '')
                else for q in txt:gmatch('%S+') do parts[#parts + 1] = q end end
                local lines, cur = {}, ''
                local gap = txt:find(',', 1, true) and ' ' or (txt:find('   ', 1, true) and '   ' or ' ')
                for _, word in ipairs(parts) do
                    local try = cur == '' and word or (cur .. gap .. word)
                    if #try <= sroom or cur == '' then cur = try else lines[#lines + 1] = cur; cur = word end
                end
                if cur ~= '' then lines[#lines + 1] = cur end
                local cut = #lines > most
                while #lines > most do table.remove(lines) end
                for i, l in ipairs(lines) do if #l > sroom then lines[i] = l:sub(1, math.max(1, sroom - 2)):gsub('%s+$', '') .. '..'; cut = true end end
                if cut and not lines[#lines]:find('%.%.$') then lines[#lines] = lines[#lines]:sub(1, math.max(1, sroom - 2)):gsub('[,%s]+$', '') .. '..' end
                e.sub_lines, e.sub_cut = lines, cut or nil
            end
        end
    end
    local w, h, cards = B.place(blocks, {way = way, wrap = lim.wrap, step = U.round(lim.step * k), colw = iw, cgap = card and rgap or U.round(8 * k),
        bw = bw, pad = pad, size = rowh, rgap = rgap, subh = tile and 0 or subh, headh = headh + (card and headh > 0 and bw + pad or 0), ggap = ggap, xres = xres})
    if card then                                           -- a card round every timer
        cards = {}
        for _, blk in ipairs(blocks) do
            for i, e in ipairs(blk.rows) do
                local hh = rowh + (e.sub and not tile and subh * #(e.sub_lines or {1}) or 0)
                cards[#cards + 1] = {x = blk.cell[i].x - bw - pad, y = blk.cell[i].y - bw - pad, w = iw + (bw + pad) * 2, h = hh + (bw + pad) * 2}
            end
        end
    end
    local ax, ay = B.anchor(b)
    local c = b.key ~= 'panel' and st.groups[b.key]
    if c and c.grow_fix then ay = ay + h; B.set_anchor(b, ax, ay); c.grow_fix = nil; S.later() end   -- once: keep its top edge
    local x, y = way.left and ax - w or ax, way.up and ay - h or ay
    x = U.clamp(x, 0, math.max(0, xres - w)); y = U.clamp(y, 0, math.max(0, yres - h))
    b.geo, b.cards, b.diag, b.tile = {x = x, y = y, w = w, h = h}, cards, way.diag, tile

    local bgc = sk.bgc or th.bg
    local bga = math.floor((bgc[4] or 255) * st.bg_opacity / 100)
    local function frame(bg, e, x, y, w, h)
        box_at(bg, x + bw, y + bw, w - bw * 2, h - bw * 2, bgc, bga)
        if border then
            local c = border
            box_at(e[1], x, y, w, bw, c); box_at(e[2], x, y + h - bw, w, bw, c)
            box_at(e[3], x, y + bw, bw, h - bw * 2, c); box_at(e[4], x + w - bw, y + bw, bw, h - bw * 2, c)
        else
            for i = 1, 4 do e[i]:hide() end
        end
    end
    if sk.bg == 'none' then                                -- nothing behind the timers
        ui.bg:hide()
        for i = 1, 4 do ui.edge[i]:hide() end
        for i, q in ipairs(cards or {}) do q.x, q.y = q.x + x, q.y + y end
        for i = 1, #ui.card do for q = 1, 5 do ui.card[i][q]:hide() end end
    elseif cards then
        ui.bg:hide()
        for i = 1, 4 do ui.edge[i]:hide() end
        for i, q in ipairs(cards) do
            q.x, q.y = q.x + x, q.y + y
            local o = ui.card[i]
            frame(o[5], o, q.x, q.y, q.w, q.h)
        end
        for i = #cards + 1, #ui.card do for q = 1, 5 do ui.card[i][q]:hide() end end
    else
        frame(ui.bg, ui.edge, x, y, w, h)
    end

    local ri, hi = 0, 0
    b.rows = {}
    local wait = ui.from and now < ui.from                 -- its pictures are still being read
    if wait then B.fast = true end
    local blink = (now * 2.5) % 1 < 0.5
    local hl_row = nil
    for _, blk in ipairs(blocks) do
        if st.headers then
            hi = hi + 1
            local o = ui.head[hi]
            o:font(st.font); o:size(hfs); o:color(GOLD[1], GOLD[2], GOLD[3]); o:text(tile and TITLE[blk.g] or D.fit_header(D.header(blk.g), iw, hfs)); text_op(o)
            o:pos(x + blk.hx, y + blk.hy + U.round((headh - hfs * 1.55) / 2)); o:show()
        end
        local col = st.bar_colors == 'theme' and (th.border or th.btn_on) or st.colors[blk.g]
        for i, e in ipairs(blk.rows) do
            ri = ri + 1
            local ix, ry = x + blk.cell[i].x, y + blk.cell[i].y
            b.rows[ri] = {x = ix, y = ry, w = iw, h = rowh + (e.sub and not tile and subh * #(e.sub_lines or {1}) or 0), e = e, g = blk.g}
            if B.hover and B.hover.box == b.key and B.hover.row == ri then hl_row = b.rows[ri] end
            -- icon
            local nx = ix
            local path = st.icons and R.row_icon(e, blk.g)
            if tile then path = R.row_icon(e, blk.g) elseif st.icons then nx = ix + isz + U.round(3 * k) end
            if path then
                local ic = ui.icon[ri]
                ic:path(path); ic:pos(tile and ix + U.round((iw - isz) / 2) + 1 or ix, ry + 1); ic:size(isz - 2, isz - 2); ic:alpha(math.floor((e.dim and 170 or 255) * OP)); ic:show()
            else
                ui.icon[ri]:hide()
            end
            -- bar
            local frac = 1
            if e.left and e.total and e.total > 0 and not e.up then frac = U.clamp(e.left / e.total, 0, 1) end
            local warn = e.left and not e.up and e.left <= st.warn
            if e.full then warn = true end                     -- READY lines blink
            if e.left and e.left < 10 and (st.decimals or (warn and st.blink)) then B.fast = true end
            local fa = (not e.left or e.up) and 110 or 230
            if warn and st.blink and blink then fa = 90 end
            local track = sk.track or th.cells or {255, 255, 255, 18}
            local recast = blk.g == 'recasts' or blk.g == 'menu' or e.next
            local col = (sk.ramp or st.bar_colors == 'time') and B.ramp(e, frac, recast, sk.ramp) or col
            local part = sk.ramp and recast and e.left and 1 - frac or frac       -- (the plugin's recasts filled up)
            local bx, bwid = nx, ix + iw - nx
            local by, bh = ry + rowh - barh - 1, barh
            if bars == 'full' then by, bh, fa = ry + 1, rowh - 2, math.floor(fa * (sk.fa or 0.45)) end
            local tr, fi, ov, bk, cp = ui.track[ri], ui.fill[ri], ui.over[ri], ui.back[ri], ui.caps[ri]
            if bk then
                if wait or sk.back == 'frame' and e.nobar then bk:hide()
                elseif sk.back == 'strip' then box_at(bk, ix - pad, ry, iw + pad * 2, rowh + (e.sub and subh * #(e.sub_lines or {1}) or 0), th.bg, math.floor(math.max(170, th.bg[4]) * st.bg_opacity / 100))
                else box_at(bk, bx, by, bwid, bh, th.border or {200, 200, 210}, 255); bx, by, bwid, bh = bx + 1, by + 1, bwid - 2, bh - 2 end
            end
            local fw = math.min(bwid, math.max(1, U.round(bwid * part)))
            if e.nobar or bars == 'none' or wait then
                tr:hide(); fi:hide()
                if ov then ov:hide() end
                if cp then for q = 1, 4 do cp[q]:hide() end end
            elseif cp then                                 -- round ends: a half circle each side, for the bar and for what's left of it
                local r = math.floor(bh / 2)
                box_at(cp[1], bx, by, r, bh, track); box_at(tr, bx + r, by, bwid - r * 2, bh, track); box_at(cp[2], bx + bwid - r, by, r, bh, track)
                if part > 0 then
                    local mid = math.floor((bwid - r * 2) * part)
                    box_at(cp[3], bx, by, r, bh, col, fa); box_at(cp[4], bx + r + mid, by, r, bh, col, fa)
                    if mid > 0 then box_at(fi, bx + r, by, mid, bh, col, fa) else fi:hide() end
                else fi:hide(); cp[3]:hide(); cp[4]:hide() end
            else
                box_at(tr, bx, by, bwid, bh, track)
                if part <= 0 then fi:hide()
                elseif sk.glow then local g = U.round(bh * 2); box_at(fi, bx, by - g, fw, bh + g * 2, col, fa)
                elseif sk.twin then fw = math.min(bwid, math.max(2, fw + (bwid - fw) % 2)); box_at(fi, bx + (bwid - fw) / 2, by, fw, bh, col, fa)
                else box_at(fi, bx, by, fw, bh, col, fa) end
                if ov then box_at(ov, bx, by, bwid, bh, {255, 255, 255}, 255) end
            end
            -- words
            local ts = e.ts or (e.up and ('+' .. U.fmt(e.left)) or U.fmt(e.left))
            if e.next and not e.ts and not tile then ts = 'Next ' .. ts end
            local ty = ry + U.round(((bars == 'under' and rowh - barh or rowh) - fs * 1.55) / 2)
            local tcol = sk.wordcol and not e.dim and e.left and B.ramp(e, frac, recast) or WHITE
            if warn and e.left then tcol = e.left <= 3 and RED or ORANGE end
            if e.tcol then tcol = e.tcol end
            local to = ui.time[ri]
            to:font(st.font); to:size(fs); to:color(tcol[1], tcol[2], tcol[3]); to:text(ts)
            if tile then to:pos(ix + U.round((iw - B.wide(ts, fs)) / 2), ry + isz)
            else to:pos(-(xres - (ix + iw) + (cp and U.round(4 * k) or 0)), ty) end
            text_op(to); to:show()
            local px = cp and nx + U.round(5 * k) or sk.bar == 'full' and nx + U.round(3 * k) or nx      -- (a little off the bar's end)
            local nm = tile and (path and '' or B.fit(e.name, sfs, iw)) or B.fit(e.name, fs, ix + iw - px - B.wide(ts, fs) - fs * 0.6 - (cp and 4 * k or 0))      -- shortened only if it would run into the time
            if nm ~= e.name then b.rows[ri].cut = true end
            b.rows[ri].ts = ts
            local no = ui.name[ri]
            local ncol = e.col or (e.dim and GREY) or sk.wordcol and U.lighter(st.bar_colors == 'theme' and (th.border or th.btn_on) or st.colors[blk.g]) or WHITE
            no:font(st.font); no:size(tile and sfs or fs); no:color(ncol[1], ncol[2], ncol[3]); no:text(nm)
            no:pos(tile and ix + U.round((iw - B.wide(nm, sfs)) / 2) or px, tile and ry + U.round((isz - sfs * 1.55) / 2) or ty); text_op(no)
            if nm ~= '' then no:show() else no:hide() end
            local so = ui.sub[ri]
            if e.sub and not tile then
                -- (1.6.4) already wrapped to fit: one, two or three lines (st.sub_lines)
                local st_ = table.concat(e.sub_lines or {e.sub}, '\n')
                if e.sub_cut then b.rows[ri].cut = true end
                so:font(st.font); so:size(sfs); so:color(SUBCOL[1], SUBCOL[2], SUBCOL[3]); so:text(st_)
                so:pos(nx + U.round(4 * k), ry + rowh - (sk.lay == 'stack' and 0 or U.round(2 * k))); text_op(so); so:show()
            else
                so:hide()
            end
        end
    end
    if hl_row then box_at(ui.hl, hl_row.x - 1, hl_row.y, hl_row.w + 2, hl_row.h, {255, 255, 255}, 28)
    else ui.hl:hide() end
    for i = ri + 1, #ui.name do
        ui.name[i]:hide(); ui.time[i]:hide(); ui.icon[i]:hide(); ui.track[i]:hide(); ui.fill[i]:hide()
        if ui.sub[i] then ui.sub[i]:hide() end
        if ui.back[i] then ui.back[i]:hide() end
        if ui.over[i] then ui.over[i]:hide() end
        for _, o in ipairs(ui.caps[i] or {}) do o:hide() end
    end
    for i = hi + 1, #ui.head do ui.head[i]:hide() end
end

function B.draw_all(now)
    local lists = {}
    B.fast = false
    OP = (st.opacity or 100) / 100
    if not B.shown() then
        B.retire(true)
        for _, b in pairs(B.boxes) do B.hide(b) end
        if B.tipo then B.tipo:hide() end
        return
    end
    for _, g in ipairs(GROUPS) do lists[g] = st.groups[g].where ~= 'hide' and D.list(g, now) or {} end
    for _, b in pairs(B.boxes) do B.draw(b, now, lists) end
    B.tip()
end

-- the hover box: a timer's full name, its value(s) and how they were worked out
local function wrap(line, n)
    local out, cur = {}, ''
    for w in line:gmatch('%S+') do
        if #cur > 0 and #cur + 1 + #w > n then out[#out + 1] = cur; cur = w
        else cur = (#cur > 0 and (cur .. ' ') or '') .. w end
    end
    if #cur > 0 then out[#out + 1] = cur end
    return out
end
function B.tip()
    local h = B.hover
    local b = h and st.hover_details ~= false and B.boxes[h.box]
    local row = b and b.rows and b.rows[h.row]
    local e = row and row.e
    if not e or not (e.info or e.sub or row.cut) or B.no_tip then
        if B.tipo then B.tipo:hide() end
        return
    end
    if not B.tipo then
        B.tipo = texts.new('', {pos = {x = 0, y = 0},
            text = {font = st.font, size = 10, alpha = 255, red = 235, green = 235, blue = 235,
                stroke = {width = 1, alpha = 180, red = 0, green = 0, blue = 0}},
            bg = {visible = true, alpha = 230, red = 0, green = 0, blue = 0},
            flags = {draggable = false, bold = true}, padding = 6})
    end
    local o = B.tipo
    local th = B.theme(b)
    local fs = math.max(8, U.round(B.size(b) * 0.47))
    local lines = {e.name .. (row.ts and row.ts ~= '' and ('   ' .. row.ts) or '')}
    if e.sub then
        lines[#lines + 1] = '\\cs(150,215,255)' .. e.sub:gsub('/t%f[%A]', '/tick') .. '\\cr'
    end
    if e.info then
        for part in e.info:gmatch('[^\n]+') do
            for _, l in ipairs(wrap(part, 58)) do lines[#lines + 1] = '\\cs(190,190,190)' .. l .. '\\cr' end
        end
    end
    local bg = th.bg or {0, 0, 0}
    o:font(st.font); o:size(fs); o:text(table.concat(lines, '\n'))
    o:bg_color(bg[1], bg[2], bg[3]); o:bg_alpha(math.max(210, bg[4] or 0))
    local xres = windower.get_windower_settings().ui_x_res
    local tw = 0
    for _, l in ipairs(lines) do tw = math.max(tw, #(l:gsub('\\c[sr]%b()', ''):gsub('\\cr', ''))) end
    tw = tw * fs * 0.62 + 12
    local x, y = b.geo.x + b.geo.w + 6, row.y
    if b.diag or b.geo.w > st.width * B.size(b) / 18 * 1.5 then   -- timers beside it: the details go under it, or over it near the bottom
        local tall = (#lines * fs * 1.7) + 12
        x, y = math.max(0, math.min(row.x, xres - tw)), row.y + row.h + 8
        if y + tall > windower.get_windower_settings().ui_y_res then y = math.max(0, row.y - tall - 6) end
    elseif x + tw > xres then x = math.max(0, b.geo.x - tw - 6) end
    o:pos(x, y); o:show()
end

function B.at(x, y)              -- the box under the mouse, and the row
    for _, k in ipairs({'buffs', 'debuffs', 'party', 'target', 'recasts', 'sleep', 'others', 'menu', 'panel'}) do
        local b = B.boxes[k]
        if b.geo and inside(b.geo, x, y) then
            local on = not b.cards                 -- diagonal: only the timers themselves, not the empty corners
            for _, q in ipairs(b.cards or {}) do on = on or inside(q, x, y) end
            if on then
                local wide = b.tile or b.geo.w > st.width * B.size(b) / 18 * 1.5
                for i, r in ipairs(b.rows or {}) do
                    if y >= r.y and y < r.y + r.h and (not wide or inside(r, x, y)) then return b, i, r end
                end
                return b
            end
        end
    end
end

----------------------------------------------------------------------------- the settings window
-- Drawn by view.lua (the window of SynergyPlus): Windower texts only, so it sits above other addons' words and pictures.
local W = require('view')
W.WIDTH, W.HEIGHT, W.MINI = 640, 537, 200
W.tab, W.top = 'look', 0
W.TITLE = 31                                        -- the title bar's height: ontop.lua always leaves that to this window
local WHERE_NAME = {panel = 'Main panel', own = 'Own box', hide = 'Hidden'}
local SORT_NAME = {time = 'Time left', name = 'Name', order = 'As cast'}

local A = {sel = 'panel', list = 'names'}           -- what the window's buttons do
function W.use()                                    -- the window's own place, size and theme
    if not st then return end
    st.win.theme, st.win.font = st.theme, 'Segoe UI'
    if W.sm then st.win.sm = W.sm end
    W.settings(st.win)
end
W.on_measured = function() S.later() end
function A.changed(rebuild)
    S.save()
    if rebuild then B.build_all(); B.grew = true end       -- (new words draw over the window: it's made again too)
    W.use()
    W.dirty = true; M.dirty = true
end
function W.open_up()
    if not st then return end
    W.use()
    W.drop, W.top = nil, 0
    TMR_PICKING = st.list_mode == 'white'
    TMR_WINDOW_OPEN = true
    W.show()
    require('ontop').focus()
end
do local park = W.close
    function W.close()
        TMR_PICKING, TMR_WINDOW_OPEN, W.drop = false, false, nil
        if W.open and D.demo then D.demo = false; M.dirty = true end      -- the demo ends with the window
        park()
    end
end
function W.toggle() if W.open then W.close() else W.open_up() end end

do
    local C, V = W.C, W.U
    local function set(k, v, rebuild) return function() st[k] = v; A.changed(rebuild) end end
    local function flip(k) return function() st[k] = not st[k]; A.changed() end end
    ---- the pieces
    -- (1.7.0) every word of a label starts with a capital: "Only My Debuffs"
    local function tc(t) return type(t) == 'string' and (t:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) or t end
    W.tc = tc
    local function card(p, x, y, w, h, title)        -- a framed part of the page
        p.fill(x, y, w, h, p.edge); p.fill(x, y, w, h, V.mix(p.bg, p.bcol, 0.05), 1)
        if title then p.lab(x + 12, y + 13, tc(title), 9.5, C.GOLD) end
    end
    local function switch(p, x, y, w, name, label, on, act, tip)
        if p.hover == name then p.fill(x + 4, y, w - 8, 21, p.hov) end
        p.lab(x + 12, y + 10.5, tc(label), 9, on and C.WHITE or C.GREY)
        p.fill(x + w - 44, y + 4, 32, 13, on and {60, 160, 80} or p.edge)
        p.fill(on and x + w - 25 or x + w - 43, y + 5, 12, 11, on and C.WHITE or C.GREY)
        p.hit(x + 4, y, w - 8, 21, name, act, tip)
    end
    local function stepper(p, x, y, w, name, value, less, more, tip)
        p.button(x, y, 22, 20, name .. '-', '-', less, false, nil, tip, 9)
        p.fill(x + 22, y, w - 44, 20, p.edge); p.fill(x + 22, y + 1, w - 44, 18, p.bg)
        p.lab(x + w / 2, y + 10, value, 9, C.WHITE, 'c')
        p.button(x + w - 22, y, 22, 20, name .. '+', '+', more, false, nil, tip, 9)
    end
    local function stepped(t, k, d, lo, hi, after)
        return function() t[k] = V.clamp(t[k] + d, lo, hi); if after then after() end A.changed() end
    end
    local function choices(p, x, y, w, name, list, cur, pick, tip)      -- a few side by side, one lit
        local bw = (w - (#list - 1) * 4) / #list
        for i, q in ipairs(list) do
            p.button(x + (i - 1) * (bw + 4), y, bw, 20, name .. q[1], q[2], function() pick(q[1]) end, cur == q[1], nil, q[3] or tip)
        end
    end
    -- a dropdown: what's chosen, and a list that opens over the page. list: {value, words}
    local function drop(p, x, y, w, name, list, cur, pick, tip, cols)
        local words = '?'
        for _, q in ipairs(list) do if q[1] == cur then words = q[2] end end
        local open = W.drop and W.drop.name == name
        local hot = open or p.hover == name
        p.fill(x, y, w, 20, hot and p.bcol or p.edge); p.fill(x, y, w, 20, hot and p.hov or p.tile, 1)
        p.lab(x + 8, y + 10, V.cut(words, 8.5, w - 28), 8.5, C.WHITE)
        p.lab(x + w - 11, y + 9.5, 'v', 8, hot and C.GOLD or C.GREY, 'c')
        p.hit(x, y, w, 20, name, function() W.drop = not open and {name = name} or nil end, tip)
        if open then W.drop = {name = name, x = x, y = y, w = w, list = list, cur = cur, pick = pick, cols = cols or 1} end
    end
    local function drop_list(p)                      -- drawn last, over the rest
        local d = W.drop
        if not d or not d.list then return end
        local each = math.max(d.w, d.cols > 1 and 96 or 0)
        local lines = math.ceil(#d.list / d.cols)
        local w, h = each * d.cols + 8, lines * 20 + 8
        local x = V.clamp(d.x, 6, p.w - w - 6)
        local y = d.y + 22
        if y + h > W.HEIGHT - 6 then y = math.max(34, d.y - h - 2) end
        p.cover(x - 2, y - 2, w + 4, h + 4)
        p.fill(x, y, w, h, p.bcol); p.fill(x, y, w, h, V.mix(p.bg, {0, 0, 0}, 0.25), 1)
        p.hit(x, y, w, h, 'drop_back')
        for i, q in ipairs(d.list) do
            local cx, cy = x + 4 + math.floor((i - 1) / lines) * each, y + 4 + (i - 1) % lines * 20
            local name, on = 'drop_' .. i, q[1] == d.cur
            if p.hover == name then p.fill(cx, cy, each, 20, p.hov) elseif on then p.fill(cx, cy, each, 20, p.edge) end
            p.lab(cx + 8, cy + 10, V.cut(q[2], 8.5, each - (q[4] and 70 or 12)), 8.5, on and C.GOLD or C.WHITE)
            if q[4] then q[4](p, cx + each - 60, cy + 2) end
            p.hit(cx, cy, each, 20, name, function() W.drop = nil; d.pick(q[1]) end, q[3])
        end
    end
    local function row(p, x, y, label, tip_name) p.lab(x + 12, y + 10, tc(label), 9, p.soft) end
    local function theme_list(first)
        local t = first and {{'', first}} or {}
        for _, n in ipairs(theme_names) do t[#t + 1] = {n, U.nice(n)} end
        return t
    end
    -- a small picture of each skin beside its name (54 x 16)
    local function skin_pic(n, sk)
        return function(p, x, y)
            local tall, dark = sk.lay == 'stack', {0, 0, 0}
            local G, O, R3 = {60, 200, 80}, {240, 160, 50}, C.RED
            local col = sk.ramp and G or p.bcol
            local ic = V.mix(p.bcol, {255, 255, 255}, 0.45)
            if sk.bg ~= 'none' then
                p.fill(x, y, 54, 16, sk.bgc and dark or p.bcol)
                if not sk.bgc then p.fill(x, y, 54, 16, p.bg, 1) end
            end
            if sk.lay == 'tile' then
                for i = 0, 2 do p.fill(x + 6 + i * 16, y + 2, 9, 8, ic); p.fill(x + 6 + i * 16, y + 11, 9 - i * 3, 3, col) end
                return
            end
            if sk.back == 'strip' then for i = 0, 4 do p.fill(x + i * 11, y + 1, 11, 14, V.mix(dark, p.bg, i * 0.22)) end end
            p.fill(x + 3, y + 3, tall and 10 or 8, tall and 10 or 8, ic)
            local bx, w = x + 16, 35
            if n == 'words' then p.fill(bx, y + 5, 20, 3, C.TEAL); p.fill(bx + 26, y + 5, 9, 3, C.GOLD); return end
            if sk.bar == 'full' then
                p.fill(bx, y + 2, w, 12, dark)
                if n == 'fade' then for i = 0, 3 do p.fill(bx + i * 7, y + 2, 7, 12, V.mix(dark, col, 0.25 + i * 0.25)) end
                elseif n == 'pill' then p.fill(bx + 2, y + 2, 20, 12, col); p.fill(bx, y + 5, 25, 6, col)
                else
                    p.fill(bx, y + 2, 25, 12, col)
                    if n == 'glossy' then p.fill(bx, y + 2, 25, 5, V.mix(col, {255, 255, 255}, 0.45))
                    else for i = 0, 2 do p.fill(bx + 4 + i * 8, y + 2, 4, 12, V.mix(col, {255, 255, 255}, 0.4)) end end
                end
                return
            end
            p.fill(bx, y + 3, 18, 2.5, C.GREY)
            local h = tall and 5 or 3
            local by = y + 13 - h
            if sk.back == 'frame' then p.fill(bx - 1, by - 1, w + 2, h + 2, C.WHITE) end
            p.fill(bx, by, w, h, dark)
            if n == 'blocks' then for i = 0, 3 do p.fill(bx + i * 6, by, 4, h, col) end
            elseif n == 'twin' then p.fill(bx + 9, by, 17, h, col)
            elseif n == 'neon' then p.fill(bx, by - 1.5, 24, h + 3, V.mix(p.bg, col, 0.45)); p.fill(bx, by, 24, h, V.mix(col, {255, 255, 255}, 0.5))
            else p.fill(bx, by, 24, h, col) end
        end
    end
    local function skin_list(first)
        local t = first and {{'', first}} or {}
        for _, n in ipairs(B.SKIN_NAMES) do t[#t + 1] = {n, B.SKINS[n].name, B.SKINS[n].tip, skin_pic(n, B.SKINS[n])} end
        return t
    end
    local function way_list(first)
        local t = first and {{'', first}} or {}
        for _, v in ipairs(B.WAYS) do t[#t + 1] = {v, B.WAY[v].name} end
        return t
    end
    -- a small picture of which way it grows: the gold corner stays where it is
    local function sketch(p, x, y, w, h, way, wrap)
        p.fill(x, y, w, h, p.edge); p.fill(x, y, w, h, p.bg, 1)
        local n, cw, ch = 5, way.across and 42 or way.diag and 60 or 72, 8
        local per = wrap > 0 and wrap or n
        for i = n, 1, -1 do
            local a, b = (i - 1) % per, math.floor((i - 1) / per)
            local c, r = a, b
            if not way.across then c, r = b, a end
            if way.diag then c, r = i - 1, i - 1 end
            local dx, dy = way.diag and 26 or cw + 4, 11
            local px = way.left and x + w - 14 - cw - c * dx or x + 14 + c * dx
            local py = way.up and y + h - 11 - ch - r * dy or y + 11 + r * dy
            if px >= x + 3 and px + cw <= x + w - 3 and py >= y + 3 and py + ch <= y + h - 3 then
                p.fill(px, py, cw, ch, V.mix(p.bg, p.bcol, 0.95 - i * 0.14))
            end
        end
        local gx, gy = way.left and x + w - 9 or x + 6, way.up and y + h - 9 or y + 6
        p.fill(way.left and gx - 16 or gx, way.up and gy + 1 or gy, 19, 2.5, C.GOLD); p.fill(way.left and gx + 0.5 or gx, way.up and gy - 13 or gy, 2.5, 16, C.GOLD)
    end
    -- direction, timers per line and step, for the main panel or one box
    local function grow_rows(p, x, y, w, b, t, first)
        local key, way = b.key, B.way(b)
        local mine = key == 'panel' or t.grow ~= ''
        row(p, x, y, 'Direction')
        drop(p, x + w - 172, y, 160, 'way_' .. key, way_list(first), t.grow, function(v) B.set_grow(b, v); A.changed(true) end,
            'Which way it gets bigger as timers come in. The gold corner stays where it is.')
        local lim = B.lines(b)
        row(p, x, y + 25, way.diag and 'Step to the side' or way.across and 'Timers per line' or 'Timers per column')
        if not mine then p.lab(x + w - 12, y + 35, 'same as the main panel', 8.5, C.DIM, 'r')
        elseif way.diag then
            stepper(p, x + w - 112, y + 25, 100, 'step_' .. key, tostring(lim.step), stepped(t, 'step', -5, 0, 300), stepped(t, 'step', 5, 0, 300), 'How far each timer moves over from the one before')
        else
            stepper(p, x + w - 112, y + 25, 100, 'wrap_' .. key, lim.wrap == 0 and (way.across and 'screen' or 'all') or tostring(lim.wrap), stepped(t, 'wrap', -1, 0, 20), stepped(t, 'wrap', 1, 0, 20),
                way.across and 'A new line starts after this many ("screen": only where the screen ends)' or 'A new column starts after this many ("all": always one column)')
        end
    end
    ---- the pages
    local function look_page(p)
        local L, R2, w, y = 12, 324, 304, 70
        card(p, L, y, w, 208, 'Skin, colours and size')
        local r = y + 26
        row(p, L, r, 'Skin'); drop(p, L + 132, r, 160, 'skin', skin_list(), st.skin, function(v) st.skin = v; A.changed(true) end, B.SKINS[st.skin].tip, 2)
        r = r + 25
        row(p, L, r, 'Theme'); drop(p, L + 132, r, 160, 'theme', theme_list(), st.theme, function(v) S.apply_theme(v); A.changed() end, 'The colours of everything here. Boxes of their own can have another (Boxes).', 4)
        row(p, L, r + 25, 'Size'); stepper(p, L + 192, r + 25, 100, 'size', tostring(st.size), stepped(st, 'size', -1, 10, 48), stepped(st, 'size', 1, 10, 48), 'The main panel. Ctrl + mouse wheel over any box does the same for that box.')
        row(p, L, r + 50, 'Width'); stepper(p, L + 192, r + 50, 100, 'width', tostring(st.width), stepped(st, 'width', -10, 120, 500), stepped(st, 'width', 10, 120, 500), 'How wide one timer is')
        row(p, L, r + 75, 'Opacity'); stepper(p, L + 192, r + 75, 100, 'opacity', st.opacity .. '%', stepped(st, 'opacity', -10, 10, 100), stepped(st, 'opacity', 10, 10, 100), 'Everything in the boxes')
        row(p, L, r + 100, 'Background'); stepper(p, L + 192, r + 100, 100, 'bg', st.bg_opacity .. '%', stepped(st, 'bg_opacity', -10, 0, 100), stepped(st, 'bg_opacity', 10, 0, 100), 'Only the colour behind the timers')
        switch(p, L, r + 125, w, 'border', 'Border', not st.border_off, function() st.border_off = not st.border_off; A.changed() end, 'Round every box. Off stays off when you pick another theme')

        card(p, R2, y, w, 208, 'Bars and time')
        r = y + 26
        row(p, R2, r, 'Bars')
        if B.SKINS[st.skin].bar then p.lab(R2 + 292, r + 10, 'Set By The Skin', 8.5, C.DIM, 'r') else choices(p, R2 + 112, r, 180, 'bars_', {{'under', 'Under'}, {'full', 'Full'}, {'none', 'None'}}, st.bars, function(v) st.bars = v; A.changed() end, 'A thin bar under the name, one behind the whole line, or none') end
        row(p, R2, r + 25, 'Bar colours')
        if B.SKINS[st.skin].ramp then p.lab(R2 + 292, r + 35, 'Set By The Skin', 8.5, C.DIM, 'r')
        else choices(p, R2 + 112, r + 25, 180, 'barc_', {{'group', 'Per Kind'}, {'theme', 'Theme'}, {'time', 'By Time'}}, st.bar_colors, function(v) st.bar_colors = v; A.changed() end, 'A colour for each kind of timer, the theme\'s, or green, orange and red by the time left') end
        row(p, R2, r + 50, 'Turns orange at'); stepper(p, R2 + 192, r + 50, 100, 'warn', st.warn .. ' s', stepped(st, 'warn', -1, 0, 60), stepped(st, 'warn', 1, 0, 60), 'Seconds left when a timer turns orange (red under 3)')
        switch(p, R2, r + 76, w, 'blink', 'Blink when it runs out', st.blink, flip('blink'))
        switch(p, R2, r + 100, w, 'decimals', 'Tenths of a second under 10', st.decimals, flip('decimals'))

        y = 286; r = y + 26
        card(p, L, y, w, 158, 'Icons and titles')
        switch(p, L, r, w, 'icons', 'Icons', st.icons, flip('icons'))
        switch(p, L, r + 25, w, 'headers', 'Titles (Buffs, Recasts...)', st.headers, flip('headers'))
        local using = R.mode and (R.mode == 'xipivot' and ('XIPivot: ' .. tostring(R.xip_name)) or R.mode) or '?'
        row(p, L, r + 50, 'Icon pack'); drop(p, L + 132, r + 50, 160, 'pack', {{'auto', 'Auto'}, {'xipivot', 'XIPivot'}, {'xivparty', 'XivParty'}, {'game', 'The game\'s own'}}, st.icon_set,
            function(v) st.icon_set = v; R.pick(); A.changed(true) end, 'In use now: ' .. using)
        row(p, L, r + 75, 'Recast icons'); drop(p, L + 132, r + 75, 160, 'ric', {{'menu', 'From the game\'s menus'}, {'status', 'Of the status they give'}}, st.recast_icons, function(v) st.recast_icons = v; A.changed(true) end)
        row(p, L, r + 100, 'Debuff icons'); drop(p, L + 132, r + 100, 160, 'dic', {{'xivparty', 'XivParty'}, {'same', 'Same as buffs'}}, st.debuff_icons, function(v) st.debuff_icons = v; R.have_x = {}; A.changed() end)

        card(p, R2, y, w, 158, 'Which way the main panel grows')
        grow_rows(p, R2, r, w, B.boxes.panel, st)
        sketch(p, R2 + 12, r + 54, w - 24, 70, B.WAY[st.grow], B.WAY[st.grow].diag and 0 or st.wrap)
    end
    local function box_page(p)
        card(p, 12, 70, 616, 244)
        for _, h in ipairs({{54, 'Timers'}, {182, 'Where'}, {290, 'Direction'}, {436, 'At most'}, {534, 'Sorted by'}}) do p.lab(h[1], 82, h[2], 8, C.GREY) end
        local order = S.order()
        local function line(i, g)
            local y = 92 + (i - 1) * 24
            local name, c = 'box_' .. g, st.groups[g]
            if A.sel == g then p.fill(16, y, 608, 23, p.edge) elseif p.hover == name then p.fill(16, y, 608, 23, p.hov) end
            p.hit(16, y, 608, 23, name, function() A.sel = g; A.changed() end, 'Click for its theme, size and the rest, below')
            local col = c and st.colors[g] or p.bcol
            p.fill(42, y + 6, 5, 11, col)
            p.lab(54, y + 11.5, c and LONG[g] or 'Main panel', 9, A.sel == g and C.GOLD or C.WHITE)
            return y + 1.5, c
        end
        local y = line(1, 'panel')
        drop(p, 284, y, 140, 'bway_panel', way_list(), st.grow, function(v) B.set_grow(B.boxes.panel, v); A.sel = 'panel'; A.changed(true) end, 'Which way the main panel grows')
        for i, g in ipairs(order) do
            local c
            y, c = line(i + 1, g)
            if i > 1 then
                p.button(19, y + 1, 18, 18, 'up_' .. g, '^', function()
                    order[i], order[i - 1] = order[i - 1], order[i]
                    st.order = table.concat(order, ','); A.changed(true)
                end, false, nil, 'Move it up the list')
            end
            drop(p, 176, y, 100, 'where_' .. g, {{'panel', WHERE_NAME.panel}, {'own', WHERE_NAME.own}, {'hide', WHERE_NAME.hide}}, c.where, function(v)
                if v == 'own' and c.where ~= 'own' then       -- a new own box starts beside the panel
                    local pb = B.boxes.panel.geo
                    if pb then c.x, c.y = B.corner(B.boxes[g], {x = pb.x + pb.w + 8, y = pb.y, w = U.round(st.width * st.size / 18), h = pb.h}) end
                    c.size = st.size
                end
                c.where = v; A.sel = g; A.changed(true)
            end, 'In the main panel, in a box of its own, or not shown')
            if c.where == 'own' then
                drop(p, 284, y, 140, 'bway_' .. g, way_list('Same As Main'), c.grow, function(v) B.set_grow(B.boxes[g], v); A.sel = g; A.changed(true) end, 'Which way this box grows')
            else p.lab(292, y + 10, c.where == 'hide' and '-' or 'with the main panel', 8.5, C.DIM) end
            stepper(p, 432, y, 86, 'max_' .. g, tostring(c.max), function() c.max = V.clamp(c.max - 1, 1, 40); A.changed(true) end, function() c.max = V.clamp(c.max + 1, 1, 40); A.changed(true) end, 'How many of these are shown')
            drop(p, 526, y, 94, 'sort_' .. g, {{'time', SORT_NAME.time}, {'name', SORT_NAME.name}, {'order', SORT_NAME.order}}, c.sort, function(v) c.sort = v; A.changed() end)
        end
        ---- the one that's picked
        local g = A.sel
        local c = st.groups[g]
        card(p, 12, 322, 616, 147, c and LONG[g] or 'Main panel')
        if c and c.where ~= 'own' then
            local l = c.where == 'hide' and 'Not shown. Pick a place for it under Where.' or 'Shown in the main panel, with its theme, size and direction. Pick "Own box" under Where to give it its own.'
            for i, t in ipairs(V.wrap(l, 9, 560)) do p.lab(24, 346 + (i - 1) * 16, t, 9, p.soft) end
            return
        end
        local b, t = B.boxes[g], c or st
        row(p, 12, 344, 'Skin'); drop(p, 144, 344, 130, 'bskin', skin_list(c and 'Same As Main'), t.skin, function(v) t.skin = v; A.changed(true) end, c and 'This box only' or nil, 2)
        if c then
            row(p, 12, 369, 'Theme'); drop(p, 144, 369, 130, 'btheme', theme_list('Same As Main'), c.theme, function(v) c.theme = v; A.changed() end, 'This box only', 4)
        else
            row(p, 12, 369, 'Theme'); drop(p, 144, 369, 130, 'btheme', theme_list(), st.theme, function(v) S.apply_theme(v); A.changed() end, nil, 4)
        end
        row(p, 12, 394, 'Size'); stepper(p, 174, 394, 100, 'bsize', tostring(t.size), stepped(t, 'size', -1, 10, 48), stepped(t, 'size', 1, 10, 48), 'Ctrl + mouse wheel over the box does it too')
        grow_rows(p, 12, 419, 274, b, t, c and 'Same As Main')
        sketch(p, 306, 344, 310, 113, B.way(b), B.way(b).diag and 0 or B.lines(b).wrap)
    end
    local function option_page(p)
        local w = 304
        local function part(x, y, title, list)
            card(p, x, y, w, 28 + #list * 22 + 4, title)
            for i, q in ipairs(list) do
                local yy = y + 26 + (i - 1) * 22
                if q.step then q.step(yy) else
                    switch(p, x, yy, w, 'o_' .. q[1], q[2], st[q[1]] ~= false, function() st[q[1]] = st[q[1]] == false; A.changed() end, q[3])
                end
            end
        end
        part(12, 70, 'What is shown', {
            {'clutter', 'Hide clutter', 'Leaves out Atma, Ensphere, Signet and the like'},
            {'untimed', 'Buffs with no timer', 'Signet, Reraise from gear...'},
            {'sources', 'Where a buff comes from', 'Blink (Occultation), Colure Active (Indi-Fury)'},
            {'two_lines', 'Values on a second line', 'Phalanx -61, Refresh 10/tick, March 22.3%...'},
            {'bundle', 'Songs and rolls together', 'Kept next to each other in the list'},
            {'effects', 'Say what debuffs do', 'Sluggish Daze 3 (Def. Down), Water Bomb (Silence)'},
            {'target_mine', 'Only my debuffs', 'On the target: only the ones you cast'},
            {'mob_ids', 'Mob IDs beside names', 'Target: Locus Wivre (1A3), and sleeping mobs'},
            {'dim_party', 'Grey my party\'s debuffs', 'Other players\' are always grey'},
            {'hover_details', 'Details when pointing at a timer'},
            {'learn', 'Learn real durations', 'Remembers how long things really lasted'},
            {step = function(y)
                row(p, 12, y, 'Leave out recasts under')
                local function go(d) return function() st.recast_min = V.clamp(st.recast_min + d, 0, 60); D.poll_recasts(); A.changed() end end
                stepper(p, 204, y, 100, 'rmin', st.recast_min .. ' s', go(-1), go(1))
            end},
        })
        local ni = 0
        for _ in pairs(st.immune) do ni = ni + 1 end
        part(324, 70, 'Alerts', {
            {'sleep_alert', 'Warn when a sleep breaks early', 'A chat line when something you slept wakes'},
            {'immunity', 'Remember immunities', '"No effect" is kept for each kind of monster, and shown'},
            {'want_battle', 'Missing buffs only in battle', 'The buffs on your Missing list (Lists)'},
            {'ready_chat', 'READY in chat too', 'For the recasts on your READY list (Lists)'},
            {'show_others', 'Show other characters\' timers', 'The ones they share with this character'},
        })
        part(324, 218, 'Game menus', {
            {'menu_hover', 'Spell under the menu cursor', 'With its MP cost and recast, or READY'},
            {'menu_only_keys', 'Only for Ctrl + M / J / W / B', 'Off: any menu shows the menu box'},
        })
        part(324, 300, 'Window', {
            {'hide_on_zone', 'Hide while zoning'},
            {'hide_on_cutscene', 'Hide in cutscenes'},
            {'hide_in_windows', 'Hide in game windows', 'Items, equipment, search, trade, macros, the Auction House...'},
            {'click_open', 'A click on a box opens this window'},
        })
        p.button(324, 434, w, 22, 'forget', ni == 0 and 'No immunities remembered' or ('Forget the immunities of %d kind%s of monster'):format(ni, ni == 1 and '' or 's'),
            ni > 0 and function() st.immune = {}; A.changed() end or nil)
    end
    local function list_page(p)
        -- (1.9.0) the lists can be for all boxes, or one box can have its own (the others keep using the main ones)
        local box = A.list_box or ''
        if box ~= '' and not st.groups[box] then box = ''; A.list_box = '' end
        local mode, only, hid, own = list_of(box ~= '' and box or nil)
        local white = mode == 'white'
        card(p, 12, 70, 616, 58, 'Which timers show')
        local boxes = {{'', 'All Boxes'}}
        for _, g in ipairs(GROUPS) do boxes[#boxes + 1] = {g, tc(LONG[g]) .. (st.groups[g].own_list and '  (Own)' or '')} end
        drop(p, 24, 99, 150, 'lbox', boxes, box, function(v) A.list_box = v; W.top = 0 end, 'All boxes, or one box with its own list (the others keep the main ones)')
        if box == '' then
            p.button(180, 98, 140, 22, 'lm_black', 'All But Hidden', function() st.list_mode = 'black'; TMR_PICKING = false; W.top = 0; A.changed() end, not white, nil, 'Everything shows except your hidden timers')
            p.button(326, 98, 140, 22, 'lm_white', 'Only My Whitelist', function() st.list_mode = 'white'; TMR_PICKING = true; W.top = 0; A.changed() end, white, nil, 'Only the timers on your whitelist show')
            p.button(472, 98, 144, 22, 'import', 'Import From Timers', function() import_timers(); A.changed() end, false, nil, 'Brings over the Timers plugin\'s whitelist or blacklist')
        else
            local function make(m) return function()
                local c = st.groups[box]
                if type(c.own_list) ~= 'table' then c.own_list = {mode = m, only = {}, hidden = {}} else c.own_list.mode = m end
                W.top = 0; WILD = {}; A.changed()
            end end
            p.button(180, 98, 140, 22, 'lm_same', 'Same As All Boxes', function() st.groups[box].own_list = false; W.top = 0; A.changed() end, not own, nil, 'This box uses the main lists')
            p.button(326, 98, 140, 22, 'lm_oblack', 'Own: All But Hidden', make('black'), own and not white, nil, 'Its own hidden list: everything else shows in this box')
            p.button(472, 98, 144, 22, 'lm_owhite', 'Own: Only Whitelist', make('white'), own and white, nil, 'Its own whitelist: only those show in this box')
        end
        local pl = windower.ffxi.get_player()
        local job = pl and pl.main_job or '?'
        st.want[job] = st.want[job] or {}
        local kinds = {
            {'names', white and 'Whitelist' or 'Hidden', white and only or hid, (box ~= '' and not own and 'This box uses the main lists (shown here). ' or own and 'Only for ' .. tc(LONG[box]) .. '. ' or '')
                .. (white and 'Double right-click a greyed timer to add it.' or 'Double right-click a timer to hide it.')},
            {'want', 'Missing (' .. job .. ')', st.want[job], 'Shift + right-click a buff: it\'s shown as missing on this job when it\'s not on.'},
            {'ready', 'READY', st.ready, 'Shift + right-click a recast: a READY line when it comes back.'},
            {'share', 'Shared', st.share, 'Ctrl + right-click a timer to send it to your other characters.'},
        }
        card(p, 12, 136, 616, 333)
        local cur = kinds[1]
        for i, k in ipairs(kinds) do
            local n = 0
            for _ in pairs(k[3]) do n = n + 1 end
            if A.list == k[1] then cur = k end
            p.button(24 + (i - 1) * 149, 146, 145, 22, 'l_' .. k[1], k[2] .. (n > 0 and ('  ' .. n) or ''), function() A.list = k[1]; W.top = 0 end, A.list == k[1])
        end
        p.lab(24, 183, cur[4] .. ' Click a name below to take it off.', 8.5, C.GREY)
        local ks = {}
        for k in pairs(cur[3]) do ks[#ks + 1] = k end
        table.sort(ks)
        if #ks == 0 then p.lab(320, 300, 'Nothing on this list', 10, C.DIM, 'c') end
        local cw, show = 145, 10                      -- four across, ten lines; the wheel goes through the rest
        W.most = math.max(0, math.ceil(#ks / 4) - show)
        W.top = V.clamp(W.top, 0, W.most)
        for i = W.top * 4 + 1, math.min(#ks, (W.top + show) * 4) do
            local k, at = ks[i], i - 1 - W.top * 4
            local x, y = 24 + at % 4 * 149, 198 + math.floor(at / 4) * 25
            local name = 'n_' .. k
            p.fill(x, y, cw, 21, p.hover == name and C.RED or p.edge); p.fill(x, y, cw, 21, p.hover == name and p.hov or p.tile, 1)
            p.lab(x + 8, y + 10.5, V.cut(U.nice(k), 8.5, cw - 30), 8.5, C.WHITE)
            p.lab(x + cw - 11, y + 10, 'x', 8, p.hover == name and C.RED or C.GREY, 'c')
            p.hit(x, y, cw, 21, name, function() cur[3][k] = nil; WILD = {}; A.changed() end)
        end
        if W.most > 0 then p.lab(616, 458, ('Mouse wheel for more  (%d of %d)'):format(math.min(#ks, (W.top + show) * 4), #ks), 8, C.GOLD, 'r') end
    end

    function W.content(p)
        local w = p.w
        p.lab(14, 16, 'TimersPlus', 12, C.GOLD)
        p.lab(106, 17.5, _addon.version, 8.5, C.GREY)
        if D.demo then p.lab(w / 2, 17, 'Demo: made-up timers and names', 8.5, C.TEAL, 'c') end
        local hot = p.hover == 'x'
        p.fill(w - 34, 5, 28, 22, hot and C.RED or p.edge); p.fill(w - 34, 5, 28, 22, hot and {120, 30, 34} or p.tile, 1)
        p.lab(w - 20, 15, 'x', 11, C.WHITE, 'c'); p.hit(w - 40, 1, 39, 30, 'x', function() W.close() end, 'Close (Esc does it too)')
        for i, t in ipairs({{'look', 'Look'}, {'boxes', 'Boxes'}, {'options', 'Options'}, {'lists', 'Lists'}}) do
            local on = W.tab == t[1]
            p.button(12 + (i - 1) * 155, 38, 151, 24, 'tab_' .. t[1], t[2], function() W.tab, W.top, W.drop = t[1], 0, nil end, on, on and C.GOLD or nil, nil, 9)
        end
        local page = ({look = look_page, boxes = box_page, options = option_page, lists = list_page})[W.tab] or look_page
        page(p)
        local y = 479
        p.button(12, y, 110, 24, 'demo', D.demo and 'Demo: on' or 'Demo', function() windower.send_command('tmr demo') end, D.demo, nil, 'Made-up timers and names, to try things out or for pictures')
        p.button(128, y, 110, 24, 'lock', st.locked and 'Locked' or 'Lock boxes', flip('locked'), st.locked, nil, 'Locked: the boxes stay put and clicks go through them')
        p.button(244, y, 246, 24, 'sync', 'Copy to my other characters', function() windower.send_command('tmr sync') end, false, nil, 'Everything here. What each one has learned stays its own.')
        local sure = A.sure and os.clock() - A.sure < 4
        p.button(496, y, 132, 24, 'reset', sure and 'Sure? Click again' or 'Reset', function()
            if A.sure and os.clock() - A.sure < 4 then A.sure = nil; windower.send_command('tmr reset') else A.sure = os.clock() end
        end, sure, C.RED, 'Everything back to how it was at first (learned durations are kept)')
        W.foot = 'Drag to move.  Ctrl + mouse wheel: size.'
        drop_list(p)
        return W.HEIGHT
    end
end

----------------------------------------------------------------------------- mouse: drag to move, Ctrl + wheel to resize
M = {ctrl = false, press = nil, drag = nil, dirty = false}   -- not local: functions earlier in the file use it too

windower.register_event('mouse', require('ontop').wrap(function(t, x, y, delta, blocked)
    -- a plain mouse move costs nothing here: it's only looked at while dragging or with the window open
    B.no_tip = M.press ~= nil or M.drag ~= nil         -- no hover box while dragging
    if t == 0 and st and st.hover_details ~= false and not M.press then
        local key = nil
        local hb, hri = B.at(x, y)
        if hb and hri then key = hb.key .. '|' .. hri end
        if key ~= B.hover_key then
            B.hover_key = key
            B.hover = key and {box = hb.key, row = hri} or nil
            M.dirty = true
        end
    end
    if t == 0 and not M.press and not W.open then return end
    if not st then return end
    -- the window first: nothing under it gets its clicks or wheel
    if W.open and W.geo then
        if W.drag then
            if t == 0 then
                if not W.ghosting and (math.abs(x - W.drag.x0) > 3 or math.abs(y - W.drag.y0) > 3) then W.ghost_on() end
                if W.ghosting then W.ghost_move(x - W.drag.dx, y - W.drag.dy) end
            elseif t == 2 then
                local moved = W.ghosting
                W.drag = nil
                if moved then W.ghost_off(); S.save() end
            end
            return true
        end
        if t == 2 and W.press then
            local was, h = W.press, W.hit(x, y)
            W.press = nil
            if h and h.name == was and h.act then W.dirty = true; h.act() end
            return true
        end
        if inside(W.geo, x, y) then
            local h = W.hit(x, y)
            if t == 0 then
                local name = h and h.name or 'window'
                if name ~= W.hover then W.hover = name; W.dirty = true end
                return true
            elseif t == 1 or t == 3 then
                if W.drop and not (h and h.name:find('^drop_')) and not (h and h.name == W.drop.name) then   -- a click beside an open list closes it
                    W.drop = nil; W.dirty = true
                elseif h and h.act then W.press = h.name
                elseif not (h and h.name == 'drop_back') then W.drag = {dx = x - W.geo.x, dy = y - W.geo.y, x0 = x, y0 = y} end    -- not on a button: move the window
            elseif t == 10 and M.ctrl then
                local n = U.clamp(U.round((st.win.scale + (delta > 0 and 0.05 or -0.05)) * 100) / 100, 0.6, 2)
                if n ~= st.win.scale then st.win.x, st.win.y, st.win.scale = W.geo.x, W.geo.y, n; S.later(); W.dirty = true end
            elseif t == 10 and W.tab == 'lists' then
                W.top = U.clamp(W.top + (delta > 0 and -1 or 1), 0, W.most or 0); W.dirty = true
            elseif t == 4 then
                if W.drop then W.drop = nil; W.dirty = true else W.close() end
            end
            return true
        end
        if t == 0 and W.hover then W.hover = nil; W.dirty = true end
        if t == 1 and not B.at(x, y) then W.close() end       -- a click elsewhere closes it, and goes through
    end

    if blocked and not M.press then return end         -- another addon took it
    if t == 0 then
        if M.press then
            if not M.drag and (math.abs(x - M.press.x) > 3 or math.abs(y - M.press.y) > 3) then
                local b = M.press.box
                local ax, ay = B.anchor(b)
                M.drag = {dx = M.press.x - ax, dy = M.press.y - ay}
            end
            if M.drag then
                B.set_anchor(M.press.box, x - M.drag.dx, y - M.drag.dy)
                M.dirty = true
                return true
            end
            return true
        end
        return
    end
    if t == 2 and M.press then
        local was = M.press
        M.press = nil
        if M.drag then
            M.drag = nil
            local b = was.box                          -- keep where it really ended up (it can't leave the screen)
            if b.geo then B.set_anchor(b, B.corner(b, b.geo)) end
            S.save()
        elseif st.click_open then
            W.toggle()                                 -- a click (no drag): the settings window, if that's turned on
        end
        return true
    end
    if not B.shown() then return end
    local b, ri, row = B.at(x, y)
    if not b then return end
    if t == 1 then
        if st.locked then return end
        M.press, M.drag = {x = x, y = y, box = b}, nil
        return true
    elseif t == 4 or t == 6 then                        -- right-click (6: Windows' double-click) a timer: hide it
        if row and row.e and row.e.base and (M.shift or M.ctrl) then
            local e, k = row.e, row.e.base:lower()
            local g = row.g
            if M.ctrl then                              -- Ctrl: send it to your other characters (or stop)
                st.share[k] = not st.share[k] or nil
                msg(st.share[k] and ('Sharing "' .. e.base .. '" with your other characters.') or ('Stopped sharing "' .. e.base .. '".'))
            elseif g == 'recasts' then                  -- Shift on a recast: READY when it comes back (or stop)
                st.ready[k] = not st.ready[k] or nil
                msg(st.ready[k] and (e.base .. ': READY alert on.') or (e.base .. ': READY alert off.'))
            elseif g == 'buffs' then                    -- Shift on a buff: remind when it's missing (or stop)
                local p = windower.ffxi.get_player()
                local job = p and p.main_job or '?'
                st.want[job] = st.want[job] or {}
                st.want[job][k] = not st.want[job][k] or nil
                msg(st.want[job][k] and (e.base .. ': shown as missing (' .. job .. ') when it is not on.') or (e.base .. ': no longer watched.'))
            end
            S.save(); M.dirty = true
            if W.open then W.use(); W.dirty = true end
            return true
        end
        -- one right-click can slip: hiding (or a whitelist change) needs a second right-click on the same timer
        if row and row.e and row.e.base then
            local key, now_c = b.key .. '|' .. row.e.base, os.clock()
            local last = M.rclick
            M.rclick = {key = key, t = now_c}
            if not (last and last.key == key and now_c - last.t < 0.45) then return true end
            M.rclick = nil
        end
        local mode, only, hid, own = list_of(row and row.g)                   -- (1.9.0) a box with its own lists: those
        local where = own and (' (' .. LONG[row.g]:gsub("(%a)([%w']*)", function(x, y) return x:upper() .. y end) .. ' only)') or ''
        if row and row.e and row.e.base and mode == 'white' then
            local k = row.e.base:lower()
            only[k] = not only[k] or nil
            S.save(); M.dirty = true
            msg(only[k] and ('Added "' .. row.e.base .. '" to your whitelist' .. where .. '.')
                or ('Took "' .. row.e.base .. '" off your whitelist' .. where .. '.'))
            if W.open then W.use(); W.dirty = true end
        elseif row and row.e and row.e.base then
            hid[row.e.base:lower()] = true
            S.save(); M.dirty = true
            msg('Hid "' .. row.e.base .. '"' .. where .. '. //tmr setup to bring it back (Lists, Hidden' .. (own and ', that box' or '') .. ')' .. (own and '' or (', or //tmr unhide ' .. row.e.base)))
            if W.open then W.use(); W.dirty = true end
        end
        return true
    elseif t == 5 then
        return true
    elseif t == 10 and M.ctrl then                      -- Ctrl + wheel: bigger or smaller
        local d = delta > 0 and 1 or -1
        if b.key == 'panel' then st.size = U.clamp(st.size + d, 10, 48)
        else local c = st.groups[b.key]; c.size = U.clamp(c.size + d, 10, 48) end
        S.save(); M.dirty = true
        if W.open then W.use(); W.dirty = true end
        return true
    end
end, {   -- ontop.lua: clicks stay with the window in use, not whatever is under it
    windows = function() return st and W.open and W.geo and W.revealed and {W.geo} or nil end,
    first = function(x, y) return st and W.open and W.geo and W.revealed and y < W.geo.y + W.TITLE * (W.k or 1) and inside(W.geo, x, y) end,   -- its title bar and x: always ours
    raise = function() W.raise() end,
    panel = function(x, y) return st and B.shown() and B.at(x, y) ~= nil end,
    busy = function() return W.drag or W.press or M.press or M.drag end,
}))

-- Ctrl held? (left 29 / right 157) - each game window only hears its own keyboard
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then M.ctrl = down end
    if dik == 42 or dik == 54 then M.shift = down end
    -- Ctrl + M / J / W / B: the game's shortcuts for the magic, job ability, weapon skill and pet menus
    if down and M.ctrl and (dik == 50 or dik == 36 or dik == 17 or dik == 48) then
        D.menu_key_t = os.clock()
        D.menu_magic = dik == 50                               -- Ctrl+M: the magic menu
        D.menu_keykind = dik == 50 and 'magic' or dik == 17 and 'ws' or 'other'
    end
    -- the menu box in battle: Enter goes into Magic / Abilities (shows it), Esc backs out (hides it)
    if down and (dik == 28 or dik == 156) then D.menu_enter_t = os.clock() end
    if down and dik == 1 then D.menu_armed = false; D.menu_enter_t = nil; M.dirty = true end
    if W.open and dik == 1 and down then                                 -- Esc closes the open list, then the window
        if W.drop then W.drop = nil; W.dirty = true else W.close() end
        return true
    end
end)

local last = {win = 0, draw = 0, rec = 0, buffs = 0, extract = 0, share = 0}
windower.register_event('prerender', function()
    if SK.cast then SK.sample() end
    SK.tick(); SK.watch_tick()
    if not st then return end
    local now = os.clock()
    if now - last.rec >= 1 then last.rec = now; if not D.demo then D.poll_recasts() end end
    if now - last.buffs >= 1 then last.buffs = now; if not D.demo then D.check_buffs(); SS.check(); SH.check() end; D.expire(now) end
    -- the game's menu opened or closed, or its cursor moved: draw now, not at the next quarter second
    if HOVER and HOVER.name then
        -- (1.9.0) a game window open over the screen (items, search, trade, the AH...): the boxes step aside (Hide In Game Windows)
        local ok, wname = pcall(HOVER.name)
        local over = ok and game_window(wname)
        if over then D.window_gone = nil; if not D.game_window then D.game_window = true; M.dirty = true end
        elseif D.game_window then
            D.window_gone = D.window_gone or now                       -- (moving the cursor can switch windows for a moment)
            if now - D.window_gone > 0.5 then D.game_window, D.window_gone = false, nil; M.dirty = true end
        end
        local key = tostring(HOVER.name())
        if not BUILD.old then key = key .. ':' .. tostring(HOVER.spell()) .. ':' .. tostring(HOVER.ws and HOVER.ws()) end
        if key ~= last.menu_key then last.menu_key = key; M.dirty = true end
    end
    local every = B.fast and 0.1 or 0.25
    if (M.dirty and now - last.draw >= 0.03) or now - last.draw >= every then
        M.dirty = false; last.draw = now
        B.draw_all(now)
    end
    B.retire()
    if W.open then
        if not W.objs then W.use(); W.build(now)
        else
            W.align(now)
            if W.dirty and not W.drag and now - last.win >= 0.05 then last.win = now; W.layout() end
            -- a box was made again: its words are newer than the window's, so the window is made again too (view.lua does it unseen)
            if B.grew and W.revealed and not W.drag and not W.press and not W.new and not W.staged then B.grew = nil; W.raise() end
        end
    else B.grew = nil end
    if #R.queue > 0 and now - last.extract > 0.05 then last.extract = now; R.extract_next() end
    if S.save_at and now >= S.save_at then S.save_at = nil; S.save() end
    if now - last.share >= 2 then last.share = now; if not D.demo and not D.zoning then D.share_send(now) end end
end)

----------------------------------------------------------------------------- start / stop
-- (1.7.4) is the Timers plugin loaded by something (Windower's settings or init script, or AddonManager)? Unloading a
-- plugin that isn't loaded only prints a red "not loaded" error
-- (1.8.2) only a real load counts: "load timers" on a line of the init script (comments left out), or a <plugin>timers</plugin>
-- in Windower's or AddonManager's settings. Before, any word "timers" did, even in a comment ("// Recast : Shows Recast
-- Timers"), so it unloaded a plugin nothing had loaded at every reload, and Windower printed a red "not loaded" each time.
local function timers_plugin_loads()
    local root = windower.windower_path or ''
    local function read(path)
        local f = io.open(path, 'r')
        if not f then return nil end
        local txt = (f:read('*a') or ''):lower()
        f:close()
        return txt
    end
    local init = read(root .. 'scripts/init.txt')
    if init then
        for line in init:gmatch('[^\r\n]+') do
            local code = line:gsub('//.*$', '')
            for part in code:gmatch('[^;]+') do
                if part:match('^%s*load%s+timers%s*$') or part:match('^%s*load%s+timers%s') then return true end
            end
        end
    end
    for _, path in ipairs({root .. 'settings.xml', windower.addon_path .. '../AddonManager/data/settings.xml'}) do
        local txt = read(path)
        if txt and txt:find('<plugin>%s*timers%s*</plugin>') then return true end
    end
    return false
end
local function retire_plugin(asked)
    if not st or not st.retire_plugin then return end
    if asked or timers_plugin_loads() then windower.send_command('unload timers') end
    -- the plugin's commands come here instead, so "timers create/delete" from GearSwap keeps working
    coroutine.schedule(function() windower.send_command('alias timers lua c timersplus plugin') end, 1)
end

local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    D.me_id = p and p.id
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    for _, f in ipairs(windower.dir_exists(ICON_DIR) and windower.get_dir(ICON_DIR) or {}) do      -- this window's unfinished icons
        if f:sub(-4) == '.tmp' and f:find('.' .. me .. '.', 1, true) then os.remove(ICON_DIR .. f) end
    end
    S.load()
    BUILD.old = HOVER ~= nil and BUILD.mod.check(HOVER.read, BUILD.path(me)) == false
    if BUILD.old and st.menu_hover ~= false then
        msg('The game was updated, so the line for the spell or ability under the menu cursor is paused: it could read the wrong thing.')
        msg('To try it again: //tmr menuhover ok')
    end
    D.atma_load()
    S.adopt_pending()
    R.pick()
    D.buffs, D.recasts, D.rec_seen, D.custom = {}, {}, {}, {}
    D.clear_fight()
    D.zoning, D.cutscene, D.demo = false, (p and p.status == 4) or false, false
    local last63 = windower.packets.last_incoming(0x063)
    if last63 then D.take_buffs(last63) end
    D.check_buffs()
    D.poll_recasts()
    retire_plugin()
    coroutine.schedule(retire_plugin, 6)               -- in case Windower loads the plugin after us
    B.build_all()
end

local function stop()
    M.press, M.drag = nil, nil
    W.close(); W.destroy()
    if st then S.save() end
    B.destroy_all()
    if B.tipo then B.tipo:destroy(); B.tipo = nil end
    st, me = nil, nil
end

windower.register_event('load', function()
    SK.load_learn = true                                   -- a first guess, only if no good value is saved yet
    if windower.ffxi.get_info().logged_in then start() end
end)
windower.register_event('login', function(name)
    coroutine.schedule(function() start(name) end, 2)
end)
windower.register_event('logout', stop)
windower.register_event('unload', function()
    if st and st.retire_plugin then windower.send_command('unalias timers') end
    stop()
end)

windower.register_event('incoming chunk', function(id, data)
    if not st then return end
    if id == 0x062 then SK.skill_packet() end             -- skills: trusted only if your gear was already still
    -- (incoming 0x050 is the game resending your gear, e.g. on zone-in: not a gear change, so not counted)
    if id == 0x063 then
        D.take_buffs(data)
    elseif id == 0x034 then
        D.atma_menu_open(data)
    elseif id == 0x05C then
        D.atma_menu_update(data)
    elseif id == 0x028 then
        local ok, act = pcall(windower.packets.parse_action, data)
        if ok then D.on_action(act) end
    elseif id == 0x029 then
        D.on_message(data)
    elseif id == 0x00B then                             -- zoning out
        D.zoning = true
        D.clear_fight(true)
        M.press, M.drag = nil, nil
        M.dirty = true
    elseif id == 0x00A then                             -- in the new zone: made again, so it's on top of other addons
        coroutine.schedule(function()
            if not st then return end
            D.zoning = false
            B.build_all(); M.dirty = true
        end, 1)
        D.atma.menu, D.aby_count = nil, nil
        coroutine.schedule(function()                   -- Atma are lost when you leave Abyssea
            if not st then return end
            for _, b in ipairs(D.buffs) do if b.id == D.ATMA_BUFF then return end end
            if next(D.atma.slots) then D.atma.slots = {}; D.atma_save() end
        end, 4)
    end
end)

windower.register_event('outgoing chunk', function(id, data)
    if id == 0x05B and st then D.atma_menu_pick(data) end
    if id == 0x050 then SK.eq_t = os.clock() end          -- a gear change (GearSwap): skill numbers not settled yet
    if id == 0x102 and st then D.blu_set() end
    -- (1.7.1) calling a mount (/mount, the Mount menu): action category 0x1A
    if id == 0x01A and data and #data >= 12 and data:byte(11) + data:byte(12) * 256 == 0x1A then
        D.mount_called = os.clock()
        D.mount_lock = D.mount_called + 60                   -- (1.7.2) counting at once; dropped again if the call fails
    end
    -- you cast, used an ability or a weapon skill: back to the battle menu, so the menu box goes
    if id == 0x01A and st then D.menu_armed = false; D.menu_enter_t = nil; M.dirty = true end
end)

windower.register_event('status change', function(new)
    if not st then return end
    D.cutscene = new == 4
    if D.cutscene then M.press, M.drag = nil, nil end
    M.dirty = true
end)

windower.register_event('ipc message', function(m)
    if m:sub(1, 9) == 'tmr str2|' then pcall(SH.ipc, m); return end
    local who, payload = m:match('^tmr share (%S+) ?(.*)$')
    if who then if st and who ~= me then D.share_take(who, payload); M.dirty = true end; return end
    local from, stamp = m:match('^tmr sync (%S+) (%d+)$')
    if from and st and S.adopt(from, tonumber(stamp)) then B.build_all(); M.dirty = true; if W.open then W.use(); W.dirty = true end end
end)

----------------------------------------------------------------------------- commands
local function find_name(text)                          -- a spell, ability or buff name, as the game writes it
    local low = text:lower()
    for _, set in ipairs({res.spells, res.job_abilities, res.buffs}) do
        for _, r in pairs(set) do
            local n = r.en or r.english
            if n and n:lower() == low then return n end
        end
    end
    return text
end

-- the Timers plugin's own commands: timers create "Name" <seconds> [down|up] [icon], timers delete "Name"
local function plugin_cmd(args)
    local words, cur = {}, nil
    for _, a in ipairs(args) do                         -- put "quoted names" back together
        if cur then
            cur = cur .. ' ' .. a
            if a:sub(-1) == '"' then words[#words + 1] = cur:sub(1, -2); cur = nil end
        elseif a:sub(1, 1) == '"' and (a:sub(-1) ~= '"' or #a == 1) then cur = a:sub(2)
        else words[#words + 1] = (a:gsub('^"(.*)"$', '%1')) end
    end
    if cur then words[#words + 1] = cur end
    local sub = (words[1] or ''):lower()
    if sub == 'create' or sub == 'c' then
        local name, secs = words[2], tonumber(words[3])
        if not name or not secs then return end
        local up = (words[4] or ''):lower() == 'up'
        local now = os.clock()
        D.custom[name] = {start = now, end_c = now + secs, total = secs, up = up}
        M.dirty = true
    elseif sub == 'delete' or sub == 'd' then
        if words[2] then D.custom[words[2]] = nil; M.dirty = true end
    end
end

local function help()
    for _, l in ipairs({
        '//tmr setup (or just //tmr)   open or close the settings window. Drag to move, Ctrl + wheel to resize, double right-click a timer to hide it.',
        '//tmr theme <name>|next|prev   colour theme (//tmr theme lists all ' .. #theme_names .. ')',
        '//tmr theme <name>|main <buffs|debuffs|party|target|recasts|sleep|others|menu>   a theme for one own box',
        '//tmr border on|off   the border round the boxes (off stays off when you change theme)',
        '//tmr windows on|off   hide while a game window is open (items, search, trade, macros, the AH...)',
        '//tmr skin <name>|next|prev   the shape of the timers: original, floating, glossy, icons... (//tmr skin lists all ' .. #B.SKIN_NAMES .. ')',
        '//tmr skin <name>|main <box>   a skin for one own box',
        '//tmr <buffs|debuffs|party|target|recasts|sleep|others|menu> panel|own|hide    where a kind of timer goes',
        '//tmr dur <name> <seconds>     how long something lasts (dur <name> reset to forget it)',
        '//tmr hide <name> | unhide <name>   leave a timer out, or bring it back',
        '//tmr list black|white   blacklist (everything except hidden) or whitelist (only //tmr add <name> | remove <name>)',
        '//tmr import [path]   bring over the Timers plugin\'s whitelist or blacklist (plugins/settings/timers.xml)',
        '//tmr create <name> <seconds> [up] | delete <name>   a timer of your own',
        '//tmr size <10-48> | width <120-500> | bars under|full|none | lock',
        '//tmr grow down|up|right|left|downright|downleft|upright|upleft [box]   which way timers go (box: buffs, target...; main = like the main panel)',
        '//tmr wrap <0-20> [box]   timers per column or line, 0 = all  |  //tmr step <0-300> [box]   how far over each one goes when diagonal',
        '//tmr show | hide | demo | reset | sync (copy this setup to your other characters)',
        '//tmr want|unwant <buff>  missing reminder (Shift + right-click a buff)',
        '//tmr ready|unready <recast>  READY alert (Shift + right-click a recast)',
        '//tmr share|unshare <timer>  send to your other characters (Ctrl + right-click a timer)',
        '//tmr immune [clear [mob]] | opacity <10-100> [bg 0-100] | clutter on|off | lines on|off (buff values on a 2nd line) | hover on|off (details box) | skill (your magic skills, with merits and gifts)',
        '//tmr ss [watch]   Stoneskin strength  |  //tmr sh [watch]   shadows left, Phalanx/Aquaveil/Barspell/Refresh/Regen strength',
        '//tmr atma [clear]   the Atma you have on, with what each does (Abyssea). Learnt from the Atma Infusionist.',
        '//tmr plugin on|off        unload the Timers plugin and take its commands (on by default)',
    }) do msg(l) end
end

-- //tmr import: the Timers plugin's list (plugins/settings/timers.xml) brought over.
-- Newer Timers: WhitelistMode plus AbilityRecastFilter, AbilityBuffFilter, SpellRecastFilter and SpellBuffFilter,
-- names separated by | with * wildcards. Older Timers: whitelistMode/blacklistMode with buffList and recastList (ids).
function import_timers(path)
    local tried = {}
    local files = path and {path} or {windower.windower_path .. 'plugins/settings/timers.xml',
        windower.windower_path .. 'plugins/settings/Timers.xml'}
    local text
    for _, f in ipairs(files) do
        local h = io.open(f, 'r')
        tried[#tried + 1] = f
        if h then text = h:read('*a'); h:close(); break end
    end
    if not text then return msg('Could not find the Timers plugin settings (' .. tried[1] .. '). //tmr import <full path to timers.xml>') end
    local function un(x) return (x:gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"'):gsub('&apos;', "'"):gsub('&amp;', '&')) end
    local function tag(name)                                -- every value of a tag, whatever its capital letters
        local out = {}
        local lname = name:lower()
        for t, v in text:gmatch('<([%w_]+)>([^<]*)</[%w_]+>') do
            if t:lower() == lname then out[#out + 1] = un(v) end
        end
        return out
    end
    local white = false
    for _, v in ipairs(tag('WhitelistMode')) do if v:lower():match('true') then white = true end end
    local names, n, ids = {}, 0, 0
    local function put(x)
        x = x:gsub('^%s+', ''):gsub('%s+$', '')
        if x ~= '' and not names[x:lower()] then names[x:lower()] = true; n = n + 1 end
    end
    for _, t in ipairs({'AbilityRecastFilter', 'AbilityBuffFilter', 'SpellRecastFilter', 'SpellBuffFilter'}) do
        for _, v in ipairs(tag(t)) do for x in v:gmatch('[^|]+') do put(x) end end
    end
    for _, v in ipairs(tag('buffList')) do                  -- older Timers: buff ids
        for id in v:gmatch('%d+') do
            local r = res.buffs[tonumber(id)]
            if r then put(r.en or r.english) else ids = ids + 1 end
        end
    end
    for _, v in ipairs(tag('recastList')) do                -- older Timers: recast ids, spell or ability
        for id in v:gmatch('%d+') do
            local r = res.spells[tonumber(id)] or res.job_abilities[tonumber(id)]
            if r then put(r.en or r.english) else ids = ids + 1 end
        end
    end
    local into = white and st.only or st.hidden
    local added = 0
    for k in pairs(names) do if not into[k] then into[k] = true; added = added + 1 end end
    st.list_mode = white and 'white' or 'black'
    TMR_PICKING = W.open and white
    WILD = {}
    msg(('Timers plugin list brought over: %s mode, %d name%s (%d new) put on your %s.'):format(white and 'whitelist' or 'blacklist',
        n, n == 1 and '' or 's', added, white and 'whitelist' or 'hidden list'))
    if ids > 0 then msg(ids .. ' old number(s) in the file matched nothing and were left out.') end
    if n == 0 then msg('The file had no names in its filters, so your lists are unchanged.') end
end

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    if not st then return msg('Log in first.') end
    local args = {...}
    cmd = (cmd or ''):lower()
    local rest = table.concat(args, ' ')
    local rebuild = false

    if cmd == 'plugin' and args[1] ~= 'on' and args[1] ~= 'off' then  -- "timers ..." from the alias
        return plugin_cmd(args)
    end
    if cmd == '' or cmd == 'setup' or cmd == 'settings' or cmd == 'menu' or cmd == 'window' or cmd == 'config' then return W.toggle()
    elseif cmd == 'help' then return help()
    elseif TITLE[cmd] then
        local v = (args[1] or ''):lower()
        if v == 'box' then v = 'own' end
        if v ~= 'panel' and v ~= 'own' and v ~= 'hide' then
            return msg(TITLE[cmd] .. ': ' .. st.groups[cmd].where .. '   (//tmr ' .. cmd .. ' panel|own|hide)')
        end
        if v == 'own' and st.groups[cmd].where ~= 'own' then
            local pg = B.boxes.panel.geo
            if pg then st.groups[cmd].x, st.groups[cmd].y = B.corner(B.boxes[cmd], {x = pg.x + pg.w + 8, y = pg.y, w = U.round(st.width * st.groups[cmd].size / 18), h = pg.h}) end
        end
        st.groups[cmd].where = v; rebuild = true
        msg(TITLE[cmd] .. ': ' .. WHERE_NAME[v])
    elseif cmd == 'theme' and args[2] and TITLE[(args[2] or ''):lower()] then
        local g, a = args[2]:lower(), (args[1] or ''):lower()
        if a == 'main' or a == 'same' then a = '' end
        if a ~= '' and not themes[a] then return msg('Themes: main, ' .. table.concat(theme_names, ', ')) end
        st.groups[g].theme = a
        msg(LONG[g] .. ' box theme: ' .. (a == '' and 'main' or a))
    elseif cmd == 'theme' then
        local a = (args[1] or ''):lower()
        local name = (a == 'next' and S.step_theme(1)) or (a == 'prev' and S.step_theme(-1)) or a
        if not S.apply_theme(name) then return msg('Themes: ' .. table.concat(theme_names, ', ') .. '   (now: ' .. st.theme .. ')') end
        msg('Theme: ' .. st.theme)
    elseif cmd == 'border' or cmd == 'borders' then                      -- (1.9.0) stays as set when the theme changes
        local a = (args[1] or ''):lower()
        if a == 'on' then st.border_off = false elseif a == 'off' then st.border_off = true else st.border_off = not st.border_off end
        msg('Border: ' .. (st.border_off and 'off (stays off when you change theme)' or 'on') .. '.   //tmr border on|off')
    elseif cmd == 'windows' or cmd == 'gamewindows' then                 -- (1.9.0) hidden while a game window is open
        local a = (args[1] or ''):lower()
        if a == 'on' then st.hide_in_windows = true elseif a == 'off' then st.hide_in_windows = false else st.hide_in_windows = not st.hide_in_windows end
        msg('Hide in game windows (items, equipment, search, trade, macros, the Auction House...): ' .. (st.hide_in_windows and 'on' or 'off') .. '.   //tmr windows on|off')
    elseif cmd == 'skin' or cmd == 'skins' then
        local g = #args > 1 and TITLE[args[#args]:lower()] and args[#args]:lower() or nil
        local a = table.concat(args, ' ', 1, g and #args - 1 or #args):lower()
        local at = 1
        for i, n in ipairs(B.SKIN_NAMES) do if n == (g and st.groups[g].skin ~= '' and st.groups[g].skin or st.skin) then at = i end end
        local step = a == 'next' and 1 or a == 'prev' and -1
        local v = step and B.SKIN_NAMES[(at - 1 + step) % #B.SKIN_NAMES + 1] or g and (a == 'main' or a == 'same') and '' or B.find_skin(a)
        if not v then
            local l = {}
            for _, n in ipairs(B.SKIN_NAMES) do l[#l + 1] = B.SKINS[n].name end
            return msg('Skins: ' .. table.concat(l, ', ') .. '   (now: ' .. B.SKINS[st.skin].name .. ')')
        end
        if g then st.groups[g].skin = v else st.skin = v end
        rebuild = true
        msg((g and LONG[g] .. ' box skin: ' or 'Skin: ') .. (v == '' and 'main' or B.SKINS[v].name))
        if g and st.groups[g].where ~= 'own' then msg('It shows when that kind has a box of its own (//tmr ' .. g .. ' own).') end
    elseif cmd == 'dur' or cmd == 'duration' then
        local secs = tonumber(args[#args])
        local reset = (args[#args] or ''):lower() == 'reset'
        local name = table.concat(args, ' ', 1, math.max(0, #args - 1))
        if name == '' then
            local n = 0
            for k, v in pairs(st.dur) do msg(('  %s: %ds (yours)'):format(U.nice(k), v)); n = n + 1 end
            for k, v in pairs(st.learned) do if not st.dur[k] then msg(('  %s: %ds (learned)'):format(U.nice(k), v)); n = n + 1 end end
            if n == 0 then msg('No durations yet. //tmr dur <name> <seconds>') end
            return
        end
        name = find_name(name)
        if reset then st.dur[name:lower()] = nil; st.learned[name:lower()] = nil; msg(name .. ': back to the game\'s time.')
        elseif secs then st.dur[name:lower()] = U.clamp(math.floor(secs), 1, 6 * 3600); msg(('%s: %ds'):format(name, st.dur[name:lower()]))
        else return msg('//tmr dur <name> <seconds>  |  //tmr dur <name> reset') end
    elseif cmd == 'list' or cmd == 'mode' then
        local v = (args[1] or ''):lower()
        if v == 'white' or v == 'whitelist' then st.list_mode = 'white'
        elseif v == 'black' or v == 'blacklist' then st.list_mode = 'black'
        else st.list_mode = st.list_mode == 'white' and 'black' or 'white' end
        TMR_PICKING = W.open and st.list_mode == 'white'
        if st.list_mode == 'white' then
            local n = 0; for _ in pairs(st.only) do n = n + 1 end
            msg('Whitelist mode: only the timers on your list show (' .. n .. ' on it). //tmr add <name>, //tmr remove <name>,'
                .. ' or open //tmr setup and double right-click timers to add or take them off.')
        else
            msg('Blacklist mode: everything shows except your hidden timers.')
        end
    elseif cmd == 'import' then
        import_timers(rest ~= '' and rest or nil)
    elseif (cmd == 'add' or cmd == 'remove' or cmd == 'rem') and rest ~= '' then
        for part in rest:gmatch('[^|]+') do                    -- several at once: //tmr add Haste|Refresh|*Spikes
            part = part:gsub('^%s+', ''):gsub('%s+$', '')
            local name = part:find('*', 1, true) and part or find_name(part)
            st.only[name:lower()] = cmd == 'add' or nil
            if cmd ~= 'add' then st.only[part:lower()] = nil end
            msg(cmd == 'add' and ('Added "' .. name .. '" to your whitelist.') or ('Took "' .. name .. '" off your whitelist.'))
        end
        WILD = {}
        if st.list_mode ~= 'white' then msg('(Your whitelist is only used in whitelist mode: //tmr list white)') end
    elseif (cmd == 'add' or cmd == 'remove' or cmd == 'rem') then
        local ks = {}; for k in pairs(st.only) do ks[#ks + 1] = U.nice(k) end
        table.sort(ks)
        return msg('Whitelist: ' .. (#ks > 0 and table.concat(ks, ', ') or 'empty') .. '   (//tmr add|remove <name>)')
    elseif cmd == 'hide' and rest ~= '' and st.list_mode == 'white' then
        local name = find_name(rest)
        st.only[name:lower()] = nil; st.only[rest:lower()] = nil
        msg('Took "' .. name .. '" off your whitelist.')
    elseif cmd == 'unhide' and rest ~= '' and st.list_mode == 'white' then
        local name = find_name(rest)
        st.only[name:lower()] = true
        msg('Added "' .. name .. '" to your whitelist.')
    elseif cmd == 'hide' and rest ~= '' then
        local name = find_name(rest)
        st.hidden[name:lower()] = true
        msg('Hid "' .. name .. '".')
    elseif cmd == 'unhide' then
        if rest == '' then st.hidden = {}; msg('Every hidden timer is back.')
        else st.hidden[rest:lower()] = nil; st.hidden[find_name(rest):lower()] = nil; msg('"' .. rest .. '" is back.') end
    elseif cmd == 'create' or cmd == 'c' or cmd == 'delete' or cmd == 'd' then
        table.insert(args, 1, cmd)
        return plugin_cmd(args)
    elseif cmd == 'icons' or cmd == 'iconset' then
        local v = (args[1] or ''):lower()
        if v == 'menu' or v == 'status' then
            st.recast_icons = v; rebuild = true
            msg('Recasts show ' .. (v == 'menu' and 'the icons from the game\'s magic and ability menus.' or 'the icon of the status they give.'))
        elseif v == 'auto' or v == 'xipivot' or v == 'xivparty' or v == 'game' then
            st.icon_set = v; R.pick(); rebuild = true
            msg('Icons: ' .. v .. ' (using ' .. R.mode .. (R.mode == 'xipivot' and (' pack "' .. R.xip_name .. '"') or '') .. ')')
        else
            return msg('//tmr icons auto|xipivot|xivparty|game, or menu|status for recasts   (now: ' .. st.icon_set .. ', recasts ' .. st.recast_icons .. ', using ' .. tostring(R.mode) .. (R.xip_name and (' ' .. R.xip_name) or '') .. ')')
        end
    elseif cmd == 'opacity' then
        local n = tonumber(args[1])
        if not n then return msg(('Opacity %d%%, background %d%%   (//tmr opacity <10-100> [background 0-100])'):format(st.opacity, st.bg_opacity)) end
        st.opacity = U.clamp(math.floor(n), 10, 100)
        if tonumber(args[2]) then st.bg_opacity = U.clamp(math.floor(tonumber(args[2])), 0, 100) end
    elseif cmd == 'hover' or cmd == 'details' then
        if args[1] == 'on' or args[1] == 'off' then st.hover_details = args[1] == 'on' else st.hover_details = not (st.hover_details ~= false) end
        if not st.hover_details then B.hover, B.hover_key = nil, nil end
        msg('Details when you point at a timer: ' .. (st.hover_details and 'on' or 'off'))
    elseif cmd == 'lines' or cmd == 'twolines' then
        if args[1] == 'on' or args[1] == 'off' then st.two_lines = args[1] == 'on' else st.two_lines = not (st.two_lines ~= false) end
        msg('Buff values on a second line: ' .. (st.two_lines and 'on' or 'off (shown after the name)'))
    elseif cmd == 'sublines' or cmd == 'lines' then
        -- (1.6.4) //tmr sublines 1|2|3: how many lines a timer's second line (an Atma's effects...) may wrap onto
        local n = tonumber(args[1])
        if not n or n < 1 or n > 3 then return msg('//tmr sublines 1|2|3   (now: ' .. (st.sub_lines or 3) .. ')') end
        st.sub_lines = math.floor(n); S.save(); D.dirty = true
        msg('Second lines wrap onto up to ' .. st.sub_lines .. ' line' .. (st.sub_lines > 1 and 's' or '') .. '.')
    elseif cmd == 'clutter' then
        st.clutter = (args[1] or (st.clutter and 'off' or 'on')) == 'on'
        msg('Hide clutter (Atma, Ensphere, Signet...): ' .. (st.clutter and 'on' or 'off'))
    elseif cmd == 'want' or cmd == 'unwant' then
        local p = windower.ffxi.get_player()
        local job = p and p.main_job or '?'
        st.want[job] = st.want[job] or {}
        if rest == '' then local l = {} for k in pairs(st.want[job]) do l[#l + 1] = U.nice(k) end
            return msg('Missing reminders (' .. job .. '): ' .. (#l > 0 and table.concat(l, ', ') or 'none') .. '   (//tmr want <buff>)') end
        local name = find_name(rest)
        local sp = res.spells:with('en', name)                  -- a spell: the buff it gives (Occultation -> Blink)
        if sp and sp.status and res.buffs[sp.status] then name = res.buffs[sp.status].en end
        st.want[job][name:lower()] = cmd == 'want' or nil
        msg(U.nice(name) .. (cmd == 'want' and (': shown as missing on ' .. job .. ' when it is not on.') or ': no longer watched.'))
    elseif cmd == 'ready' or cmd == 'unready' then
        if rest == '' then local l = {} for k in pairs(st.ready) do l[#l + 1] = U.nice(k) end
            return msg('READY alerts: ' .. (#l > 0 and table.concat(l, ', ') or 'none') .. '   (//tmr ready <spell or ability>)') end
        local name = find_name(rest)
        st.ready[name:lower()] = cmd == 'ready' or nil
        msg(name .. ': READY alert ' .. (cmd == 'ready' and 'on.' or 'off.'))
    elseif cmd == 'share' or cmd == 'unshare' then
        if rest == '' then local l = {} for k in pairs(st.share) do l[#l + 1] = U.nice(k) end
            return msg('Shared with your other characters: ' .. (#l > 0 and table.concat(l, ', ') or 'none') .. '   (//tmr share <name>)') end
        local name = find_name(rest)
        st.share[name:lower()] = cmd == 'share' or nil
        msg(name .. (cmd == 'share' and ': sent to your other characters.' or ': no longer shared.'))
    elseif cmd == 'immune' then
        if (args[1] or '') == 'clear' then
            local who = table.concat(args, ' ', 2)
            if who == '' then st.immune = {} else st.immune[who] = nil end
            msg('Immunities forgotten' .. (who ~= '' and (' for ' .. who) or '') .. '.')
        else
            local n = 0
            for m, l in pairs(st.immune) do local t = {} for k in pairs(l) do t[#t + 1] = k end; msg('  ' .. m .. ': ' .. table.concat(t, ', ')); n = n + 1 end
            if n == 0 then msg('No immunities remembered yet.') end
            return
        end
    elseif cmd == 'debug' then
        D.debug = not D.debug
        return msg('Debug ' .. (D.debug and 'on: your spells and abilities are written to chat.' or 'off.'))
    elseif cmd == 'size' then
        local n = tonumber(args[1])
        if not n then return msg('Size: ' .. st.size) end
        st.size = U.clamp(math.floor(n), 10, 48)
    elseif cmd == 'width' then
        local n = tonumber(args[1])
        if not n then return msg('Width: ' .. st.width) end
        st.width = U.clamp(math.floor(n), 120, 500)
    elseif cmd == 'bars' then
        local v = (args[1] or ''):lower()
        if v ~= 'under' and v ~= 'full' and v ~= 'none' then return msg('//tmr bars under|full|none   (now: ' .. st.bars .. ')') end
        st.bars = v
    elseif cmd == 'grow' then
        local v = (args[1] or ''):lower()
        local box = (args[2] or 'panel'):lower()
        if box ~= 'panel' and not TITLE[box] then return msg('//tmr grow <way> [' .. table.concat(GROUPS, '|') .. ']') end
        if (v == 'main' or v == 'same') and box ~= 'panel' then v = '' end
        if v ~= '' and not B.WAY[v] or v == '' and (box == 'panel' or not args[1]) then return msg('//tmr grow ' .. table.concat(B.WAYS, '|') .. ' [box]') end
        B.set_grow(B.boxes[box], v); rebuild = true
        msg((box == 'panel' and 'Main panel' or LONG[box]) .. ': ' .. (v == '' and 'same way as the main panel' or B.WAY[v].name:lower()) .. '.')
    elseif cmd == 'wrap' or cmd == 'step' then
        local n, box = tonumber(args[1]), (args[2] or 'panel'):lower()
        if not n or box ~= 'panel' and not TITLE[box] then return msg('//tmr ' .. cmd .. ' <number> [' .. table.concat(GROUPS, '|') .. ']') end
        local t = box == 'panel' and st or st.groups[box]
        t[cmd] = U.clamp(math.floor(n), 0, cmd == 'wrap' and 20 or 300)
        msg((box == 'panel' and 'Main panel' or LONG[box]) .. ': ' .. (cmd == 'wrap' and (t.wrap == 0 and 'all in one go' or t.wrap .. ' per column or line') or ('a step of ' .. t.step)) .. '.')
    elseif cmd == 'lock' or cmd == 'unlock' then
        st.locked = cmd == 'lock'
        msg(st.locked and 'Locked: the timers stay put and clicks go through.' or 'Unlocked: drag to move.')
    elseif cmd == 'show' or (cmd == 'hide' and rest == '') then
        st.visible = cmd == 'show'
    elseif cmd == 'pos' then
        local x, y = tonumber(args[1]), tonumber(args[2])
        if not (x and y) then return msg(('Position: %d %d'):format(st.x, st.y)) end
        st.x, st.y = x, y
    elseif cmd == 'shadows' or cmd == 'sh' then
        -- shadows left and buff strengths: what they were worked out from; "//tmr sh watch" reports each cast and shadow used
        local a = (args[1] or ''):lower()
        if a == 'watch' then SH.verbose = not SH.verbose; msg('Shadow reports: ' .. (SH.verbose and 'on' or 'off')); return end
        if SH.left then msg(('%s: %d of %d shadows left'):format(SH.spell or 'Shadows', SH.left, SH.max or 0))
        else msg('Shadows: none counted (cast Occultation, Zephyr Mantle, Blink or Utsusemi on yourself)') end
        if SH.info then msg('  last cast: ' .. SH.info) end
        for _, pc in ipairs(SH.pieces or {}) do msg('    ' .. pc) end
        for id, v in pairs(STR) do
            msg(('%s: %s'):format(v.spell, v.info))
            for _, pc in ipairs(v.pieces or {}) do msg('    ' .. pc) end
        end
        for _, v in pairs(SH.extra()) do msg(v) end
    elseif cmd == 'menuhover' then                         -- (1.8.3: //tmr hover is the details box, so this one was never reached)
        if args[1] == 'ok' then
            if HOVER and BUILD.mod.accept(HOVER.read, BUILD.path(me)) then BUILD.old = false; st.menu_hover = true end
        elseif args[1] == 'on' then st.menu_hover = true elseif args[1] == 'off' then st.menu_hover = false else st.menu_hover = not st.menu_hover end
        A.changed()
        msg('Spell under the magic menu cursor: ' .. (st.menu_hover and (BUILD.old and 'paused since the game update (//tmr menuhover ok to try it)' or 'shown') or 'off') .. (HOVER and '' or ' (the helper libs/_TimersMenu.dll did not load)'))
    elseif (cmd == 'skill' or cmd == 'skills') and args[1] == 'watch' then
        SK.watch = not SK.watch
        msg('Skill packets ' .. (SK.watch and 'shown as they come (//tmr skill watch again to stop).' or 'no longer shown.'))
        return
    elseif (cmd == 'skill' or cmd == 'skills') and args[1] == 'base' then
        local names = {blue = 'blue_magic', blu = 'blue_magic', enhancing = 'enhancing_magic', enh = 'enhancing_magic',
            geo = 'geomancy', geomancy = 'geomancy', handbell = 'handbell'}
        local k, n = 'blue_magic', args[2]
        if names[(args[2] or ''):lower()] then k, n = names[args[2]:lower()], args[3] end
        st.skill_base = type(st.skill_base) == 'table' and st.skill_base or {}
        if n == 'auto' then st.skill_base[k] = nil; msg(k:gsub('_', ' ') .. ': without-gear skill worked out by itself again.')
        elseif tonumber(n) then
            st.skill_base[k] = math.floor(tonumber(n))
            msg(('%s without gear: %d (fixed; gear you wear is added to it). //tmr skill base %s auto to undo.')
                :format(k:gsub('_', ' '), st.skill_base[k], k == 'blue_magic' and '' or args[2]))
        else
            return msg('//tmr skill base [blue|enhancing|geo] <number|auto>   your skill without gear (merits and gifts in)')
        end
    elseif cmd == 'skill' or cmd == 'skills' then
        -- each magic skill as TimersPlus counts it for what you have on, and which pieces it counted
        for _, it in ipairs({{'enhancing_magic', 'Enhancing'}, {'blue_magic', 'Blue Magic'}, {'geomancy', 'Geomancy'},
                {'handbell', 'Handbell'}}) do
            local v = SK.now(it[1])
            if v > 0 then
                local total, base, gear, pieces = skill_parts(it[1])
                msg(('%s: %d = %d without gear%s + %d from what you have on'):format(it[2], total, base,
                    SK.fixed(it[1]) and ' (fixed)' or '', gear))
                msg('   gear counted: ' .. (#pieces > 0 and table.concat(pieces, ', ') or 'none'))
            end
        end
        msg('  A piece with skill on it missing from "gear counted" is one TimersPlus can\'t read yet.')
        msg('  "Without gear" should stay the same whatever set you have on.')
    elseif cmd == 'stoneskin' or cmd == 'ss' then
        -- what the Stoneskin strength is based on; "//tmr ss watch" also reports each cast and when it wears off
        local a = (args[1] or ''):lower()
        if a == 'watch' then SS.verbose = not SS.verbose; msg('Stoneskin reports: ' .. (SS.verbose and 'on' or 'off')); return end
        if SS.left then msg(('Stoneskin: %d when cast'):format(SS.max or 0)) else msg('Stoneskin: not on (or not cast since loading)') end
        if SS.info then msg('  last cast: ' .. SS.info) end
        for _, pc in ipairs(SS.pieces or {}) do msg('    ' .. pc) end
        local gs, gp, now_pieces = SS.gear()
        msg(('  wearing now: MND %s, skill +%d from gear, Stoneskin+ %d'):format(tostring(SS.mnd() or '?'), gs, gp))
        for _, pc in ipairs(now_pieces) do msg('    ' .. pc) end
    elseif cmd == 'atma' then
        if (args[1] or ''):lower() == 'clear' then D.atma_set({}); msg('Atma list cleared.'); return end
        local any = false
        for i = 1, 3 do
            local a = D.atma_by_name(D.atma.slots[i])
            if a then any = true; msg(('%d. %s: %s'):format(i, a.name, a.fx)) end
        end
        if not any then msg('No Atma known. Talk to an Atma Infusionist (or infuse one) and TimersPlus will name them.') end
    elseif cmd == 'demo' then
        local pet = (args[1] or ''):lower() == 'pet'
        if pet and not (D.demo and D.demo_pet) then D.demo, D.demo_pet = true, true
        elseif not pet and D.demo and D.demo_pet then D.demo_pet = false
        else D.demo, D.demo_pet = not D.demo, false end
        D.demo_t0 = os.clock()
        M.dirty = true
        msg(not D.demo and 'Demo off.' or D.demo_pet and 'Demo on: only your made-up pet\'s buffs and debuffs. //tmr demo pet again to stop.'
            or 'Demo on: made-up timers and names. //tmr demo again to stop (//tmr demo pet: only the pet\'s).')
    elseif cmd == 'plugin' then
        st.retire_plugin = args[1] == 'on'
        if st.retire_plugin then retire_plugin(true); msg('The Timers plugin is unloaded, and its commands come here.')
        else windower.send_command('unalias timers; load timers'); msg('The Timers plugin is back, and TimersPlus leaves it alone.') end
    elseif cmd == 'sync' then
        st.synced = os.time()
        S.save()
        local f = io.open(SYNC_PATH, 'w')
        if f then f:write(('return {from = %q, t = %d}\n'):format(me, st.synced)); f:close() end
        windower.send_ipc_message(('tmr sync %s %d'):format(me, st.synced))
        msg('Copied this character\'s setup to your other characters. Ones that are logged out take it on when they next load.')
        return
    elseif cmd == 'reset' then
        local keep_learned, synced, naked, hist, selfd = st.learned, st.synced, st.naked_skill3, st.lhist, st.selfdur
        st = U.copy(defaults); st.learned = keep_learned; st.synced = synced; st.lhist = hist; st.selfdur = selfd or {}
        st.naked_skill3 = naked                   -- skills stay learned; a fixed //tmr skill base goes (back to auto)
        S.sanitize(); rebuild = true
        msg('Settings back to default (learned durations kept).')
    else
        return help()
    end
    S.save()
    if rebuild then B.build_all() end
    M.dirty = true
    if W.open then W.use(); W.dirty = true end
end)
