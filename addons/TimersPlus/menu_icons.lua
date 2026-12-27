-- TimersPlus: the game's own menu icons for spells, abilities and weapon skills
--   menu_icons.bin holds them, drawn from the XIPivot "Icons" pack (ROM/280/15 and ROM/324/95: the pictures and
--   the table that says which icon number uses which picture, tint and tier numeral). Windower's data gives each
--   spell / ability its icon number. An icon is written to icons/menu/<number>.png the first time it's needed.
--   A few abilities only have a plain "Ab" square in the game (runes, wards...): those use the pack's status icon.
local I = {}
local BIN, DIR = windower.addon_path .. 'menu_icons.bin', windower.addon_path .. 'icons/menu/'
local index, base

local function load_index()
    index = {}
    local f = io.open(BIN, 'rb')
    if not f then return end
    local head = f:read(12) or ''
    local n = tonumber(head:match('^HICO(%d+)$'))
    local s = n and f:read(n) or ''
    f:close()
    base = 12 + (n or 0)
    for k, o, l in s:gmatch('([^=;]+)=(%d+):(%d+);') do index[k] = {tonumber(o), tonumber(l)} end
end

local ready = {}
local function file(key)
    if ready[key] ~= nil then return ready[key] end
    if not index then load_index() end
    local e = index[key]
    if not e then ready[key] = false; return false end
    local path = DIR .. key .. '.png'
    if not windower.file_exists(path) then
        if not windower.dir_exists(windower.addon_path .. 'icons/') then windower.create_dir(windower.addon_path .. 'icons/') end
        if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
        local f = io.open(BIN, 'rb')
        if not f then return false end
        f:seek('set', base + e[1])
        local s = f:read(e[2])
        f:close()
        -- several game windows may want the same one at once: each writes its own temporary file, the first one wins
        local p = windower.ffxi.get_player()
        local tmp = path .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
        local o = io.open(tmp, 'wb')
        if not o or not s then return false end
        o:write(s); o:close()
        if not windower.file_exists(path) then os.rename(tmp, path) end
        os.remove(tmp)
    end
    ready[key] = path
    return path
end

-- true = a picture shared by a whole family (the blue magic snake, the song note, the ninjutsu scroll, geo orbs)
function I.generic(x)
    local k = x and x.icon_id
    if not k or k < 0 then k = x and x.icon_id_nq end
    return not k or k < 40 or (k >= 48 and k <= 64)
end

-- x = an entry of Windower's spells / job_abilities / weapon_skills
function I.of(x)
    if not x then return nil end
    local k = x.icon_id
    if not k or k < 0 then k = x.icon_id_nq end
    if not k or k < 0 then return nil end
    if k >= 40 and k <= 47 and x.status then
        local s = file('s' .. x.status)
        if s then return s end
    end
    if k == 64 then k = 62 end                   -- physical blue magic: blank in the pack, so the plain blue magic one
    return file(tostring(k)) or nil
end

return I
