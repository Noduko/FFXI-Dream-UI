--[[
    view - the window: drawn from Windower texts, so it sits on top of other addons' words. For TimersPlus.
    Copyright (c) 2026, Draylo. The drawing is the one made for RoePlus and SynergyPlus.
]]
local texts = require('texts')
local images = require('images')
local W = {open = false, mini = false, widths = {}, high = {}}
local U, C = {}, {
    GREEN = {130, 235, 130}, ORANGE = {255, 180, 80}, RED = {255, 95, 95}, GOLD = {255, 218, 110},
    TEAL = {130, 215, 240}, GREY = {165, 165, 170}, WHITE = {240, 240, 240}, DIM = {115, 115, 122},
}
W.U, W.C = U, C
local st
function W.settings(s) st = s end
function U.clamp(v, a, b) return math.max(a, math.min(b, v)) end
function U.round(v) return math.floor(v + 0.5) end
function U.mix(a, b, t) return {U.round(a[1] + (b[1] - a[1]) * t), U.round(a[2] + (b[2] - a[2]) * t), U.round(a[3] + (b[3] - a[3]) * t)} end
function U.inside(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end

local themes = {
    classic    = {bg = {0, 0, 0, 72}, border = false, cells = false},
    slate      = {bg = {16, 18, 24, 190}, border = {150, 160, 180, 255, 2}, cells = {255, 255, 255, 18}},
    vanadiel   = {bg = {10, 20, 60, 200}, border = {170, 190, 255, 255, 2}, cells = {120, 150, 255, 30}},
    azure      = {bg = {4, 22, 40, 200}, border = {60, 180, 230, 255, 2}, cells = {90, 200, 255, 26}},
    gold       = {bg = {20, 14, 4, 200}, border = {220, 180, 90, 255, 2}, cells = {255, 210, 120, 24}},
    crimson    = {bg = {30, 6, 8, 200}, border = {200, 70, 70, 255, 2}, cells = {255, 120, 120, 24}},
    glass      = {bg = {255, 255, 255, 28}, border = {255, 255, 255, 120, 1}, cells = false},
    sandoria   = {bg = {40, 8, 12, 205}, border = {200, 200, 215, 255, 2}, cells = {255, 120, 120, 24}},
    bastok     = {bg = {18, 26, 36, 205}, border = {80, 150, 230, 255, 2}, cells = {120, 170, 240, 24}},
    windurst   = {bg = {8, 28, 14, 205}, border = {220, 190, 80, 255, 2}, cells = {140, 220, 120, 24}},
    jeuno      = {bg = {30, 12, 34, 205}, border = {225, 185, 90, 255, 2}, cells = {230, 180, 255, 24}},
    ahturhgan  = {bg = {4, 32, 34, 205}, border = {215, 180, 110, 255, 2}, cells = {100, 220, 210, 24}},
    adoulin    = {bg = {34, 40, 44, 200}, border = {225, 240, 225, 255, 2}, cells = {140, 220, 160, 24}},
    ffwindow   = {bg = {8, 16, 96, 215}, border = {225, 230, 240, 255, 2}, cells = {120, 140, 255, 28}},
    promathia  = {bg = {8, 6, 12, 215}, border = {190, 170, 230, 255, 2}, cells = {190, 170, 230, 20}},
    abyssea    = {bg = {24, 6, 30, 210}, border = {220, 60, 200, 255, 2}, cells = {220, 90, 220, 24}},
    dynamis    = {bg = {16, 2, 4, 215}, border = {170, 20, 30, 255, 2}, cells = {200, 40, 50, 24}},
    moghouse   = {bg = {40, 26, 16, 210}, border = {235, 220, 180, 255, 2}, cells = {240, 210, 160, 22}},
    crystal    = {bg = {170, 220, 235, 60}, border = {235, 250, 255, 200, 1}, cells = {255, 255, 255, 30}},
    fire       = {bg = {36, 8, 4, 205}, border = {240, 90, 40, 255, 2}, cells = {255, 120, 80, 24}},
    ice        = {bg = {10, 26, 40, 200}, border = {170, 230, 255, 255, 2}, cells = {190, 235, 255, 26}},
    wind       = {bg = {6, 30, 16, 200}, border = {90, 220, 120, 255, 2}, cells = {120, 240, 150, 24}},
    earth      = {bg = {34, 24, 6, 205}, border = {220, 160, 50, 255, 2}, cells = {240, 190, 90, 24}},
    lightning  = {bg = {24, 8, 40, 205}, border = {190, 120, 255, 255, 2}, cells = {200, 150, 255, 24}},
    water      = {bg = {4, 12, 40, 205}, border = {50, 120, 240, 255, 2}, cells = {90, 150, 255, 24}},
    light      = {bg = {40, 36, 24, 190}, border = {255, 245, 200, 255, 2}, cells = {255, 250, 220, 26}},
    dark       = {bg = {8, 4, 14, 220}, border = {120, 70, 170, 255, 2}, cells = {140, 90, 190, 20}},
    moogle     = {bg = {40, 34, 40, 200}, border = {230, 50, 70, 255, 2}, cells = {255, 170, 200, 26}},
    chocobo    = {bg = {44, 36, 6, 205}, border = {250, 210, 60, 255, 2}, cells = {255, 225, 110, 24}},
    mythril    = {bg = {28, 32, 38, 200}, border = {200, 210, 225, 255, 2}, cells = {220, 230, 245, 22}},
    tonberry   = {bg = {14, 30, 20, 205}, border = {255, 150, 40, 255, 2}, cells = {120, 200, 140, 24}},
}
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok',
    'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse',
    'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo',
    'mythril', 'tonberry'}

