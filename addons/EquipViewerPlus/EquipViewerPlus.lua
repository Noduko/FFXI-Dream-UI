--[[
        EquipViewerPlus - a reworked EquipViewer.
        Based on EquipViewer 3.3.1, Copyright © 2021, Rubenator (original by Tako).
        All rights reserved.

        Redistribution and use in source and binary forms, with or without
        modification, are permitted provided that the following conditions are met:

            * Redistributions of source code must retain the above copyright
              notice, this list of conditions and the following disclaimer.
            * Redistributions in binary form must reproduce the above copyright
              notice, this list of conditions and the following disclaimer in the
              documentation and/or other materials provided with the distribution.
            * Neither the name of EquipViewer nor the
              names of its contributors may be used to endorse or promote products
              derived from this software without specific prior written permission.

        THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
        ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
        WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
        DISCLAIMED. IN NO EVENT SHALL Rubenator BE LIABLE FOR ANY
        DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
        (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
        LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
        ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
        (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
        SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]
--[[
    What is new over EquipViewer:
      * drag the panel with the left mouse button, any time (//evp lock stops it)
      * Ctrl + mouse wheel over the panel resizes it
      * border, slot squares, padding and spacing, colour themes
      * a theme for each job if you like, and //evp border off stays off whatever the theme
      * layouts: 4x4 grid, 8x2, one row, one column
      * hover a slot for the item's name, augments and description
      * a slot marks a gear change in a style you pick (glow, fade, dot, tint, full), and can ignore quick swaps
      * settings are kept per character (data/<name>.lua), so several game windows never share a file
      * //evp demo fills the panel with a made-up set for testing and screenshots
]]
_addon.name = 'EquipViewerPlus'
_addon.version = '1.4.1'
_addon.author = 'Draylo (EquipViewer by Tako, Rubenator)'
_addon.commands = { 'equipviewerplus', 'evp' }
-- Windower grows its room for text in steps, for every addon together, and the screen flashes for a frame when it does.
-- So hidden spare texts are made when the addon loads (when a reload flashes anyway), as many as this character's
-- busiest moment needed last time, and every text made later lets one spare go first: windows opening later fit in
-- the room already there instead of growing it. (The number is kept per character in data/textpeak_<name>.txt.)
do
    local T_ = require('texts')
    local real_new, real_destroy = T_.new, T_.destroy
    local live, peak, saved, spare, me_ = 0, 0, 0, {}, nil
    local DIR = windower.addon_path .. 'data/'
    local function path() return me_ and (DIR .. 'textpeak_' .. me_ .. '.txt') end
    local function fill()
        local p = windower.ffxi.get_player()
        if not p or me_ == p.name then return end
        me_ = p.name
        local h = io.open(path(), 'r')
        local n = h and tonumber(h:read('*l')) or 250
        if h then h:close() end
        saved = n
        n = math.min(400, math.max(0, n - live))
        for i = #spare + 1, n do
            local o = real_new('', {pos = {x = -6000, y = -6000}, text = {size = 1, alpha = 0}, bg = {visible = false, alpha = 0}, flags = {draggable = false}})
            o:hide(); spare[i] = o
        end
    end
    local function keep()
        if not me_ or peak <= saved then return end
        if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
        local h = io.open(path(), 'w')
        if h then h:write(tostring(peak)); h:close(); saved = peak end
    end
    T_.new = function(...)
        local o = table.remove(spare)
        if o then real_destroy(o) end
        live = live + 1
        if live > peak then peak = live end
        return real_new(...)
    end
    T_.destroy = function(t) live = live - 1; return real_destroy(t) end
    fill()
    local last = os.clock()
    windower.register_event('login', function() coroutine.schedule(fill, 1) end)
    windower.register_event('logout', function() keep(); me_, peak = nil, live end)
    windower.register_event('unload', keep)
    windower.register_event('prerender', function()
        local now = os.clock()
        if now - last > 30 then last = now; keep() end
    end)
end

require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)
require('retire').setup({'equipviewer'})          -- offers to rename the old addon this replaces (//<command> retire)

require('luau')
local bit = require('bit')
local images = require('images')
local texts = require('texts')
local packets = require('packets')
local res = require('resources')
local icon_extractor = require('icon_extractor')
local has_extdata, extdata = pcall(require, 'extdata')

local PATH = windower.addon_path
local ICONS = PATH .. 'icons/'
local DATA = PATH .. 'data/'

local function msg(s) windower.add_to_chat(207, '[EquipViewerPlus] ' .. s) end

----------------------------------------------------------------------------- slots
-- display_pos is the slot's place in the game's own 4x4 equipment grid, read left to right, top to bottom
local slots = {
    [0] =  {slot_name = 'main',       display_pos = 0},
    [1] =  {slot_name = 'sub',        display_pos = 1},
    [2] =  {slot_name = 'range',      display_pos = 2},
    [3] =  {slot_name = 'ammo',       display_pos = 3},
    [4] =  {slot_name = 'head',       display_pos = 4},
    [5] =  {slot_name = 'body',       display_pos = 8},
    [6] =  {slot_name = 'hands',      display_pos = 9},
    [7] =  {slot_name = 'legs',       display_pos = 14},
    [8] =  {slot_name = 'feet',       display_pos = 15},
    [9] =  {slot_name = 'neck',       display_pos = 5},
    [10] = {slot_name = 'waist',      display_pos = 13},
    [11] = {slot_name = 'left_ear',   display_pos = 6},
    [12] = {slot_name = 'right_ear',  display_pos = 7},
    [13] = {slot_name = 'left_ring',  display_pos = 10},
    [14] = {slot_name = 'right_ring', display_pos = 11},
    [15] = {slot_name = 'back',       display_pos = 12},
}
for id, d in pairs(slots) do d.slot_id = id; d.item_id = 0 end

local LAYOUT_COLS = {grid = 4, wide = 8, row = 16, column = 1}
-- how a gear change is marked, and for how long (seconds)
local FX_TIME = {off = 0, glow = 1.0, fade = 0.5, dot = 2.5, tint = 0.9, full = 0.4}
local FX_NAMES = {'off', 'glow', 'fade', 'dot', 'tint', 'full'}

----------------------------------------------------------------------------- settings (one file per character)
local themes = {
    classic    = {bg = {0, 0, 0, 72}, border = false, cells = false, pad = 0, gap = 0},
    slate      = {bg = {16, 18, 24, 190}, border = {150, 160, 180, 255, 2}, cells = {255, 255, 255, 18}, pad = 4, gap = 2},
    vanadiel   = {bg = {10, 20, 60, 200}, border = {170, 190, 255, 255, 2}, cells = {120, 150, 255, 30}, pad = 4, gap = 2},
    azure      = {bg = {4, 22, 40, 200}, border = {60, 180, 230, 255, 2}, cells = {90, 200, 255, 26}, pad = 4, gap = 2},
    gold       = {bg = {20, 14, 4, 200}, border = {220, 180, 90, 255, 2}, cells = {255, 210, 120, 24}, pad = 4, gap = 2},
    crimson    = {bg = {30, 6, 8, 200}, border = {200, 70, 70, 255, 2}, cells = {255, 120, 120, 24}, pad = 4, gap = 2},
    glass      = {bg = {255, 255, 255, 28}, border = {255, 255, 255, 120, 1}, cells = false, pad = 3, gap = 1},
    sandoria   = {bg = {40, 8, 12, 205}, border = {200, 200, 215, 255, 2}, cells = {255, 120, 120, 24}, pad = 4, gap = 2},
    bastok     = {bg = {18, 26, 36, 205}, border = {80, 150, 230, 255, 2}, cells = {120, 170, 240, 24}, pad = 4, gap = 2},
    windurst   = {bg = {8, 28, 14, 205}, border = {220, 190, 80, 255, 2}, cells = {140, 220, 120, 24}, pad = 4, gap = 2},
    jeuno      = {bg = {30, 12, 34, 205}, border = {225, 185, 90, 255, 2}, cells = {230, 180, 255, 24}, pad = 4, gap = 2},
    ahturhgan  = {bg = {4, 32, 34, 205}, border = {215, 180, 110, 255, 2}, cells = {100, 220, 210, 24}, pad = 4, gap = 2},
    adoulin    = {bg = {34, 40, 44, 200}, border = {225, 240, 225, 255, 2}, cells = {140, 220, 160, 24}, pad = 4, gap = 2},
    ffwindow   = {bg = {8, 16, 96, 215}, border = {225, 230, 240, 255, 2}, cells = {120, 140, 255, 28}, pad = 4, gap = 2},
    promathia  = {bg = {8, 6, 12, 215}, border = {190, 170, 230, 255, 2}, cells = {190, 170, 230, 20}, pad = 4, gap = 2},
    abyssea    = {bg = {24, 6, 30, 210}, border = {220, 60, 200, 255, 2}, cells = {220, 90, 220, 24}, pad = 4, gap = 2},
    dynamis    = {bg = {16, 2, 4, 215}, border = {170, 20, 30, 255, 2}, cells = {200, 40, 50, 24}, pad = 4, gap = 2},
    moghouse   = {bg = {40, 26, 16, 210}, border = {235, 220, 180, 255, 2}, cells = {240, 210, 160, 22}, pad = 4, gap = 2},
    crystal    = {bg = {170, 220, 235, 60}, border = {235, 250, 255, 200, 1}, cells = {255, 255, 255, 30}, pad = 3, gap = 2},
    fire       = {bg = {36, 8, 4, 205}, border = {240, 90, 40, 255, 2}, cells = {255, 120, 80, 24}, pad = 4, gap = 2},
    ice        = {bg = {10, 26, 40, 200}, border = {170, 230, 255, 255, 2}, cells = {190, 235, 255, 26}, pad = 4, gap = 1},
    wind       = {bg = {6, 30, 16, 200}, border = {90, 220, 120, 255, 2}, cells = {120, 240, 150, 24}, pad = 4, gap = 1},
    earth      = {bg = {34, 24, 6, 205}, border = {220, 160, 50, 255, 2}, cells = {240, 190, 90, 24}, pad = 4, gap = 1},
    lightning  = {bg = {24, 8, 40, 205}, border = {190, 120, 255, 255, 2}, cells = {200, 150, 255, 24}, pad = 4, gap = 2},
    water      = {bg = {4, 12, 40, 205}, border = {50, 120, 240, 255, 2}, cells = {90, 150, 255, 24}, pad = 4, gap = 2},
    light      = {bg = {40, 36, 24, 190}, border = {255, 245, 200, 255, 2}, cells = {255, 250, 220, 26}, pad = 4, gap = 2},
    dark       = {bg = {8, 4, 14, 220}, border = {120, 70, 170, 255, 2}, cells = {140, 90, 190, 20}, pad = 4, gap = 2},
    moogle     = {bg = {40, 34, 40, 200}, border = {230, 50, 70, 255, 2}, cells = {255, 170, 200, 26}, pad = 4, gap = 2},
    chocobo    = {bg = {44, 36, 6, 205}, border = {250, 210, 60, 255, 2}, cells = {255, 225, 110, 24}, pad = 4, gap = 2},
    mythril    = {bg = {28, 32, 38, 200}, border = {200, 210, 225, 255, 2}, cells = {220, 230, 245, 22}, pad = 4, gap = 2},
    tonberry   = {bg = {14, 30, 20, 205}, border = {255, 150, 40, 255, 2}, cells = {120, 200, 140, 24}, pad = 4, gap = 2},
}
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok', 'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse', 'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo', 'mythril', 'tonberry'}

local JOBS = {'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN'}

local defaults = {
    x = 500, y = 500,
    size = 32,                  -- pixels per slot; padding, spacing and border scale with it
    layout = 'grid',
    theme = 'slate',
    pad = 4, gap = 2,
    bg = {red = 16, green = 18, blue = 24, alpha = 190},
    border = {on = true, width = 2, red = 150, green = 160, blue = 180, alpha = 255},
    cells = {on = true, red = 255, green = 255, blue = 255, alpha = 18},
    border_off = false,         -- //evp border off: no border, whatever the theme
    job_themes = {},            -- job = theme name ('' = none: the normal look)
    icon_alpha = 255,
    tooltip = true,
    colormode = false,          -- tooltip colours and grouping on/off (off = the plain text tooltip)
    flash_style = 'glow',       -- off | glow | fade | dot | tint | full
    flash_delay = 1.5,          -- seconds an item must stay on before its change is marked (0 = at once)
    flash_slots = 'all',        -- all | weapons
    flash_combat = true,        -- false = no marks while engaged
    locked = false,
    visible = true,
    show_encumbrance = true,
    show_ammo_count = true,
    hide_on_zone = true,
    hide_on_cutscene = true,
    left_justify = false,
    synced = 0,                 -- time of the last //evp sync this character took on
}

for _, j in ipairs(JOBS) do defaults.job_themes[j] = '' end

local st = nil              -- this character's settings
local me = nil              -- this character's name

local function copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = type(v) == 'table' and copy(v) or v end
    return o
end
local function overlay(base, over)
    for k, v in pairs(over) do
        if type(v) == 'table' and type(base[k]) == 'table' then overlay(base[k], v)
        elseif type(v) == type(base[k]) then base[k] = v end
    end
    return base
end
local function ser(v, ind)
    if type(v) == 'table' then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys)
        local out = {'{\n'}
        for _, k in ipairs(keys) do
            out[#out + 1] = ind .. '    ' .. k .. ' = ' .. ser(v[k], ind .. '    ') .. ',\n'
        end
        out[#out + 1] = ind .. '}'
        return table.concat(out)
    elseif type(v) == 'string' then
        return ('%q'):format(v)
    end
    return tostring(v)
end

local function save()
    if not st or not me then return end
    local file, tmp = DATA .. me .. '.lua', DATA .. me .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write('return ' .. ser(st, '') .. '\n')
    f:close()
    os.remove(file)
    os.rename(tmp, file)
end

-- reads a settings file as data only: a plain table, with nothing it could call
local function read_table(path)
    local f = io.open(path, 'r')
    if not f then return nil end
    local s = f:read('*a'); f:close()
    if not s:match('^%s*return%s*{') then return nil, true end
    local fn = loadstring(s)
    if not fn then return nil, true end
    setfenv(fn, {})
    local ok, t = pcall(fn)
    if ok and type(t) == 'table' then return t end
    return nil, true                            -- there, but not readable
end

local function check_settings()                 -- names that no longer mean anything go back to normal
    if not LAYOUT_COLS[st.layout] then st.layout = 'grid' end
    if not FX_TIME[st.flash_style] then st.flash_style = 'glow' end
    for j, n in pairs(st.job_themes) do if n ~= '' and not themes[n] then st.job_themes[j] = '' end end
end

local function load_settings()
    st = copy(defaults)
    local t, broken = read_table(DATA .. me .. '.lua')
    if t then
        overlay(st, t)
        if t.flash == false then st.flash_style = 'off' end     -- from 1.0.0
    elseif broken then
        -- keep the defaults
    else                                        -- first time: start where this character's EquipViewer was
        local f = io.open(PATH .. '../equipviewer/data/settings.xml', 'r')
        if f then
            local xml = f:read('*a'); f:close()
            local tag = me:lower()
            local sec = xml:match('<' .. tag .. '>(.-)</' .. tag .. '>')
            if sec then
                local x, y = sec:match('<pos>.-<x>(%-?%d+)</x>.-<y>(%-?%d+)</y>')
                local size = sec:match('<size>(%d+)</size>')
                if x and y then st.x, st.y = tonumber(x), tonumber(y) end
                if size then st.size = math.max(16, math.min(96, tonumber(size))) end
            end
        end
    end
    check_settings()
end

-- //evp sync: one character's look copied to the others. Each character still keeps its own file;
-- data/_sync.lua only says whose file to copy and when, and is written by the character that typed the command.
local SYNC_PATH = DATA .. '_sync.lua'
local function adopt(from, stamp)       -- take on another character's settings; true if anything was copied
    if not st or not me or from == me or (st.synced or 0) >= stamp then return false end
    local t = read_table(DATA .. from .. '.lua')
    if not t then return false end
    st = overlay(copy(defaults), t)
    check_settings()
    st.synced = stamp
    save()
    return true
end
local function adopt_pending()          -- a sync that happened while this character was not loaded
    local s = read_table(SYNC_PATH)
    if s and type(s.from) == 'string' and s.from:match('^%a+$') and type(s.t) == 'number' then return adopt(s.from, s.t) end
    return false
end

local function step_theme(cur, dir)              -- 'next' / 'prev' through the list
    local at = 1
    for i, n in ipairs(theme_names) do if n == cur then at = i end end
    return theme_names[(at - 1 + dir) % #theme_names + 1]
end

local function apply_theme(o, name)              -- o: the settings, or a job's look
    local t = themes[name]
    if not t then return false end
    o.theme = name
    o.bg.red, o.bg.green, o.bg.blue, o.bg.alpha = t.bg[1], t.bg[2], t.bg[3], t.bg[4]
    o.border.on = t.border and not st.border_off or false
    if t.border then
        o.border.red, o.border.green, o.border.blue, o.border.alpha, o.border.width =
            t.border[1], t.border[2], t.border[3], t.border[4], t.border[5]
    end
    o.cells.on = t.cells and true or false
    if t.cells then
        o.cells.red, o.cells.green, o.cells.blue, o.cells.alpha = t.cells[1], t.cells[2], t.cells[3], t.cells[4]
    end
    o.pad, o.gap = t.pad, t.gap
    return true
end

-- What the panel is drawn with: the settings, or the current job's own theme on top of them.
-- The normal look is never overwritten, so a job without a theme of its own goes back to it.
local job = nil             -- 'BLU', ...
local look = nil
local function job_theme()  -- the current job's own theme, or nil
    local n = st and job and st.job_themes[job]
    return n and n ~= '' and n or nil
end
local function set_look()
    local n = job_theme()
    if not n then look = st; return end
    look = {bg = copy(st.bg), border = copy(st.border), cells = copy(st.cells)}
    apply_theme(look, n)
end

----------------------------------------------------------------------------- ui objects
local ui = nil              -- nil until built
local zoning, cutscene = false, false
local demo = false
local enc_bits = 0
local hover = nil           -- slot id under the mouse
local mouse_x, mouse_y = 0, 0
local fx_busy = false        -- a change is waiting out the delay, or a mark is fading
local geo = {}              -- the last layout: x, y, w, h and each slot's square

local function shown()
    return ui ~= nil and st.visible and not zoning and not cutscene
end

local function rect(r, g, b, a)
    local o = images.new({color = {alpha = a or 255, red = r or 255, green = g or 255, blue = b or 255},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false})
    o:hide()
    return o
end
local function picture(path)
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 32, height = 32}, draggable = false})
    if path then o:path(path) end
    o:hide()
    return o
end

local function destroy()
    if not ui then return end
    for _, o in ipairs(ui.all) do o:destroy() end
    ui = nil
    hover = nil
end

-- The tooltip is text with its own background. Windower draws newer text over older text, so it is
-- made again each time it appears: then no other addon's text shows through it.
local function new_tip()
    local t = texts.new('', {
        pos = {x = 0, y = 0},
        text = {size = 10, font = 'Arial', alpha = 255, red = 235, green = 235, blue = 235,
            stroke = {width = 1, alpha = 160, red = 0, green = 0, blue = 0}},
        bg = {visible = true, alpha = 225, red = 10, green = 12, blue = 20},
        flags = {draggable = false, bold = false},
        padding = 6,
    })
    t:hide()
    return t
end

local function build()
    destroy()
    ui = {all = {}, border = {}, cell = {}, icon = {}, flash = {}, glow = {}, enc = {}}
    local function keep(o) ui.all[#ui.all + 1] = o; return o end

    ui.bg = keep(rect())
    for i = 1, 4 do ui.border[i] = keep(rect()) end
    for i = 0, 15 do ui.cell[i] = keep(rect()) end
    for i = 0, 15 do ui.icon[i] = keep(picture()) end
    for i = 0, 15 do ui.flash[i] = keep(rect(255, 255, 255, 0)) end
    for i = 0, 15 do
        ui.glow[i] = {}
        for e = 1, 4 do ui.glow[i][e] = keep(rect(255, 255, 255, 0)) end
    end
    for i = 0, 15 do ui.enc[i] = keep(picture(PATH .. 'encumbrance.png')) end
    ui.hl = keep(rect(255, 255, 255, 45))

    ui.ammo = keep(texts.new('', {
        pos = {x = 0, y = 0},
        text = {size = 9, alpha = 230, red = 255, green = 255, blue = 255,
            stroke = {width = 1, alpha = 127, red = 0, green = 0, blue = 0}},
        bg = {alpha = 0, red = 255, green = 255, blue = 255},
        flags = {draggable = false, right = not st.left_justify, bold = true, italic = true},
    }))
    ui.tip = keep(new_tip())
    ui.ammo:hide()
    ui.tip:hide()

    for id, d in pairs(slots) do                -- put back the icons we already know
        if d.item_id ~= 0 and d.icon_path then ui.icon[id]:path(d.icon_path) end
    end
end

-- positions, sizes, colours and visibility of everything, from the settings
local function redraw()
    if not ui then return end
    set_look()
    local vis = shown()
    local size = st.size
    local k = size / 32
    local bw = look.border.on and math.max(1, math.floor(look.border.width * k + 0.5)) or 0
    local pad = math.floor(look.pad * k + 0.5)
    local gap = math.floor(look.gap * k + 0.5)
    local cols = LAYOUT_COLS[st.layout]
    local rows = 16 / cols
    local w = bw * 2 + pad * 2 + cols * size + (cols - 1) * gap
    local h = bw * 2 + pad * 2 + rows * size + (rows - 1) * gap

    local xres, yres = windower.get_windower_settings().ui_x_res, windower.get_windower_settings().ui_y_res
    st.x = math.max(0, math.min(st.x, xres - w))            -- never off the screen
    st.y = math.max(0, math.min(st.y, yres - h))
    local x, y = st.x, st.y
    geo.x, geo.y, geo.w, geo.h = x, y, w, h

    local function place(o, px, py, pw, ph, on)
        o:pos(px, py); o:size(pw, ph)
        if on then o:show() else o:hide() end
    end

    ui.bg:color(look.bg.red, look.bg.green, look.bg.blue); ui.bg:alpha(look.bg.alpha)
    place(ui.bg, x + bw, y + bw, w - bw * 2, h - bw * 2, vis)

    local b = look.border
    for i = 1, 4 do ui.border[i]:color(b.red, b.green, b.blue); ui.border[i]:alpha(b.alpha) end
    place(ui.border[1], x, y, w, bw, vis and b.on)
    place(ui.border[2], x, y + h - bw, w, bw, vis and b.on)
    place(ui.border[3], x, y + bw, bw, h - bw * 2, vis and b.on)
    place(ui.border[4], x + w - bw, y + bw, bw, h - bw * 2, vis and b.on)

    local c = look.cells
    for id, d in pairs(slots) do
        local sx = x + bw + pad + (d.display_pos % cols) * (size + gap)
        local sy = y + bw + pad + math.floor(d.display_pos / cols) * (size + gap)
        d.x, d.y = sx, sy
        ui.cell[id]:color(c.red, c.green, c.blue); ui.cell[id]:alpha(c.alpha)
        place(ui.cell[id], sx, sy, size, size, vis and c.on)
        ui.icon[id]:alpha(st.icon_alpha)
        place(ui.icon[id], sx, sy, size, size, vis and d.item_id ~= 0 and d.icon_path ~= nil)
        local fx = vis and d.fx_t ~= nil and st.flash_style
        if st.flash_style == 'dot' then
            local ds = math.max(4, math.floor(size * 0.2))
            ui.flash[id]:color(b.red, b.green, b.blue)
            place(ui.flash[id], sx + size - ds - 1, sy + 1, ds, ds, fx == 'dot')
        else
            ui.flash[id]:color(255, 255, 255)
            place(ui.flash[id], sx, sy, size, size, fx == 'full')
        end
        local gw, g = math.max(1, math.floor(2 * k + 0.5)), ui.glow[id]
        for e = 1, 4 do g[e]:color(b.red, b.green, b.blue) end
        place(g[1], sx, sy, size, gw, fx == 'glow')
        place(g[2], sx, sy + size - gw, size, gw, fx == 'glow')
        place(g[3], sx, sy + gw, gw, size - gw * 2, fx == 'glow')
        place(g[4], sx + size - gw, sy + gw, gw, size - gw * 2, fx == 'glow')
        ui.enc[id]:alpha(st.icon_alpha * 0.8)
        place(ui.enc[id], sx, sy, size, size, vis and st.show_encumbrance and bit.band(enc_bits, bit.lshift(1, id)) ~= 0)
    end

    local hs = hover and slots[hover]
    place(ui.hl, hs and hs.x or 0, hs and hs.y or 0, size, size, vis and hs ~= nil and st.tooltip)

    local am = slots[3]
    ui.ammo:size(size * 0.27)
    if st.left_justify then
        ui.ammo:pos(am.x + 1, am.y + size * 0.58)
    else
        ui.ammo:pos(-(xres - (am.x + size)), am.y + size * 0.58)
    end
    if vis and st.show_ammo_count and am.item_id ~= 0 and (am.count or 0) > 1 then
        ui.ammo:text(tostring(am.count)); ui.ammo:show()
    else
        ui.ammo:hide()
    end
    if not vis or not hover then ui.tip:hide() end
end

----------------------------------------------------------------------------- equipment
local function equipped_item(d)
    local eq = windower.ffxi.get_items('equipment')
    if not eq then return 0, 0 end
    d.bag_id = eq[d.slot_name .. '_bag']
    d.index = eq[d.slot_name]
    if not d.index or d.index == 0 then return 0, 0 end
    local it = windower.ffxi.get_items(d.bag_id, d.index)
    if not it then return 0, 0 end
    return it.id, it.count
end

-- icons are pulled from the game's own files the first time an item is seen
local function icon_for(item)
    local p = ICONS .. item .. '.bmp'
    if not windower.file_exists(p) then pcall(icon_extractor.item_by_id, item, p) end
    return windower.file_exists(p) and p or nil
end

local function set_slot(id, item, count, quiet)
    local d = slots[id]
    if not item or item == 65535 then item = 0 end
    if id == 3 then d.count = item ~= 0 and (count or d.count or 0) or nil end
    if item ~= d.item_id then
        d.item_id = item
        d.icon_path = item ~= 0 and icon_for(item) or nil
        if ui and d.icon_path then ui.icon[id]:path(d.icon_path) end
        if quiet or not st then
            d.settled, d.pending_t = item, nil
        else                                            -- every slot waits out the delay, so brief swaps are not marked
            d.pending_t = os.clock() + st.flash_delay
            fx_busy = true
        end
        if hover == id then hover = nil end             -- the tooltip is about the old item
    end
end

local function update_slot(id, bag, index, item, count)
    if demo or not st then return end
    local d = slots[id]
    if bag then d.bag_id, d.index = bag, index end
    if not item then
        if bag and index then
            if index == 0 then item, count = 0, 0
            else
                local it = windower.ffxi.get_items(bag, index)
                item, count = it and it.id or 0, count or (it and it.count) or 0
            end
        else
            item, count = equipped_item(d)
        end
    end
    set_slot(id, item, count)
    redraw()
end

local function read_all(quiet)
    for id, d in pairs(slots) do
        local item, count = equipped_item(d)
        set_slot(id, item, count, quiet)
    end
    redraw()
end

local function clear_all()
    for id, d in pairs(slots) do
        d.bag_id, d.index, d.fx_t = nil, nil, nil
        set_slot(id, 0, nil, true)
    end
    redraw()
end

----------------------------------------------------------------------------- demo: a made-up set, for testing and screenshots
local demo_set = {
    [0] = {'Tizona'}, [1] = {'Thibron'}, [3] = {'Chrono Bullet'},
    [4] = {'Adhemar Bonnet +1'}, [9] = {'Mirage Stole +2'}, [11] = {'Cessance Earring'}, [12] = {'Telos Earring'},
    [5] = {"Gleti's Cuirass"}, [6] = {'Adhemar Wrist. +1', 'adhemar wristbands +1'},
    [13] = {"Epona's Ring"}, [14] = {'Ilabrat Ring'},
    [15] = {"Rosmerta's Cape"}, [10] = {'Sailfi Belt +1'}, [7] = {'Samnuha Tights'}, [8] = {'Herculean Boots'},
}
local function demo_on()
    demo = true
    for id, d in pairs(slots) do
        local names, item = demo_set[id], nil
        if names then
            item = res.items:with('en', names[1]) or (names[2] and res.items:with('enl', names[2]))
        end
        d.bag_id, d.index = nil, nil
        set_slot(id, item and item.id or 0, id == 3 and 99 or nil)
    end
    redraw()
end
local function demo_off()
    demo = false
    read_all(true)
end

----------------------------------------------------------------------------- tooltip
-- weapons carry a skill, damage and delay; armour carries slots. Other items keep the plain layout.
local function is_gear(item, text)
    if item.type == 'Weapon' or item.type == 'Armor' or item.skill ~= nil
        or item.damage ~= nil or item.slots ~= nil then return true end
    -- any item whose text lists stats (DMG, or a number with + or -) gets the same grouped layout
    text = text or ''
    return text:find('DMG', 1, true) ~= nil or text:find('[%+%-]%d') ~= nil
end

local function tip_text(d)
    local item = res.items[d.item_id]
    if not item then return nil end
    local lines = {'\\cs(255,215,120)' .. (item.en or '?') .. '\\cr'}
    if has_extdata and d.bag_id and d.index and d.index ~= 0 then
        local it = windower.ffxi.get_items(d.bag_id, d.index)
        if it and it.id == d.item_id and it.extdata then
            local ok, x = pcall(extdata.decode, it)
            if ok and type(x) == 'table' and type(x.augments) == 'table' then
                for _, a in ipairs(x.augments) do
                    if type(a) == 'string' and a ~= '' and a ~= 'none' then
                        lines[#lines + 1] = '\\cs(120,220,255)' .. a .. '\\cr'
                    end
                end
            end
        end
    end
    local desc = res.item_descriptions[d.item_id]
    if not (desc and desc.en and desc.en ~= '') then return table.concat(lines, '\n') end

    -- weapons and armour: stats first, then a blank line and the effect text in a dimmer colour
    local body = {}
    for l in (desc.en .. '\n'):gmatch('(.-)\r?\n') do
        if l ~= '' then body[#body + 1] = l end
    end
    -- spacing: HP+100 -> HP +100, DEF:138 -> DEF: 138, Haste10% -> Haste 10%, "Regen"+3 -> "Regen" +3
    local function space_stats(l)
        l = l:gsub('([%a"%)])([%+%-]%d)', '%1 %2')
        l = l:gsub('(%a):(%d)', '%1: %2')
        l = l:gsub('(%a)(%d)', '%1 %2')
        return l
    end

    local cut = #body + 1                       -- effect text starts at the first line with no number, or with a "quoted" name
    for i, l in ipairs(body) do
        if not l:find('%d') or l:find('"', 1, true) then cut = i; break end
    end
    -- colours taken from the in-game Gain icons (XivParty buff icons 119-125), brightened for the dark tooltip
    local ICON = {STR = 'e8604a', DEX = 'd070e0', VIT = 'e0b050', AGI = '9ee05a', INT = '60dcc8', MND = '5a8ef0',
        CHR = 'd8d890', HP = 'ff966e', MP = '6ee86e', DEF = '8fd3ff', ATK = 'ff8a8a', DT = 'd9b85c',
        MATK = 'b8f0ff', MACC = 'c08cf0', MEVA = '5ee8a8'}  -- magic attack: ice blue; magic accuracy: purple; magic evasion: minty green
    local function cs(hex, text)
        return string.format('\\cs(%d,%d,%d)%s\\cr', tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16),
            tonumber(hex:sub(5, 6), 16), text)
    end
    -- reopen: the colour to return to after each coloured word (grey in the effect block, '' elsewhere)
    local function colour_stats(l, reopen)
        reopen = reopen or ''
        local function ccs(hex, text) return cs(hex, text) .. reopen end
        if l:find('Magic Damage') or l:find('Magic Attack') then return ccs(ICON.MATK, l) end
        if l:match('^Magic Accuracy %+%d+$') then return ccs(ICON.MACC, l) end   -- a plain 'Magic Accuracy +40' line: whole line purple, like Magic Damage
        -- 'Magic Accuracy' is set aside with a placeholder, so the word 'Accuracy' below does not split it
        l = l:gsub('%f[%w]Magic Accuracy%f[^%w]', '\1')
        l = l:gsub('%f[%w]Magic Evasion%f[^%w]', '\2')
        -- 'Ranged Accuracy' and 'Ranged Attack' are set aside too, so 'Ranged' takes the colour of its stat
        l = l:gsub('%f[%w]Ranged Accuracy%f[^%w]', '\4')
        l = l:gsub('%f[%w]Ranged Attack%f[^%w]', '\5')
        -- 'Damage taken -6%' is set aside the same way, so only that phrase turns yellow
        local dt_text = {}
        l = l:gsub('%f[%w]Damage taken %-%d+%%', function(m) dt_text[#dt_text + 1] = m; return '\3' end)
        -- a stat word is coloured on its own, so 'STR +28' shows only STR in red
        local tokens = {STR = ICON.STR, DEX = ICON.DEX, VIT = ICON.VIT, AGI = ICON.AGI, INT = ICON.INT,
            MND = ICON.MND, CHR = ICON.CHR, HP = ICON.HP, MP = ICON.MP, DEF = ICON.DEF, DMG = ICON.ATK,
            MATK = ICON.MATK, MAB = ICON.MATK, Attack = ICON.ATK, Accuracy = ICON.MACC,
            Evasion = '96e664', MACC = ICON.MACC}       -- Accuracy purple, Evasion green
        for word, hex in pairs(tokens) do
            l = l:gsub('%f[%w]' .. word .. '%f[^%w]', function(w) return ccs(hex, w) end)
        end
        l = l:gsub('\1', function() return ccs(ICON.MACC, 'Magic Accuracy') end)
        l = l:gsub('\2', function() return ccs(ICON.MEVA, 'Magic Evasion') end)
        l = l:gsub('\4', function() return ccs(ICON.MACC, 'Ranged Accuracy') end)
        l = l:gsub('\5', function() return ccs(ICON.ATK, 'Ranged Attack') end)
        l = l:gsub('\3', function() return ccs(ICON.DT, table.remove(dt_text, 1)) end)
        return l
    end

    if not st.colormode then                    -- colour mode off: the plain text tooltip
        for _, l in ipairs(body) do lines[#lines + 1] = l end
        return table.concat(lines, '\n')
    end
    if not is_gear(item, desc.en) then          -- plain items (text only): same stat colours, no grouping
        for _, l in ipairs(body) do lines[#lines + 1] = colour_stats(space_stats(l)) end
        return table.concat(lines, '\n')
    end

    local main, stats, skills, out = {}, {}, {}, {}
    -- the core stats (STR..CHR) are pulled out of whatever line they are on and put on one row of their own,
    -- right after the main line (DEF, HP, MP), so the main line and the core row read as one block
    local CORE = {'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR'}
    local core_parts = {}
    for i = 1, cut - 1 do
        local l = space_stats(body[i])
        local pos
        for _, w in ipairs(CORE) do
            local s = l:find('%f[%w]' .. w .. '%f[^%w]')
            if s and (not pos or s < pos) then pos = s end
        end
        if pos then
            core_parts[#core_parts + 1] = l:sub(pos)
            l = l:sub(1, pos - 1):gsub('%s+$', '')
        end
        if l ~= '' then
            if l:find('DMG') or l:find('DEF') then main[#main + 1] = colour_stats(l)
            elseif l:lower():find('skill') then skills[#skills + 1] = colour_stats(l)
            else stats[#stats + 1] = colour_stats(l) end
        end
    end
    if #core_parts > 0 then
        main[#main + 1] = colour_stats(table.concat(core_parts, ' '))
    end
    local function add_group(g)
        if #g == 0 then return end
        if #out > 0 then out[#out + 1] = '' end
        for _, l in ipairs(g) do out[#out + 1] = l end
    end
    add_group(main); add_group(stats); add_group(skills)

    -- effect text: a gap before the first effect, before each quoted name, and before each line with a number
    for i = cut, #body do
        local l = body[i]
        if i == cut or l:sub(1, 1) == '"' or l:find('%d') then
            if #out > 0 and out[#out] ~= '' then out[#out + 1] = '' end
        end
        -- effect text is grey, but named effects take the colour of their buff icon (XivParty buffIcons 33, 42, 43, 44)
        local txt = colour_stats(space_stats(l), '\\cs(165,170,185)')
        for _, e in ipairs({
            {'"Refresh"', '96e664'},    -- buff 43, green
            {'"Regen"', 'f5843c'},      -- buff 42, orange
            {'"Regain"', '8fd8ff'},     -- buff 44, light blue (was red)
            {'Haste', 'ff7a7c'},        -- buff 33, red-pink
            {'"Magic Def. Bonus"', '8fd3ff'}, -- defence, light blue (no buff icon)
            {'"Magic Atk. Bonus"', 'b8f0ff'}, -- magic attack, ice blue
        }) do
            local hex = e[2]
            txt = txt:gsub(e[1], string.format('\\cs(%d,%d,%d)%s\\cr\\cs(165,170,185)',
                tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16), e[1]))
        end
        out[#out + 1] = '\\cs(165,170,185)' .. txt .. '\\cr'
    end
    if #out > 0 then lines[#lines + 1] = '' end
    for _, l in ipairs(out) do lines[#lines + 1] = l end
    return table.concat(lines, '\n')
end

local function slot_at(x, y)
    for id, d in pairs(slots) do
        if d.x and x >= d.x and x < d.x + st.size and y >= d.y and y < d.y + st.size then return id end
    end
end

local function set_hover(id)
    if id and (not st.tooltip or slots[id].item_id == 0) then id = nil end
    if id == hover then return end
    hover = id
    if hover then
        local s = tip_text(slots[hover])
        if s then
            local old, new = ui.tip, new_tip()          -- a fresh tooltip: the newest text on screen
            for i, o in ipairs(ui.all) do if o == old then ui.all[i] = new; break end end
            old:destroy(); ui.tip = new
            ui.tip:text(s); ui.tip:pos(mouse_x + 18, mouse_y + 18); ui.tip:show()
        else hover = nil end
    end
    redraw()
end

----------------------------------------------------------------------------- mouse: drag to move, Ctrl + wheel to resize
local press, drag = nil, nil
local dirty = false
local last_draw = 0
-- ontop.lua briefly hands the mouse to another addon when its note covers our panel. Those notes are read
-- five times a second, so a note that comes and goes would close and reopen the tooltip five times a second
-- (the blink). The tooltip now only closes if the mouse stays given away for a moment.
local LET_GO = 0.4
local lost_t = nil
local lost_to = nil         -- the last addon we gave the mouse to, for //evp why
local ctrl_down = false

local function on_panel(x, y)
    return shown() and geo.x ~= nil and x >= geo.x and x < geo.x + geo.w and y >= geo.y and y < geo.y + geo.h
end

windower.register_event('mouse', require('ontop').wrap(function(t, x, y, delta, blocked)
    if not st or not ui then return end
    if t == 2 and press then                        -- left up: finish a drag whatever else is going on
        local was_drag = drag
        press, drag = nil, nil
        if was_drag then save() end
        return true
    end
    if blocked then return end
    if t == 0 then                                  -- move
        if x == -9999 then                          -- ontop: another addon's window has the mouse here
            if hover and not lost_t then lost_t = os.clock() end
            local n = require('ontop').note()
            if n then lost_to = n end
            return
        end
        lost_t = nil
        mouse_x, mouse_y = x, y
        if press then
            if not drag and (math.abs(x - press.x) > 3 or math.abs(y - press.y) > 3) then
                drag = {dx = press.x - st.x, dy = press.y - st.y}
                set_hover(nil)
            end
            if drag then st.x, st.y = x - drag.dx, y - drag.dy; dirty = true; return true end
            return
        end
        set_hover(on_panel(x, y) and slot_at(x, y) or nil)
    elseif t == 1 then                              -- left down
        if not st.locked and on_panel(x, y) then press = {x = x, y = y}; return true end
    elseif t == 10 then                             -- wheel
        if ctrl_down and on_panel(x, y) then
            local n = math.max(16, math.min(96, st.size + (delta > 0 and 2 or -2)))
            if n ~= st.size then st.size = n; set_hover(nil); save(); redraw() end
            return true
        end
    end
end, {   -- ontop.lua: clicks stay with the window in use, not whatever is under it
    windows = function() return nil end,
    panel = function(x, y) return st and ui and on_panel(x, y) end,
    busy = function() return press ~= nil end,
}))

-- Ctrl held? (left 29 / right 157) - each game window only hears its own keyboard
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)

windower.register_event('prerender', function()
    if not ui then return end
    local now = os.clock()
    if dirty and now - last_draw >= 0.02 then dirty = false; last_draw = now; redraw() end

    if fx_busy then                                 -- gear-change marks
        local any, vis, style, ended = false, shown(), st.flash_style, false
        local dur = FX_TIME[style]
        for id, d in pairs(slots) do
            if d.pending_t and now >= d.pending_t then      -- the item stayed on: is it a real change?
                d.pending_t = nil
                if d.item_id ~= d.settled then
                    d.settled = d.item_id
                    if d.item_id ~= 0 and dur > 0 and vis and (st.flash_slots == 'all' or id <= 3)
                        and (st.flash_combat or (windower.ffxi.get_player() or {}).status ~= 1) then
                        d.fx_t = now
                    end
                end
            end
            if d.fx_t then
                local e = now - d.fx_t
                local p = dur > 0 and e / dur or 1
                if p >= 1 or not vis then
                    d.fx_t = nil; ended = true
                elseif style == 'full' then
                    ui.flash[id]:alpha(math.floor(170 * (1 - p))); ui.flash[id]:show()
                elseif style == 'dot' then                  -- stays, then fades in the last half second
                    ui.flash[id]:alpha(e < dur - 0.5 and 255 or math.floor(255 * (dur - e) / 0.5)); ui.flash[id]:show()
                elseif style == 'glow' then
                    local a = math.floor(255 * (1 - p))
                    for i = 1, 4 do ui.glow[id][i]:alpha(a); ui.glow[id][i]:show() end
                elseif style == 'fade' then
                    ui.icon[id]:alpha(math.floor(st.icon_alpha * (0.35 + 0.65 * p)))
                elseif style == 'tint' then                 -- the square behind the icon, in the border colour
                    local base = look.cells.on and look.cells.alpha or 0
                    ui.cell[id]:color(look.border.red, look.border.green, look.border.blue)
                    ui.cell[id]:alpha(math.floor(150 * (1 - p) + base * p)); ui.cell[id]:show()
                end
            end
            if d.fx_t or d.pending_t then any = true end
        end
        fx_busy = any
        if ended then redraw() end                      -- back to normal
    end

    if lost_t and now - lost_t >= LET_GO then lost_t = nil; set_hover(nil) end

    if hover and ui.tip:visible() then              -- keep the tooltip by the cursor and on the screen
        local w, h = ui.tip:extents()
        local ws = windower.get_windower_settings()
        local tx, ty = mouse_x + 18, mouse_y + 18
        if w and tx + w > ws.ui_x_res then tx = mouse_x - w - 8 end
        if h and ty + h > ws.ui_y_res then ty = mouse_y - h - 8 end
        ui.tip:pos(math.max(0, tx), math.max(0, ty))
    end
end)

----------------------------------------------------------------------------- start / stop
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    if not windower.dir_exists(ICONS) then windower.create_dir(ICONS) end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    for _, f in ipairs(windower.get_dir(ICONS) or {}) do        -- leftovers from 1.0 / 1.1
        if f:sub(-4) == '.tmp' and f:find('.' .. me .. '.', 1, true) then os.remove(ICONS .. f) end
    end
    load_settings()
    adopt_pending()
    job = p and p.main_job or nil
    set_look()
    zoning, cutscene, demo = false, (p and p.status == 4 and st.hide_on_cutscene) or false, false

    local last = windower.packets.last_incoming(0x01B)      -- encumbrance as of the last job info
    if last then
        local ok, pk = pcall(packets.parse, 'incoming', last)
        if ok and pk and pk['Encumbrance Flags'] then enc_bits = pk['Encumbrance Flags'] end
    end

    for _, d in pairs(slots) do d.item_id, d.icon_path, d.fx_t, d.pending_t, d.settled = 0, nil, nil, nil, 0 end
    build()
    read_all(true)
end

local function stop()
    press, drag = nil, nil
    save()
    destroy()
    st, me, job, look = nil, nil, nil, nil
end

windower.register_event('load', function()
    if windower.ffxi.get_info().logged_in then start() end
end)
windower.register_event('login', function(name)
    coroutine.schedule(function() start(name) end, 2)
end)
windower.register_event('logout', stop)
windower.register_event('unload', stop)

windower.register_event('incoming chunk', function(id, original)
    if not st then return end
    if id == 0x050 then                             -- equip / unequip
        local packet = packets.parse('incoming', original)
        local slot = packet['Equipment Slot']
        if slots[slot] then
            update_slot:schedule(0, slot, packet['Inventory Bag'], packet['Inventory Index'])
        end
    elseif id == 0x020 or id == 0x01F or id == 0x01E then   -- item update / assign / count (ammo used up)
        local packet = packets.parse('incoming', original)
        local bag, index = packet['Bag'], packet['Index']
        local slot = nil
        for sid, d in pairs(slots) do
            if d.bag_id == bag and d.index == index and index ~= 0 then slot = sid; break end
        end
        if slot then
            if packet['Status'] ~= 5 and packet['Count'] == 0 then      -- no longer equipped
                update_slot:schedule(0, slot, 0, 0, 0, 0)
                return
            end
            update_slot:schedule(0, slot, bag, index, packet['Item'], slot == 3 and packet['Count'] or nil)
        end
    elseif id == 0x01B then                         -- job info: encumbrance flags
        local packet = packets.parse('incoming', original)
        enc_bits = packet['Encumbrance Flags'] or 0
        local j = packet['Main Job'] and res.jobs[packet['Main Job']]
        if j then job = j.ens end
        redraw()
    elseif id == 0x00A then                         -- finished zoning
        zoning = false
        redraw()
    elseif id == 0x00B then                         -- zoning
        if st.hide_on_zone then zoning = true; press, drag = nil, nil; set_hover(nil); redraw() end
    end
end)

windower.register_event('job change', function(id)
    local j = res.jobs[id]
    if not st or not j or j.ens == job then return end
    job = j.ens
    redraw()
end)

windower.register_event('ipc message', function(m)
    local from, stamp = m:match('^evp sync (%a+) (%d+)$')
    if from and st and ui and adopt(from, tonumber(stamp)) then build(); redraw() end
end)

windower.register_event('outgoing chunk', function(id)
    if id == 0x100 and st and not demo then clear_all() end     -- job change request
end)

windower.register_event('status change', function(new)
    if not st then return end
    cutscene = new == 4 and st.hide_on_cutscene
    if cutscene then press, drag = nil, nil; hover = nil end
    redraw()
end)

----------------------------------------------------------------------------- commands
local function alpha_arg(v)
    v = tonumber(v)
    if not v then return nil end
    if v > 0 and v <= 1 then return math.floor(255 * v) end
    return math.max(0, math.min(255, math.floor(v)))
end
local function colour_args(t, a)
    local r, g, b = tonumber(a[1]), tonumber(a[2]), tonumber(a[3])
    if not (r and g and b) then return false end
    t.red, t.green, t.blue = math.max(0, math.min(255, r)), math.max(0, math.min(255, g)), math.max(0, math.min(255, b))
    if a[4] then t.alpha = alpha_arg(a[4]) or t.alpha end
    return true
end
local function onoff(v) return v and 'on' or 'off' end

local function job_look()    -- colours and spacing belong to the theme while a job has its own: say so, true if so
    local n = job_theme()
    if n then msg(('%s has its own theme (%s), so that would not show. //evp job off gives %s the normal look back.'):format(job, n, job)) end
    return n ~= nil
end
local function find_job(v)
    v = (v or ''):upper()
    return st.job_themes[v] and v or nil
end
local function theme_list(now)
    msg('Themes: ' .. table.concat(theme_names, ', ') .. '   (now: ' .. now .. ')')
end

local function help()
    msg('Drag the panel to move it. Ctrl + mouse wheel over it to resize.')
    msg('//evp theme <name> | theme next | theme prev   (//evp theme lists all ' .. #theme_names .. ')')
    msg('//evp job <theme>: a theme for the job you are on | job <WAR|MNK|...> <theme> | job [WAR|...] off | job list | job clear')
    msg('//evp layout <grid|wide|row|column>')
    msg('//evp border [on|off] (off stays off with every theme) | border <r> <g> <b> [a] | border width <1-8>')
    msg('//evp bg <r> <g> <b> [a] | bg <a>      cells [on|off] | cells <r> <g> <b> [a]')
    msg('//evp pad <0-16> | gap <0-16> | size <16-96> | scale <0.5-3> | alpha <0-255> | pos <x> <y>')
    msg('//evp flash <' .. table.concat(FX_NAMES, '|') .. '> | flash delay <0-5> | flash slots <all|weapons> | flash combat <on|off> | flash test')
    msg('//evp tooltip | colormode | lock |ammocount | encumbrance | justify | hideonzone | hideoncutscene')
    msg('//evp show | hide | demo | reset | why | sync (copy this panel to your other characters)')
end

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    if require('retire').command(cmd, ...) then return end
    if not st then msg('Log in to a character first.'); return end
    cmd = (cmd or ''):lower()
    local a = {...}
    local rebuild = false

    if cmd == 'pos' or cmd == 'position' then
        local x, y = tonumber(a[1]), tonumber(a[2])
        if not (x and y) then msg(('Position: %d %d'):format(st.x, st.y)); return end
        st.x, st.y = x, y
    elseif cmd == 'size' or cmd == 'scale' then
        local n = tonumber(a[1])
        if not n then msg(('Size: %d px a slot (scale %.2f)'):format(st.size, st.size / 32)); return end
        if cmd == 'scale' then n = n * 32 end
        st.size = math.max(16, math.min(96, math.floor(n + 0.5)))
        msg(('Size: %d px a slot'):format(st.size))
    elseif cmd == 'alpha' or cmd == 'opacity' then
        local n = alpha_arg(a[1])
        if not n then msg('Icon opacity: ' .. st.icon_alpha .. '/255'); return end
        st.icon_alpha = n
    elseif cmd == 'bg' or cmd == 'background' then
        if a[1] and job_look() then return end
        if #a == 1 and alpha_arg(a[1]) then st.bg.alpha = alpha_arg(a[1])
        elseif not colour_args(st.bg, a) then
            msg(('Background: %d %d %d, opacity %d'):format(st.bg.red, st.bg.green, st.bg.blue, st.bg.alpha)); return
        end
        st.theme = 'custom'
    elseif cmd == 'border' then
        local v = (a[1] or ''):lower()
        if v == '' then v = look.border.on and 'off' or 'on' end
        if v == 'on' or v == 'off' then         -- not part of the theme: off stays off when the theme changes
            st.border_off = v == 'off'
            st.border.on = v == 'on' and not (job_theme() and themes[st.theme] and not themes[st.theme].border)
            set_look()
            msg(v == 'off' and 'Border off, and it stays off with every theme. //evp border on brings it back.'
                or look.border.on and 'Border on' or ('Border on, but the ' .. look.theme .. ' theme has none.'))
        else
            if job_look() then return end
            if v == 'width' and tonumber(a[2]) then
                st.border.width = math.max(1, math.min(8, math.floor(tonumber(a[2]))))
            elseif not colour_args(st.border, a) then
                msg('//evp border [on|off] | border <r> <g> <b> [a] | border width <1-8>'); return
            end
            st.border.on, st.border_off = true, false
            st.theme = 'custom'
            msg('Border on')
        end
    elseif cmd == 'cells' or cmd == 'slots' then
        if job_look() then return end
        local v = (a[1] or ''):lower()
        if v == 'on' or v == 'off' then st.cells.on = v == 'on'
        elseif colour_args(st.cells, a) then st.cells.on = true
        else st.cells.on = not st.cells.on end
        st.theme = 'custom'
        msg('Slot squares ' .. onoff(st.cells.on))
    elseif cmd == 'pad' or cmd == 'gap' then
        local n = tonumber(a[1])
        if not n then msg(('Padding %d, spacing %d'):format(look.pad, look.gap)); return end
        if job_look() then return end
        st[cmd] = math.max(0, math.min(16, math.floor(n)))
    elseif cmd == 'layout' then
        local v = (a[1] or ''):lower()
        if not LAYOUT_COLS[v] then msg('//evp layout <grid|wide|row|column>   (now: ' .. st.layout .. ')'); return end
        st.layout = v
    elseif cmd == 'theme' then
        local v = (a[1] or ''):lower()
        if v == 'next' or v == 'prev' then v = step_theme(look.theme, v == 'next' and 1 or -1) end
        if not themes[v] then theme_list(look.theme); return end
        if job_theme() then                     -- this job has its own: that is the one on screen, so change that
            st.job_themes[job] = v
            msg(('Theme for %s: %s   (//evp job off: back to the normal look)'):format(job, v))
        else
            apply_theme(st, v)
            msg('Theme: ' .. v)
        end
    elseif cmd == 'job' or cmd == 'jobs' or cmd == 'jobtheme' then
        local v = (a[1] or ''):lower()
        if v == '' or v == 'list' then
            local out = {}
            for _, j in ipairs(JOBS) do
                if st.job_themes[j] ~= '' then out[#out + 1] = j .. ' ' .. st.job_themes[j] end
            end
            msg('Job themes: ' .. (#out > 0 and table.concat(out, ', ') or 'none yet') .. '.   Other jobs: ' .. st.theme)
            msg('//evp job <theme> for the job you are on, //evp job <WAR|MNK|...> <theme>, //evp job [WAR|...] off, //evp job clear')
            return
        elseif v == 'clear' then
            for _, j in ipairs(JOBS) do st.job_themes[j] = '' end
            msg('Job themes cleared: every job has the normal look.')
        else
            local j = find_job(v)
            if j then v = (a[2] or ''):lower() else j = find_job(job) end
            if not j then msg('Your job is not known yet. Name it: //evp job BLU azure'); return end
            if v == 'next' or v == 'prev' then
                v = step_theme(st.job_themes[j] ~= '' and st.job_themes[j] or st.theme, v == 'next' and 1 or -1)
            end
            if v == 'off' or v == 'none' then
                st.job_themes[j] = ''
                msg(j .. ' has the normal look again.')
            elseif themes[v] then
                st.job_themes[j] = v
                msg(('Theme for %s: %s'):format(j, v))
            else theme_list(j .. ' ' .. (st.job_themes[j] ~= '' and st.job_themes[j] or 'normal look')); return end
        end
    elseif cmd == 'colormode' or cmd == 'colour' or cmd == 'color' then
        if a[1] == 'on' or a[1] == 'off' then st.colormode = a[1] == 'on'
        else st.colormode = not st.colormode end
        hover = nil
        msg('Tooltip colours ' .. onoff(st.colormode))
    elseif cmd == 'why' then                    -- which addon's window took the mouse from the panel last
        local n = lost_to
        if n then msg(('The tooltip last gave way to %s (its window at %d,%d to %d,%d).'):format(n.name, n.x1, n.y1, n.x2, n.y2))
        else msg('No other addon has taken the mouse from the panel since loading.') end
        return
    elseif cmd == 'tooltip' or cmd == 'tip' then
        st.tooltip = not st.tooltip; hover = nil
        msg('Tooltips ' .. onoff(st.tooltip))
    elseif cmd == 'flash' or cmd == 'mark' then
        local v = (a[1] or ''):lower()
        if FX_TIME[v] then st.flash_style = v
        elseif v == 'delay' and tonumber(a[2]) then st.flash_delay = math.max(0, math.min(5, tonumber(a[2])))
        elseif v == 'slots' and (a[2] == 'all' or a[2] == 'weapons') then st.flash_slots = a[2]
        elseif v == 'combat' and (a[2] == 'on' or a[2] == 'off') then st.flash_combat = a[2] == 'on'
        elseif v == 'test' then
            for _, d in pairs(slots) do if d.item_id ~= 0 then d.fx_t = os.clock() end end
            fx_busy = true; redraw(); return
        elseif v ~= '' then
            msg('//evp flash <' .. table.concat(FX_NAMES, '|') .. '> | flash delay <0-5> | flash slots <all|weapons> | flash combat <on|off> | flash test')
            return
        end
        for _, d in pairs(slots) do d.fx_t = nil end
        msg(('Gear change mark: %s, after %.1fs, slots: %s, while engaged: %s'):format(
            st.flash_style, st.flash_delay, st.flash_slots, onoff(st.flash_combat)))
    elseif cmd == 'lock' or cmd == 'unlock' then
        st.locked = cmd == 'lock' and not (a[1] == 'off') and (a[1] == 'on' or not st.locked)
        msg(st.locked and 'Locked: the panel stays put and clicks pass through.' or 'Unlocked: drag the panel to move it.')
    elseif cmd:find('ammo') or cmd:find('count') then
        st.show_ammo_count = not st.show_ammo_count
        msg('Ammo count ' .. onoff(st.show_ammo_count))
    elseif cmd:find('encumb') then
        st.show_encumbrance = not st.show_encumbrance
        msg('Encumbrance marks ' .. onoff(st.show_encumbrance))
    elseif cmd == 'hideonzone' or cmd == 'zone' then
        st.hide_on_zone = not st.hide_on_zone
        msg('Hide while zoning ' .. onoff(st.hide_on_zone))
    elseif cmd == 'hideoncutscene' or cmd == 'cutscene' then
        st.hide_on_cutscene = not st.hide_on_cutscene
        cutscene = cutscene and st.hide_on_cutscene
        msg('Hide in cutscenes and menus ' .. onoff(st.hide_on_cutscene))
    elseif cmd == 'justify' then
        st.left_justify = not st.left_justify; rebuild = true
        msg('Ammo count on the ' .. (st.left_justify and 'left' or 'right'))
    elseif cmd == 'show' or cmd == 'hide' then
        st.visible = cmd == 'show'
    elseif cmd == 'demo' then
        if demo then demo_off(); msg('Demo off.') else demo_on(); msg('Demo on: a made-up set. //evp demo again to go back.') end
        return
    elseif cmd == 'sync' then
        st.synced = os.time()
        save()
        local f = io.open(SYNC_PATH, 'w')
        if f then f:write(('return {from = %q, t = %d}\n'):format(me, st.synced)); f:close() end
        windower.send_ipc_message(('evp sync %s %d'):format(me, st.synced))
        msg('Copied this character\'s position, size and look to your other characters. Ones that are logged out take it on when they next load.')
        return
    elseif cmd == 'testenc' then
        enc_bits = enc_bits == 0xFFFF and 0 or 0xFFFF
    elseif cmd == 'reset' then
        local synced = st.synced
        st = copy(defaults); st.synced = synced; rebuild = true
        msg('Settings back to default.')
    else
        help(); return
    end

    save()
    if rebuild then build() end
    redraw()
end)
