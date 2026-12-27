-- gamebuild.lua: is this still the game version the fixed memory places were found on?
-- A game update can move them, and what is read there afterwards would be some other number. So the game's own build
-- stamp (in the header of FFXiMain.dll) is kept per character, and when it changes, whatever reads those places is
-- paused until you say it's right again. It only reads: nothing in the game is changed.
local M = {}

-- read(offset, size) -> a number from FFXiMain.dll, as the menu helpers give it
function M.stamp(read)
    if type(read) ~= 'function' then return nil end
    local ok, s = pcall(function()
        local pe = read(0x3C, 4)
        if not pe or pe < 0x40 or pe > 0x1000 or read(pe, 4) ~= 0x4550 then return nil end
        local time, size = read(pe + 8, 4), read(pe + 0x50, 4)
        return time and size and ('%.0f-%.0f'):format(time, size) or nil
    end)
    return ok and s or nil
end
local function keep(path, s)
    local f = io.open(path, 'w')
    if f then f:write(s, '\n'); f:close() end
end
-- -> true (same build, or the first time), false (another build), nil (can't tell)
function M.check(read, path)
    local s = M.stamp(read)
    if not s then return nil end
    local f = io.open(path, 'r')
    local old = f and f:read('*l')
    if f then f:close() end
    if not old or not old:match('^%d+%-%d+$') then keep(path, s); return true end
    return old == s
end
function M.accept(read, path)
    local s = M.stamp(read)
    if s then keep(path, s) end
    return s ~= nil
end
return M
