--[[
    retire - for an addon that replaces an older one: offers to rename the old addon's folder to <name>OLD, so it
    can't be loaded by mistake next to this one. For Windower 4.
    Copyright (c) 2026, Draylo. Free to copy into any addon, with this notice.

    What it does:
      * when you log in or load the addon, it looks in your addons folder for the old addon. If it's there, it says
        so in the chat log once (one game window says it, not all of them) and asks you. Nothing is changed by itself.
      * only when you type the command below does it unload the old addon in that window and rename its folder,
        e.g. InvSpace to InvSpaceOLD. Nothing is deleted: rename it back by hand, or with  retire undo.

    In game (with the addon's own command):
      retire          unload the old addon and rename its folder to <name>OLD
      retire undo     rename it back
      retire no       don't ask again
]]
local M = {}
local OLD = {}                                   -- the old addons' folder names, from setup()
local QUIET = 60                                 -- seconds: with several game windows, the first one asks, the rest don't

local function name() return _addon and _addon.name or 'addon' end
local function command()                         -- the shortest one
    local best = _addon.command
    for _, c in ipairs(_addon.commands or {}) do if not best or #c < #best then best = c end end
    return '//' .. (best or name():lower())
end
local function say(s, color) windower.add_to_chat(color or 207, '[' .. name() .. '] ' .. s) end

---------------------------------------------------------------- folders and small files
local ADDONS = windower.addon_path .. '../'
local function has(dir)
    if windower.dir_exists then return windower.dir_exists(dir) end
    local ok, _, code = os.rename(dir, dir)      -- (renaming a folder to itself: is it there?)
    return ok or code == 13
end
local function read(p)
    local f = io.open(p, 'rb')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    return s
end
local function write(p, s)
    local f = io.open(p, 'wb')
    if not f then return false end
    f:write(s)
    f:close()
    return true
end
local NO, ASKED = windower.addon_path .. 'retire_no.txt', windower.addon_path .. 'retire_asked.txt'

-- the old addons that are still there
local function present()
    local l = {}
    for _, old in ipairs(OLD) do if has(ADDONS .. old) then l[#l + 1] = old end end
    return l
end
-- InvSpaceOLD, or InvSpaceOLD2 if that's taken already
local function free_name(old)
    local t, n = old .. 'OLD', 2
    while has(ADDONS .. t) do t, n = old .. 'OLD' .. n, n + 1 end
    return t
end
-- ticked in Windower's launcher? Then the launcher would download it again
local function in_launcher(old)
    local txt = (read((windower.windower_path or '') .. 'settings.xml') or ''):lower()
    return txt:find('<addon>' .. old:lower() .. '</addon>', 1, true) ~= nil
end
local function launcher_note(l)
    local t = {}
    for _, old in ipairs(l) do if in_launcher(old) then t[#t + 1] = old end end
    if #t > 0 then
        say(table.concat(t, ', ') .. ' is ticked in the Windower launcher\'s addon list: untick it there too, '
            .. 'or the launcher downloads it again.')
    end
end

---------------------------------------------------------------- asking
local asked = false
local function offer()
    if asked or read(NO) then return end
    local l = present()
    if #l == 0 then return end
    asked = true
    local last = tonumber(read(ASKED) or '')
    if last and os.time() - last < QUIET then return end      -- another game window just asked
    write(ASKED, tostring(os.time()))
    local list = table.concat(l, ' and ')
    say(('This replaces %s, which is still in your addons folder. %s retire renames it to %s so it can\'t be loaded '
        .. 'by mistake (nothing is deleted). %s retire no: don\'t ask again.'):format(list, command(),
        l[1] .. 'OLD', command()))
end

function M.setup(old)
    OLD = type(old) == 'table' and old or {old}
    windower.register_event('load', function()
        if windower.ffxi.get_info().logged_in then coroutine.schedule(offer, 10) end
    end)
    windower.register_event('login', function() coroutine.schedule(offer, 15) end)
    return M
end

---------------------------------------------------------------- the command
local function retire()
    local l = present()
    if #l == 0 then return say('The old addon isn\'t in your addons folder (already done).') end
    for _, old in ipairs(l) do windower.send_command('lua u ' .. old) end
    say('Unloading ' .. table.concat(l, ' and ') .. '...')
    coroutine.schedule(function()
        for _, old in ipairs(l) do
            local to = free_name(old)
            local ok, err = os.rename(ADDONS .. old, ADDONS .. to)
            if ok then say(old .. ' renamed to ' .. to .. '. ' .. (to == old .. 'OLD' and command() .. ' retire undo puts it back.'
                or 'Rename it back by hand if you want it again.'))
            else say(old .. ' could not be renamed (' .. tostring(err) .. '). Close anything that has it open and try again.') end
        end
        launcher_note(l)
        say('If another game window still runs it, //lua u ' .. l[1] .. ' there (or it stops when that window closes).')
    end, 1.5)
end

local function undo()
    local done = 0
    for _, old in ipairs(OLD) do
        if not has(ADDONS .. old) and has(ADDONS .. old .. 'OLD') then
            local ok, err = os.rename(ADDONS .. old .. 'OLD', ADDONS .. old)
            if ok then done = done + 1; say(old .. 'OLD renamed back to ' .. old .. '.')
            else say(old .. 'OLD could not be renamed back (' .. tostring(err) .. ').') end
        end
    end
    if done == 0 then say('Nothing to put back.') end
end

-- call from the addon command handler; true when it was ours
function M.command(cmd, arg)
    if not cmd or cmd:lower() ~= 'retire' then return false end
    arg = arg and arg:lower() or ''
    if arg == 'undo' then undo()
    elseif arg == 'no' then write(NO, 'no'); say('Won\'t ask again. ' .. command() .. ' retire still works.')
    else retire() end
    return true
end

return M
