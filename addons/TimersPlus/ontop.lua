--[[
    ontop - keeps clicks on the addon window you're using, for Windower 4.
    Copyright (c) 2026, Draylo. Free to copy into any addon, with this notice.

    Windower hands every click to every addon in turn, so with two addons' windows or panels over each other,
    both react. Addons that use this file settle it between them:
      * while the mouse is on an addon's open window, that addon leaves a one-line note in the PC's temp folder
        (one note per character, so several game windows never mix): whose window, where, and since when it has
        had the focus. The other addons leave the mouse alone there.
      * the window you clicked or opened last has the focus and wins where two windows overlap.
      * a focused window gets its clicks even when an addon that doesn't use this file claimed them first.
      * whenever an addon's window opens or comes to the front, it says so in a second note, so an addon that
        must stay on top (Libra's target bar) can draw itself again over it: M.last_raise() -> name, time.

      * Windower draws every addon's words over every addon's pictures, so the words of whatever is under an open window
        would show through it. So each addon also keeps its open windows on a second list (windower_ontop_open_<name>.txt),
        and takes its own words away while they're under another addon's window that came to the front later. They come
        back by themselves. An addon that always draws itself on top (it calls M.last_raise) is left alone.

    Use:  windower.register_event('mouse', require('ontop').wrap(handler, {
              windows = function() return {{x =, y =, w =, h =}, ...} end,   -- open windows and menus (nil: none)
              panel = function(x, y) return true end,                       -- on an always-there panel of yours?
              busy = function() return dragging end,                        -- in the middle of a click or drag
              raise = function() end,                                       -- optional: draw your window again, on top
              first = function(x, y) return true end}))                     -- optional: a part that's always yours (title bar, x)
]]
local M = {}
local NAME = _addon and _addon.name or 'addon'
local S = {on = false, focus = false, at = 0, n = 0, read = -1, away = false}
local o = nil                                    -- the addon's functions, from wrap()

local function who()
    if not S.me then
        local p = windower.ffxi.get_player()
        S.me = p and p.name or nil
    end
    return S.me
end
windower.register_event('login', function(name) S.me = name end)
windower.register_event('logout', function() M.release(); S.me = nil end)

local function file()
    local dir = os.getenv and (os.getenv('TEMP') or os.getenv('TMP'))
    return dir and who() and (dir .. '/windower_ontop_' .. S.me .. '.txt') or nil
end
local function read()
    local p = file()
    local f = p and io.open(p, 'r')
    local l = f and f:read('*l')
    if f then f:close() end
    local name, x1, y1, x2, y2, t, focus, at = (l or ''):match('^(%S+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%d+) (%d) ([%d%.]+)')
    if not name or os.time() - tonumber(t) > 3 then return nil end       -- nobody, or left behind by a crash
    return {name = name, x1 = tonumber(x1), y1 = tonumber(y1), x2 = tonumber(x2), y2 = tonumber(y2),
        focus = focus == '1', at = tonumber(at)}
end
-- another addon's note covering x, y (a mouse move looks at most 5 times a second, a click always)
local function other(x, y, now)
    local c = os.clock()
    if now or c - S.read > 0.2 then
        S.read = c
        local n = read()
        S.note = n and n.name ~= NAME and n or nil
    end
    local n = S.note
    return n and x >= n.x1 and x < n.x2 and y >= n.y1 and y < n.y2 and n or nil
end
local function windows()
    local ok, r = pcall(o.windows)
    return ok and r and #r > 0 and r or nil
end
local function inside(r, x, y)
    for _, b in ipairs(r or {}) do
        if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then return b end
    end
    return nil
end
local function claim(r)
    local p = file()
    local f = p and io.open(p, 'w')
    if not f then return end
    f:write(('%s %d %d %d %d %d %d %.3f'):format(NAME, r.x, r.y, r.x + r.w, r.y + r.h, os.time(), S.focus and 1 or 0, S.at))
    f:close()
    S.on, S.t, S.rect = true, os.clock(), r
end
-- "a window of mine just opened or came to the front": NAME and the time (the process clock, the same for
-- every addon in this game window)
local function rfile()
    local dir = os.getenv and (os.getenv('TEMP') or os.getenv('TMP'))
    return dir and who() and (dir .. '/windower_ontop_raised_' .. S.me .. '.txt') or nil
end
local function raised()
    local p = rfile()
    local f = p and io.open(p, 'w')
    if not f then return end
    f:write(('%s %.3f'):format(NAME, os.clock()))
    f:close()
end
function M.last_raise()                          -- (asking means you stay on top: your words are never taken away) name of the addon whose window came up last, and when
    S.above = true
    local p = rfile()
    local f = p and io.open(p, 'r')
    local l = f and f:read('*l')
    if f then f:close() end
    local name, t = (l or ''):match('^(%S+) ([%d%.]+)')
    return name, tonumber(t)
end
function M.note() return read() end              -- the window the mouse is on (another addon's or ours), or nil
function M.release()
    if not S.on then return end
    S.on, S.rect = false, nil
    local n = read()
    if n and n.name == NAME then                 -- only our own note: the mouse may be on someone else's window by now
        local f = io.open(file(), 'w')
        if f then f:close() end
    end
end
function M.focused() return S.focus end
function M.focus()                               -- this window just came to the front
    S.focus, S.at = true, os.clock()
end

-- who gets the mouse at x, y: true = leave it to the other addon
local function yields(over, n)
    if not n then return false end
    if not over then return true end             -- our panel, their window
    return S.at < n.at                          -- the one that came to the front last (also when neither has the focus: a click on the game takes it from both)
end
local function settle(x, y, now)                 -- shared by the mouse and the once-a-second check
    local r = windows()
    local n_open = r and #r or 0                 -- a window or menu just opened: it's the newest, so it has the focus
    if n_open > (S.n or 0) then M.focus(); raised() elseif not r then S.focus = false end
    S.n = n_open
    local over = inside(r, x, y)
    local n = nil
    if over or (o.panel and o.panel(x, y)) then n = other(x, y, now) end
    local lose = yields(over, n)
    if over and not lose then
        local q = S.rect
        if not S.on or now or q.x ~= over.x or q.y ~= over.y or q.w ~= over.w or q.h ~= over.h then claim(over) end
    else M.release() end
    return over, lose
end

---------------------------------------------------------------- words under another addon's window
local T = {want = {}, gone = {}, size = {}, right = {}, over = {}, t = 0, said = '', said_t = 0}
do                                               -- which texts this addon has on screen (Windower's own functions still do the work)
    local W = windower.text
    T.show = W.set_visibility
    local right, delete = W.set_right_justified, W.delete
    T.ok = pcall(function()
        W.set_visibility = function(n, v)
            T.want[n] = v and true or nil
            if v and (T.gone[n] or #T.over > 0 and T.under(n)) then
                if not T.gone[n] then T.gone[n] = true; T.show(n, false) end
                return
            end
            T.gone[n] = nil
            return T.show(n, v)
        end
        if right then W.set_right_justified = function(n, v) T.right[n] = v and true or nil; return right(n, v) end end
        W.delete = function(n) T.want[n], T.gone[n], T.size[n], T.right[n] = nil, nil, nil, nil; return delete(n) end
    end)
end
function T.under(n)
    local ok, x, y = pcall(windower.text.get_location, n)
    if not ok or type(x) ~= 'number' or type(y) ~= 'number' then return false end
    local ok2, w, h = false, nil, nil            -- (a hidden text measures wrong, only its padding: what was measured before counts, or it would come back and go again)
    if not T.gone[n] or not T.size[n] then ok2, w, h = pcall(windower.text.get_extents, n) end
    if ok2 and type(w) == 'number' and type(h) == 'number' and w > 0 then T.size[n] = {w, h} end
    w, h = 1, 1
    if T.size[n] then w, h = T.size[n][1], T.size[n][2] end
    if T.right[n] then x = x - w end
    for _, c in ipairs(T.over) do
        if x < c.x2 and x + w > c.x1 and y < c.y2 and y + h > c.y1
            and not (S.at >= c.at and inside(T.mine, x + w / 2, y + h / 2)) then
            -- a big background with only a corner under the other window stays: taking it away would leave the whole
            -- window see-through (AddonManager under MiniMap's small map). The other window is drawn over it anyway.
            local ow = math.min(x + w, c.x2) - math.max(x, c.x1)
            local oh = math.min(y + h, c.y2) - math.max(y, c.y1)
            if w * h <= 4 * ow * oh or w * h < 20000 then return true end
        end
    end
    return false
end
local function ofile()
    local dir = os.getenv and (os.getenv('TEMP') or os.getenv('TMP'))
    return dir and who() and (dir .. '/windower_ontop_open_' .. S.me .. '.txt') or nil
end
-- our open windows on the list, and everyone else's off it. Addons in a game window run one after the other, so nobody's line gets lost
function T.list(now, bye)
    local p = ofile()
    if not p then return end
    T.mine = not bye and windows() or nil
    local us, key = {}, ''
    for i, b in ipairs(T.mine or {}) do
        if i <= 8 then us[#us + 1] = ('%s %d %.3f %d %d %d %d'):format(NAME, os.time(), S.at, b.x, b.y, b.x + b.w, b.y + b.h); key = ('%s|%.3f %d %d %d %d'):format(key, S.at, b.x, b.y, b.w, b.h) end
    end
    local f = io.open(p, 'r')
    local keep, over = {}, {}
    for l in (f and f:read('*a') or ''):gmatch('[^\n]+') do
        local name, t, at, x1, y1, x2, y2 = l:match('^(%S+) (%d+) ([%d%.]+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+)$')
        if name and name ~= NAME and os.time() - tonumber(t) <= 6 then
            keep[#keep + 1] = l
            over[#over + 1] = {at = tonumber(at), x1 = tonumber(x1), y1 = tonumber(y1), x2 = tonumber(x2), y2 = tonumber(y2)}
        end
    end
    if f then f:close() end
    T.seen = over                                -- everyone else's open windows (for M.behind)
    T.over = S.above and {} or over
    if key ~= T.said or #us > 0 and now - T.said_t > 2 then
        T.said, T.said_t = key, now
        for _, l in ipairs(us) do keep[#keep + 1] = l end
        f = io.open(p, 'w')
        if f then f:write(table.concat(keep, '\n') .. '\n'); f:close() end
    end
end
function T.check(now)
    T.list(now)
    if #T.over == 0 and not next(T.gone) then return end
    for n in pairs(T.want) do
        local u = T.under(n)
        if u and not T.gone[n] then T.gone[n] = true; T.show(n, false)
        elseif not u and T.gone[n] then T.gone[n] = nil; T.show(n, true) end
    end
end
function T.learn()                               -- texts made (with Windower's texts library) before this file was loaded
    for _, t in ipairs(windower.text.saved_texts or {}) do pcall(function() if t:visible() then t:visible(true) end end) end
end

-- is another addon's window, opened or clicked after ours, over this one of ours?
function M.behind(r)
    for _, c in ipairs(T.seen or {}) do
        if c.at > S.at and r.x < c.x2 and r.x + r.w > c.x1 and r.y < c.y2 and r.y + r.h > c.y1 then return true end
    end
    return false
end

function M.wrap(handler, opts)
    o = opts
    if T.ok then T.learn() end
    return function(t, x, y, delta, blocked, ...)
        if x and x >= 0 then S.x, S.y = x, y end
        if o.busy and o.busy() then return handler(t, x, y, delta, false, ...) end
        local click = t == 1 or t == 4
        -- the part that's always ours: pointing at it brings the window to the front, so its x can be clicked whatever is next to it
        if t ~= 2 and o.first and windows() and o.first(x, y) then
            if click or not S.first then S.first = true; M.release(); M.focus() end
        else S.first = nil end
        local over, lose = settle(x, y, t ~= 0 and t ~= 2)
        if lose then
            if click then S.focus = false end
            if t == 0 and not S.away then        -- let go of whatever was lit up under the mouse
                S.away = true
                handler(0, -9999, -9999, 0, false, ...)
            end
            return
        end
        S.away = false
        if click then
            if not over then S.focus = false
            elseif (not S.focus or M.behind(over)) and not blocked then      -- (also: focused, but another window came up over ours since)
                M.focus(); claim(over)
                if T.ok then T.check(os.clock()) end         -- our words come back at once
                if o.raise then pcall(o.raise) end
                raised()
            end
        end
        return handler(t, x, y, delta, blocked and not (over and S.focus), ...)
    end
end

local last = 0
windower.register_event('prerender', function()  -- keeps the note fresh, and notices windows opening or closing
    local now = os.clock()
    if o and T.ok and now - T.t > 0.2 then
        T.t = now
        if now - (T.look or -9) > 1 then T.look = now; T.away = windower.has_focus and windower.has_focus() == false end
        if not T.away or now - (T.slow or -9) > 1 then T.slow = now; T.check(now) end       -- (a game window you're not in: once a second)
    end
    if not o or not S.x or now - last < 1 then return end
    last = now
    if S.on or windows() then settle(S.x, S.y, true) else S.n, S.focus = 0, false end
end)
windower.register_event('unload', function() M.release(); if T.said ~= '' then T.list(os.clock(), true) end end)

return M