-- how wide words are, about: each character's width in hundredths of the font's height (from space to ~)
local CW = {26,29,47,65,57,90,75,27,34,34,54,57,29,32,29,41,57,57,57,57,57,57,57,57,57,57,29,29,57,57,57,48,90,69,67,64,74,56,55,72,77,33,33,66,56,94,81,80,63,80,66,55,58,76,65,97,67,62,58,33,41,33,57,41,36,60,63,51,63,59,39,56,66,31,31,62,31,98,66,62,63,63,45,50,43,66,57,86,58,57,49,39,55,39,57}
function U.width(s, size)
    local n = 0
    for i = 1, #s do n = n + (CW[s:byte(i) - 31] or 57) end
    return n / 100 * size * 4 / 3 * 1.06
end
function U.cut(s, size, w)                       -- shortened to fit
    if U.width(s, size) <= w then return s end
    while #s > 1 and U.width(s .. '..', size) > w do s = s:sub(1, -2) end
    return (s:gsub('[%s,.]+$', '')) .. '..'
end
function U.wrap(s, size, w, max)                 -- as lines; max: the last one is shortened if there are more
    local out = {}
    for para in (s .. '\n'):gmatch('(.-)\n') do
        local line = ''
        for word in para:gmatch('%S+') do
            local try = line == '' and word or line .. ' ' .. word
            if line ~= '' and U.width(try, size) > w then out[#out + 1] = line; line = word else line = try end
        end
        out[#out + 1] = line
    end
    while out[#out] == '' do out[#out] = nil end
    if max and #out > max then
        for i = #out, max + 1, -1 do out[i] = nil end
        if max > 0 then out[max] = U.cut(out[max] .. ' ...', size, w); if not out[max]:find('%.%.$') then out[max] = out[max] .. '..' end end
    end
    return out
end

W.themes, W.theme_names = themes, theme_names
-- Every change to a Windower text costs something, even when it changes nothing, so each object remembers
-- what it was last told and skips a call that would change nothing.
-- Everything is made and measured this far off the screen. Windower can draw a new piece for a frame before it has been
-- told its place, its size or to stay hidden, and in the corner of the screen that shows as a flash.
local FAR = 6000
local FAST = {'text', 'size', 'font', 'pos', 'path', 'alpha', 'color', 'pad', 'bg_color', 'bg_alpha', 'stroke_alpha'}
local function fast(o)
    for _, n in ipairs(FAST) do
        local orig = o[n]
        if orig then
            local key = '_c_' .. n
            rawset(o, n, function(self, a, b, c)
                if a == nil then return orig(self) end
                local k = c ~= nil and (tostring(a) .. ',' .. tostring(b) .. ',' .. tostring(c))
                    or (b ~= nil and (tostring(a) .. ',' .. tostring(b)) or a)
                if rawget(self, key) == k then return end
                rawset(self, key, k)
                return orig(self, a, b, c)
            end)
        end
    end
    local show, hide = o.show, o.hide
    rawset(o, 'show', function(self) if rawget(self, '_c_vis') ~= true then rawset(self, '_c_vis', true); show(self) end end)
    rawset(o, 'hide', function(self) if rawget(self, '_c_vis') ~= false then rawset(self, '_c_vis', false); hide(self) end end)
    o:hide()
    return o
end
local function label()
    return fast(texts.new('', {pos = {x = -FAR, y = -FAR},
        text = {font = st.font, size = 10, alpha = 255, red = 240, green = 240, blue = 240,
            stroke = {width = 1, alpha = 170, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false, bold = true}, padding = 0}))
end
local PICS = 60
-- Windower draws text above pictures, and newer text above older text. So the window's background is made
-- of text objects ("slabs": invisible characters on a coloured background), made when it opens, which puts
-- it above other addons' text.
local function slab()
    return fast(texts.new('', {pos = {x = -FAR, y = -FAR},
        text = {font = 'Consolas', size = 1, alpha = 0, red = 0, green = 0, blue = 0,
            stroke = {width = 0, alpha = 0, red = 0, green = 0, blue = 0}},
        bg = {visible = true, alpha = 255, red = 0, green = 0, blue = 0}, flags = {draggable = false}, padding = 0}))
end
-- A slab's size comes from invisible characters, and how wide the game really draws them isn't known ahead.
-- So each size is drawn by a guess, measured, and corrected by a character or two until it's exact; the answer
-- is kept (FIT), so it's worked out once per size.
local FIT = {}
local function fit(w, h)
    local key = w .. ',' .. h
    local f = FIT[key]
    if f then return f, key end
    local m = W.sm or {cw = 1, lead = 0, lh = 2, step = 2}
    local pad, lines, n = math.max(0, math.ceil((h - m.lh) / 2)), 1, nil
    local most = math.max(0, math.min(math.floor((h - m.lh) / 2), math.floor((w - m.lead - m.cw) / 2)))
    local best
    for p = most, math.max(0, most - 24), -1 do  -- a padding that leaves whole lines of characters, and a whole number of them
        local rest = h - m.lh - 2 * p
        if rest >= 0 and rest % m.step == 0 then
            local k = math.max(1, math.floor((w - p * 2 - m.lead) / m.cw + 0.5))
            local off = math.abs(m.lead + k * m.cw + p * 2 - w)
            if not best or off < best - 0.15 then best, pad, lines, n = off, p, rest / m.step + 1, k end
            if best < 0.2 then break end
        end
    end
    f = {key = key, w = w, h = h, pad = pad, lines = lines, n = n or math.max(1, math.floor((w - pad * 2 - m.lead) / m.cw + 0.5)), v = 0, tries = 0, at = W.frame or 0}
    if W.sm then FIT[key] = f end
    return f, key
end
-- heights come in steps (usually every second pixel): the nearest one that can be drawn, not taller than asked
local function fit_h(h)
    local m = W.sm
    if not m or h < m.lh then return h end
    for d = 0, 3 do
        for p = 0, 3 do local r = h - d - m.lh - 2 * p; if r >= 0 and r % m.step == 0 then return h - d end end
    end
    return h
end
local function slab_put(o, x, y, w, h, c, a)
    x, y, w, h = U.round(x), U.round(y), U.round(w), U.round(h)
    if w < 1 or h < 1 then rawset(o, 'fit', nil); o:hide(); return end
    local f, key = fit(w, h)
    rawset(o, 'fit', f)
    if rawget(o, 'key') ~= key .. ':' .. f.v then
        rawset(o, 'key', key .. ':' .. f.v); rawset(o, 'since', W.frame or 0)
        local line = f.n >= 2 and ('.' .. (' '):rep(f.n - 2) .. '.') or '.'
        local t = {}
        for i = 1, f.lines do t[i] = line end
        o:pad(f.pad); o:text(table.concat(t, '\n'))
    end
    o:bg_color(c[1], c[2], c[3]); o:bg_alpha(a); o:pos(x, y); o:show()
end
-- measure what was drawn and correct it; true while something is still being worked out
local function fit_check(list)
    local busy, changed, seen = false, false, {}
    for _, o in ipairs(list) do
        local f = rawget(o, 'fit')
        if f and not f.ok and rawget(o, '_c_vis') and not seen[f] then
            busy = true
            -- only one that shows the latest try, and has for a few frames: else an old size would be measured
            if rawget(o, 'key') == f.key .. ':' .. f.v and W.frame - (rawget(o, 'since') or 0) >= 2 then
                seen[f] = true
                local got = o:extents()
                local want, age = W.sm.lead + f.n * W.sm.cw + (W.sm.pads and f.pad * 2 or 0), W.frame - (rawget(o, 'since') or 0)
                local same = rawget(o, 'got') == got
                rawset(o, 'got', got)
                -- the size is sometimes still that of the text before: wait for one that repeats, and that can be true
                if got and got > 0 and (same and math.abs(got - want) < 4 or age > 30) then
                    if not W.sm.pads then got = got + f.pad * 2 end
                    local off = f.w - got
                    if not f.best or math.abs(off) < math.abs(f.best[1]) then f.best = {off, f.n} end
                    f.tries = f.tries + 1
                    if math.abs(off) < 0.5 or f.tries >= 6 then
                        f.ok = true
                        if f.n ~= f.best[2] then f.n, f.v, changed = f.best[2], f.v + 1, true end
                    else
                        local by = off / W.sm.cw
                        by = by > 0 and math.max(1, math.floor(by + 0.5)) or math.min(-1, -math.floor(-by + 0.5))
                        f.n, f.v, f.at, changed = math.max(1, f.n + by), f.v + 1, W.frame, true
                    end
                end
            end
        end
    end
    if changed then W.dirty = true end
    return busy
end

-- Pictures always end up under texts, so the background leaves a hole for every item icon. (From GobbieBoxPlus.)
local function picture()
    return fast(images.new({color = {alpha = 0, red = 0, green = 0, blue = 0}, texture = {fit = false},
        pos = {x = -FAR, y = -FAR}, size = {width = 1, height = 1}, draggable = false}))
end
local function minus(r, holes)                   -- a rectangle minus the holes in it, as a few rectangles
    local ys, hs = {r.y, r.y + r.h}, {}
    for _, h in ipairs(holes) do
        if h.x < r.x + r.w and h.x + h.w > r.x and h.y < r.y + r.h and h.y + h.h > r.y then
            hs[#hs + 1] = h
            ys[#ys + 1] = math.max(r.y, h.y); ys[#ys + 1] = math.min(r.y + r.h, h.y + h.h)
        end
    end
    if #hs == 0 then return {r} end
    table.sort(ys)
    local out = {}
    for i = 1, #ys - 1 do
        local y0, y1 = ys[i], ys[i + 1]
        if y1 > y0 then
            local cuts = {}
            for _, h in ipairs(hs) do if h.y < y1 and h.y + h.h > y0 then cuts[#cuts + 1] = h end end
            table.sort(cuts, function(a, b) return a.x < b.x end)
            local x = r.x
            for _, h in ipairs(cuts) do
                if h.x > x then out[#out + 1] = {x = x, y = y0, w = h.x - x, h = y1 - y0} end
                x = math.max(x, h.x + h.w)
            end
            if x < r.x + r.w then out[#out + 1] = {x = x, y = y0, w = r.x + r.w - x, h = y1 - y0} end
        end
    end
    return out
end
-- icons are taken from the game's files once and kept in icons/<id>.bmp, a few a second so nothing stutters
local ICONS = windower.addon_path .. 'icons/'
local have, queued, queue, extractor = {}, {}, {}, nil
function W.item_icon(id)
    if not id or id == 0 then return nil end
    if have[id] then return have[id] end
    if not queued[id] then
        local p = ICONS .. id .. '.bmp'
        if windower.file_exists(p) then have[id] = p; return p end
        queued[id] = true
        queue[#queue + 1] = id
    end
    return nil
end
function W.extract_next(who)
    local id = table.remove(queue, 1)
    if not id then return end
    if extractor == nil then local ok, m = pcall(require, 'icon_extractor'); extractor = ok and m or false end
    if not extractor then return end
    if not windower.dir_exists(ICONS) then windower.create_dir(ICONS) end
    local p = ICONS .. id .. '.bmp'
    if not windower.file_exists(p) then          -- each game window writes its own file, then moves it into place
        local tmp = p .. '.' .. (who or 'x') .. '.tmp'
        pcall(extractor.item_by_id, id, tmp)
        if windower.file_exists(p) then os.remove(tmp) elseif windower.file_exists(tmp) then os.rename(tmp, p) end
    end
    if windower.file_exists(p) then have[id] = p; W.dirty = true end
end
local function pics_off() for _, o in ipairs(W.pics or {}) do for k = 1, 3 do o[k]:hide() end end for _, o in ipairs(W.unders or {}) do o:hide() end W.later = nil end
-- //synp flash: the steps of loading, three seconds apart, each announced, to find out which one makes the screen flash
function W.flash_test(say)
    local made = {}
    local function drop() for _, o in ipairs(made) do o:destroy() end made = {} end
    local steps = {
        {'making 100 hidden text pieces', function() for i = 1, 100 do made[i] = slab() end end},
        {'removing them', drop},
        {'drawing a 900 letter line off the screen', function() local o = slab(); o:text(('.'):rep(900)); o:show(); made[1] = o end},
        {'removing it', drop},
        {'drawing 60 words off the screen', function() for i = 1, 60 do local o = label(); o:text('Synergy ' .. i); o:show(); made[i] = o end end},
        {'removing them', drop},
        {'making 20 hidden pictures', function() for i = 1, 20 do made[i] = picture() end end},
        {'removing them', drop},
        {'nothing at all', function() end},
    }
    say('Watch the screen and note the number when it flashes. Starting in 3 seconds...')
    for i, e in ipairs(steps) do
        coroutine.schedule(function() say(i .. ': ' .. e[1]); coroutine.schedule(e[2], 1) end, i * 3)
    end
    coroutine.schedule(function() drop(); say('Done.') end, #steps * 3 + 3)
end
function W.destroy()
    for _, o in ipairs(W.pics or {}) do for k = 1, 3 do o[k]:destroy() end end
    for _, o in ipairs(W.unders or {}) do o:destroy() end
    W.pics, W.unders, W.later = nil, nil, nil
    W.unstage()
    for _, o in ipairs(W.objs or {}) do o:destroy() end
    W.objs, W.slabs, W.labels, W.hits, W.geo = nil, nil, nil, nil, nil
    W.revealed, W.drag, W.press, W.hover, W.ghosting = false, nil, nil, nil, false
end
function W.park()                                -- closed: everything is hidden and kept for next time
    W.unstage()
    for _, o in ipairs(W.objs or {}) do o:hide() end
    pics_off()
    for _, o in ipairs(W.labels or {}) do rawset(o, 'was', nil) end
    W.hits, W.geo, W.placed = nil, nil, nil
    W.revealed, W.drag, W.press, W.hover, W.ghosting = false, nil, nil, nil, false
end
function W.on_measured() end
function W.build(now)                            -- the first time: nothing but what's needed to measure with. The first layout counts the rest
    if not W.sm and st.sm and (tonumber(st.sm.cw) or 0) > 0.1 then W.sm = st.sm end      -- measured another time
    W.objs, W.slabs, W.labels = {}, {}, {}
    if not W.sm then                             -- how big a slab's characters are: measured once
        W.pa, W.pb, W.pc, W.pd = slab(), slab(), slab(), slab()
        W.pd:text(('.'):rep(900))
        W.pc:pad(10); W.pc:text(('.'):rep(100))
        W.pa:text(('.'):rep(100)); W.pb:text(('.\n'):rep(10) .. '.')
        for _, o in ipairs({W.pa, W.pb, W.pc, W.pd}) do o:show(); W.objs[#W.objs + 1] = o end
    end
    W.ghost = slab(); W.objs[#W.objs + 1] = W.ghost
    if not W.pics then W.pics, W.unders = {}, {} end           -- (made when a page needs them)
    W.born, W.dirty, W.placed = now, true, nil
end
-- A new set of background pieces and words (the first one, one for a fuller page, or one to be the newest text on screen).
-- Making them all in one frame stalls the game, and new words show up later than new backgrounds: an empty box for a
-- moment. So they're made a few a frame (W.new), laid out and drawn off the screen (W.staged), and only then take the
-- place of the old ones (W.old), which stay where they are until that moment.
local retired = {}
local function retire(all)
    for i = #retired, 1, -1 do
        local r = retired[i]
        r.left = r.left - 1
        if all or r.left <= 0 then for _, o in ipairs(r.objs) do o:destroy() end table.remove(retired, i) end
    end
end
local function drop(objs) if objs then for _, o in ipairs(objs) do o:destroy() end end end
local function new_set(n, l)
    if W.new then W.new.n, W.new.l = math.max(W.new.n, n), math.max(W.new.l, l); return end
    W.new = {objs = {}, slabs = {}, labels = {}, n = n, l = l}
end
local function make_some()
    local q = W.new
    if not q.ghost then q.ghost = slab(); q.objs[1] = q.ghost end
    for _ = 1, 16 do
        local o, l
        if #q.slabs < q.n and #q.labels == 0 then o, l = slab(), q.slabs elseif #q.labels < q.l then o, l = label(), q.labels else break end
        l[#l + 1] = o; q.objs[#q.objs + 1] = o
    end
    if #q.labels < q.l then return end
    W.new = nil
    if W.revealed and not W.staged then W.old, W.staged = W.objs, true else drop(W.objs) end
    W.objs, W.slabs, W.labels, W.ghost = q.objs, q.slabs, q.labels, q.ghost
    W.pa, W.pb, W.pc, W.pd, W.placed, W.settled = nil, nil, nil, nil, nil, 0
    W.layout()
end
function W.swap()                                -- they're drawn: they take the old ones' place
    if not W.staged then return end
    local old = W.old
    W.old, W.staged = nil, nil
    W.layout()
    if W.new then W.old, W.staged = old, true; return end      -- (the page got fuller meanwhile)
    retired[#retired + 1] = {objs = old, left = 2}
end
function W.unstage()                             -- closed, or being dragged: done with whatever was in the making
    if W.new then drop(W.new.objs); W.new = nil end
    if W.staged then drop(W.old); W.old, W.staged = nil, nil end
    retire(true)
end
function W.raise()
    if not W.open or not W.objs or not W.revealed or W.ghosting or W.new or W.staged then return end
    W.force = true                               -- (the next layout counts how many it takes)
    W.layout()
end
function W.away() return not W.revealed or W.staged end
local function pics_ready()                      -- every picture on the page has been read
    for i = 1, W.used and W.used[3] or 0 do
        local o = W.pics[i]
        if not o or rawget(o[3], 'file') and (W.frame or 0) < rawget(o[3], 'from') then return false end
    end
    return true
end

-- what's in the window comes from W.content(p, mini): p has fill, lab, hit, button, bar and the colours. It returns the height.
function W.layout()
    if not W.open or not W.objs or W.ghosting or not W.content or not W.sm then return end
    W.dirty = false
    local ws = windower.get_windower_settings()
    local full = not W.mini
    local w, h = full and W.WIDTH or W.MINI, full and W.HEIGHT or 80
    local k = full and math.min(st.scale, (ws.ui_y_res - 4) / h, (ws.ui_x_res - 4) / w) or st.mscale
    W.k = k
    local function px(v) return U.round(v * k) end
    local th = themes[st.theme]
    local bcol = th.border or {150, 160, 180}
    local bg = {th.bg[1], th.bg[2], th.bg[3]}
    if st.theme == 'glass' or st.theme == 'crystal' then bg = U.mix(bg, {20, 28, 36}, 0.82) end
    if st.theme == 'classic' then bg = {12, 16, 28} end
    local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
    local bar, hov = U.mix({0, 0, 0}, bcol, 0.26), U.mix(bg, bcol, 0.27)
    local soft = U.mix(bcol, {255, 255, 255}, 0.35)
    local fills, labs, hits, icons = {}, {}, {}, {}
    local function fill(x, y, ww, hh, c, inset) fills[#fills + 1] = {x = x, y = y, w = ww, h = hh, c = c, inset = inset} end
    local function lab(x, y, s, size, col, how) if s ~= '' then labs[#labs + 1] = {x = x, y = y, s = s, size = size, col = col or C.WHITE, how = how or 'l'} end end
    local function hit(x, y, ww, hh, name, act, tip, item) hits[#hits + 1] = {item = item, x = x, y = y, w = ww, h = hh, name = name, act = act, tip = tip} end
    local function button(x, y, ww, hh, name, s, act, on, col, tip, size)
        local hot = W.hover == name and act
        local lit = on and (col or bcol)          -- switched on: filled and framed in its own colour
        fill(x, y, ww, hh, lit or edge)
        fill(x, y, ww, hh, lit and U.mix(bg, lit, hot and 0.48 or 0.38) or hot and hov or tile, 1)
        lab(x + ww / 2, y + hh / 2, s, size or 8, on and C.WHITE or act and (col or C.WHITE) or C.DIM, 'c')
        hit(x, y, ww, hh, name, act, tip)
    end
    -- a bar: how full (0 to 1), its colour, and a mark somewhere on it
    local function meter(x, y, ww, hh, part, col, mark, mcol)
        fill(x, y, ww, hh, U.mix(bg, bcol, 0.2))
        part = U.clamp(part, 0, 1)
        if part > 0 then fill(x, y, math.max(4, ww * math.ceil(part * 60) / 60), hh, col) end
        if mark then fill(x + U.clamp(ww * mark - 1, 0, ww - 3), y - 2, 3, hh + 4, mcol or C.WHITE) end
    end
    local p = {fill = fill, lab = lab, hit = hit, button = button, meter = meter, w = w, bg = bg, tile = tile, edge = edge, bar = bar, hov = hov, soft = soft, bcol = bcol, hover = W.hover}
    function p.cover(x, y, ww, hh)               -- something opens over the page here: words and buttons under it go (words always draw over backgrounds)
        for i = #labs, 1, -1 do
            local l = labs[i]
            local lw = U.width(l.s, l.size)
            local x0 = l.how == 'c' and l.x - lw / 2 or l.how == 'r' and l.x - lw or l.x
            if x0 < x + ww and x0 + lw > x and l.y + l.size * 0.6 > y and l.y - l.size * 0.6 < y + hh then table.remove(labs, i) end
        end
        for i = #hits, 1, -1 do local q = hits[i]; if q.x >= x and q.x + q.w <= x + ww and q.y >= y and q.y + q.h <= y + hh then table.remove(hits, i) end end
    end
    -- an item's picture; back: the colour behind it, dim: one you don't have
    -- cell: {w, h, colour}: a framed box around it
    function p.icon(x, y, sz, id, back, dim, cell)
        if #icons >= PICS then return end
        local ic = {x = x, y = y, w = sz, h = sz, id = id, back = back or bg, dim = dim}
        if cell then ic.frame, ic.around, ic.pic, ic.x, ic.y, ic.w, ic.h = cell[3], cell[4], {x = x, y = y, w = sz, h = sz}, x - (cell[1] - sz) / 2, y - (cell[2] - sz) / 2, cell[1], cell[2] end
        icons[#icons + 1] = ic
    end
    h = W.content(p, W.mini) or h
    if full then
        local tip
        for _, q in ipairs(hits) do if q.name == W.hover then tip = q.tip end end
        local l = tip and W.roomy and U.wrap(tip, 8.5, w - 34, 2) or {U.cut(tip or W.foot or '', 8.5, w - 28)}
        for i, t in ipairs(l) do lab(14, h - 15 - (#l - i) * 14, t, 8.5, tip and soft or C.DIM) end
    end

    ---- where it sits, and drawing it
    local bw = th.border and math.max(1, px(th.border[5])) or 1
    if full and st.x == -1 and st.y == -1 then st.x, st.y = math.floor((ws.ui_x_res - w * k) / 2), math.max(0, math.floor((ws.ui_y_res - h * k) / 2)) end
    local X0 = U.round(U.clamp(full and st.x or st.mx, 0, math.max(0, ws.ui_x_res - w * k)))
    local Y0 = U.round(U.clamp(full and st.y or st.my, 0, math.max(0, ws.ui_y_res - h * k)))
    W.geo = {x = X0, y = Y0, w = px(w), h = fit_h(px(h))}
    W.bcol = bcol
    local away = W.away()
    local hide = away and FAR or 0
    local n, pieces = 0, {}
    local holes = {}
    local function put0(r, c)
        local function one(y, hh) n = n + 1; pieces[n] = {r.x - hide, y, r.w, hh, c} end
        local short = fit_h(r.h)
        if short == r.h or not W.sm then one(r.y, r.h)
        elseif short < 1 or r.h < W.sm.lh then one(r.y, W.sm.lh)
        else one(r.y, short); one(r.y + r.h - short, short) end       -- not a height that can be drawn: two that overlap
    end
    local function put(r, c) for _, q in ipairs(minus(r, holes)) do put0(q, c) end end
    local function rect(r) local x, y = X0 + px(r.x), Y0 + px(r.y); return {x = x, y = y, w = math.max(1, X0 + px(r.x + r.w) - x), h = math.max(1, Y0 + px(r.y + r.h) - y)} end
    for i, ic in ipairs(icons) do holes[i] = rect(ic) end
    local top = px(full and 31 or 24)
    -- the frame as four strips, thicker than they look: the background goes over the inner part
    local thick, side = math.min(math.max(bw, 8), math.floor(W.geo.h / 2)), math.max(bw, 14)
    put0({x = X0, y = Y0, w = W.geo.w, h = thick}, bcol)
    put0({x = X0, y = Y0 + W.geo.h - thick, w = W.geo.w, h = thick}, bcol)
    put0({x = X0, y = Y0, w = side, h = W.geo.h}, bcol)
    put0({x = X0 + W.geo.w - side, y = Y0, w = side, h = W.geo.h}, bcol)
    put({x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = W.geo.h - bw * 2}, bg)
    put({x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = top - bw}, bar)
    for _, f in ipairs(fills) do
        local r = rect(f)
        if f.inset then local b = math.max(1, px(f.inset)); r = {x = r.x + b, y = r.y + b, w = r.w - b * 2, h = r.h - b * 2} end
        put(r, f.c)
    end
    W.used = {n, #labs, #icons}
    if W.force or n > #W.slabs or #labs > #W.labels then      -- a new set is needed. Until it's there, what's on screen stays as it is
        W.force = nil
        return new_set(n + 20, #labs + 8)
    end
    for i, q in ipairs(pieces) do slab_put(W.slabs[i], q[1], q[2], q[3], q[4], q[5], 255) end
    -- pictures. Windower shows a change to a picture a frame before a change to a text, so these wait a frame
    if not W.staged then W.later = function()
    local ready = #W.pics
    for i = ready + 1, math.min(#icons, ready + 5) do        -- a few at a time, and first used a moment after
        W.unders[i] = picture(); W.pics[i] = {picture(), picture(), picture()}
        W.soon = (W.frame or 0) + 2
    end
    for i, o in ipairs(W.pics) do
        if i > ready then break end
        if not W.revealed and icons[i] then      -- read ahead, unseen
            local path = W.item_icon(icons[i].id)
            if path and rawget(o[3], 'file') ~= path then rawset(o[3], 'file', path); rawset(o[3], 'from', (W.frame or 0) + 4); o[3]:path(path) end
        end
        local ic, q, u = icons[i], holes[i], W.unders[i]
        if ic and W.revealed then                -- a bit of background under the edges, in case one isn't exact for a moment
            local c = ic.around or ic.back
            u:color(c[1], c[2], c[3]); u:alpha(255); u:pos(q.x - 4, q.y); u:size(q.w + 8, q.h); u:show()
        else u:hide() end
        if ic and W.revealed then
            local function box(k, c, x, y, w, h) o[k]:color(c[1], c[2], c[3]); o[k]:alpha(255); o[k]:pos(x, y); o[k]:size(w, h); o[k]:show() end
            if ic.frame then box(1, ic.frame, q.x, q.y, q.w, q.h); box(2, ic.back, q.x + 1, q.y + 1, q.w - 2, q.h - 2)
            else box(1, ic.back, q.x, q.y, q.w, q.h); o[2]:hide() end
            local path, i2 = W.item_icon(ic.id), ic.pic and rect(ic.pic) or q
            if path then
                -- a picture is a white box until its file has been read: it's given the file first and shown a few frames later
                if rawget(o[3], 'file') ~= path then rawset(o[3], 'file', path); rawset(o[3], 'from', (W.frame or 0) + 4); o[3]:hide(); o[3]:path(path) end
                o[3]:color(255, 255, 255); o[3]:alpha(ic.dim and 95 or 255); o[3]:pos(i2.x, i2.y); o[3]:size(i2.w, i2.h)
                if (W.frame or 0) >= rawget(o[3], 'from') then o[3]:show() else o[3]:hide(); W.soon = rawget(o[3], 'from') end
            else o[3]:hide() end
        else for k = 1, 3 do o[k]:hide() end end
    end
    end end
    for i = n + 1, #W.slabs do W.slabs[i]:hide() end
    -- words: placed by their measured size; one not measured yet is placed by a guess for a frame
    W.placed = {}
    for i, o in ipairs(W.labels) do
        local l = labs[i]
        if l then
            local fs = math.max(6, U.round(l.size * k))
            o:size(fs); o:text(l.s); o:color(l.col[1], l.col[2], l.col[3])
            local key = fs .. '|' .. l.s
            local m = W.widths[key]
            local lw = m and m[1] or U.width(l.s:match('^[^\n]*'), fs)
            local lh = m and m[2] or W.high[fs] or fs * 1.7
            local x, y = X0 + l.x * k, Y0 + l.y * k
            local function at(a, b)
                return U.round(l.how == 'c' and x - a / 2 or l.how == 'r' and x - a or x), U.round(l.how == 't' and y or y - b / 2)
            end
            local ax, ay = at(lw, lh)
            local seen = not away and (m or l.how == 'l' or l.how == 't' or rawget(o, 'was'))
            o:pos(ax - (seen and 0 or FAR), ay)
            o:show()
            if i == 1 then W.head = {ax - X0, ay - Y0} end
            if m then rawset(o, 'was', true) else W.placed[#W.placed + 1] = {about = U.width(l.s:match('^[^\n]*'), fs), o = o, key = key, fs = fs, at = at, one = not l.s:find('\n')} end
        else o:hide(); rawset(o, 'was', nil) end
    end
    W.measure_in = 3
    for _, q in ipairs(hits) do local r = rect(q); q.x, q.y, q.w, q.h = r.x, r.y, r.w, r.h end
    W.hits = hits
end
function W.align(now)                            -- each frame: measure what's new, show the window once it can be drawn properly
    W.frame = (W.frame or 0) + 1
    retire()
    if W.new then make_some() end
    W.settled = (W.settled or 0) + 1
    if W.soon and W.frame >= W.soon then W.soon, W.dirty = nil, true end
    if W.later then local f = W.later; W.later = nil; f() end
    local fitting = W.sm and fit_check(W.slabs) or false
    if not W.sm and W.pa then
        local wa, ha = W.pa:extents()
        local _, hb = W.pb:extents()
        local wc, wd = W.pc:extents(), W.pd:extents()
        if wa and wa > 0 and ha and ha > 0 and hb and hb > ha and wc and wc > 0 and wd and wd > wa then
            local cw = (wd - wa) / 800           -- one character; what's left over is added once to every line
            W.sm = {cw = cw, lead = wa - 100 * cw, lh = ha, step = (hb - ha) / 10, pads = wc > wa + 5}      -- pads: whether a measured size includes its padding
            W.pa:hide(); W.pb:hide(); W.pc:hide(); W.pd:hide()
            for _, o in ipairs(W.slabs) do rawset(o, 'key', nil) end
            W.dirty = true
            st.sm = W.sm
            W.on_measured()
        end
    end
    if W.placed and #W.placed > 0 then
        W.measure_in = W.measure_in - 1
        if W.measure_in <= 0 then
            local left = {}
            for _, p in ipairs(W.placed) do
                local w, h = p.o:extents()
                local same = p.w == w
                p.w, p.n = w, (p.n or 0) + 1
                -- a size can still be that of the text this label showed before: it has to repeat, and be believable
                local ok = w and w > 0 and same and (w > p.about * 0.55 - 8 and w < p.about * 1.7 + 8 or p.n > 40)
                if ok then
                    W.widths[p.key] = {w, h}
                    if p.one then W.high[p.fs] = h end
                    if not W.away() and not W.ghosting then p.o:pos(p.at(w, h)) end
                    rawset(p.o, 'was', true)
                else left[#left + 1] = p end
            end
            W.placed = left
            W.known = (W.known or 0) + 1
            if W.known > 400 then W.widths, W.known = {}, 0 end
        end
    end
    local drawn = W.sm and W.placed and #W.placed == 0 and not fitting and not W.new and W.settled >= 5      -- (Windower takes a few frames to draw new text)
    if W.staged and not W.new then
        if drawn or W.settled > 60 then W.swap() end
    elseif not W.revealed and W.placed and not W.new and (drawn and pics_ready() or now - W.born > 4) then
        W.revealed, W.dirty = true, true
    end
end
-- dragging: one box and the title follow the mouse, the rest is drawn again where you let go
function W.ghost_on()
    if W.staged then W.swap() end
    W.unstage()
    W.ghosting = true
    pics_off()
    for _, o in ipairs(W.objs) do if o ~= W.ghost and o ~= W.labels[1] then o:hide() end end
end
function W.ghost_move(x, y)
    local g, ws = W.geo, windower.get_windower_settings()
    x = U.round(U.clamp(x, 0, math.max(0, ws.ui_x_res - g.w)))
    y = U.round(U.clamp(y, 0, math.max(0, ws.ui_y_res - g.h)))
    if W.mini then st.mx, st.my = x, y else st.x, st.y = x, y end
    slab_put(W.ghost, x, y, g.w, g.h, U.mix({0, 0, 0}, W.bcol, 0.25), 200)
    if W.head then W.labels[1]:pos(x + W.head[1], y + W.head[2]); W.labels[1]:show() end
end
function W.ghost_off() W.ghosting = false; W.ghost:hide(); W.layout() end
function W.hit(x, y)
    for i = #(W.hits or {}), 1, -1 do if U.inside(W.hits[i], x, y) then return W.hits[i] end end
    return nil
end
function W.show(mini)
    local was = W.open
    W.open, W.mini, W.hover = true, mini and true or false, nil
    if not was then W.born, W.placed, W.force = os.clock(), nil, W.objs and #W.slabs > 0 or nil elseif not mini then W.raise() end
    W.dirty = true
end
function W.close() if W.open then W.open = false; W.park() end end
function W.step_theme(dir)
    local at = 1
    for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
    return theme_names[(at - 1 + dir) % #theme_names + 1]
end
return W
