--[[
    updatecheck - says in the chat log when a newer version of this addon is out, and what changed in it. For Windower 4.
    Copyright (c) 2026, Draylo. Free to copy into any addon, with this notice.

    What it does, when you log in or load the addon:
      * reads one small text file, updates.txt, from github.com/Draylo-Azure/FFXI-Windower-Addons. Nothing about you or your
        characters is sent, and nothing is downloaded or installed: you get a message, the rest is up to you.
      * the file is read at most once an hour for all these addons and all your game windows together (a copy is kept in the
        PC's temp folder), and bit by bit, so the game doesn't stop for it. No internet: no message.
      * with several game windows open, one of them says it: the one you're looking at if it can.

    In game (with the addon's own command):
      updates            look now
      updates off | on   for this addon
      updates offall | onall   for every addon that uses this file
]]
local M = {}
local HOST, FILE = 'raw.githubusercontent.com', '/Draylo-Azure/FFXI-Windower-Addons/main/updates.txt'
local PAGE = 'github.com/Draylo-Azure/FFXI-Windower-Addons'
local HELP = 'Need help? Message Draylo on Discord: @Draylo'      -- under a new version, and under the addon's help
local HEAD = '# Draylo addon updates'            -- the file starts with this; anything else isn't used
local HOUR, SHOWN = 3600, 3                      -- how long a copy is good; the most versions described at once

local function name() return _addon and _addon.name or 'addon' end
local function command()                         -- the shortest one
    local best = _addon.command
    for _, c in ipairs(_addon.commands or {}) do if not best or #c < #best then best = c end end
    return '//' .. (best or name():lower())
end
local function say(s, color) windower.add_to_chat(color or 207, '[' .. name() .. '] ' .. s) end

---------------------------------------------------------------- small files
local function temp(what)
    local dir = os.getenv('TEMP') or os.getenv('TMP')
    return dir and dir .. '/windower_draylo_' .. what .. '.txt'
end
local function read(p)
    local f = p and io.open(p, 'rb')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    return s
end
local function write(p, s)
    local f = p and io.open(p, 'wb')
    if not f then return false end
    f:write(s)
    f:close()
    return true
end
local function off_file(all) return windower.addon_path .. (all and '../draylo_updates_off.txt' or 'updates_off.txt') end
local function is_off() return read(off_file(true)) ~= nil or read(off_file()) ~= nil end

---------------------------------------------------------------- versions
-- 1.59.1 against 1.60: number by number, so letters between them don't matter (2.1.0-draylo.3)
function M.newer(a, b)                           -- is a newer than b?
    local x, y = {}, {}
    for n in tostring(a):gmatch('%d+') do x[#x + 1] = tonumber(n) end
    for n in tostring(b):gmatch('%d+') do y[#y + 1] = tonumber(n) end
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end
-- the versions of this addon that are newer than the one that's loaded, newest first
function M.list(text, who, mine)
    local l, on = {}, false
    for line in (text .. '\n'):gmatch('(.-)\r?\n') do
        local part = line:match('^%[(.-)%]%s*$')
        if part then on = part:lower() == who:lower()
        elseif on and line:sub(1, 1) ~= '#' then
            local v, what = line:match('^%s*(%S+)%s*|%s*(.-)%s*$')
            if v and M.newer(v, mine) then
                -- printable letters only: it can only ever show as words
                l[#l + 1] = {v = v:gsub('[^%w%.%-]', ''):sub(1, 24), what = what:gsub('[^\32-\126]', ''):sub(1, 300)}
            end
        end
    end
    table.sort(l, function(a, b) return M.newer(a.v, b.v) end)
    return l
end

---------------------------------------------------------------- reading the file, a little at a time
local function fetch()
    local ok, socket = pcall(require, 'socket')
    local ok2, ssl = pcall(require, 'ssl')
    if not ok or not ok2 or type(socket) ~= 'table' or type(ssl) ~= 'table' then return nil end
    local till = os.time() + 20
    local function wait() coroutine.sleep(0.1); return os.time() < till end
    local c = socket.tcp()
    if not c then return nil end
    c:settimeout(0)
    local function quit() pcall(function() c:close() end) end
    local done, err = c:connect(HOST, 443)
    if not done and err ~= 'timeout' and not tostring(err):find('progress') then quit(); return nil end
    while not done do                            -- being connected
        local _, w = socket.select(nil, {c}, 0)
        if w and w[1] then done = true elseif not wait() then quit(); return nil end
    end
    local s = ssl.wrap(c, {mode = 'client', protocol = 'any', options = {'all', 'no_sslv2', 'no_sslv3', 'no_tlsv1'}, verify = 'none'})
    if not s then quit(); return nil end
    c = s
    c:settimeout(0)
    if c.sni then c:sni(HOST) end
    while true do
        local good, why = c:dohandshake()
        if good then break end
        if why ~= 'wantread' and why ~= 'wantwrite' and why ~= 'timeout' or not wait() then quit(); return nil end
    end
    local ask, at = 'GET ' .. FILE .. ' HTTP/1.0\r\nHost: ' .. HOST .. '\r\nUser-Agent: Windower addon\r\nConnection: close\r\n\r\n', 1
    while at <= #ask do
        local sent, why, part = c:send(ask, at)
        at = (sent or part or at - 1) + 1
        if not sent and why ~= 'wantread' and why ~= 'wantwrite' and why ~= 'timeout' then quit(); return nil end
        if at <= #ask and not wait() then quit(); return nil end
    end
    local got, ended = '', false
    while true do
        local all, why, part = c:receive(8192)
        got = got .. (all or part or '')
        local head, body = got:match('^(.-)\r\n\r\n(.*)$')
        local long = head and tonumber(head:lower():match('\ncontent%-length:%s*(%d+)'))
        if long and #body >= long or ended or #got > 200000 then      -- all of it is here (or it isn't coming)
            quit()
            if not head or not head:match('^HTTP/%d%.%d 200') or long and #body < long or body:sub(1, #HEAD) ~= HEAD then return nil end
            return body
        end
        if not all then
            if why ~= 'wantread' and why ~= 'wantwrite' and why ~= 'timeout' then ended = why == 'closed' or long ~= nil; if not ended then quit(); return nil end
            elseif not wait() then quit(); return nil end
        end
    end
end

---------------------------------------------------------------- one copy for all addons and all game windows
local function copy()                            -- the text, and how old it is in seconds
    local s = read(temp('updates'))
    local t, text = (s or ''):match('^(%d+)\n(.*)$')
    if not t or text:sub(1, #HEAD) ~= HEAD then return nil end
    local age = os.time() - tonumber(t)
    return text, age >= 0 and age or 1e9
end
local function unique() return tostring(os.time()) .. '_' .. tostring(M):gsub('%W', '') .. '_' .. math.random(1e6) end
local function turn(again)                       -- mine to read it? Only one at a time: renaming fails when the name is taken
    local lock, mine = temp('updates_busy'), temp('updates_' .. unique())
    local t, failed = (read(lock) or ''):match('^(%d+)(.*)$')
    t = tonumber(t)
    if t and math.abs(os.time() - t) < (failed == '' and 25 or again and 0 or 600) then return false, failed ~= '' end      -- someone is at it, or it failed a moment ago
    if t or read(lock) then os.remove(lock) end
    if not write(mine, tostring(os.time())) then return false end
    if os.rename(mine, lock) then return true end
    os.remove(mine)
    return false
end
local function text(again)                       -- inside a coroutine. again: asked by hand, so a copy is good for a minute only
    local good = again and 60 or HOUR
    for _ = 1, 30 do
        local s, age = copy()
        if s and age < good then return s end
        local ours, failed = turn(again)
        if failed then return s end
        if ours then
            local new = fetch()
            if not new then write(temp('updates_busy'), os.time() .. ' failed'); return s end      -- nobody tries again by itself for ten minutes
            local p, tmp = temp('updates'), temp('updates_' .. unique())
            if write(tmp, os.time() .. '\n' .. new) then
                os.remove(p)
                if not os.rename(tmp, p) then os.remove(tmp) end
            end
            os.remove(temp('updates_busy'))
            return new
        end
        coroutine.sleep(1)
    end
    return (copy())
end

---------------------------------------------------------------- saying it
local function mine_to_say(v)                    -- one game window says it; the same character again (a reload) always does
    local p = windower.ffxi.get_player()
    local me = p and p.name or '?'
    local f = temp('updates_said_' .. name():gsub('%W', ''))
    local function other()
        local who, ver, t = (read(f) or ''):match('^(%S+) (%S+) (%d+)$')
        return who and who ~= me and ver == v and math.abs(os.time() - tonumber(t)) < 600
    end
    if other() then return false end
    write(f, me .. ' ' .. v .. ' ' .. os.time())
    coroutine.sleep(0.5)
    return not other()                           -- (two at the same moment: the last one to write)
end
local function tell(l, quiet)
    say('Version ' .. l[1].v .. ' is out (you have ' .. tostring(_addon.version) .. ').', 158)
    for i = 1, math.min(#l, SHOWN) do say('  ' .. l[i].v .. ': ' .. l[i].what) end
    if #l > SHOWN then say('  and ' .. #l - SHOWN .. ' more before that.') end
    say('  Get it: ' .. PAGE .. (quiet and '' or '   (' .. command() .. ' updates off: don\'t tell me)'))
    say('  ' .. HELP)
end
local run = 0
local function look(again)
    run = run + 1
    local this = run
    if not again then
        coroutine.sleep(5 + math.random() * 3)
        if this ~= run or is_off() or not windower.ffxi.get_info().logged_in then return end
    end
    local s = text(again)
    if this ~= run then return end
    if not s then if again then say('Couldn\'t read the list of updates. Try again later, or see ' .. PAGE, 123) end return end
    local l = M.list(s, name(), _addon.version)
    if #l == 0 then if again then say('You have the newest version (' .. tostring(_addon.version) .. ').', 158); say('  ' .. HELP) end return end
    if not again then
        if not windower.has_focus() then coroutine.sleep(4) end
        if this ~= run or not mine_to_say(l[1].v) then return end
    end
    tell(l, again)
end
local function start(again) coroutine.schedule(function() look(again) end, 0.1) end

-- In the addon's command handler, first thing: if updatecheck.command(cmd, arg) then return end
function M.command(cmd, arg)
    if cmd and cmd:lower() == 'help' then coroutine.schedule(function() say(HELP) end, 0.3) end      -- after the addon's own lines
    if not cmd or cmd:lower() ~= 'updates' then return false end
    arg = (arg or ''):lower()
    if arg == 'off' then write(off_file(), 'off'); say('It won\'t tell you about new versions any more. ' .. command() .. ' updates on: again.')
    elseif arg == 'offall' then write(off_file(true), 'off'); say('None of Draylo\'s addons will tell you about new versions any more. ' .. command() .. ' updates onall: again.')
    elseif arg == 'on' or arg == 'onall' then
        os.remove(off_file())
        if arg == 'onall' then os.remove(off_file(true)) end
        say(is_off() and 'It\'s still off for all of them: ' .. command() .. ' updates onall' or 'It tells you when a new version is out.')
    else say('Looking for a new version...'); start(true) end
    return true
end

windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function() start() end)
windower.register_event('logout', function() run = run + 1 end)
return M
